import 'dart:io';

import 'package:app_links/app_links.dart';
import 'package:bangu_lite/internal/event_bus.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:flutter/foundation.dart';
import 'package:win32_registry/win32_registry.dart';

Future<void> registerWindowDeepLink(String scheme) async {
  String appPath = Platform.resolvedExecutable;

  String protocolRegKey = 'Software\\Classes\\$scheme';
  const protocolCmdRegKey = 'shell\\open\\command';

  final regKey = CURRENT_USER.create(protocolRegKey);

  try {
    regKey.setValue('URL Protocol', const RegistryValue.string(''));

    final cmdKey = regKey.create(protocolCmdRegKey);
    try {
      cmdKey.setValue('', RegistryValue.string('"$appPath" "%1"'));
    } 

    finally {
      cmdKey.close();
    }
  } 

  finally {
    regKey.close();
  }
}

Future<void> registerBGMLoginDeepLink() async {
  try {
    await registerWindowDeepLink("bangulite");
  } catch (e) {
    // 注册失败会导致登录不可用
    debugPrint("register window deep link error:$e");
  }

  debugPrint("register windows bgm.tv deepLink success");
}

Future<void> listenAPPLink() async {
  if (Platform.isWindows) {
    await registerBGMLoginDeepLink();
  }

  AppLinks().uriLinkStream.listen((uri) {
    handleLink(uri);
  });
}

bool handleLink(Uri uri) {
  debugPrint("listenAPPLink: $uri");

  final String normalizedScheme = uri.scheme.toLowerCase();
  final Uri oauthCallbackUri = APPInformationRepository.bangumiOAuthCallbackUri;
  final Uri turnstileCallbackUri = APPInformationRepository.bangumiTurnstileCallbackUri;

  if (
    normalizedScheme == oauthCallbackUri.scheme.toLowerCase() &&
    uri.host.toLowerCase() == oauthCallbackUri.host.toLowerCase() &&
    uri.path.toLowerCase() == oauthCallbackUri.path.toLowerCase()
  ) {
    if (uri.queryParameters["client_id"] == APPInformationRepository.bangumiAPPID) {
      bus.emitLoginRoute(uri.toString());
      return true;
    }
  }

  if (
    normalizedScheme == turnstileCallbackUri.scheme.toLowerCase() &&
    uri.host.toLowerCase().startsWith('turnstile')
  ) {
    AccountModel.loginedUserInformations.turnstileToken = uri.queryParameters["token"];
    return true;
  }

  return false;
}
