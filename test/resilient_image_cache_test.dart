@Tags(['network'])
library;

import 'dart:async';
import 'dart:io';

import 'package:bangu_lite/internal/bangumi_mirror.dart';
import 'package:bangu_lite/internal/proxy_cache.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

class SequenceHttpClient(
  final Future<http.StreamedResponse> Function(http.BaseRequest request) handler,
) extends http.BaseClient {
  final List<http.BaseRequest> requests = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    requests.add(request);
    return handler(request);
  }
}

void main() {
  tearDown(() {
    BangumiHostConfig.applyConfig(isMirrorMode: false);
  });

  test('ResilientImageFileService retries with Connection: close on mid-stream disconnect', () async {
    int calls = 0;
    final client = SequenceHttpClient((request) async {
      calls++;
      if (calls == 1) {
        final controller = StreamController<List<int>>();
        controller.add([0xFF, 0xD8, 0xFF]);
        controller.addError(
          http.ClientException('Connection closed while receiving data', request.url),
        );
        unawaited(controller.close());
        return http.StreamedResponse(
          controller.stream,
          200,
          contentLength: 100,
          headers: {'content-type': 'image/jpeg'},
          request: request,
        );
      }

      return http.StreamedResponse(
        Stream<List<int>>.value([0xFF, 0xD8, 0xFF, 0xD9]),
        200,
        contentLength: 4,
        headers: {'content-type': 'image/jpeg'},
        request: request,
      );
    });

    final service = ResilientImageFileService(
      httpClient: client,
      retryDelay: Duration.zero,
    );

    final response = await service.get(
      'https://lain.bgm.lat/pic/photo/l/19/57/138463_sUZdM.jpg',
    );

    expect(response.statusCode, 200);
    expect(calls, 2);
    expect(client.requests[1].headers[HttpHeaders.connectionHeader], 'close');
    final bytes = await response.content.expand((chunk) => chunk).toList();
    expect(bytes, [0xFF, 0xD8, 0xFF, 0xD9]);
    expect(response.fileExtension, '.jpg');
  });

  test('ResilientImageFileService falls back from lain.bgm.lat to wsrv.nl and WordPress on official host', () async {
    BangumiHostConfig.applyConfig(isMirrorMode: true, mirrorMode: 'bgm.lat');

    final client = SequenceHttpClient((request) async {
      final url = request.url.toString();
      if (url.contains('lain.bgm.lat')) {
        throw http.ClientException('Connection closed while receiving data', request.url);
      }
      if (url.contains('wsrv.nl')) {
        return http.StreamedResponse(
          Stream<List<int>>.value([1, 2, 3, 4]),
          200,
          contentLength: 4,
          headers: {'content-type': 'image/webp'},
          request: request,
        );
      }
      throw StateError('Unexpected request: $url');
    });

    final service = ResilientImageFileService(
      httpClient: client,
      retryDelay: Duration.zero,
    );

    final response = await service.get(
      'https://lain.bgm.lat/pic/photo/l/19/57/138463_sUZdM.jpg',
      headers: {HttpHeaders.ifNoneMatchHeader: '"old-etag"'},
    );

    expect(response.statusCode, 200);
    expect(client.requests.length, 3);
    expect(client.requests[2].url.host, 'wsrv.nl');
    expect(
      client.requests[2].url.toString(),
      contains(Uri.encodeComponent('https://lain.bgm.tv/pic/photo/l/19/57/138463_sUZdM.jpg')),
    );
    expect(client.requests[2].headers.containsKey(HttpHeaders.ifNoneMatchHeader), isFalse);
    expect(response.fileExtension, '.webp');
  });

  test('ResilientImageFileService treats truncated body as failure and falls back to WordPress if wsrv fails', () async {
    BangumiHostConfig.applyConfig(isMirrorMode: true, mirrorMode: 'bgm.lat');

    final client = SequenceHttpClient((request) async {
      final url = request.url.toString();
      if (url.contains('lain.bgm.lat')) {
        // Content-Length 声明 100 字节但仅返回 2 字节，应判定为截断并触发回退
        return http.StreamedResponse(
          Stream<List<int>>.value([0xFF, 0xD8]),
          200,
          contentLength: 100,
          headers: {'content-type': 'image/jpeg'},
          request: request,
        );
      }
      if (url.contains('wsrv.nl')) {
        return http.StreamedResponse(
          const Stream<List<int>>.empty(),
          502,
          request: request,
        );
      }
      if (url.contains('i1.wp.com')) {
        return http.StreamedResponse(
          Stream<List<int>>.value([0x89, 0x50, 0x4E, 0x47]),
          200,
          contentLength: 4,
          headers: {'content-type': 'image/png'},
          request: request,
        );
      }
      throw StateError('Unexpected request: $url');
    });

    final service = ResilientImageFileService(
      httpClient: client,
      retryDelay: Duration.zero,
    );

    final response = await service.get(
      'https://lain.bgm.lat/pic/photo/l/19/57/138463_sUZdM.jpg',
    );

    expect(response.statusCode, 200);
    expect(client.requests.length, 4);
    expect(client.requests[3].url.toString(), 'https://i1.wp.com/lain.bgm.tv/pic/photo/l/19/57/138463_sUZdM.jpg');
    expect(response.fileExtension, '.png');
  });

  test('ResilientImageFileService does not retry permanent 404 responses', () async {
    BangumiHostConfig.applyConfig(isMirrorMode: true, mirrorMode: 'bgm.lat');

    final client = SequenceHttpClient((request) async {
      return http.StreamedResponse(
        const Stream<List<int>>.empty(),
        404,
        request: request,
      );
    });

    final service = ResilientImageFileService(
      httpClient: client,
      retryDelay: Duration.zero,
    );

    final response = await service.get(
      'https://lain.bgm.lat/pic/photo/l/19/57/missing.jpg',
    );

    expect(response.statusCode, 404);
    expect(client.requests.length, 1);
  });

  test('BangumiHostConfig recognizes lain.bgm.lat resource URL even when mirror mode is off', () {
    BangumiHostConfig.applyConfig(isMirrorMode: false);

    expect(
      BangumiHostConfig.isBangumiResourceUrl('https://lain.bgm.lat/pic/cover/c/12/34/56.jpg'),
      isTrue,
    );
    expect(
      BangumiHostConfig.toOfficialResourceUrl('https://lain.bgm.lat/pic/cover/c/12/34/56.jpg'),
      'https://lain.bgm.tv/pic/cover/c/12/34/56.jpg',
    );
  });
}
