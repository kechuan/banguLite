import 'package:bangu_lite/internal/custom_toaster.dart';
import 'package:bangu_lite/internal/utils/callback.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/internal/utils/judge.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:bangu_lite/widgets/fragments/unvisible_response.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class const MaskDisplay({
  super.key,
  required final List<InlineSpan> content,
  final bool selectable = true,
}) extends StatefulWidget {
  @override
  State<MaskDisplay> createState() => _MaskDisplayState();
}

class _MaskDisplayState extends State<MaskDisplay> {
  final ValueNotifier<bool> activedNotifier = ValueNotifier<bool>(false);

  @override
  void dispose() {
    activedNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDarkMode = judgeDarknessMode(context);
    final Color maskBackgroundColor = isDarkMode ? getCurrentThemeColor(context) : Colors.black;

    return MouseRegion(
      onEnter: (_) => activedNotifier.value = true,
      onExit: (_) => activedNotifier.value = false,
      child: Listener(
        onPointerDown: (_) => activedNotifier.value = true,
        child: ValueListenableBuilder<bool>(
          valueListenable: activedNotifier,
          builder: (_, activedStatus, _) {
            final Color targetTextColor =
              isDarkMode ?
              (activedStatus ? Colors.black : maskBackgroundColor) :
              (activedStatus ? Colors.white : Colors.black);

            return DecoratedBox(
              decoration: BoxDecoration(
                color: maskBackgroundColor,
                boxShadow: [
                  BoxShadow(
                    color: maskBackgroundColor,
                    blurRadius: 2,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: TweenAnimationBuilder<Color?>(
                duration: const Duration(milliseconds: 300),
                tween: ColorTween(
                  begin: maskBackgroundColor,
                  end: targetTextColor,
                ),
                builder: (_, color, _) {
                  final List<InlineSpan> maskedSpans = widget.content.map((currentSpan) {
                    if (currentSpan is WidgetSpan) {
                      return WidgetSpan(
                        alignment: currentSpan.alignment,
                        baseline: currentSpan.baseline,
                        style: currentSpan.style,
                        child: Opacity(
                          opacity: activedStatus ? 1.0 : 0.0,
                          child: currentSpan.child,
                        ),
                      );
                    }

                    return TextSpan(
                      text: currentSpan.toPlainText(),
                      style: (currentSpan.style ?? const TextStyle()).merge(
                        TextStyle(color: color),
                      ),
                    );
                  }).toList();

                  return widget.selectable ?
                    SelectableText.rich(TextSpan(children: maskedSpans)) :
                    RichText(text: TextSpan(children: maskedSpans));
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

class const AdapterQuoteDisplay({
  super.key,
  required final List<InlineSpan> content,
  final String? author,
  final TextStyle headerTextStyle = const TextStyle(),
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final bool isDarkMode = judgeDarknessMode(context);
    final Color quoteTextColor = isDarkMode ? Colors.white : Colors.black;

    final List<InlineSpan> renderedSpans = content.map((currentSpan) {
      if (currentSpan is WidgetSpan) return currentSpan;

      return TextSpan(
        text: currentSpan.toPlainText(),
        style: (currentSpan.style ?? const TextStyle()).merge(
          TextStyle(color: quoteTextColor),
        ),
      );
    }).toList();

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(
        border: Border(left: BorderSide(color: Colors.grey, width: 2)),
      ),
      child: Column(
        children: [
          if (author != null)
            Container(
              padding: const EdgeInsets.all(5),
              width: double.infinity,
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: Colors.grey, width: 1)),
              ),
              child: ScalableText("$author 说:", style: headerTextStyle),
            ),

          UnVisibleResponse(
            onTap: () {
              if (content.isEmpty) return;
              final String fullPlainText = content.map((span) => span.toPlainText()).join();
              Clipboard.setData(
                ClipboardData(
                  text: fullPlainText.split('说:').last.trim(),
                ),
              );

              fadeToaster(
                context: context,
                message: "引用内容已复制到剪切板",
                color: getCurrentThemeColor(context).withValues(alpha: 0.6),
              );
            },
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(5),
              child: RichText(text: TextSpan(children: renderedSpans)),
            ),
          ),
        ],
      ),
    );
  }
}

class const CodeBlockDisplay({
  super.key,
  required final String codeText,
  final bool showHeader = true,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: Padding16,
      child: Container(
        color: Colors.grey.withValues(alpha: 0.1),
        child: Column(
          children: [
            if (showHeader)
              Padding(
                padding: PaddingH6,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const ScalableText(
                      "Code",
                      style: TextStyle(fontSize: 14, color: Colors.grey),
                    ),
                    IconButton(
                      onPressed: () => copyClipboardCallback(context, codeText),
                      icon: const Icon(Icons.copy),
                      iconSize: 18,
                      color: Colors.grey,
                    ),
                  ],
                ),
              ),

            ScalableText(codeText, selectable: true),
          ],
        ),
      ),
    );
  }
}
