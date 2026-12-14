import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/custom_bbcode_tag.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/internal/utils/judge.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/custom_bbcode_text.dart';
import 'package:bangu_lite/widgets/fragments/cached_image_loader.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:ff_annotation_route_core/ff_annotation_route_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bbcode/flutter_bbcode.dart';
import 'package:provider/provider.dart';

@FFRoute(name: '/loginAuth')
class const BangumiAuthPage({
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final accountModel = context.read<AccountModel>();
    final palette = AppSurfacePalette.of(context);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () {
            Navigator.pop(context);
          },
          icon: const Icon(Icons.arrow_back)
        ),
        title: const Text('登入到Bangumi'),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (_, constraints) {
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Column(
                  spacing: 24,
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [

            Padding(
              padding: Padding16,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 24,
                children: [

                  Flexible(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: 80,
                        maxWidth: 100,
                      ),
                      child: Image.asset(
                        'assets/icons/icon.png',
                      ),
                    ),
                  ),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children:
                    [
                      Transform.translate(
                        offset: const Offset(12, 0),
                        child: const Icon(Icons.arrow_forward_ios)
                      ),
                      const Icon(Icons.arrow_forward_ios),
                      Transform.translate(
                        offset: const Offset(-12, 0),
                        child: const Icon(Icons.arrow_forward_ios)
                      ),
                    ],
                  ),

                  Flexible(
                    child: Image.asset(
                      'assets/icons/bangumi_logo.png',
                    ),
                  ),

                ],
              ),
            ),

            Padding(
              padding: PaddingH16V6,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: getCurrentThemeColor(context).withValues(alpha: 0.2)
                ),
                child: Padding(
                  padding: Padding16,
                  child: AdapterBBCodeText(
                    data: 
                    '[center]本软件支持 [color=F1A8D6]Bangumi[/color] 登录,登录后即可透过本软件管理你的 [color=F1A8D6]Bangumi[/color] 账号,用于执行发帖、回帖、点赞、收藏等操作。[/center]\n'
                    '[center]当然即使 [b]不登录[/b]，你依旧可以像浏览未登录情况下的 [color=F1A8D6]Bangumi[/color] 网站一样使用本软件。[/center]'
                    '[center][s]除非访问API的服务炸了。[/s][/center]'
                    '\n\n'
                    '[center][b]注意[/b] 镜像站可能会有[b]不一样[/b]的OAuth请求方式[/center]'
                    '[center]在通过其请求回到APP时可能会有额外的步骤[/center]'
                    ,
                    stylesheet: BBStylesheet(
                      tags: allEffectTag,
                      defaultText: TextStyle(
                        height: 2,
                        fontFamilyFallback: convertSystemFontFamily(),
                        fontSize: AppFontSize.s16,
                        color: judgeDarknessMode(context) ? Colors.white : Colors.black,
                      )
                    ),
                  ),
                ),
              ),
            ),

            Selector<AccountModel, LoginStatus>(
              selector: (_, accountModel) => accountModel.accountLoginStatus,
              builder: (_, loginStatus, _) {
                return BangumiAuthStatusSection(
                  loginStatus: loginStatus,
                  accountModel: accountModel,
                  palette: palette,
                );
              },
            ),

            Selector<AccountModel, LoginStatus>(
              selector: (_, accountModel) => accountModel.accountLoginStatus,
              builder: (_, loginStatus, _) {
                return BangumiAuthActionSection(
                  loginStatus: loginStatus,
                  accountModel: accountModel,
                  palette: palette,
                );
              },
            ),

            ScalableText(
              '*登录操作将会在外部打开浏览器操作完成',
              style: TextStyle(
                fontSize: AppFontSize.s12,
                color: palette.textTertiary,
              ),
            ),

                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class const BangumiAuthStatusSection({
  super.key,
  required final LoginStatus loginStatus,
  required final AccountModel accountModel,
  required final AppSurfacePalette palette,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    switch (loginStatus) {
      case LoginStatus.logined:
        return Wrap(
          spacing: 12,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const ScalableText('当前登录用户:'),
            SizedBox(
              height: 24,
              width: 24,
              child: CachedImageLoader(
                imageUrl: AccountModel.loginedUserInformations.userInformation?.avatarUrl,
              ),
            ),
            ScalableText(
              AccountModel.loginedUserInformations.userInformation?.nickName ?? '',
            ),
            ElevatedButton(
              onPressed: accountModel.logout,
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  Icon(Icons.logout, size: 18),
                  Text('登出'),
                ],
              ),
            ),
          ],
        );

      case LoginStatus.logining:
        return Padding(
          padding: PaddingH16,
          child: Column(
            spacing: 6,
            children: [
              Row(
                spacing: 12,
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const ScalableText('正在等待外部浏览器验证'),
                  SizedBox(
                    height: 24,
                    width: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: palette.accent,
                    ),
                  ),
                ],
              ),
              ScalableText(
                '若目标网站重新登录后跳转至首页未回到授权页，可取消或重新发起认证',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppFontSize.s12,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
        );

      case LoginStatus.failed:
        return Row(
          spacing: 12,
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            const ScalableText('验证会话已过期 请再次重试'),
            IconButton(
              tooltip: '重新发起验证',
              onPressed: accountModel.loginWebAuth,
              icon: const Icon(Icons.refresh),
            ),
          ],
        );

      case LoginStatus.logout:
        return const SizedBox.shrink();
    }
  }
}

class const BangumiAuthActionSection({
  super.key,
  required final LoginStatus loginStatus,
  required final AccountModel accountModel,
  required final AppSurfacePalette palette,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final double actionWidth = (MediaQuery.sizeOf(context).width * 2 / 3).clamp(240.0, 480.0);

    if (loginStatus == LoginStatus.logining) {
      return SizedBox(
        width: actionWidth,
        height: 48,
        child: Row(
          spacing: 12,
          children: [
            Expanded(
              child: SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: palette.border),
                    foregroundColor: palette.textPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: accountModel.cancelLoginAuth,
                  icon: const Icon(Icons.close_rounded, size: 18),
                  label: const ScalableText('取消等待'),
                ),
              ),
            ),
            Expanded(
              child: SizedBox(
                height: 48,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    elevation: 0,
                    backgroundColor: const Color.fromARGB(255, 238, 201, 226),
                    foregroundColor: Colors.black87,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: accountModel.loginWebAuth,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const ScalableText('重新开始'),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final String buttonText =
      loginStatus == LoginStatus.logined ?
      '返回主页' :
      (loginStatus == LoginStatus.failed ? '重新登入' : '登入');

    return SizedBox(
      width: actionWidth,
      height: 48,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          padding: EdgeInsets.zero,
          backgroundColor: const Color.fromARGB(255, 238, 201, 226),
          foregroundColor: Colors.black87,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        onPressed: () {
          if (loginStatus == LoginStatus.logined) {
            if (Navigator.canPop(context)) {
              Navigator.popUntil(
                context,
                (route) => route.settings.name == Routes.index || route.isFirst,
              );
            } else {
              Navigator.pushReplacementNamed(context, Routes.index);
            }
          } else {
            accountModel.loginWebAuth();
          }
        },
        child: ScalableText(buttonText),
      ),
    );
  }
}
