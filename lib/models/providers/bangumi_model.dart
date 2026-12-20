
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/models/informations/subjects/bangumi_details.dart';
import 'package:bangu_lite/widgets/fragments/request_snack_bar.dart';


class BangumiModel({
  required var int subjectID,
  var BangumiDetails? bangumiDetails,
}) extends ChangeNotifier {

  Color? bangumiThemeColor;
  Color? imageColor;
  bool isExtractingColor = false;

  bool isDisposed = false;
  final CancelToken requestCancelToken = CancelToken();

  Future<void>? loadingDetailsFuture;

  @override
  void notifyListeners() {
    if (isDisposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    isDisposed = true;

    if (!requestCancelToken.isCancelled) {
      requestCancelToken.cancel('BangumiModel disposed');
    }

    super.dispose();
  }

  Future<void> loadDetails({bool? isRefresh}) {
    if (isDisposed || subjectID == 0) return Future.value();

    if (bangumiDetails?.summary?.isNotEmpty == true && isRefresh != true) {
      return Future.value();
    }

    if (loadingDetailsFuture != null) return loadingDetailsFuture!;

    late final Future<void> requestFuture;

    requestFuture = requestDetails().whenComplete(() {
      if (identical(loadingDetailsFuture, requestFuture)) {
        loadingDetailsFuture = null;
      }
    });

    loadingDetailsFuture = requestFuture;
    return requestFuture;
  }

  Future<void> requestDetails() async {
    if (isDisposed) return;

    Response<dynamic>? detailInformation;

    try {
      detailInformation = await HttpApiClient.client.get(
        "${BangumiAPIUrls.subject}/$subjectID",
        cancelToken: requestCancelToken,
      );

      if (isDisposed) return;

      if (detailInformation.data != null) {
        bangumiDetails = loadDetailsData(detailInformation.data, detailFlag: true);
        notifyListeners();
      }
    }

    on DioException catch (e) {
      if (CancelToken.isCancel(e) || isDisposed) return;

      debugPrint("[BangumiModel] loadDetails error: $e");
    }

    catch (e) {
      if (isDisposed) return;

      debugPrint("[BangumiModel] parse error: $e");
      showResponseErrorSnackBar(
        source: 'BangumiModel',
        requestUrl: '${BangumiAPIUrls.subject}/$subjectID',
        statusCode: detailInformation?.statusCode,
        responseData: detailInformation?.data,
        error: e,
      );
    }
  }

  void getThemeColor(Color imageProviderColor,{bool? darkMode}){
    if (isDisposed) return;

    if(!AppThemeColor.values.any((currentTheme) => currentTheme.color == imageProviderColor)){
      imageColor ??= imageProviderColor;
    }

    bangumiThemeColor = convertFineTuneColor(imageProviderColor,darkMode: darkMode);

    debugPrint("[detailPage] ID: $subjectID, Color:$imageProviderColor => $bangumiThemeColor, Lumi:${bangumiThemeColor?.computeLuminance()}");
    notifyListeners();

  }

}