import 'package:bangu_lite/internal/custom_bbcode_tag.dart';
import 'package:bangu_lite/models/informations/surf/user_details.dart';
import 'package:bangu_lite/widgets/dialogs/user_information_dialog.dart';
import 'package:bangu_lite/widgets/fragments/refresh_indicator.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bbcode/flutter_bbcode.dart';
import 'package:waterfall_flow/waterfall_flow.dart';

class const TestPage({super.key}) extends StatelessWidget {
  static const List<String> testList = [
    "[url=https://bangumi.tv/subject/topic/37962]Topic链接[/url]",
    "[url=https://bangumi.tv/blog/363176]Blog链接[/url]",
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const ScalableText('测试页面'),
      ),
      body: EasyRefresh(
        footer: const TextFooter(),
        child: CustomScrollView(
          slivers: [
            SliverWaterfallFlow(
              delegate: SliverChildBuilderDelegate(
                (context, index) => ListTile(
                  title: BBCodeText(
                    data: testList[index],
                    stylesheet: appDefaultBBStyleSheet(context),
                  ),
                ),
                childCount: testList.length,
              ),
              gridDelegate: const SliverWaterfallFlowDelegateWithFixedCrossAxisCount(
                crossAxisCount: 1,
              ),
            ),

            SliverToBoxAdapter(
              child: ListTile(
                onTap: () {
                  showUserInfomationDialog(
                    context,
                    UserInformation()..userName = "shironegi",
                  );
                },
                title: const Text("打开所属id的个人信息"),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
