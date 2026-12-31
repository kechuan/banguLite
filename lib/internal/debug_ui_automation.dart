import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:bangu_lite/internal/platforms/debug_window_resizer.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// 仅在 `kDebugMode` 下挂载的路由栈追踪器，供 `ext.banguLite.routes` / `findTargets` 查询。
class DebugRouteTracker extends NavigatorObserver {
  final List<Route<dynamic>> activeRoutes = [];

  void reset() => activeRoutes.clear();

  List<Map<String, dynamic>> snapshot() {
    return [
      for (int i = 0; i < activeRoutes.length; i++)
        {
          'index': i,
          'name': activeRoutes[i].settings.name ?? '',
          'routeType': activeRoutes[i].runtimeType.toString(),
          'isCurrent': activeRoutes[i].isCurrent,
          'isActive': activeRoutes[i].isActive,
        },
    ];
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    activeRoutes.add(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    activeRoutes.remove(route);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didRemove(route, previousRoute);
    activeRoutes.remove(route);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    final int index = oldRoute != null ? activeRoutes.indexOf(oldRoute) : -1;
    if (index != -1 && newRoute != null) {
      activeRoutes[index] = newRoute;
    } else {
      if (oldRoute != null) activeRoutes.remove(oldRoute);
      if (newRoute != null) activeRoutes.add(newRoute);
    }
  }
}

/// 仅在 `kDebugMode` 下注册的 VM Service UI 自动化扩展。
///
/// 通过进程内 `GestureBinding.instance.handlePointerEvent` 与 `EditableTextState`
/// 直接驱动界面，Windows 后台窗口与 Android Debug 包均可使用，不抢焦点、不占用物理鼠标。
class DebugUiAutomation {
  static bool registered = false;
  static int nextPointerId = 10000;
  static final Stopwatch eventClock = Stopwatch()..start();
  static final RegExp iconGlyphOnlyRegExp = RegExp(r'^[\uE000-\uF8FF\s]+$');
  static final DebugRouteTracker routeTracker = DebugRouteTracker();

  static const Set<String> genericWidgetNames = {
    'Actions',
    'Align',
    'AnimatedContainer',
    'AnimatedDefaultTextStyle',
    'AnimatedSize',
    'Builder',
    'Center',
    'ClipOval',
    'ClipRect',
    'ClipRRect',
    'Column',
    'ConstrainedBox',
    'Container',
    'CustomScrollView',
    'DecoratedBox',
    'DefaultSelectionStyle',
    'DefaultTextStyle',
    'Directionality',
    'Expanded',
    'Flexible',
    'Focus',
    'FocusScope',
    'GestureDetector',
    'IconTheme',
    'InkResponse',
    'InkWell',
    'KeyedSubtree',
    'LayoutBuilder',
    'ListView',
    'Listener',
    'Material',
    'MediaQuery',
    'MouseRegion',
    'NotificationListener',
    'Opacity',
    'Padding',
    'PhysicalModel',
    'PhysicalShape',
    'PopScope',
    'Positioned',
    'RepaintBoundary',
    'Row',
    'SafeArea',
    'Scaffold',
    'ScaffoldMessenger',
    'Semantics',
    'Shortcuts',
    'SingleChildScrollView',
    'SizedBox',
    'SliverPadding',
    'SliverToBoxAdapter',
    'Stack',
    'Theme',
    'Tooltip',
    'Transform',
    'UnVisibleResponse',
    'Wrap',
  };

  static void registerExtensions() {
    if (!kDebugMode || registered) return;
    registered = true;

    developer.registerExtension('ext.banguLite.viewport', (_, _) async {
      return developer.ServiceExtensionResponse.result(jsonEncode(readViewportInfo()));
    });

    developer.registerExtension('ext.banguLite.setViewport', (_, params) async {
      if (!Platform.isWindows) {
        return developer.ServiceExtensionResponse.error(
          developer.ServiceExtensionResponse.invalidParams,
          'ext.banguLite.setViewport is currently supported on Windows debug builds only.',
        );
      }

      final ({bool isReset, double? width, double? height, String mode})? parsed =
        parseViewportRequest(params);

      if (parsed == null) {
        return developer.ServiceExtensionResponse.error(
          developer.ServiceExtensionResponse.invalidParams,
          'Provide preset=("portrait"|"landscape"|"default"|"reset") or numeric width & height.',
        );
      }

      final FlutterView? view = resolveActiveView();
      final double dpr = (view != null && view.devicePixelRatio > 0) ? view.devicePixelRatio : 1.0;

      final bool ok =
        parsed.isReset ?
        DebugWindowResizer.restoreDefaultLandscape(devicePixelRatio: dpr) :
        DebugWindowResizer.setClientLogicalSize(
          logicalWidth: parsed.width!,
          logicalHeight: parsed.height!,
          devicePixelRatio: dpr,
        );

      if (!ok) {
        return developer.ServiceExtensionResponse.error(
          developer.ServiceExtensionResponse.invalidParams,
          'Failed to resize Windows Flutter debug window.',
        );
      }

      await waitForViewportSettle();

      return developer.ServiceExtensionResponse.result(
        jsonEncode({
          'ok': true,
          'mode': parsed.mode,
          'requestedWidth': ?parsed.width,
          'requestedHeight': ?parsed.height,
          'viewport': readViewportInfo(),
        }),
      );
    });

    developer.registerExtension('ext.banguLite.routes', (_, _) async {
      final routes = routeTracker.snapshot();
      return developer.ServiceExtensionResponse.result(
        jsonEncode({
          'count': routes.length,
          'routes': routes,
        }),
      );
    });

    developer.registerExtension('ext.banguLite.findTargets', (_, params) async {
      final String query = params['query']?.trim() ?? '';
      final int limit = int.tryParse(params['limit'] ?? '') ?? 60;
      final targets = findVisibleTargets(query: query, limit: limit.clamp(1, 200));

      return developer.ServiceExtensionResponse.result(
        jsonEncode({
          'count': targets.length,
          'routes': routeTracker.snapshot(),
          'viewport': readViewportInfo(),
          'targets': [for (final target in targets) target.toJson()],
        }),
      );
    });

    developer.registerExtension('ext.banguLite.tap', (_, params) async {
      final int holdMs = (int.tryParse(params['holdMs'] ?? '') ?? 40).clamp(0, 5000);
      double? x = double.tryParse(params['x'] ?? '');
      double? y = double.tryParse(params['y'] ?? '');
      String? matchedText;

      if (x == null || y == null) {
        final String query = params['query']?.trim() ?? '';
        if (query.isEmpty) {
          return developer.ServiceExtensionResponse.error(
            developer.ServiceExtensionResponse.invalidParams,
            'Provide numeric x & y or a non-empty query parameter.',
          );
        }

        final int matchIndex = int.tryParse(params['index'] ?? '') ?? 0;
        final targets = findVisibleTargets(query: query, limit: matchIndex + 10);
        if (matchIndex < 0 || matchIndex >= targets.length) {
          return developer.ServiceExtensionResponse.error(
            developer.ServiceExtensionResponse.invalidParams,
            'No visible target matched query="$query" at index=$matchIndex (found ${targets.length}).',
          );
        }

        final target = targets[matchIndex];
        x = target.centerX;
        y = target.centerY;
        matchedText = target.text;
      }

      await dispatchTap(Offset(x, y), holdDuration: Duration(milliseconds: holdMs));

      return developer.ServiceExtensionResponse.result(
        jsonEncode({
          'ok': true,
          'x': roundCoord(x),
          'y': roundCoord(y),
          'holdMs': holdMs,
          'matchedText': ?matchedText,
        }),
      );
    });

    developer.registerExtension('ext.banguLite.drag', (_, params) async {
      final double? fromX = double.tryParse(params['fromX'] ?? '');
      final double? fromY = double.tryParse(params['fromY'] ?? '');
      final double? toX = double.tryParse(params['toX'] ?? '');
      final double? toY = double.tryParse(params['toY'] ?? '');

      if (fromX == null || fromY == null || toX == null || toY == null) {
        return developer.ServiceExtensionResponse.error(
          developer.ServiceExtensionResponse.invalidParams,
          'Provide numeric fromX, fromY, toX and toY parameters.',
        );
      }

      final int steps = (int.tryParse(params['steps'] ?? '') ?? 12).clamp(1, 120);
      final int durationMs = (int.tryParse(params['durationMs'] ?? '') ?? 240).clamp(16, 5000);

      await dispatchDrag(
        from: Offset(fromX, fromY),
        to: Offset(toX, toY),
        steps: steps,
        duration: Duration(milliseconds: durationMs),
      );

      return developer.ServiceExtensionResponse.result(
        jsonEncode({
          'ok': true,
          'fromX': roundCoord(fromX),
          'fromY': roundCoord(fromY),
          'toX': roundCoord(toX),
          'toY': roundCoord(toY),
          'steps': steps,
          'durationMs': durationMs,
        }),
      );
    });

    developer.registerExtension('ext.banguLite.enterText', (_, params) async {
      final String? text = params['text'];
      if (text == null) {
        return developer.ServiceExtensionResponse.error(
          developer.ServiceExtensionResponse.invalidParams,
          'Provide a text parameter.',
        );
      }

      final double? x = double.tryParse(params['x'] ?? '');
      final double? y = double.tryParse(params['y'] ?? '');
      final String query = params['query']?.trim() ?? '';
      final int matchIndex = int.tryParse(params['index'] ?? '') ?? 0;
      final bool submit = params['submit'] == 'true';

      if (x != null && y != null) {
        await dispatchTap(Offset(x, y));
      } else if (query.isNotEmpty) {
        final targets = findVisibleTargets(query: query, limit: matchIndex + 10);
        if (matchIndex < 0 || matchIndex >= targets.length) {
          return developer.ServiceExtensionResponse.error(
            developer.ServiceExtensionResponse.invalidParams,
            'No visible input matched query="$query" at index=$matchIndex.',
          );
        }
        await dispatchTap(Offset(targets[matchIndex].centerX, targets[matchIndex].centerY));
      }

      final bool applied = enterText(text, submit: submit);
      if (!applied) {
        return developer.ServiceExtensionResponse.error(
          developer.ServiceExtensionResponse.invalidParams,
          'No active or visible EditableText found to receive text.',
        );
      }

      return developer.ServiceExtensionResponse.result(
        jsonEncode({
          'ok': true,
          'text': text,
          'submitted': submit,
        }),
      );
    });
  }

  static FlutterView? resolveActiveView() {
    final dispatcher = WidgetsBinding.instance.platformDispatcher;
    return dispatcher.implicitView ?? (dispatcher.views.isNotEmpty ? dispatcher.views.first : null);
  }

  /// 解析 `ext.banguLite.setViewport` 参数：
  /// - `preset=portrait` → Penpot 移动端尺寸（390×844）
  /// - `preset=landscape|default|reset` → 保持/恢复默认桌面横屏尺寸
  /// - `width` & `height` → 自定义逻辑尺寸
  static ({bool isReset, double? width, double? height, String mode})? parseViewportRequest(
    Map<String, String> params,
  ) {
    final String preset = (params['preset'] ?? '').trim().toLowerCase();
    final double? customWidth = double.tryParse(params['width'] ?? '');
    final double? customHeight = double.tryParse(params['height'] ?? '');

    if (customWidth != null && customHeight != null) {
      return (
        isReset: false,
        width: customWidth.clamp(240.0, 3840.0).toDouble(),
        height: customHeight.clamp(320.0, 2160.0).toDouble(),
        mode: 'custom',
      );
    }

    switch (preset) {
      case 'portrait':
      case 'mobile':
        return (
          isReset: false,
          width: kDebugPortraitViewportSize.width,
          height: kDebugPortraitViewportSize.height,
          mode: 'portrait',
        );
      case 'landscape':
      case 'desktop':
      case 'default':
      case 'reset':
        return (
          isReset: true,
          width: null,
          height: null,
          mode: 'landscape',
        );
      default:
        return null;
    }
  }

  static Future<void> waitForViewportSettle() async {
    await WidgetsBinding.instance.endOfFrame;
    await Future<void>.delayed(const Duration(milliseconds: 90));
    await WidgetsBinding.instance.endOfFrame;
  }

  static Map<String, dynamic> readViewportInfo() {
    final view = resolveActiveView();
    if (view == null) {
      return const {'width': 0.0, 'height': 0.0, 'devicePixelRatio': 1.0, 'viewId': 0};
    }

    final double dpr = view.devicePixelRatio > 0 ? view.devicePixelRatio : 1.0;
    return {
      'width': roundCoord(view.physicalSize.width / dpr),
      'height': roundCoord(view.physicalSize.height / dpr),
      'devicePixelRatio': roundCoord(dpr),
      'paddingTop': roundCoord(view.padding.top / dpr),
      'paddingBottom': roundCoord(view.padding.bottom / dpr),
      'viewId': view.viewId,
    };
  }

  static Future<void> dispatchTap(
    Offset position, {
    Duration holdDuration = const Duration(milliseconds: 40),
  }) async {
    final int viewId = resolveActiveView()?.viewId ?? 0;
    final int pointer = nextPointerId++;

    GestureBinding.instance.handlePointerEvent(
      PointerDownEvent(
        viewId: viewId,
        timeStamp: eventClock.elapsed,
        kind: PointerDeviceKind.touch,
        pointer: pointer,
        position: position,
        buttons: kPrimaryButton,
      ),
    );

    if (holdDuration > Duration.zero) {
      await Future<void>.delayed(holdDuration);
    }

    GestureBinding.instance.handlePointerEvent(
      PointerUpEvent(
        viewId: viewId,
        timeStamp: eventClock.elapsed,
        kind: PointerDeviceKind.touch,
        pointer: pointer,
        position: position,
      ),
    );
  }

  static Future<void> dispatchDrag({
    required Offset from,
    required Offset to,
    int steps = 12,
    Duration duration = const Duration(milliseconds: 240),
  }) async {
    final int viewId = resolveActiveView()?.viewId ?? 0;
    final int pointer = nextPointerId++;
    final int clampedSteps = steps < 1 ? 1 : steps;
    final Duration stepDelay = Duration(
      microseconds: duration.inMicroseconds ~/ clampedSteps,
    );

    GestureBinding.instance.handlePointerEvent(
      PointerDownEvent(
        viewId: viewId,
        timeStamp: eventClock.elapsed,
        kind: PointerDeviceKind.touch,
        pointer: pointer,
        position: from,
        buttons: kPrimaryButton,
      ),
    );

    Offset previousPosition = from;
    for (int step = 1; step <= clampedSteps; step++) {
      if (stepDelay > Duration.zero) {
        await Future<void>.delayed(stepDelay);
      }

      final double progress = step / clampedSteps;
      final Offset currentPosition = Offset.lerp(from, to, progress)!;

      GestureBinding.instance.handlePointerEvent(
        PointerMoveEvent(
          viewId: viewId,
          timeStamp: eventClock.elapsed,
          kind: PointerDeviceKind.touch,
          pointer: pointer,
          position: currentPosition,
          delta: currentPosition - previousPosition,
          buttons: kPrimaryButton,
        ),
      );
      previousPosition = currentPosition;
    }

    GestureBinding.instance.handlePointerEvent(
      PointerUpEvent(
        viewId: viewId,
        timeStamp: eventClock.elapsed,
        kind: PointerDeviceKind.touch,
        pointer: pointer,
        position: to,
      ),
    );
  }

  static bool enterText(String text, {bool submit = false}) {
    final EditableTextState? editableState = findActiveEditableTextState();
    if (editableState == null) return false;

    editableState.userUpdateTextEditingValue(
      TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      ),
      SelectionChangedCause.keyboard,
    );

    if (submit) {
      editableState.performAction(editableState.widget.textInputAction ?? TextInputAction.done);
    }

    return true;
  }

  static EditableTextState? findActiveEditableTextState() {
    final BuildContext? primaryContext = FocusManager.instance.primaryFocus?.context;
    if (primaryContext is Element) {
      final EditableTextState? focusedEditable = findEditableInSubtree(primaryContext);
      if (focusedEditable != null) return focusedEditable;
      final EditableTextState? ancestorEditable =
        primaryContext.findAncestorStateOfType<EditableTextState>();
      if (ancestorEditable != null) return ancestorEditable;
    }

    final Element? rootElement = WidgetsBinding.instance.rootElement;
    if (rootElement == null) return null;

    final int viewId = resolveActiveView()?.viewId ?? 0;
    EditableTextState? fallbackEditable;

    void search(Element element) {
      if (fallbackEditable != null) return;
      final Widget widget = element.widget;
      if (widget is Offstage && widget.offstage) return;
      if (widget is Opacity && widget.opacity == 0) return;

      if (element is StatefulElement && element.state is EditableTextState) {
        final RenderObject? ro = element.renderObject;
        if (ro is RenderBox && ro.attached && ro.hasSize) {
          final Offset center = ro.localToGlobal(ro.size.center(Offset.zero));
          if (isHitTestableAt(ro, center, viewId)) {
            fallbackEditable = element.state as EditableTextState;
            return;
          }
        }
      }

      element.visitChildren(search);
    }

    search(rootElement);
    return fallbackEditable;
  }

  static EditableTextState? findEditableInSubtree(Element root) {
    EditableTextState? found;
    void visit(Element element) {
      if (found != null) return;
      if (element is StatefulElement && element.state is EditableTextState) {
        found = element.state as EditableTextState;
        return;
      }
      element.visitChildren(visit);
    }

    visit(root);
    return found;
  }

  static bool isHitTestableAt(RenderBox targetBox, Offset globalPoint, int viewId) {
    final hitResult = HitTestResult();
    GestureBinding.instance.hitTestInView(hitResult, globalPoint, viewId);
    return hitResult.path.any((entry) => identical(entry.target, targetBox));
  }

  static String resolveWidgetDisplayName(Widget widget) {
    final String rawName = widget.runtimeType.toString();
    final int genericIndex = rawName.indexOf('<');
    return genericIndex == -1 ? rawName : rawName.substring(0, genericIndex);
  }

  static bool isNamedComponent(Widget widget) {
    final String name = resolveWidgetDisplayName(widget);
    if (name.isEmpty || name.startsWith('_')) return false;
    if (genericWidgetNames.contains(name)) return false;
    if (name.startsWith('ValueListenableBuilder') || name.startsWith('Selector') || name.startsWith('Consumer')) {
      return false;
    }
    return true;
  }

  static bool hasLabelDescendant(Element root) {
    bool found = false;

    void visit(Element element) {
      if (found) return;
      final Widget widget = element.widget;
      if (widget is Offstage && widget.offstage) return;
      if (widget is Opacity && widget.opacity == 0) return;

      if (widget is Tooltip && (widget.message?.trim().isNotEmpty ?? false)) {
        found = true;
        return;
      }
      if (widget is Semantics && (widget.properties.label?.trim().isNotEmpty ?? false)) {
        found = true;
        return;
      }
      if (widget is EditableText || widget is Switch || widget is Checkbox) {
        found = true;
        return;
      }

      final RenderObject? ro = element.renderObject;
      if (ro is RenderParagraph && ro.attached && ro.hasSize) {
        final String plain = ro.text.toPlainText().trim();
        if (plain.isNotEmpty && !iconGlyphOnlyRegExp.hasMatch(plain)) {
          found = true;
          return;
        }
      }

      element.visitChildren(visit);
    }

    root.visitChildren(visit);
    return found;
  }

  static List<DebugUiTarget> findVisibleTargets({
    String query = '',
    int limit = 60,
  }) {
    final Element? rootElement = WidgetsBinding.instance.rootElement;
    if (rootElement == null) return const [];

    final Map<String, dynamic> viewport = readViewportInfo();
    final double viewportWidth = (viewport['width'] as num).toDouble();
    final double viewportHeight = (viewport['height'] as num).toDouble();
    final Rect viewportRect =
      (viewportWidth > 0 && viewportHeight > 0) ?
      Rect.fromLTWH(0, 0, viewportWidth, viewportHeight) :
      Rect.largest;

    final String normalizedQuery = query.trim().toLowerCase();
    final List<DebugUiTarget> results = [];
    final Set<String> seenKeys = {};
    final Set<String> labeledCenters = {};
    final int viewId = resolveActiveView()?.viewId ?? 0;

    bool matchesQuery(String candidateText) {
      return normalizedQuery.isEmpty || candidateText.toLowerCase().contains(normalizedQuery);
    }

    void addCandidate(
      String kind,
      String text,
      Rect globalRect,
      RenderBox targetBox, {
      Map<String, dynamic>? meta,
    }) {
      if (results.length >= limit) return;
      if (globalRect.width <= 0 || globalRect.height <= 0) return;
      if (!viewportRect.contains(globalRect.center)) return;
      if (!isHitTestableAt(targetBox, globalRect.center, viewId)) return;

      final String centerKey = '${globalRect.center.dx.round()}|${globalRect.center.dy.round()}';
      if (kind == 'interactive' && labeledCenters.contains(centerKey)) return;

      final String trimmedText = text.trim();
      final String dedupeKey = '$kind|$trimmedText|$centerKey';
      if (!seenKeys.add(dedupeKey)) return;

      if (kind != 'interactive') {
        labeledCenters.add(centerKey);
      }

      results.add(
        DebugUiTarget(
          kind: kind,
          text: trimmedText,
          x: roundCoord(globalRect.left),
          y: roundCoord(globalRect.top),
          width: roundCoord(globalRect.width),
          height: roundCoord(globalRect.height),
          centerX: roundCoord(globalRect.center.dx),
          centerY: roundCoord(globalRect.center.dy),
          meta: meta,
        ),
      );
    }

    void visit(Element element, String nearestNamedWidget, String? nearestInputHint) {
      if (results.length >= limit) return;

      final Widget widget = element.widget;
      if (widget is Offstage && widget.offstage) return;
      if (widget is Opacity && widget.opacity == 0) return;

      final String nextNamedWidget =
        isNamedComponent(widget) ?
        resolveWidgetDisplayName(widget) :
        nearestNamedWidget;

      String? nextInputHint = nearestInputHint;
      if (widget is InputDecorator) {
        final String? hint = widget.decoration.hintText?.trim();
        final String? label = widget.decoration.labelText?.trim();
        if (hint != null && hint.isNotEmpty) {
          nextInputHint = hint;
        } else if (label != null && label.isNotEmpty) {
          nextInputHint = label;
        }
      }

      final RenderObject? renderObject = element.renderObject;
      if (renderObject is RenderBox && renderObject.attached && renderObject.hasSize) {
        if (renderObject is RenderParagraph) {
          final String plainText = renderObject.text.toPlainText().trim();
          if (plainText.isNotEmpty && !iconGlyphOnlyRegExp.hasMatch(plainText)) {
            final String lowerPlainText = plainText.toLowerCase();
            if (normalizedQuery.isEmpty) {
              final Offset topLeft = renderObject.localToGlobal(Offset.zero);
              addCandidate('text', plainText, topLeft & renderObject.size, renderObject);
            } else {
              final String rawPlainText = renderObject.text.toPlainText();
              final String lowerRawText = rawPlainText.toLowerCase();
              int searchStart = 0;
              while (searchStart < lowerRawText.length && results.length < limit) {
                final int matchStart = lowerRawText.indexOf(normalizedQuery, searchStart);
                if (matchStart == -1) break;

                final int matchEnd = matchStart + normalizedQuery.length;
                final List<TextBox> boxes = renderObject.getBoxesForSelection(
                  TextSelection(baseOffset: matchStart, extentOffset: matchEnd),
                );
                final Offset origin = renderObject.localToGlobal(Offset.zero);

                if (boxes.isNotEmpty) {
                  final Rect localRect = boxes.first.toRect();
                  addCandidate(
                    'text',
                    rawPlainText.substring(matchStart, matchEnd),
                    localRect.shift(origin),
                    renderObject,
                  );
                } else if (lowerPlainText.contains(normalizedQuery)) {
                  addCandidate('text', plainText, origin & renderObject.size, renderObject);
                }
                searchStart = matchEnd;
              }
            }
          }
        } else if (widget is EditableText) {
          final String currentText = widget.controller.text;
          final String displayLabel =
            currentText.isNotEmpty ?
            currentText :
            (nextInputHint ?? 'TextField');
          if (matchesQuery(displayLabel) || matchesQuery('input')) {
            final Offset topLeft = renderObject.localToGlobal(Offset.zero);
            addCandidate(
              'input',
              displayLabel,
              topLeft & renderObject.size,
              renderObject,
              meta: {
                'value': currentText,
                'hint': ?nextInputHint,
                'focused': widget.focusNode.hasFocus,
              },
            );
          }
        } else if (widget is Switch) {
          final String label = 'Switch(${widget.value})';
          if (matchesQuery(label) || matchesQuery('toggle')) {
            final Offset topLeft = renderObject.localToGlobal(Offset.zero);
            addCandidate(
              'toggle',
              label,
              topLeft & renderObject.size,
              renderObject,
              meta: {'value': widget.value, 'enabled': widget.onChanged != null},
            );
          }
        } else if (widget is Checkbox) {
          final String label = 'Checkbox(${widget.value})';
          if (matchesQuery(label) || matchesQuery('toggle')) {
            final Offset topLeft = renderObject.localToGlobal(Offset.zero);
            addCandidate(
              'toggle',
              label,
              topLeft & renderObject.size,
              renderObject,
              meta: {'value': widget.value, 'enabled': widget.onChanged != null},
            );
          }
        } else if (widget is Tooltip) {
          final String message = widget.message?.trim() ?? '';
          if (message.isNotEmpty && matchesQuery(message)) {
            final Offset topLeft = renderObject.localToGlobal(Offset.zero);
            addCandidate('tooltip', message, topLeft & renderObject.size, renderObject);
          }
        } else if (widget is Semantics) {
          final String label = widget.properties.label?.trim() ?? '';
          if (label.isNotEmpty && matchesQuery(label)) {
            final Offset topLeft = renderObject.localToGlobal(Offset.zero);
            addCandidate('semantics', label, topLeft & renderObject.size, renderObject);
          }
        } else if (widget is PopupMenuButton) {
          final String label =
            (widget.tooltip != null && widget.tooltip!.trim().isNotEmpty) ?
            widget.tooltip!.trim() :
            nextNamedWidget;
          if (matchesQuery(label) && !hasLabelDescendant(element)) {
            final Offset topLeft = renderObject.localToGlobal(Offset.zero);
            addCandidate('interactive', label, topLeft & renderObject.size, renderObject);
          }
        } else if (widget is IconButton) {
          final String label =
            (widget.tooltip != null && widget.tooltip!.trim().isNotEmpty) ?
            widget.tooltip!.trim() :
            nextNamedWidget;
          if (matchesQuery(label) && !hasLabelDescendant(element)) {
            final Offset topLeft = renderObject.localToGlobal(Offset.zero);
            addCandidate('interactive', label, topLeft & renderObject.size, renderObject);
          }
        } else if (
          (widget is InkWell && (widget.onTap != null || widget.onLongPress != null)) ||
          (widget is GestureDetector && (widget.onTap != null || widget.onLongPress != null))
        ) {
          if (
            nextNamedWidget.isNotEmpty &&
            matchesQuery(nextNamedWidget) &&
            !hasLabelDescendant(element)
          ) {
            final Offset topLeft = renderObject.localToGlobal(Offset.zero);
            addCandidate('interactive', nextNamedWidget, topLeft & renderObject.size, renderObject);
          }
        }
      }

      element.visitChildren((child) => visit(child, nextNamedWidget, nextInputHint));
    }

    visit(rootElement, '', null);
    return results;
  }

  static double roundCoord(double value) => (value * 10).roundToDouble() / 10;
}

class const DebugUiTarget({
  required final String kind,
  required final String text,
  required final double x,
  required final double y,
  required final double width,
  required final double height,
  required final double centerX,
  required final double centerY,
  final Map<String, dynamic>? meta,
}) {
  Map<String, dynamic> toJson() {
    return {
      'kind': kind,
      'text': text,
      'x': x,
      'y': y,
      'width': width,
      'height': height,
      'centerX': centerX,
      'centerY': centerY,
      'meta': ?meta,
    };
  }
}
