import 'dart:async';

import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/template.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

sealed class LatencyTestState {
  const LatencyTestState();
}

class const LatencyIdle() extends LatencyTestState;

class const LatencyLoading() extends LatencyTestState;

class const LatencyTimeout() extends LatencyTestState;

class const LatencyResult(
  final int milliseconds,
) extends LatencyTestState;

Dio? latencyTestClient;
String? latencyClientProxyAddress;

final Map<String, DateTime> warmedHostTimestamps = {};
final Map<String, Future<void>> pendingWarmupTasks = {};

const Duration latencyWarmupValidDuration = Duration(seconds: 25);

void disposeLatencyTestClient() {
  latencyTestClient?.close(force: true);
  latencyTestClient = null;
  latencyClientProxyAddress = null;
  warmedHostTimestamps.clear();
  pendingWarmupTasks.clear();
}

Dio getLatencyTestClient(String proxyAddress) {
  if (latencyTestClient != null && latencyClientProxyAddress == proxyAddress) {
    return latencyTestClient!;
  }

  latencyTestClient?.close(force: true);
  warmedHostTimestamps.clear();
  pendingWarmupTasks.clear();

  final newClient = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 5),
      sendTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 5),
      followRedirects: false,
      validateStatus: (status) => status != null && status < 500,
    ),
  );

  newClient.httpClientAdapter = HttpApiClient.configHTTPProxySetting(proxyAddress);

  latencyTestClient = newClient;
  latencyClientProxyAddress = proxyAddress;

  return newClient;
}

Future<void> ensureLatencyConnectionWarmed({
  required Dio dio,
  required String targetUrl,
  required String hostKey,
  required Options requestOptions,
}) async {
  final lastWarmedAt = warmedHostTimestamps[hostKey];

  if (
    lastWarmedAt != null &&
    DateTime.now().difference(lastWarmedAt) < latencyWarmupValidDuration
  ) {
    return;
  }

  final existingTask = pendingWarmupTasks[hostKey];
  if (existingTask != null) {
    await existingTask;
    return;
  }

  final warmupFuture = dio
    .head(targetUrl, options: requestOptions)
    .timeout(const Duration(seconds: 5))
    .then((_) {
      warmedHostTimestamps[hostKey] = DateTime.now();
    });

  pendingWarmupTasks[hostKey] = warmupFuture;

  try {
    await warmupFuture;
  } finally {
    pendingWarmupTasks.remove(hostKey);
  }
}

Future<int> checkLatency({String targetUrl = "", String? proxyAddress}) async {
  final stopwatch = Stopwatch();
  final activeProxy = (proxyAddress ?? "").trim();
  final parsedUri = Uri.tryParse(targetUrl);

  if (parsedUri == null || parsedUri.host.isEmpty) return -1;

  final hostKey = "$activeProxy|${parsedUri.scheme}://${parsedUri.host}:${parsedUri.port}";

  final requestOptions = Options(
    followRedirects: false,
    validateStatus: (status) => status != null && status < 500,
  );

  try {
    final dio = getLatencyTestClient(activeProxy);

    await ensureLatencyConnectionWarmed(
      dio: dio,
      targetUrl: targetUrl,
      hostKey: hostKey,
      requestOptions: requestOptions,
    );

    stopwatch.start();

    await dio
      .head(targetUrl, options: requestOptions)
      .timeout(const Duration(seconds: 5));

    stopwatch.stop();
    warmedHostTimestamps[hostKey] = DateTime.now();

    return stopwatch.elapsedMilliseconds;
  } on DioException catch (e) {
    debugPrint("[Network Latency] ${extractDioException(e)}");
    warmedHostTimestamps.remove(hostKey);
    stopwatch.stop();
    return -1;
  } on TimeoutException {
    warmedHostTimestamps.remove(hostKey);
    stopwatch.stop();
    return -1;
  } catch (e) {
    debugPrint("[Network Latency] unexpected error: $e");
    warmedHostTimestamps.remove(hostKey);
    stopwatch.stop();
    return -1;
  }
}
