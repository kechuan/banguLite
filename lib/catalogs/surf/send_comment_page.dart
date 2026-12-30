
import 'dart:async';

import 'package:bangu_lite/bangu_lite_routes.dart';
@FFAutoImport()
import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/custom_bbcode_tag.dart';
import 'package:bangu_lite/internal/custom_toaster.dart';
import 'package:bangu_lite/internal/lifecycle.dart';
@FFAutoImport()
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/internal/utils/judge.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/custom_bbcode_text.dart';
import 'package:bangu_lite/widgets/dialogs/draft_content_preserve_dialog.dart';
import 'package:bangu_lite/widgets/dialogs/webview_verify_dialog.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:bangu_lite/widgets/views/sticker_select_view.dart';
import 'package:bangu_lite/widgets/views/text_style_select_view.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:ff_annotation_route_library/ff_annotation_route_library.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';



@FFRoute(name: '/sendComment')
class const SendCommentPage({
  super.key,

  //如果是 timeline 则应无需 id
  final dynamic contentID,
  final int? replyID,
  final String? title,
  final PostCommentType? postCommentType,
  final UserContentActionType? actionType,

  //有可能是创建 但也有可能是编辑回复
  //quote 标签 之类的东西
  final String? referenceObject,

  final Function(String)? onSendMessage,

  //草稿箱/编辑回复 依赖字段
  final (String,String)? preservationContent,
  final Color? themeColor,
}) extends StatefulWidget {

  @override
  State<SendCommentPage> createState() => _SendCommentPageState();
}

class _SendCommentPageState extends LifecycleState<SendCommentPage> {
  final ValueNotifier<bool> expandedToolKitNotifier = ValueNotifier(false);

  final TextEditingController titleEditingController = TextEditingController();
  final TextEditingController contentEditingController = TextEditingController();
  final TextEditingController hexColorEditingController = TextEditingController();

  final FocusNode textEditingFocus = FocusNode();

  final PageController toolkitPageController = PageController();
  final PageController stickerPageController = PageController();

  final ValueNotifier<bool> turnstileTokenNotifier = ValueNotifier(false);

  Timer? resetTimer;
  bool isVerifyingTurnstile = false;

  bool get requiresTurnstile => widget.actionType != UserContentActionType.edit;

  @override 
  void onResume() {
    expandedToolKitNotifier.value = false;
    super.onResume();
  }

  @override
  void initState() {
    AccountModel.loginedUserInformations.turnstileToken = null;

    if (widget.preservationContent != null) {
      titleEditingController.text = widget.preservationContent!.$1;
      contentEditingController.text = widget.preservationContent!.$2;
    }
    textEditingFocus.requestFocus();
    super.initState();
  }

  void applyTurnstileToken(String token) {
    AccountModel.loginedUserInformations.turnstileToken = token;
    turnstileTokenNotifier.value = true;

    resetTimer?.cancel();
    resetTimer = Timer(
      const Duration(seconds: 300),
      () {
        if (!mounted) return;

        AccountModel.loginedUserInformations.turnstileToken = null;
        turnstileTokenNotifier.value = false;
        resetTimer = null;
      },
    );
  }

  Future<bool> requestTurnstileVerify() async {
    if (
      turnstileTokenNotifier.value &&
      AccountModel.loginedUserInformations.turnstileToken != null
    ) {
      return true;
    }

    if (isVerifyingTurnstile) return false;

    isVerifyingTurnstile = true;

    try {
      final String? token = await showTurnstileVerifyDialog(context);

      if (!mounted) return false;

      if (token != null && token.isNotEmpty) {
        applyTurnstileToken(token);
        return true;
      }

      return false;
    }

    finally {
      isVerifyingTurnstile = false;
    }
  }

  Future<void> handleSendAction(AccountModel accountModel) async {
    if (isVerifyingTurnstile) return;

    final bool needsTitle = [
      PostCommentType.postBlog,
      PostCommentType.postTopic,
      PostCommentType.postGroupTopic,
    ].contains(widget.postCommentType);

    if (!accountModel.isLogined()) {
      fadeToaster(
        color: getCurrentThemeColor(context),
        context: context,
        message: '请先登录以发布内容',
      );
      return;
    }

    if (
      (needsTitle && titleEditingController.text.isEmpty) ||
      contentEditingController.text.isEmpty
    ) {
      fadeToaster(
        color: getCurrentThemeColor(context),
        context: context,
        message: '不允许发布空白内容',
      );
      return;
    }

    if (requiresTurnstile) {
      final bool verified = await requestTurnstileVerify();

      if (!mounted) return;

      if (!verified) {
        fadeToaster(
          color: getCurrentThemeColor(context),
          context: context,
          message: '请通过验证以发布内容',
        );
        return;
      }
    }

    if (needsTitle) {
      Navigator.of(context).pop((titleEditingController.text, contentEditingController.text));
    }

    else {
      Navigator.of(context).pop(contentEditingController.text);
    }
  }

  @override
  void dispose() {
    resetTimer?.cancel();

    titleEditingController.dispose();
    contentEditingController.dispose();
    hexColorEditingController.dispose();

    textEditingFocus.dispose();

    toolkitPageController.dispose();
    stickerPageController.dispose();

    expandedToolKitNotifier.dispose();
    turnstileTokenNotifier.dispose();

    super.dispose();
  }

  bool get canPopDirectly =>
    (
      titleEditingController.text.isEmpty &&
      contentEditingController.text.isEmpty
    ) ||
    (titleEditingController.text, contentEditingController.text) == widget.preservationContent;

  void popInterceptionCallback() {
    if (canPopDirectly) {

      Navigator.of(context).pop();
    }

    else {

      showDraftContentPreserveDialog(
        context,
        widget.replyID ?? widget.contentID ?? 0,
        title: titleEditingController.text.isEmpty ? null : titleEditingController.text,
        content: contentEditingController.text
      );
    }
  }

  @override
  Widget build(BuildContext context) {

    debugPrint("[Enter SendCommentPage] id:${widget.contentID} type:${widget.postCommentType} replyTo:${widget.replyID}");

    final accountModel = context.read<AccountModel>();

    return ListenableBuilder(
      listenable: Listenable.merge([
        titleEditingController,
        contentEditingController,
      ]),
      builder: (_, child) {
        return PopScope(
          canPop: canPopDirectly,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              popInterceptionCallback();
            });
          },
          child: child!,
        );
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            onPressed: () {
              popInterceptionCallback();
            },
            icon: const Icon(Icons.arrow_back),
          ),
          backgroundColor: getCurrentThemeColor(context).withValues(alpha: 0.8),
          title: ScalableText(widget.title ?? '吐槽', style: const TextStyle(fontSize: 18)),
          actions: [

            IconButton(
              onPressed: () {
                Navigator.of(context).pushNamed(
                  Routes.commentPreview,
                  arguments: {'renderText': contentEditingController.text}
                );
              },
              icon: const Icon(Icons.remove_red_eye),
            ),

            const Padding(padding: PaddingH6),

            IconButton(
              onPressed: () => handleSendAction(accountModel),
              icon: const Icon(Icons.send)
            ),

          ],
        ),
        body: ValueListenableBuilder(
          valueListenable: expandedToolKitNotifier,
          builder: (_, expandedToolKitStatus, toolKit) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: !expandedToolKitNotifier.value ? MediaQuery.paddingOf(context).bottom : 0,
              ),
              child: toolKit!
            );
          },
          child: Column(
            children: [

              widget.referenceObject != null ?

              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: Padding16,
                  child: EasyRefresh(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 200),
                      child: AdapterBBCodeText(
                        data: '${widget.title?.split('回复').last} 说: ${widget.referenceObject}',
                        stylesheet: appDefaultBBStyleSheet(context, richless: true)

                      ),
                    ),
                  ),
                ),
              ) : const SizedBox.shrink(),

              Expanded(
                child: Stack(
                  children: [

                    Padding(
                      padding: Padding12,
                      child: Column(
                        spacing: 16,
                        children: [

                          if (
                          [
                            PostCommentType.postBlog,
                            PostCommentType.postTopic,
                            PostCommentType.postGroupTopic
                          ].contains(widget.postCommentType)

                          ) ...[
                            TextField(
                              decoration: const InputDecoration(
                                labelText: '这里填可以引喷的标题',
                              ),
                              controller: titleEditingController,
                              maxLines: null,
                            ),
                          ],

                          Expanded(
                            child: TextField(		
                              focusNode: textEditingFocus,
                              maxLength: 2000,
                              controller: contentEditingController,
                              onTap: () async {
                                expandedToolKitNotifier.value = false;
                              },

                              textAlignVertical: TextAlignVertical.top,
                              buildCounter: (context, {required currentLength, required isFocused, required maxLength}) {
                                return Text("$currentLength/$maxLength");
                              },
                              decoration: InputDecoration(
                                hintText: '这里填可以引喷的内容',
                                hintStyle: TextStyle(color: judgeDarknessMode(context) ? Colors.white : Colors.black,),
                                border: const OutlineInputBorder(),
                              ),
                              expands: true,
                              maxLines: null,
                            ),
                          ),

                          if (requiresTurnstile)
                            Row(
                              spacing: 6,
                              children: [

                                RichText(
                                  text: TextSpan(
                                    style: TextStyle(
                                      fontFamilyFallback: convertSystemFontFamily(),
                                      fontSize: AppFontSize.s14,
                                      color: judgeDarknessMode(context) ? Colors.white : Colors.black
                                    ),

                                    children: const [
                                      TextSpan(text: "发帖验证"),

                                      WidgetSpan(
                                        alignment: PlaceholderAlignment.middle,
                                        child: Padding(
                                          padding: EdgeInsets.symmetric(horizontal: 2),
                                          child: Tooltip(
                                            triggerMode: TooltipTriggerMode.tap,
                                            message: '镜像站无法加速 Turnstile（绑定官方域名），需代理完成弹窗验证',
                                            child: Icon(Icons.help_outline, size: 18),
                                          ),
                                        ),
                                      ),

                                      TextSpan(text: ":"),
                                    ],
                                  ),
                                ),

                                ValueListenableBuilder<bool>(
                                  valueListenable: turnstileTokenNotifier,
                                  builder: (_, isEffect, _) {
                                    if (isEffect) {
                                      return Row(
                                        mainAxisSize: MainAxisSize.min,
                                        spacing: 4,
                                        children: [
                                          const Icon(Icons.check_circle, size: 18, color: Colors.green),
                                          ScalableText(
                                            '已通过验证',
                                            style: TextStyle(fontSize: AppFontSize.s14, color: Colors.green),
                                          ),
                                        ],
                                      );
                                    }

                                    return Flexible(
                                      child: TextButton.icon(
                                        style: TextButton.styleFrom(
                                          visualDensity: VisualDensity.compact,
                                          padding: const EdgeInsets.symmetric(horizontal: 8),
                                        ),
                                        onPressed: () => requestTurnstileVerify(),
                                        icon: const Icon(Icons.verified_user_outlined, size: 18),
                                        label: const ScalableText(
                                          '点击验证',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),

                          //countText 预留位置
                          const Padding(padding: PaddingV24)

                        ],
                      ),
                    ),

                    //工具栏
                    ValueListenableBuilder(
                      valueListenable: expandedToolKitNotifier,
                      builder: (_, expandedStatus, toolKitWidget) {
                        return AnimatedPositioned(
                          height: 400,
                          width: MediaQuery.sizeOf(context).width,
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.ease,
                          bottom: expandedStatus ? MediaQuery.systemGestureInsetsOf(context).bottom : -350,
                          child: toolKitWidget!,
                        );
                      },
                      child: Listener(

                        onPointerDown: (event) {

                          if (!expandedToolKitNotifier.value) {
                            SystemChannels.textInput.invokeMethod('TextInput.hide');
                          }

                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (!textEditingFocus.hasFocus) {
                              textEditingFocus.requestFocus();
                              SystemChannels.textInput.invokeMethod('TextInput.hide');
                            }
                          });

                        },
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: getCurrentThemeColor(context).withValues(alpha: 0.9),
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(16))
                          ),
                          child: Column(
                            children: [
                              SizedBox(
                                height: kToolbarHeight,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [

                                    IconButton(
                                      icon: const Row(
                                        spacing: 6,
                                        children: [
                                          Icon(Icons.emoji_emotions),
                                          ScalableText("贴纸表情")
                                        ],
                                      ),
                                      onPressed: () {
                                        expandedToolKitNotifier.value = true;
                                        toolkitPageController.animateToPage(
                                          0, 
                                          duration: const Duration(milliseconds: 300),
                                          curve: Curves.easeIn
                                        );
                                      },
                                    ),

                                    IconButton(
                                      icon: const Row(
                                        spacing: 6,
                                        children: [
                                          Icon(Icons.format_color_text),
                                          ScalableText("文字样式")
                                        ],
                                      ),
                                      onPressed: () {
                                        expandedToolKitNotifier.value = true;
                                        toolkitPageController.animateToPage(
                                          1, 
                                          duration: const Duration(milliseconds: 300),
                                          curve: Curves.easeIn
                                        );
                                      },
                                    ),

                                    IconButton(
                                      icon: const Icon(Icons.keyboard),
                                      onPressed: () {

                                        expandedToolKitNotifier.value = !expandedToolKitNotifier.value;

                                      },
                                    ),

                                  ],
                                ),
                              ),

                              Divider(color: judgeDarknessMode(context) ? Colors.white : Colors.black, height: 1),

                              Expanded(
                                child: PageView(
                                  controller: toolkitPageController,

                                  children: [

                                    StickerSelectView(contentEditingController: contentEditingController),

                                    TextStyleSelectView(contentEditingController: contentEditingController),

                                  ],
                                ),
                              )
                            ],
                          ),
                        ),
                      ),

                    )
                  ]
                ),
              ),

            ],
          ),

        ),
      ),
    );
  }
}

