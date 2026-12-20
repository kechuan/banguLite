import 'package:bangu_lite/internal/event_bus.dart';
import 'package:bangu_lite/internal/proxy_cache.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/judge.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/fragments/bbcode_displays.dart';
import 'package:bangu_lite/widgets/fragments/comment_image_panel.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:bbob_dart/bbob_dart.dart' as bbob;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bbcode/flutter_bbcode.dart';
import 'package:url_launcher/url_launcher_string.dart';

export 'package:bangu_lite/widgets/fragments/bbcode_displays.dart';

String? firstBBAttributeKey(Map<String, String>? attributes) {
  if (attributes == null || attributes.isEmpty) return null;
  return attributes.entries.first.key;
}

String? firstBBAttributeValue(Map<String, String>? attributes) {
  if (attributes == null || attributes.isEmpty) return null;
  return attributes.entries.first.value;
}

List<AbstractTag> buildBBCodeTags({
  bool richless = false,
  bool showCodeHeader = true,
  Color? linkColor,
  bool underlineLinks = true,
}) {
  final List<AbstractTag> tags = [
    BoldTag(),
    PatchItalicTag(),
    UnderlineTag(),
    StrikeThroughTag(),
    PatchColorTag(),
    SizeTag(),
    AdapterQuoteTag(),
    LeftAlignTag(),
    CenterAlignTag(),
    RightAlignTag(),
    MaskTag(),
    BangumiStickerTag(),
    BangumiNetStickerTag(),
    AdapterUrlTag(
      tagName: "URL",
      linkColor: linkColor,
      underline: underlineLinks,
    ),
    AdapterUrlTag(
      tagName: "url",
      linkColor: linkColor,
      underline: underlineLinks,
    ),
  ];

  if (!richless) {
    tags.addAll([
      LateLoadImgTag(),
      LateLoadImgTag(tagName: "photo"),
      LateLoadImgTag(tagName: "IMG"),
      CodeTag(showHeader: showCodeHeader),
      UserTag(),
    ]);
  }

  return List<AbstractTag>.unmodifiable(tags);
}

final List<AbstractTag> richlessEffectTag = buildBBCodeTags(richless: true);
final List<AbstractTag> allEffectTag = buildBBCodeTags(richless: false);

BBStylesheet appDefaultBBStyleSheet(
  BuildContext context, {
  bool selectableText = false,
  bool richless = false,
  bool showCodeHeader = true,
  double? fontSize,
  double? lineHeight,
  Color? textColor,
  FontWeight? fontWeight,
  Color? linkColor,
  bool underlineLinks = true,
  TextOverflow? overflow = TextOverflow.ellipsis,
}) {
  final List<AbstractTag> resolvedTags =
    (
      showCodeHeader &&
      linkColor == null &&
      underlineLinks
    ) ?
    (richless ? richlessEffectTag : allEffectTag) :
    buildBBCodeTags(
      richless: richless,
      showCodeHeader: showCodeHeader,
      linkColor: linkColor,
      underlineLinks: underlineLinks,
    );

  return BBStylesheet(
    tags: resolvedTags,
    selectableText: selectableText,
    defaultText: TextStyle(
      overflow: overflow,
      height: lineHeight,
      fontSize: fontSize ?? AppFontSize.s16,
      fontWeight: fontWeight,
      fontFamilyFallback: convertSystemFontFamily(),
      color: textColor ?? (judgeDarknessMode(context) ? Colors.white : Colors.black),
    ),
  );
}

class AdapterUrlTag({
  final String? tagName,
  final Function(String)? onTap,
  final Color? linkColor,
  final bool underline = true,
}) extends StyleTag {
  this : super(tagName ?? "url");

  Future<void> handleUrlTap(String link) async {
    final String trimmedLink = link.trim();
    if (trimmedLink.isEmpty) return;

    if (onTap != null) {
      onTap!(trimmedLink);
      return;
    }

    try {
      final bool launchable = await canLaunchUrlString(trimmedLink);
      if (launchable) {
        bus.emitAppRoute(trimmedLink);
      }
    } catch (e) {
      debugPrint('[AdapterUrlTag] handleUrlTap error ($trimmedLink): $e');
    }
  }

  @override
  void onTagStart(FlutterRenderer renderer) {
    final bbob.Element? currentTag = renderer.currentTag;
    final String? attrUrl = firstBBAttributeKey(currentTag?.attributes)?.trim();
    final String bodyUrl = currentTag?.textContent.trim() ?? '';
    final String url =
      (attrUrl != null && attrUrl.isNotEmpty) ?
      attrUrl :
      bodyUrl;

    renderer.pushTapAction(() {
      if (url.isNotEmpty) {
        handleUrlTap(url);
      }
    });
    super.onTagStart(renderer);
  }

  @override
  void onTagEnd(FlutterRenderer renderer) {
    renderer.popTapAction();
    super.onTagEnd(renderer);
  }

  @override
  TextStyle transformStyle(
    TextStyle oldStyle,
    Map<String, String>? attributes,
  ) {
    return oldStyle.copyWith(
      color: linkColor ?? Colors.blue,
      decoration: underline ? TextDecoration.underline : TextDecoration.none,
    );
  }
}

class CodeTag extends AdvancedTag {
  CodeTag({
    this.showHeader = true,
  }) : super("code");

  final bool showHeader;

  @override
  List<InlineSpan> parse(FlutterRenderer renderer, bbob.Element element) {
    if (element.children.isEmpty) return [TextSpan(text: "[$tag]")];

    final String codeText = element.children.map((currentNode) => currentNode.textContent).join();

    return [
      WidgetSpan(
        child: CodeBlockDisplay(
          codeText: codeText,
          showHeader: showHeader,
        ),
      ),
    ];
  }
}

class UserTag extends WrappedStyleTag {
  UserTag() : super("user");

  @override
  List<InlineSpan> wrap(FlutterRenderer renderer, bbob.Element element, List<InlineSpan> spans) {
    if (spans.isEmpty) return const [];

    final String userText = spans.map((span) => span.toPlainText()).join();

    return [
      WidgetSpan(
        child: DecoratedBox(
          decoration: BoxDecoration(
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withValues(alpha: 0.5),
                spreadRadius: 1,
                blurRadius: 1,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: ScalableText(
            '@$userText',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ),
    ];
  }
}

class MaskTag extends WrappedStyleTag {
  MaskTag() : super("mask");

  @override
  List<InlineSpan> wrap(
    FlutterRenderer renderer,
    bbob.Element element,
    List<InlineSpan> spans,
  ) {
    return [
      WidgetSpan(
        child: MaskDisplay(
          content: spans,
          selectable: renderer.stylesheet.selectableText,
        ),
      ),
    ];
  }
}

class PatchItalicTag extends AdvancedTag {
  PatchItalicTag() : super('i');

  @override
  List<InlineSpan> parse(FlutterRenderer renderer, bbob.Element element) {
    final String textItalicContent = element.textContent;

    return [
      WidgetSpan(
        alignment: PlaceholderAlignment.baseline,
        baseline: TextBaseline.alphabetic,
        child: Transform(
          transform: Matrix4.skewX(-0.2),
          child: ScalableText(textItalicContent),
        ),
      ),
    ];
  }
}

class BangumiStickerTag extends AdvancedTag {
  BangumiStickerTag() : super("sticker");

  @override
  List<InlineSpan> parse(FlutterRenderer renderer, bbob.Element element) {
    if (element.children.isEmpty) {
      return [TextSpan(text: "[$tag]")];
    }

    final String imageUrl = element.textContent;

    // scale 参数指代多少图片像素映射到一个逻辑像素
    final image = Image.asset(
      imageUrl,
      scale: (1 / AppFontSize.scale.fontScale) - 0.2,
      errorBuilder: (context, error, stack) => ScalableText("[$tag]"),
    );

    return [
      WidgetSpan(child: image),
    ];
  }
}

class BangumiNetStickerTag extends AdvancedTag {
  BangumiNetStickerTag() : super("net_sticker");

  @override
  List<InlineSpan> parse(FlutterRenderer renderer, bbob.Element element) {
    if (element.children.isEmpty) return [TextSpan(text: "[$tag]")];

    final image = SizedBox(
      height: 65,
      width: 65,
      child: Builder(
        builder: (context) {
          return CachedNetworkImage(
            imageUrl: element.textContent,
            httpHeaders: HttpApiClient.browserHeader,
            scale: 3,
            cacheManager: ProxyCacheManager.resolve(
              useProxy: judgeIsProxyMode(context),
              proxyAddress: HttpApiClient.currentProxyAddress,
            ),
            errorWidget: (context, url, error) => ScalableText("[$tag]"),
          );
        },
      ),
    );

    return [
      WidgetSpan(child: image),
    ];
  }
}

class LateLoadImgTag extends AdvancedTag {
  LateLoadImgTag({this.tagName}) : super(tagName ?? "img");

  final String? tagName;

  @override
  List<InlineSpan> parse(FlutterRenderer renderer, bbob.Element element) {
    if (element.children.isEmpty) {
      return [TextSpan(text: "[$tag]")];
    }

    String imageUrl = element.textContent.trim();
    if (imageUrl.isEmpty) {
      return [TextSpan(text: "[$tag]")];
    }

    if (tagName == "photo") {
      imageUrl = BangumiAPIUrls.imgurl(imageUrl);
    }

    if (renderer.peekTapAction() != null) {
      return [
        WidgetSpan(
          child: GestureDetector(
            onTap: renderer.peekTapAction(),
            child: CommentImagePanel(imageUrl: imageUrl),
          ),
        ),
      ];
    }

    return [WidgetSpan(child: CommentImagePanel(imageUrl: imageUrl))];
  }
}

class SizeTag extends StyleTag {
  SizeTag() : super('size');

  static const double minFontSize = 8.0;
  static const double maxFontSize = 64.0;

  @override
  TextStyle transformStyle(TextStyle oldStyle, Map<String, String>? attributes) {
    final String? rawSize = firstBBAttributeKey(attributes);
    if (rawSize == null || rawSize.isEmpty) return oldStyle;

    final double? parsedSize = double.tryParse(rawSize);
    if (parsedSize == null || parsedSize <= 0) return oldStyle;

    return oldStyle.copyWith(
      fontSize: parsedSize.clamp(minFontSize, maxFontSize).toDouble(),
    );
  }
}

class AdapterQuoteTag extends WrappedStyleTag {
  final TextStyle headerTextStyle;

  AdapterQuoteTag({
    this.headerTextStyle = const TextStyle(),
  }) : super("quote");

  @override
  List<InlineSpan> wrap(
    FlutterRenderer renderer,
    bbob.Element element,
    List<InlineSpan> spans,
  ) {
    final String? author = firstBBAttributeValue(element.attributes);

    return [
      WidgetSpan(
        child: AdapterQuoteDisplay(
          author: author,
          headerTextStyle: headerTextStyle,
          content: spans,
        ),
      ),
    ];
  }
}

class PatchColorTag extends StyleTag {
  PatchColorTag() : super('color');

  static final RegExp hexColorRegExp = RegExp(r'^#?[0-9a-f]{6}$', caseSensitive: false);

  @override
  TextStyle transformStyle(
    TextStyle oldStyle,
    Map<String, String>? attributes,
  ) {
    final String? hexColor = firstBBAttributeKey(attributes);
    if (hexColor == null || hexColor.isEmpty) {
      return oldStyle;
    }

    if (hexColorRegExp.hasMatch(hexColor)) {
      return oldStyle.copyWith(color: HexColor.fromHex(hexColor));
    }

    return oldStyle;
  }
}

extension HexColor on Color {
  /// String is in the format "aabbcc" or "ffaabbcc" with an optional leading "#".
  static Color fromHex(String hexString) {
    final buffer = StringBuffer();
    if (hexString.length == 6 || hexString.length == 7) buffer.write('ff');
    buffer.write(hexString.replaceFirst('#', ''));
    return Color(int.parse(buffer.toString(), radix: 16));
  }

  /// Prefixes a hash sign if [leadingHashSign] is set to `true` (default is `true`).
  String toHex({bool leadingHashSign = true}) => '${leadingHashSign ? '#' : ''}'
      '${(a * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0')}'
      '${(r * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0')}'
      '${(g * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0')}'
      '${(b * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0')}';
}
