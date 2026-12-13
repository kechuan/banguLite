import 'dart:async';

import 'package:bangu_lite/internal/bangumi_mirror.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/informations/subjects/bangumi_details.dart';
import 'package:bangu_lite/widgets/fragments/request_snack_bar.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

typedef SwitchCalendarLoader = Future<List<BangumiDetails>> Function(CancelToken cancelToken);

/// 番剧放送日历与季度切换状态（从 [IndexModel] 拆分独立，避免切星期/刷新日历波及全局配置订阅者）。
class CalendarModel extends ChangeNotifier {
  static const Duration defaultCalendarLoadTimeout = Duration(seconds: 5);
  static const Duration defaultConfiguredLoadTimeout = Duration(seconds: 20);
  static const Duration defaultSeasonSwitchTimeout = Duration(seconds: 60);

  Duration? calendarLoadTimeout;

  Duration resolveLoadTimeout({bool isSeasonSwitch = false}) {
    if (calendarLoadTimeout != null) return calendarLoadTimeout!;
    if (isSeasonSwitch) return defaultSeasonSwitchTimeout;

    final bool hasConfiguredRoute =
      BangumiHostConfig.isUsingMirror ||
      HttpApiClient.currentProxyAddress.trim().isNotEmpty;

    return hasConfiguredRoute ?
      defaultConfiguredLoadTimeout :
      defaultCalendarLoadTimeout;
  }

  DateTime dataTime = DateTime.now();

  int selectedYear = DateTime.now().year;
  int selectedWeekDay = DateTime.now().weekday;
  SeasonType selectedSeason = getSeasonRange(DateTime.now().month, currentTime: true);

  bool get isCurrentSeason {
    final DateTime now = DateTime.now();
    return selectedYear == now.year &&
      selectedSeason.seasonText == getSeasonRange(now.month, currentTime: true).seasonText;
  }

  Future<void>? loadingCalendarFuture;
  CancelToken? activeCancelToken;
  int requestEpoch = 0;
  bool lastLoadTimedOut = false;
  bool hasShownNetworkGuideDialog = false;

  // 除了 星期一-日之外 还有一个 最热门 的属性存放评分7.0+的番剧
  Map<String, List<BangumiDetails>> calendarBangumis = {
    for (var weekday in WeekDay.values) '星期${weekday.dayText}': [],
    "最热门": [],
  };

  List<BangumiDetails> get hotBangumis => calendarBangumis["最热门"] ?? const [];

  List<BangumiDetails> getWeekdayBangumis(int weekdayIndex) {
    final weekday = WeekDay.values.elementAtOrNull(weekdayIndex - 1);

    if (weekday == null) return const [];

    return calendarBangumis['星期${weekday.dayText}'] ?? const [];
  }

  Future<void> reloadCalendar({SwitchCalendarLoader? switchCalendar}) {
    if (activeCancelToken != null && !activeCancelToken!.isCancelled) {
      activeCancelToken!.cancel('calendar reloaded');
    }
    loadingCalendarFuture = null;

    return loadCalendar(switchCalendar: switchCalendar);
  }

  @override
  void dispose() {
    if (activeCancelToken != null && !activeCancelToken!.isCancelled) {
      activeCancelToken!.cancel('calendar model disposed');
    }
    super.dispose();
  }

  Future<void> loadCalendar({SwitchCalendarLoader? switchCalendar}) {
    if (loadingCalendarFuture != null) return loadingCalendarFuture!;

    final requestFuture = requestCalendarData(switchCalendar: switchCalendar);
    loadingCalendarFuture = requestFuture;

    return requestFuture;
  }

  static bool isTimeoutError(Object error) {
    if (error is TimeoutException) return true;

    if (error is DioException) {
      return error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.receiveTimeout;
    }

    return false;
  }

  Future<void> requestCalendarData({SwitchCalendarLoader? switchCalendar}) async {
    debugPrint("timestamp: ${DateTime.now()} calendar start");

    final int currentEpoch = ++requestEpoch;
    lastLoadTimedOut = false;
    final cancelToken = CancelToken();
    activeCancelToken = cancelToken;
    final Duration effectiveTimeout = resolveLoadTimeout(
      isSeasonSwitch: switchCalendar != null,
    );
    Response<dynamic>? response;

    try {
      if (switchCalendar != null) {
        final detailsList = await switchCalendar(cancelToken).timeout(effectiveTimeout);
        if (currentEpoch != requestEpoch) return;
        debugPrint("timestamp: ${DateTime.now()} calendar get");

        calendarBangumis = searchDataAdapter(detailsList);
      }

      else {
        final requestOptions = Options(
          method: 'GET',
          sendTimeout: effectiveTimeout,
          receiveTimeout: effectiveTimeout,
        )
          .compose(
            HttpApiClient.client.options,
            BangumiAPIUrls.calendar,
            cancelToken: cancelToken,
          )
          .copyWith(connectTimeout: effectiveTimeout);

        response = await HttpApiClient.client
          .fetch<dynamic>(requestOptions)
          .timeout(effectiveTimeout);
        if (currentEpoch != requestEpoch) return;
        debugPrint("timestamp: ${DateTime.now()} calendar get");

        calendarBangumis = loadCalendarData(response, animeFilter: true);
      }

      dataTime = DateTime.now();
      debugPrint("timestamp: $dataTime calendar done");

      notifyListeners();
    }

    catch (e) {
      if (!cancelToken.isCancelled && e is TimeoutException) {
        cancelToken.cancel('calendar load timeout');
      }

      if (currentEpoch != requestEpoch) return;

      lastLoadTimedOut = isTimeoutError(e);
      loadingCalendarFuture = null;
      debugPrint(
        "[CalendarModel] loadCalendar error (timeout=$lastLoadTimedOut, "
        "limit=${effectiveTimeout.inMilliseconds}ms, "
        "url=${switchCalendar == null ? BangumiAPIUrls.calendar : 'switchCalendar'}): $e",
      );

      final bool isCancelled = e is DioException && CancelToken.isCancel(e);
      if (!lastLoadTimedOut && !isCancelled) {
        final DioException? dioError = e is DioException ? e : null;

        showResponseErrorSnackBar(
          source: 'CalendarModel',
          requestUrl: switchCalendar == null ?
            BangumiAPIUrls.calendar :
            BangumiAPIUrls.bangumiSubjectSort,
          statusCode: response?.statusCode ?? dioError?.response?.statusCode,
          responseData: response?.data ?? dioError?.response?.data,
          error: e,
        );
      }
    }
  }

  void updateSelectedWeekDay(int newWeekDay) {
    selectedWeekDay = newWeekDay;
    notifyListeners();
  }

  void updateSeason(int year, SeasonType season) {
    selectedYear = year;
    selectedSeason = season;
    notifyListeners();
  }
}
