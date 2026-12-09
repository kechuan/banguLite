import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:bangu_lite/internal/bangumi_mirror.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

/// 缓冲完成的图片响应，避免底层流在写入磁盘缓存中途因对端提前断开而直接抛出未捕获异常。
class BufferedImageFileResponse({
  required final Uint8List bytes,
  @override required final int statusCode,
  required final Map<String, String> headers,
  required final Uri uri,
}) implements FileServiceResponse {
  final DateTime receivedTime = DateTime.now();

  String? header(String name) {
    return headers[name.toLowerCase()];
  }

  @override
  Stream<List<int>> get content => Stream<List<int>>.value(bytes);

  @override
  int? get contentLength => bytes.length;

  @override
  DateTime get validTill {
    var ageDuration = const Duration(days: 7);
    final controlHeader = header(HttpHeaders.cacheControlHeader);
    if (controlHeader != null) {
      final controlSettings = controlHeader.split(',');
      for (final setting in controlSettings) {
        final sanitizedSetting = setting.trim().toLowerCase();
        if (sanitizedSetting == 'no-cache') {
          ageDuration = Duration.zero;
        }
        if (sanitizedSetting.startsWith('max-age=')) {
          final validSeconds = int.tryParse(sanitizedSetting.split('=')[1]) ?? 0;
          if (validSeconds > 0) {
            ageDuration = Duration(seconds: validSeconds);
          }
        }
      }
    }

    return receivedTime.add(ageDuration);
  }

  @override
  String? get eTag => header(HttpHeaders.etagHeader);

  @override
  String get fileExtension {
    final contentType = header(HttpHeaders.contentTypeHeader)?.split(';').first.trim().toLowerCase();
    switch (contentType) {
      case 'image/jpeg':
      case 'image/jpg':
        return '.jpg';
      case 'image/png':
        return '.png';
      case 'image/gif':
        return '.gif';
      case 'image/webp':
        return '.webp';
      case 'image/avif':
        return '.avif';
      case 'image/svg+xml':
        return '.svg';
    }

    final path = uri.path;
    final dotIndex = path.lastIndexOf('.');
    if (dotIndex != -1 && dotIndex > path.lastIndexOf('/')) {
      final candidate = path.substring(dotIndex).toLowerCase();
      if (candidate.length <= 6) return candidate;
    }

    return '.jpg';
  }
}

/// 带连接复位重试、流读取超时与 Bangumi 图床中转回退（wsrv.nl -> WordPress）的图片下载服务。
/// 解决镜像站 Cloudflare 节点在 HTTP/1.1 并发与长连接复用下频繁触发
/// `ClientException: Connection closed while receiving data` 或卡死的问题。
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

  /// 仅对 Bangumi 图床（官方或当前镜像 lainHost）构造中转回退链路，避免外部任意 URL 被意外改写。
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
    BufferedImageFileResponse? lastErrorResponse;

    // 第一阶段：原始地址最多尝试 2 次；第 2 次强制关闭长连接，绕开 Cloudflare 已失效的 keep-alive socket
    for (int attempt = 0; attempt < 2; attempt++) {
      final requestHeaders = <String, String>{
        ...?headers,
      };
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
      } catch (e) {
        lastError = e;
      }
    }

    // 第二阶段：Bangumi 图床失败后按顺序自动回退到 wsrv.nl -> WordPress，仍缓存到原 url 键下
    final fallbackUrls = buildFallbackUrls(url);
    for (final fallbackUrl in fallbackUrls) {
      final fallbackHeaders = <String, String>{
        ...?headers,
      }
        ..remove(HttpHeaders.ifNoneMatchHeader)
        ..remove('if-none-match')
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
      } catch (e) {
        lastError = e;
      }
    }

    if (lastErrorResponse != null) {
      return lastErrorResponse;
    }

    if (lastError != null) {
      Error.throwWithStackTrace(lastError, StackTrace.current);
    }

    throw http.ClientException('Failed to fetch image', Uri.tryParse(url));
  }

  Future<BufferedImageFileResponse> fetchBuffered(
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

    if (streamedResponse.statusCode == HttpStatus.notModified) {
      await streamedResponse.stream.drain<void>();
      return BufferedImageFileResponse(
        bytes: Uint8List(0),
        statusCode: streamedResponse.statusCode,
        headers: normalizedHeaders,
        uri: uri,
      );
    }

    if (
      streamedResponse.statusCode != HttpStatus.ok &&
      streamedResponse.statusCode != HttpStatus.accepted
    ) {
      await streamedResponse.stream.drain<void>();
      return BufferedImageFileResponse(
        bytes: Uint8List(0),
        statusCode: streamedResponse.statusCode,
        headers: normalizedHeaders,
        uri: uri,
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

    return BufferedImageFileResponse(
      bytes: bytes,
      statusCode: streamedResponse.statusCode,
      headers: normalizedHeaders,
      uri: uri,
    );
  }
}

/// 统一的图片缓存管理器：直连/镜像站与代理模式均走 [ResilientImageFileService]，
/// 控制并发与连接空闲超时，并在图床异常断连时自动短连接重试及中转回退。
class ProxyCacheManager extends CacheManager with ImageCacheManager {
  static const key = 'libCachedImageData';
  static ProxyCacheManager? instance;

  static String currentProxyAddress = '';
  static bool usesResilientFileService = false;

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

    if (
      instance == null ||
      currentProxyAddress != normalizedAddress ||
      !usesResilientFileService
    ) {
      instance?.httpClient?.close();

      final http.Client client = buildProxyClient(normalizedAddress);

      instance = ProxyCacheManager.create(client);
      currentProxyAddress = normalizedAddress;
      usesResilientFileService = true;
    }

    return instance!;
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
