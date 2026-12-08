import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:flutter/material.dart';

class const ScalableText(
  final String text, {
  super.key,
  super.maxLines,
  super.overflow,
  super.style,
  super.textAlign,
  super.strutStyle,
  final bool selectable = false,
}) extends Text {
  this : super('');

  @override
  Widget build(BuildContext context) {

    TextStyle? currentStyle = style ?? const TextStyle();
    double? originalSize = currentStyle.fontSize;

    final resultStyle = currentStyle.copyWith(
      fontSize: originalSize != null ? 
      AppFontSize.getScaledSize(originalSize) : 
      AppFontSize.getScaledSize(AppFontSize.s16)
      ,
      fontFamilyFallback:
          currentStyle.fontFamilyFallback ?? convertSystemFontFamily(),
      overflow: overflow
    );

    return selectable ?
    SelectableText(
      text,
      style: resultStyle,
      textAlign: textAlign,
      maxLines: maxLines,
      strutStyle: strutStyle,
    ) :
    Text(
      text,
      style: resultStyle,
      textAlign: textAlign,
      maxLines: maxLines,
      strutStyle: strutStyle,
    );
  }
}
