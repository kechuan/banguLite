import 'dart:ffi' hide Size;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Penpot 移动端竖屏设计稿对应的标准逻辑视口尺寸（390×844）。
const Size kDebugPortraitViewportSize = Size(390, 844);

/// Windows 端默认启动窗口外框逻辑尺寸（与 `windows/runner/main.cpp` 一致），用于极端兜底恢复。
const Size kDebugDefaultLandscapeWindowSize = Size(1280, 720);

/// 桌面端横屏宽度的兜底判定阈值。
const double kDebugLandscapeWidthThreshold = 860;

final class Win32Rect extends Struct {
  @Int32()
  external int left;

  @Int32()
  external int top;

  @Int32()
  external int right;

  @Int32()
  external int bottom;
}

class const DebugWindowSnapshot({
  required final int left,
  required final int top,
  required final int outerWidth,
  required final int outerHeight,
  required final bool wasMaximized,
}) {}

typedef GetCurrentProcessIdNative = Uint32 Function();
typedef GetCurrentProcessIdDart = int Function();

typedef LocalAllocNative = Pointer<Void> Function(Uint32 uFlags, IntPtr uBytes);
typedef LocalAllocDart = Pointer<Void> Function(int uFlags, int uBytes);

typedef LocalFreeNative = Pointer<Void> Function(Pointer<Void> hMem);
typedef LocalFreeDart = Pointer<Void> Function(Pointer<Void> hMem);

typedef FindWindowExWNative = IntPtr Function(
  IntPtr hWndParent,
  IntPtr hWndChildAfter,
  Pointer<Uint16> lpszClass,
  Pointer<Uint16> lpszWindow,
);
typedef FindWindowExWDart = int Function(
  int hWndParent,
  int hWndChildAfter,
  Pointer<Uint16> lpszClass,
  Pointer<Uint16> lpszWindow,
);

typedef GetWindowThreadProcessIdNative = Uint32 Function(
  IntPtr hWnd,
  Pointer<Uint32> lpdwProcessId,
);
typedef GetWindowThreadProcessIdDart = int Function(
  int hWnd,
  Pointer<Uint32> lpdwProcessId,
);

typedef GetWindowRectNative = Int32 Function(
  IntPtr hWnd,
  Pointer<Win32Rect> lpRect,
);
typedef GetWindowRectDart = int Function(
  int hWnd,
  Pointer<Win32Rect> lpRect,
);

typedef GetClientRectNative = Int32 Function(
  IntPtr hWnd,
  Pointer<Win32Rect> lpRect,
);
typedef GetClientRectDart = int Function(
  int hWnd,
  Pointer<Win32Rect> lpRect,
);

typedef IsZoomedNative = Int32 Function(IntPtr hWnd);
typedef IsZoomedDart = int Function(int hWnd);

typedef ShowWindowNative = Int32 Function(IntPtr hWnd, Int32 nCmdShow);
typedef ShowWindowDart = int Function(int hWnd, int nCmdShow);

typedef SetWindowPosNative = Int32 Function(
  IntPtr hWnd,
  IntPtr hWndInsertAfter,
  Int32 x,
  Int32 y,
  Int32 cx,
  Int32 cy,
  Uint32 uFlags,
);
typedef SetWindowPosDart = int Function(
  int hWnd,
  int hWndInsertAfter,
  int x,
  int y,
  int cx,
  int cy,
  int uFlags,
);

/// 仅在 `kDebugMode` + Windows 桌面端使用的无焦点窗口缩放器（零第三方依赖，纯 `dart:ffi`）。
class DebugWindowResizer {
  static const int lmemZeroInit = 0x0040;
  static const int swShowMaximized = 3;
  static const int swShowNoActivate = 4;
  static const int swpNoMove = 0x0002;
  static const int swpNoZOrder = 0x0004;
  static const int swpNoActivate = 0x0010;
  static const String flutterWindowClassName = 'FLUTTER_RUNNER_WIN32_WINDOW';

  static DebugWindowSnapshot? savedDefaultSnapshot;

  static DynamicLibrary? _kernel32;
  static DynamicLibrary? _user32;

  static DynamicLibrary get kernel32 => _kernel32 ??= DynamicLibrary.open('kernel32.dll');
  static DynamicLibrary get user32 => _user32 ??= DynamicLibrary.open('user32.dll');

  static GetCurrentProcessIdDart get getCurrentProcessId =>
    kernel32.lookupFunction<GetCurrentProcessIdNative, GetCurrentProcessIdDart>(
      'GetCurrentProcessId',
    );

  static LocalAllocDart get localAlloc =>
    kernel32.lookupFunction<LocalAllocNative, LocalAllocDart>('LocalAlloc');

  static LocalFreeDart get localFree =>
    kernel32.lookupFunction<LocalFreeNative, LocalFreeDart>('LocalFree');

  static FindWindowExWDart get findWindowExW =>
    user32.lookupFunction<FindWindowExWNative, FindWindowExWDart>('FindWindowExW');

  static GetWindowThreadProcessIdDart get getWindowThreadProcessId =>
    user32.lookupFunction<GetWindowThreadProcessIdNative, GetWindowThreadProcessIdDart>(
      'GetWindowThreadProcessId',
    );

  static GetWindowRectDart get getWindowRect =>
    user32.lookupFunction<GetWindowRectNative, GetWindowRectDart>('GetWindowRect');

  static GetClientRectDart get getClientRect =>
    user32.lookupFunction<GetClientRectNative, GetClientRectDart>('GetClientRect');

  static IsZoomedDart get isZoomed =>
    user32.lookupFunction<IsZoomedNative, IsZoomedDart>('IsZoomed');

  static ShowWindowDart get showWindow =>
    user32.lookupFunction<ShowWindowNative, ShowWindowDart>('ShowWindow');

  static SetWindowPosDart get setWindowPos =>
    user32.lookupFunction<SetWindowPosNative, SetWindowPosDart>('SetWindowPos');

  static int findCurrentFlutterWindowHandle() {
    if (!kDebugMode || !Platform.isWindows) return 0;

    final int currentPid = getCurrentProcessId();
    final List<int> units = flutterWindowClassName.codeUnits;
    final Pointer<Void> rawClassMem = localAlloc(lmemZeroInit, (units.length + 1) * 2);
    final Pointer<Void> rawPidMem = localAlloc(lmemZeroInit, sizeOf<Uint32>());

    if (rawClassMem.address == 0 || rawPidMem.address == 0) {
      if (rawClassMem.address != 0) localFree(rawClassMem);
      if (rawPidMem.address != 0) localFree(rawPidMem);
      return 0;
    }

    try {
      final Pointer<Uint16> classPtr = rawClassMem.cast<Uint16>();
      for (int i = 0; i < units.length; i++) {
        classPtr[i] = units[i];
      }
      classPtr[units.length] = 0;

      final Pointer<Uint32> pidPtr = rawPidMem.cast<Uint32>();
      int candidate = 0;

      while (true) {
        candidate = findWindowExW(0, candidate, classPtr, Pointer.fromAddress(0));
        if (candidate == 0) return 0;

        pidPtr.value = 0;
        getWindowThreadProcessId(candidate, pidPtr);
        if (pidPtr.value == currentPid) {
          return candidate;
        }
      }
    } finally {
      localFree(rawClassMem);
      localFree(rawPidMem);
    }
  }

  static ({
    DebugWindowSnapshot snapshot,
    int clientWidth,
    int clientHeight,
  })? readWindowMetrics(int hwnd) {
    final Pointer<Void> rawWinRect = localAlloc(lmemZeroInit, sizeOf<Win32Rect>());
    final Pointer<Void> rawClientRect = localAlloc(lmemZeroInit, sizeOf<Win32Rect>());

    if (rawWinRect.address == 0 || rawClientRect.address == 0) {
      if (rawWinRect.address != 0) localFree(rawWinRect);
      if (rawClientRect.address != 0) localFree(rawClientRect);
      return null;
    }

    try {
      final Pointer<Win32Rect> winRect = rawWinRect.cast<Win32Rect>();
      final Pointer<Win32Rect> clientRect = rawClientRect.cast<Win32Rect>();

      if (getWindowRect(hwnd, winRect) == 0 || getClientRect(hwnd, clientRect) == 0) {
        return null;
      }

      final int outerWidth = winRect.ref.right - winRect.ref.left;
      final int outerHeight = winRect.ref.bottom - winRect.ref.top;
      final int clientWidth = clientRect.ref.right - clientRect.ref.left;
      final int clientHeight = clientRect.ref.bottom - clientRect.ref.top;

      return (
        snapshot: DebugWindowSnapshot(
          left: winRect.ref.left,
          top: winRect.ref.top,
          outerWidth: outerWidth,
          outerHeight: outerHeight,
          wasMaximized: isZoomed(hwnd) != 0,
        ),
        clientWidth: clientWidth,
        clientHeight: clientHeight,
      );
    } finally {
      localFree(rawWinRect);
      localFree(rawClientRect);
    }
  }

  /// 将 Windows 调试窗口客户区无焦点缩放到指定逻辑宽高（首次调用自动记录默认窗口尺寸）。
  static bool setClientLogicalSize({
    required double logicalWidth,
    required double logicalHeight,
    required double devicePixelRatio,
  }) {
    final int hwnd = findCurrentFlutterWindowHandle();
    if (hwnd == 0) return false;

    final metrics = readWindowMetrics(hwnd);
    if (metrics == null) return false;

    savedDefaultSnapshot ??= metrics.snapshot;

    if (metrics.snapshot.wasMaximized) {
      showWindow(hwnd, swShowNoActivate);
    }

    final refreshedMetrics =
      metrics.snapshot.wasMaximized ? (readWindowMetrics(hwnd) ?? metrics) : metrics;

    final int chromeWidth =
      (refreshedMetrics.snapshot.outerWidth - refreshedMetrics.clientWidth).clamp(0, 200);
    final int chromeHeight =
      (refreshedMetrics.snapshot.outerHeight - refreshedMetrics.clientHeight).clamp(0, 200);

    final double safeDpr = devicePixelRatio > 0 ? devicePixelRatio : 1.0;
    final int targetOuterWidth = (logicalWidth * safeDpr).round() + chromeWidth;
    final int targetOuterHeight = (logicalHeight * safeDpr).round() + chromeHeight;

    final int ok = setWindowPos(
      hwnd,
      0,
      0,
      0,
      targetOuterWidth,
      targetOuterHeight,
      swpNoMove | swpNoZOrder | swpNoActivate,
    );

    return ok != 0;
  }

  /// 恢复到首次缩放前记录的默认桌面横屏尺寸；若尚未缩放且当前已为横屏则保持现状。
  static bool restoreDefaultLandscape({
    required double devicePixelRatio,
  }) {
    final int hwnd = findCurrentFlutterWindowHandle();
    if (hwnd == 0) return false;

    final DebugWindowSnapshot? snapshot = savedDefaultSnapshot;
    if (snapshot != null) {
      if (snapshot.wasMaximized) {
        showWindow(hwnd, swShowMaximized);
        return true;
      }

      final int ok = setWindowPos(
        hwnd,
        0,
        snapshot.left,
        snapshot.top,
        snapshot.outerWidth,
        snapshot.outerHeight,
        swpNoZOrder | swpNoActivate,
      );
      return ok != 0;
    }

    final metrics = readWindowMetrics(hwnd);
    if (metrics == null) return false;

    final double safeDpr = devicePixelRatio > 0 ? devicePixelRatio : 1.0;
    final double currentLogicalWidth = metrics.clientWidth / safeDpr;

    // 尚未缩放过且当前本身就是默认横屏窗口：记录并保持原样
    if (currentLogicalWidth >= kDebugLandscapeWidthThreshold) {
      savedDefaultSnapshot = metrics.snapshot;
      return true;
    }

    // 若热重启前窗口停留在窄屏，则兜底恢复为默认 1280×720 外框尺寸
    final int fallbackWidth = (kDebugDefaultLandscapeWindowSize.width * safeDpr).round();
    final int fallbackHeight = (kDebugDefaultLandscapeWindowSize.height * safeDpr).round();
    final int ok = setWindowPos(
      hwnd,
      0,
      0,
      0,
      fallbackWidth,
      fallbackHeight,
      swpNoMove | swpNoZOrder | swpNoActivate,
    );
    return ok != 0;
  }
}
