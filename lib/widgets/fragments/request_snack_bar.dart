import 'dart:async';

import 'package:bangu_lite/internal/utils/template.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

void showRequestSnackBar({
  bool? requestStatus,
  String? message,
  String? detailText,
  Duration? duration,
  Color? backgroundColor,
  Widget? trailingWidget,
}) {
  switch (requestStatus) {
    case null:
      trailingWidget ??= const SizedBox(
        height: 25,
        width: 25,
        child: CircularProgressIndicator(),
      );
      message ??= '正在请求...';

    case true:
      trailingWidget ??= const Icon(Icons.done_all);
      message ??= '发送成功';

    case false:
      trailingWidget ??= const Icon(Icons.close);
      message ??= '发送失败';
  }

  final bool hasDetail = detailText != null && detailText.trim().isNotEmpty;

  final Color? contentTextColor = backgroundColor != null
    ? (backgroundColor.computeLuminance() > 0.45 ? Colors.black : Colors.white)
    : null;

  final Duration autoDismissDuration = duration ?? const Duration(seconds: 6);

  scaffoldMessengerKey.currentState?.clearSnackBars();
  scaffoldMessengerKey.currentState?.showSnackBar(
    SnackBar(
      backgroundColor: backgroundColor,
      // Flutter 3.38+ 带展开详情的 SnackBar - ExpandableSnackBarContent
      persist: hasDetail ? true : null,
      duration: hasDetail ? Duration.zero : (duration ?? const Duration(seconds: 5)),
      content: hasDetail
        ? ExpandableSnackBarContent(
            message: message,
            detailText: detailText,
            textColor: contentTextColor,
            //此时 实质上是由 ExpandableSnackBarContent 的 回调来控制snackbar 而并非 snackbar自身
            // 未展开时按定时器自动收起，点击「展开」后取消定时器不再自动消失
            autoDismissDuration: autoDismissDuration,
          )
        : Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            spacing: 8,
            children: [
              Expanded(
                child: ScalableText(
                  message,
                  style: TextStyle(color: contentTextColor ?? Colors.black),
                ),
              ),
              trailingWidget,
            ],
          ),
    ),
  );
}

/// 接口返回非预期结构/类型错误时，在 SnackBar 中展示简短提示并支持一键展开格式化响应数据
void showResponseErrorSnackBar({
  required String source,
  Object? error,
  dynamic responseData,
  int? statusCode,
  String? requestUrl,
  Color? backgroundColor,
}) {
  final errorInfo = buildResponseErrorInfo(
    source: source,
    error: error,
    responseData: responseData,
    statusCode: statusCode,
    requestUrl: requestUrl,
  );

  showRequestSnackBar(
    requestStatus: false,
    message: errorInfo.summary,
    detailText: errorInfo.detail,
    backgroundColor: backgroundColor,
  );
}

class const ExpandableSnackBarContent({
  super.key,
  required final String message,
  required final String detailText,
  final Color? textColor,
  final Duration autoDismissDuration = const Duration(seconds: 6),
}) extends StatefulWidget {
  @override
  State<ExpandableSnackBarContent> createState() => _ExpandableSnackBarContentState();
}

class _ExpandableSnackBarContentState extends State<ExpandableSnackBarContent> {
  bool isExpanded = false;
  bool hasCopied = false;
  Timer? autoDismissTimer;

  @override
  void initState() {
    super.initState();

    autoDismissTimer = Timer(widget.autoDismissDuration, () {
      if (!mounted || isExpanded) return;
      scaffoldMessengerKey.currentState?.hideCurrentSnackBar();
    });
  }

  @override
  void dispose() {
    autoDismissTimer?.cancel();
    super.dispose();
  }

  void toggleExpanded() {
    setState(() {
      isExpanded = !isExpanded;
    });

    // 一旦用户主动点击展开，立即取消自动关闭定时器，由用户手动关闭或划掉
    if (isExpanded) {
      autoDismissTimer?.cancel();
      autoDismissTimer = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color foregroundColor = widget.textColor ??
      Theme.of(context).snackBarTheme.contentTextStyle?.color ??
      Theme.of(context).colorScheme.onInverseSurface;

    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Row(
            spacing: 6,
            children: [
              Expanded(
                child: ScalableText(
                  widget.message,
                  maxLines: isExpanded ? 4 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: foregroundColor, fontSize: AppFontSize.s14),
                ),
              ),

              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: foregroundColor,
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
                onPressed: toggleExpanded,
                icon: Icon(
                  isExpanded ? Icons.expand_less : Icons.expand_more,
                  size: 18,
                ),
                label: ScalableText(
                  isExpanded ? '收起' : '展开',
                  style: TextStyle(color: foregroundColor, fontSize: AppFontSize.s12),
                ),
              ),

              IconButton(
                tooltip: '关闭',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                color: foregroundColor,
                onPressed: () => scaffoldMessengerKey.currentState?.hideCurrentSnackBar(),
                icon: const Icon(Icons.close, size: 18),
              ),
            ],
          ),

          if (isExpanded)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 6,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      ScalableText(
                        '响应数据详情',
                        style: TextStyle(
                          color: foregroundColor.withValues(alpha: 0.85),
                          fontSize: AppFontSize.s12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),

                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: foregroundColor,
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                        ),
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: widget.detailText));
                          if (!mounted) return;
                          setState(() {
                            hasCopied = true;
                          });
                        },
                        icon: Icon(hasCopied ? Icons.check : Icons.copy, size: 14),
                        label: ScalableText(
                          hasCopied ? '已复制' : '复制',
                          style: TextStyle(color: foregroundColor, fontSize: AppFontSize.s12),
                        ),
                      ),
                    ],
                  ),

                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 220),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        widget.detailText,
                        style: TextStyle(
                          color: foregroundColor,
                          fontSize: AppFontSize.s12,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
