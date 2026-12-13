import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:bangu_lite/internal/bangumi_mirror.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

/// 带连接复位重试、流读取超时与 Bangumi 图床中转回退（wsrv.nl -> WordPress）的图片下载服务。
class ResilientImageFileService({
  required final http.Client httpClient,
  final Duration requestTimeout = const Duration(seconds: 10),
  final Duration bodyChunkTimeout = const Duration(seconds: 10),
  final Duration retryDelay = const Duration(milliseconds: 120),
  int concurrentFetches = 6,
}) extends FileService {
  this {
    this.concurrentFetches = concurrentFetches;
  }

  static bool isRetryableStatusCode(int statusCode) {
    return statusCode == HttpStatus.forbidden ||
      statusCode == HttpStatus.requestTimeout ||
      statusCode == HttpStatus.tooManyRequests ||
      statusCode >= 500;
  }

  /// 仅对 Bangumi 图床（官方或镜像 lainHost）构造中转回退链路，避免外部任意 URL 被意外改写。
  static List<String> buildFallbackUrls(String url) {
    if (!BangumiHostConfig.isBangumiResourceUrl(url)) return const [];

    final String officialUrl = BangumiHostConfig.toOfficialResourceUrl(url);
    final List<String> fallbacks = [];

    final String wsrvUrl = convertWsrvImageUri(officialUrl);
    if (wsrvUrl.isNotEmpty && wsrvUrl != url) {
      fallbacks.add(wsrvUrl);
    }

    final String wpUrl = convertProxyImageUri(officialUrl);
    if (wpUrl.isNotEmpty && wpUrl != url && !fallbacks.contains(wpUrl)) {
      fallbacks.add(wpUrl);
    }

    return fallbacks;
  }

  @override
  Future<FileServiceResponse> get(
    String url, {
    Map<String, String>? headers,
  }) async {
    Object? lastError;
    StackTrace? lastStackTrace;
    FileServiceResponse? lastErrorResponse;

    // 第一阶段：原始地址最多尝试 2 次；第 2 次强制关闭长连接，绕开已失效的 keep-alive socket
    for (int attempt = 0; attempt < 2; attempt++) {
      final requestHeaders = <String, String>{...?headers};
      if (attempt > 0) {
        requestHeaders[HttpHeaders.connectionHeader] = 'close';
        if (retryDelay > Duration.zero) {
          await Future<void>.delayed(retryDelay);
        }
      }

      try {
        final response = await fetchBuffered(url, requestHeaders);
        if (
          response.statusCode == HttpStatus.ok ||
          response.statusCode == HttpStatus.accepted ||
          response.statusCode == HttpStatus.notModified
        ) {
          return response;
        }

        if (!isRetryableStatusCode(response.statusCode)) {
          return response;
        }

        lastErrorResponse = response;
        lastError = HttpException(
          'HTTP ${response.statusCode} while fetching image',
          uri: Uri.tryParse(url),
        );
        lastStackTrace = StackTrace.current;
      } catch (e, stackTrace) {
        lastError = e;
        lastStackTrace = stackTrace;
      }
    }

    // 第二阶段：Bangumi 图床失败后按顺序自动回退到 wsrv.nl -> WordPress，仍缓存到原 url 键下
    for (final fallbackUrl in buildFallbackUrls(url)) {
      final fallbackHeaders = <String, String>{...?headers}
        ..removeWhere((key, _) => key.toLowerCase() == HttpHeaders.ifNoneMatchHeader)
        ..[HttpHeaders.connectionHeader] = 'close';

      debugPrint('[ImageCache Fallback] $url => $fallbackUrl');

      try {
        final response = await fetchBuffered(fallbackUrl, fallbackHeaders);
        if (
          response.statusCode == HttpStatus.ok ||
          response.statusCode == HttpStatus.accepted
        ) {
          return response;
        }

        lastErrorResponse ??= response;
      } catch (e, stackTrace) {
        lastError = e;
        lastStackTrace = stackTrace;
      }
    }

    if (lastErrorResponse != null) {
      return lastErrorResponse;
    }

    if (lastError != null) {
      Error.throwWithStackTrace(lastError, lastStackTrace ?? StackTrace.current);
    }

    throw http.ClientException('Failed to fetch image', Uri.tryParse(url));
  }

  Future<FileServiceResponse> fetchBuffered(
    String targetUrl,
    Map<String, String> requestHeaders,
  ) async {
    final uri = Uri.parse(targetUrl);
    final req = http.Request('GET', uri)..headers.addAll(requestHeaders);

    final streamedResponse = await httpClient.send(req).timeout(requestTimeout);
    final normalizedHeaders = <String, String>{
      for (final entry in streamedResponse.headers.entries)
        entry.key.toLowerCase(): entry.value,
    };

    if (
      streamedResponse.statusCode != HttpStatus.ok &&
      streamedResponse.statusCode != HttpStatus.accepted
    ) {
      try {
        await streamedResponse.stream.drain<void>().timeout(const Duration(seconds: 2));
      } catch (_) {}

      return HttpGetResponse(
        http.StreamedResponse(
          Stream<List<int>>.value(Uint8List(0)),
          streamedResponse.statusCode,
          contentLength: 0,
          headers: normalizedHeaders,
          request: req,
        ),
        uri,
      );
    }

    final builder = BytesBuilder(copy: false);
    await for (final chunk in streamedResponse.stream.timeout(bodyChunkTimeout)) {
      builder.add(chunk);
    }

    final bytes = builder.takeBytes();
    final int? expectedLength = streamedResponse.contentLength;
    if (
      expectedLength != null &&
      expectedLength > 0 &&
      bytes.length < expectedLength
    ) {
      throw http.ClientException(
        'Connection closed while receiving data (${bytes.length}/$expectedLength)',
        uri,
      );
    }

    if (bytes.isEmpty) {
      throw http.ClientException('Empty image response body', uri);
    }

    return HttpGetResponse(
      http.StreamedResponse(
        Stream<List<int>>.value(bytes),
        streamedResponse.statusCode,
        contentLength: bytes.length,
        headers: normalizedHeaders,
        request: req,
      ),
      uri,
    );
  }
}

/// 统一的图片缓存管理器：直连与代理各自持有独立复用的客户端，避免同页混用直连/代理图片时互相关闭在途连接。
class ProxyCacheManager extends CacheManager with ImageCacheManager {
  static const key = 'libCachedImageData';

  static ProxyCacheManager? directInstance;
  static ProxyCacheManager? proxyInstance;
  static String currentProxyAddress = '';

  final http.Client? httpClient;

  ProxyCacheManager.create(http.Client client)
    : httpClient = client,
      super(
        Config(
          key,
          fileService: ResilientImageFileService(httpClient: client),
        ),
      );

  factory ProxyCacheManager({String proxyAddress = ''}) {
    final String normalizedAddress = proxyAddress.trim();

    if (normalizedAddress.isEmpty) {
      return directInstance ??= ProxyCacheManager.create(buildProxyClient(''));
    }

    if (proxyInstance == null || currentProxyAddress != normalizedAddress) {
      final previous = proxyInstance;
      previous?.httpClient?.close();
      if (previous != null) {
        unawaited(previous.dispose());
      }

      proxyInstance = ProxyCacheManager.create(buildProxyClient(normalizedAddress));
      currentProxyAddress = normalizedAddress;
    }

    return proxyInstance!;
  }

  static ProxyCacheManager resolve({
    required bool useProxy,
    String proxyAddress = '',
  }) {
    return ProxyCacheManager(
      proxyAddress: useProxy ? proxyAddress : '',
    );
  }

  static http.Client buildProxyClient(String proxyAddress) {
    final ioClient = HttpClient()
      ..connectionTimeout = const Duration(seconds: 8)
      ..idleTimeout = const Duration(seconds: 4)
      ..maxConnectionsPerHost = 6;

    ioClient.findProxy = (uri) {
      if (proxyAddress.isNotEmpty) return 'PROXY $proxyAddress';
      return 'DIRECT';
    };

    if (proxyAddress.isNotEmpty) {
      ioClient.badCertificateCallback = (cert, host, port) => true;
    }

    return IOClient(ioClient);
  }
}
