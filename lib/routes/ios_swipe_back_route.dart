import 'dart:math';

import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';

/// iOS / iPadOS 侧滑返回路由：
/// - 左侧边缘保留强触发区（iPad 48pt / iPhone 30pt），向右滑返回，避开 iPadOS 系统边缘手势并可穿透内部横向滚动组件；
/// - 右侧边缘同步提供安卓式强触发区（iPad 48pt / iPhone 30pt），向左滑返回，单手握持也可顺手触发；
/// - 常规页面在屏幕左侧舒适区（iPad 最宽 240pt / iPhone 约左 1/3）内支持向右滑动返回（落在横向滚动组件内时自动让位），中间/右侧内容区不误触；
/// - 针对 iPad 宽屏使用合理的物理距离与速度阈值，避免必须拖过半个大屏才能触发返回。
class IosSwipeBackPageRoute<T>({
  required super.builder,
  super.title,
  super.settings,
  super.requestFocus,
  super.maintainState,
  super.fullscreenDialog,
  super.allowSnapshotting,
  super.barrierDismissible,
  final bool enableFullScreenBackGesture = true,
}) extends CupertinoPageRoute<T> {

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final bool linearTransition = popGestureInProgress;
    if (fullscreenDialog) {
      return CupertinoFullscreenDialogTransition(
        primaryRouteAnimation: animation,
        secondaryRouteAnimation: secondaryAnimation,
        linearTransition: linearTransition,
        child: child,
      );
    }

    return CupertinoPageTransition(
      primaryRouteAnimation: animation,
      secondaryRouteAnimation: secondaryAnimation,
      linearTransition: linearTransition,
      child: IosSwipeBackGestureDetector<T>(
        enabledCallback: () => popGestureEnabled,
        enableFullScreenBackGesture: enableFullScreenBackGesture,
        onStartPopGesture: () => IosSwipeBackController<T>(
          navigator: navigator!,
          controller: controller!,
          getIsActive: () => isActive,
          getIsCurrent: () => isCurrent,
        ),
        child: child,
      ),
    );
  }
}

/// 计算 iOS / iPadOS 起始边缘（LTR 左侧）强触发宽度（iPad 48pt，iPhone 30pt，且不小于安全区起始边距）。
double resolveIosSwipeBackEdgeWidth(BuildContext context) {
  final double paddingStart = switch (Directionality.of(context)) {
    TextDirection.rtl => MediaQuery.paddingOf(context).right,
    TextDirection.ltr => MediaQuery.paddingOf(context).left,
  };
  final bool isTablet = MediaQuery.sizeOf(context).shortestSide >= 600;
  final double baseEdgeWidth = isTablet ? 48.0 : 30.0;
  return max(paddingStart, baseEdgeWidth);
}

/// 计算 iOS / iPadOS 结束边缘（LTR 右侧）强触发宽度（iPad 48pt，iPhone 30pt，且不小于安全区结束边距）。
double resolveIosSwipeBackEndEdgeWidth(BuildContext context) {
  final double paddingEnd = switch (Directionality.of(context)) {
    TextDirection.rtl => MediaQuery.paddingOf(context).left,
    TextDirection.ltr => MediaQuery.paddingOf(context).right,
  };
  final bool isTablet = MediaQuery.sizeOf(context).shortestSide >= 600;
  final double baseEdgeWidth = isTablet ? 48.0 : 30.0;
  return max(paddingEnd, baseEdgeWidth);
}

/// 计算常规页面左侧内容区允许右滑返回的最大宽度（iPad 最宽 240pt，iPhone 最宽 144pt），
/// 既不用贴死物理边沿，也避免右侧单手/右手滑动时误触发返回。
double resolveIosSwipeBackContentZoneWidth(BuildContext context) {
  final Size screenSize = MediaQuery.sizeOf(context);
  final bool isTablet = screenSize.shortestSide >= 600;
  final double edgeWidth = resolveIosSwipeBackEdgeWidth(context);
  final double zoneWidth =
    isTablet ?
    min(screenSize.width * 0.32, 240.0) :
    min(screenSize.width * 0.35, 144.0);
  return max(edgeWidth, zoneWidth);
}

/// 仅响应指定返回方向（`isLeftward == false` 向右 / `isLeftward == true` 向左）的水平手势识别器；
/// 若手势反向移动或以纵向滚动为主，在竞技场未胜出前立刻主动拒绝，避免干扰列表滚动与点击操作。
class IosBackDragGestureRecognizer({
  super.debugOwner,
  required final bool isLeftward,
  final bool Function(Offset globalPosition)? shouldAcceptPointer,
}) extends HorizontalDragGestureRecognizer {
  final Map<int, Offset> initialPositions = <int, Offset>{};
  bool isGestureAccepted = false;

  @override
  bool isPointerAllowed(PointerEvent event) {
    if (event is PointerDownEvent && shouldAcceptPointer != null) {
      if (!shouldAcceptPointer!(event.position)) {
        return false;
      }
    }
    return super.isPointerAllowed(event);
  }

  @override
  void addAllowedPointer(PointerDownEvent event) {
    initialPositions[event.pointer] = event.position;
    super.addAllowedPointer(event);
  }

  @override
  void acceptGesture(int pointer) {
    isGestureAccepted = true;
    initialPositions.clear();
    super.acceptGesture(pointer);
  }

  @override
  void rejectGesture(int pointer) {
    initialPositions.remove(pointer);
    super.rejectGesture(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    isGestureAccepted = false;
    initialPositions.clear();
    super.didStopTrackingLastPointer(pointer);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (!isGestureAccepted && event is PointerMoveEvent) {
      final Offset? start = initialPositions[event.pointer];
      if (start != null) {
        final double dx = event.position.dx - start.dx;
        final double dy = event.position.dy - start.dy;
        final double directedDx = isLeftward ? -dx : dx;

        if (
          directedDx < -4.0 ||
          (dy.abs() > 8.0 && dy.abs() > directedDx.abs() * 1.15)
        ) {
          initialPositions.remove(event.pointer);
          resolve(GestureDisposition.rejected);
          return;
        }
      }
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      initialPositions.remove(event.pointer);
    }

    super.handleEvent(event);
  }

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) {
    final double slop = computeHitSlop(pointerDeviceKind, gestureSettings);
    return isLeftward ?
      globalDistanceMoved < -slop :
      globalDistanceMoved > slop;
  }
}

class const IosSwipeBackGestureDetector<T>({
  super.key,
  required final ValueGetter<bool> enabledCallback,
  required final ValueGetter<IosSwipeBackController<T>> onStartPopGesture,
  required final Widget child,
  final bool enableFullScreenBackGesture = true,
}) extends StatefulWidget {
  @override
  State<IosSwipeBackGestureDetector<T>> createState() =>
    IosSwipeBackGestureDetectorState<T>();
}

class IosSwipeBackGestureDetectorState<T>
    extends State<IosSwipeBackGestureDetector<T>> {
  IosSwipeBackController<T>? backGestureController;
  IosBackDragGestureRecognizer? startEdgeRecognizer;
  IosBackDragGestureRecognizer? endEdgeRecognizer;

  double currentEdgeWidth = 30.0;
  double currentEndEdgeWidth = 30.0;
  double currentContentZoneWidth = 144.0;
  TextDirection currentDirection = TextDirection.ltr;
  bool activeDragIsLeftward = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final TextDirection nextDirection = Directionality.of(context);
    currentEdgeWidth = resolveIosSwipeBackEdgeWidth(context);
    currentEndEdgeWidth = resolveIosSwipeBackEndEdgeWidth(context);
    currentContentZoneWidth = resolveIosSwipeBackContentZoneWidth(context);

    if (
      startEdgeRecognizer == null ||
      endEdgeRecognizer == null ||
      currentDirection != nextDirection
    ) {
      currentDirection = nextDirection;
      final bool isRtl = currentDirection == TextDirection.rtl;

      startEdgeRecognizer?.dispose();
      startEdgeRecognizer = IosBackDragGestureRecognizer(
        debugOwner: this,
        isLeftward: isRtl,
      )
        ..onStart = ((details) => handleDragStart(details, isLeftward: isRtl))
        ..onUpdate = handleDragUpdate
        ..onEnd = handleDragEnd
        ..onCancel = handleDragCancel;

      endEdgeRecognizer?.dispose();
      endEdgeRecognizer = IosBackDragGestureRecognizer(
        debugOwner: this,
        isLeftward: !isRtl,
      )
        ..onStart = ((details) => handleDragStart(details, isLeftward: !isRtl))
        ..onUpdate = handleDragUpdate
        ..onEnd = handleDragEnd
        ..onCancel = handleDragCancel;
    }
  }

  @override
  void dispose() {
    startEdgeRecognizer?.dispose();
    endEdgeRecognizer?.dispose();

    if (backGestureController != null) {
      final controllerToStop = backGestureController;
      backGestureController = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (controllerToStop?.navigator.mounted ?? false) {
          controllerToStop?.navigator.didStopUserGesture();
        }
      });
    }
    super.dispose();
  }

  double? resolveDistanceFromStartEdge(Offset globalPosition) {
    final RenderBox? renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) return null;
    final Offset local = renderBox.globalToLocal(globalPosition);
    return currentDirection == TextDirection.rtl ?
      renderBox.size.width - local.dx :
      local.dx;
  }

  bool allowFullScreenPointer(Offset globalPosition) {
    if (!widget.enableFullScreenBackGesture) return false;
    if (!widget.enabledCallback()) return false;
    if (backGestureController != null) return false;

    final double? startDistance = resolveDistanceFromStartEdge(globalPosition);
    if (startDistance == null) return false;

    return startDistance > currentEdgeWidth &&
      startDistance <= currentContentZoneWidth;
  }

  void handleStartEdgePointerDown(PointerDownEvent event) {
    if (widget.enabledCallback() && backGestureController == null) {
      startEdgeRecognizer?.addPointer(event);
    }
  }

  void handleEndEdgePointerDown(PointerDownEvent event) {
    if (widget.enabledCallback() && backGestureController == null) {
      endEdgeRecognizer?.addPointer(event);
    }
  }

  void handleDragStart(
    DragStartDetails details, {
    required bool isLeftward,
  }) {
    if (!mounted || backGestureController != null || !widget.enabledCallback()) {
      return;
    }
    activeDragIsLeftward = isLeftward;
    backGestureController = widget.onStartPopGesture();
  }

  void handleDragUpdate(DragUpdateDetails details) {
    final controller = backGestureController;
    final double width = context.size?.width ?? 0;
    if (!mounted || controller == null || width <= 0) return;

    final double primaryDelta = details.primaryDelta ?? 0.0;
    controller.dragUpdate(convertToPopProgress(primaryDelta / width));
  }

  void handleDragEnd(DragEndDetails details) {
    final controller = backGestureController;
    final double width = context.size?.width ?? 0;
    if (!mounted || controller == null) return;

    backGestureController = null;
    final double velocityPx = convertToPopProgress(
      details.velocity.pixelsPerSecond.dx,
    );
    controller.dragEnd(
      velocityPx: velocityPx,
      screenWidth: width > 0 ? width : 400.0,
    );
  }

  void handleDragCancel() {
    final controller = backGestureController;
    if (!mounted || controller == null) return;

    backGestureController = null;
    final double width = context.size?.width ?? 400.0;
    controller.dragEnd(velocityPx: 0.0, screenWidth: width);
  }

  double convertToPopProgress(double value) {
    return activeDragIsLeftward ? -value : value;
  }

  @override
  Widget build(BuildContext context) {
    assert(debugCheckHasDirectionality(context));
    currentEdgeWidth = resolveIosSwipeBackEdgeWidth(context);
    currentEndEdgeWidth = resolveIosSwipeBackEndEdgeWidth(context);
    currentContentZoneWidth = resolveIosSwipeBackContentZoneWidth(context);
    final bool isRtl = currentDirection == TextDirection.rtl;

    Widget content = widget.child;

    if (widget.enableFullScreenBackGesture) {
      content = RawGestureDetector(
        behavior: HitTestBehavior.translucent,
        gestures: <Type, GestureRecognizerFactory>{
          IosBackDragGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<IosBackDragGestureRecognizer>(
              () => IosBackDragGestureRecognizer(
                debugOwner: this,
                isLeftward: isRtl,
                shouldAcceptPointer: allowFullScreenPointer,
              ),
              (IosBackDragGestureRecognizer instance) {
                instance
                  ..onStart = ((details) => handleDragStart(details, isLeftward: isRtl))
                  ..onUpdate = handleDragUpdate
                  ..onEnd = handleDragEnd
                  ..onCancel = handleDragCancel;
              },
            ),
        },
        child: content,
      );
    }

    return Stack(
      fit: StackFit.passthrough,
      children: <Widget>[
        content,
        PositionedDirectional(
          start: 0.0,
          width: currentEdgeWidth,
          top: 0.0,
          bottom: 0.0,
          child: Listener(
            onPointerDown: handleStartEdgePointerDown,
            behavior: HitTestBehavior.translucent,
          ),
        ),
        PositionedDirectional(
          end: 0.0,
          width: currentEndEdgeWidth,
          top: 0.0,
          bottom: 0.0,
          child: Listener(
            onPointerDown: handleEndEdgePointerDown,
            behavior: HitTestBehavior.translucent,
          ),
        ),
      ],
    );
  }
}

class IosSwipeBackController<T>({
  required final NavigatorState navigator,
  required final AnimationController controller,
  required final ValueGetter<bool> getIsActive,
  required final ValueGetter<bool> getIsCurrent,
}) {
  static const double minFlingVelocityPx = 350.0;
  static const double maxPopDragDistancePx = 220.0;
  static const Duration dropAnimationDuration = Duration(milliseconds: 300);

  this {
    navigator.didStartUserGesture();
  }

  void dragUpdate(double delta) {
    controller.value -= delta;
  }

  void dragEnd({
    required double velocityPx,
    required double screenWidth,
  }) {
    const Curve animationCurve = Curves.fastEaseInToSlowEaseOut;
    final bool isCurrent = getIsCurrent();
    final bool animateForward;

    if (!isCurrent) {
      animateForward = getIsActive();
    } else if (velocityPx.abs() >= minFlingVelocityPx) {
      animateForward = velocityPx <= 0;
    } else {
      final double draggedPx = (1.0 - controller.value) * screenWidth;
      final double popThresholdPx = min(screenWidth * 0.5, maxPopDragDistancePx);
      animateForward = draggedPx < popThresholdPx;
    }

    if (animateForward) {
      controller.animateTo(
        1.0,
        duration: dropAnimationDuration,
        curve: animationCurve,
      );
    } else {
      if (isCurrent) {
        navigator.pop();
      }

      if (controller.isAnimating) {
        controller.animateBack(
          0.0,
          duration: dropAnimationDuration,
          curve: animationCurve,
        );
      }
    }

    if (controller.isAnimating) {
      late AnimationStatusListener animationStatusCallback;
      animationStatusCallback = (AnimationStatus status) {
        navigator.didStopUserGesture();
        controller.removeStatusListener(animationStatusCallback);
      };
      controller.addStatusListener(animationStatusCallback);
    } else {
      navigator.didStopUserGesture();
    }
  }
}
