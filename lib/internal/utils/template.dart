import 'dart:async';
import 'dart:convert';

import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/bangumi_define/response_status_code.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

Future<T> generalRequest<T>(
  String requestUrl, {
  Map<String, dynamic>? queryParameters,
  Map<String, dynamic>? data,
  Options? options,
  UserContentActionType? userContentActionType,
  required FutureOr<T> Function(Response response) onSuccess,
  required FutureOr<T> Function(String errorMessage) onError,
  FutureOr<T> Function(String summary, String detail)? onDataError,
}) async {
  Response<dynamic>? lastResponse;

  try {
    final Response<dynamic> response = switch (userContentActionType) {
      null => await HttpApiClient.client.get(
        requestUrl,
        queryParameters: queryParameters,
        options: options ?? BangumiAPIUrls.bangumiAccessOption(),
      ),

      UserContentActionType.post => await HttpApiClient.client.post(
        requestUrl,
        queryParameters: queryParameters,
        data: data,
        options: options ?? BangumiAPIUrls.bangumiAccessOption(),
      ),

      UserContentActionType.delete => await HttpApiClient.client.delete(
        requestUrl,
        queryParameters: queryParameters,
        data: data,
        options: options ?? BangumiAPIUrls.bangumiAccessOption(),
      ),

      UserContentActionType.edit => await HttpApiClient.client.put(
        requestUrl,
        queryParameters: queryParameters,
        data: data,
        options: options ?? BangumiAPIUrls.bangumiAccessOption(),
      ),
    };

    lastResponse = response;

    final statusCode = response.statusCode;

    if (statusCode != null && statusCode >= 200 && statusCode < 300) {
      return await onSuccess(response);
    }

    return await onError('$statusCode ${response.statusMessage}');
  }

  on DioException catch (e) {
    debugPrint('[generalRequest - $requestUrl]: request error: $e');

    if (e.response?.statusCode == BangumiResponseStatusCode.unauthorized.code) {
      return await onError('${e.response?.statusCode} 登录会话已过期 请重新登录');
    }

    return await onError('${e.response?.statusCode} ${extractDioException(e)}');
  }

  catch (e) {
    debugPrint('[generalRequest - $requestUrl]: unexpected error: $e');

    final errorInfo = buildResponseErrorInfo(
      source: 'API',
      requestUrl: requestUrl,
      statusCode: lastResponse?.statusCode,
      responseData: lastResponse?.data,
      error: e,
    );

    if (onDataError != null) {
      return await onDataError(errorInfo.summary, errorInfo.detail);
    }

    return await onError(errorInfo.summary);
  }
}

//尽可能的从 DioException 中拉取有用的信息
String extractDioException(DioException e) {

  final responseData = e.response?.data;

  if (responseData is Map && responseData["message"] != null) {
    return responseData["message"].toString();
  }

  return e.response?.statusMessage ?? e.message ?? e.type.name;
}

/// 将任意响应体格式化为适合展开排查的可读文本（Map/List 走格式化 JSON，字符串/HTML 保留原始片段并限制最大长度）
String formatRawResponseData(dynamic responseData, {int maxLength = 3000}) {
  if (responseData == null) return 'null';

  String formatted;

  if (responseData is Map || responseData is List) {
    try {
      formatted = const JsonEncoder.withIndent('  ').convert(responseData);
    }

    catch (_) {
      formatted = responseData.toString();
    }
  }

  else if (responseData is String) {
    final trimmed = responseData.trim();

    if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
      try {
        final decoded = jsonDecode(trimmed);
        formatted = const JsonEncoder.withIndent('  ').convert(decoded);
      }

      catch (_) {
        formatted = trimmed;
      }
    }

    else {
      formatted = trimmed;
    }
  }

  else {
    formatted = responseData.toString();
  }

  if (formatted.length > maxLength) {
    return '${formatted.substring(0, maxLength)}\n... (已截断，共 ${formatted.length} 字符)';
  }

  return formatted;
}

/// 判断接口返回体是否为人机验证/防爬 HTML 页面（如 Anubis、Cloudflare Challenge）。
bool isAntiBotChallengeHtml(dynamic responseData) {
  if (responseData is! String) return false;

  final String lower = responseData.trim().toLowerCase();
  if (lower.isEmpty || !lower.contains('<') || !lower.contains('>')) {
    return false;
  }

  return lower.contains("making sure you're not a bot") ||
    lower.contains('making sure you&#39;re not a bot') ||
    lower.contains('/.within.website/') ||
    lower.contains('cf-challenge') ||
    lower.contains('just a moment...') ||
    lower.contains('attention required! | cloudflare');
}

/// 从异常响应数据中提炼单行摘要（HTML 剔除脚本与标签，JSON 优先取 message，否则展示错误本身）
String summarizeUnexpectedResponse(dynamic responseData, {Object? error}) {
  if (responseData is Map && responseData['message'] != null) {
    return responseData['message'].toString().trim();
  }

  if (isAntiBotChallengeHtml(responseData)) {
    return '站点 API 返回了人机验证页（非 JSON），该镜像站 API 子域可能开启了防爬验证，请切换其他可用镜像或使用官方源/代理';
  }

  if (responseData is String) {
    final trimmed = responseData.trim();

    if (trimmed.isNotEmpty) {
      final bool looksLikeHtml = trimmed.contains('<') && trimmed.contains('>');

      if (looksLikeHtml) {
        final plainText = trimmed
          .replaceAll(RegExp(r'<script[\s\S]*?</script>', caseSensitive: false), ' ')
          .replaceAll(RegExp(r'<style[\s\S]*?</style>', caseSensitive: false), ' ')
          .replaceAll(RegExp(r'<[^>]+>'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

        if (plainText.isNotEmpty) {
          return plainText.length > 100 ? '${plainText.substring(0, 100)}...' : plainText;
        }
      }

      return trimmed.length > 100 ? '${trimmed.substring(0, 100)}...' : trimmed;
    }
  }

  if (error != null) {
    return error.toString();
  }

  return '返回数据类型异常 (${responseData.runtimeType})';
}

/// 组装接口数据异常时的 SnackBar 简短提示与可展开完整详情
({String summary, String detail}) buildResponseErrorInfo({
  required String source,
  Object? error,
  dynamic responseData,
  int? statusCode,
  String? requestUrl,
}) {
  final String shortReason = summarizeUnexpectedResponse(responseData, error: error);
  final String summary = '[$source] 返回数据异常: $shortReason';

  final List<String> lines = [
    '来源: $source',
    if (requestUrl != null && requestUrl.isNotEmpty) '请求: $requestUrl',
    if (statusCode != null) '状态码: $statusCode',
    if (error != null) '错误: $error',
    if (responseData != null) '返回类型: ${responseData.runtimeType}',
  ];

  if (responseData != null) {
    lines.add('');
    lines.add('返回数据:');
    lines.add(formatRawResponseData(responseData));
  }

  return (
    summary: summary,
    detail: lines.join('\n'),
  );
}
