import 'dart:math';

import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';

/// iOS / iPadOS 侧滑返回路由：
/// - 左侧边缘保留适度加宽的强触发区（iPad 48pt / iPhone 32pt），避开 iPadOS 系统边缘手势并可穿透内部横向滚动组件；
/// - 常规页面在屏幕左侧舒适区（iPad 最宽 240pt / iPhone 约左 1/3）内支持向右滑动返回（落在横向滚动组件内时自动让位），右侧区域不误触；
/// - 针对 iPad 宽屏使用合理的物理距离与速度阈值，避免必须拖过半个大屏才能触发返回。
class IosSwipeBackPageRoute<T> extends CupertinoPageRoute<T> {
  IosSwipeBackPageRoute({
    required super.builder,
    super.title,
    super.settings,
    super.requestFocus,
    super.maintainState,
    super.fullscreenDialog,
    super.allowSnapshotting,
    super.barrierDismissible,
    this.enableFullScreenBackGesture = true,
  });

  final bool enableFullScreenBackGesture;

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

/// 计算 iOS / iPadOS 左侧边缘强触发宽度（iPad 48pt，iPhone 32pt，且不小于安全区起始边距）。
double resolveIosSwipeBackEdgeWidth(BuildContext context) {
  final double paddingStart = switch (Directionality.of(context)) {
    TextDirection.rtl => MediaQuery.paddingOf(context).right,
    TextDirection.ltr => MediaQuery.paddingOf(context).left,
  };
  final bool isTablet = MediaQuery.sizeOf(context).shortestSide >= 600;
  final double baseEdgeWidth = isTablet ? 48.0 : 32.0;
  return max(paddingStart, baseEdgeWidth);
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

/// 仅响应正向返回方向（LTR 向右 / RTL 向左）的水平手势识别器；
/// 若手势反向移动或以纵向滚动为主，在竞技场未胜出前立刻主动拒绝，避免干扰列表滚动与左侧切页。
class IosBackDragGestureRecognizer extends HorizontalDragGestureRecognizer {
  IosBackDragGestureRecognizer({
    super.debugOwner,
    required this.isRtl,
    this.shouldAcceptPointer,
  });

  final bool isRtl;
  final bool Function(Offset globalPosition)? shouldAcceptPointer;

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
        final double directedDx = isRtl ? -dx : dx;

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
    return isRtl ?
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
    _IosSwipeBackGestureDetectorState<T>();
}

class _IosSwipeBackGestureDetectorState<T>
    extends State<IosSwipeBackGestureDetector<T>> {
  IosSwipeBackController<T>? backGestureController;
  IosBackDragGestureRecognizer? edgeRecognizer;

  double currentEdgeWidth = 32.0;
  double currentContentZoneWidth = 144.0;
  TextDirection currentDirection = TextDirection.ltr;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final TextDirection nextDirection = Directionality.of(context);
    currentEdgeWidth = resolveIosSwipeBackEdgeWidth(context);
    currentContentZoneWidth = resolveIosSwipeBackContentZoneWidth(context);

    if (edgeRecognizer == null || currentDirection != nextDirection) {
      currentDirection = nextDirection;
      edgeRecognizer?.dispose();
      edgeRecognizer = IosBackDragGestureRecognizer(
        debugOwner: this,
        isRtl: currentDirection == TextDirection.rtl,
      )
        ..onStart = handleDragStart
        ..onUpdate = handleDragUpdate
        ..onEnd = handleDragEnd
        ..onCancel = handleDragCancel;
    }
  }

  @override
  void dispose() {
    edgeRecognizer?.dispose();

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

  void handleEdgePointerDown(PointerDownEvent event) {
    if (widget.enabledCallback() && backGestureController == null) {
      edgeRecognizer?.addPointer(event);
    }
  }

  void handleDragStart(DragStartDetails details) {
    if (!mounted || backGestureController != null || !widget.enabledCallback()) {
      return;
    }
    backGestureController = widget.onStartPopGesture();
  }

  void handleDragUpdate(DragUpdateDetails details) {
    final controller = backGestureController;
    final double width = context.size?.width ?? 0;
    if (!mounted || controller == null || width <= 0) return;

    final double primaryDelta = details.primaryDelta ?? 0.0;
    controller.dragUpdate(convertToLogical(primaryDelta / width));
  }

  void handleDragEnd(DragEndDetails details) {
    final controller = backGestureController;
    final double width = context.size?.width ?? 0;
    if (!mounted || controller == null) return;

    backGestureController = null;
    final double velocityPx = convertToLogical(details.velocity.pixelsPerSecond.dx);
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

  double convertToLogical(double value) {
    return switch (currentDirection) {
      TextDirection.rtl => -value,
      TextDirection.ltr => value,
    };
  }

  @override
  Widget build(BuildContext context) {
    assert(debugCheckHasDirectionality(context));
    currentEdgeWidth = resolveIosSwipeBackEdgeWidth(context);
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
                isRtl: isRtl,
                shouldAcceptPointer: allowFullScreenPointer,
              ),
              (IosBackDragGestureRecognizer instance) {
                instance
                  ..onStart = handleDragStart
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
            onPointerDown: handleEdgePointerDown,
            behavior: HitTestBehavior.translucent,
          ),
        ),
      ],
    );
  }
}

class IosSwipeBackController<T> {
  IosSwipeBackController({
    required this.navigator,
    required this.controller,
    required this.getIsActive,
    required this.getIsCurrent,
  }) {
    navigator.didStartUserGesture();
  }

  static const double minFlingVelocityPx = 350.0;
  static const double maxPopDragDistancePx = 220.0;
  static const Duration dropAnimationDuration = Duration(milliseconds: 300);

  final AnimationController controller;
  final NavigatorState navigator;
  final ValueGetter<bool> getIsActive;
  final ValueGetter<bool> getIsCurrent;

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
