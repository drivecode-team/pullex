/*
    Based on original work by Jpeng (peng8350@gmail.com)
    Original repository: https://github.com/xxzj990-game/flutter_pulltorefresh

    Modified and maintained by Drivecode Team
    Modifications include bug fixes, refactoring, enhancements
    This file is part of the pullex package.
 */

import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';
import 'package:pullex/pullex.dart';
import 'package:pullex/src/internal/indicator_wrap.dart';
import 'package:pullex/src/internal/theme_bridge.dart';
import 'dart:math' as math;

/// How a [StretchHeader] hides its shape after a refresh completes or fails.
enum StretchDismissType {
  /// The shape is not animated and leaves with the header's spring-back.
  none,

  /// A gap opens in the middle of the shape and spreads to both sides.
  rectSpread,

  /// The shape is clipped to a circle that shrinks into its center.
  scaleToCenter,
}

/// The indicator a [StretchCircleHeader] draws inside its shape.
enum StretchCircleType {
  /// A filled circle; while refreshing, a ring surrounds it and a lighter
  /// sector sweeps over it.
  radial,

  /// A filled circle with a circular spinner around it while refreshing.
  progress,
}

/// A header whose colored shape bulges as the user pulls past its height.
///
/// The shape bounces back when the refresh starts and plays [dismissType]
/// when the refresh completes or fails. Put the indicator in [child], or use
/// [StretchCircleHeader] for a ready-made circle.
///
/// See also:
///
/// * [StretchCircleHeader], a [StretchHeader] with a circle indicator.
class StretchHeader extends RefreshIndicator {
  /// Called on every scroll update with how far, in logical pixels, the
  /// header is pulled into view.
  final OffsetCallBack? onOffsetChange;

  /// Called with the new status whenever the header status changes.
  final ModeChangeCallBack? onModeChange;

  /// Called when the header is about to refresh, while the shape bounces
  /// back.
  ///
  /// After a pull, [PullexRefresh.onRefresh] or
  /// [PullexRefresh.onRefreshAsync] is called once the returned future
  /// completes.
  final VoidFutureCallBack? readyRefresh;

  /// Called when the refresh completes or fails; the shape plays
  /// [dismissType] once the returned future completes, and the header then
  /// springs back.
  final VoidFutureCallBack? endRefresh;

  /// Called whenever the status becomes [RefreshStatus.idle] or
  /// [RefreshStatus.canRefresh], after the shape has been reset.
  final VoidCallback? onResetValue;

  /// The color of the shape.
  ///
  /// Defaults to the ambient `ThemeData.primaryColor`. Where that is
  /// Flutter's own default for a dark theme and as dark as the background
  /// (`ColorScheme.surface` in Material 3, `Colors.grey[900]` in Material 2),
  /// the default is `ColorScheme.primary` blended over the background instead:
  /// at the highest opacity, in 5% steps down from 60% in Material 3 and from
  /// 100% in Material 2, that gives the shape 3:1 against the background and
  /// keeps white at 3:1 on it. If no step does, `ThemeData.primaryColor`
  /// stays.
  final Color? stretchColor;

  /// How the shape is hidden after the refresh completes or fails.
  ///
  /// Defaults to [StretchDismissType.rectSpread].
  final StretchDismissType dismissType;

  /// Whether [child] may paint outside its box instead of being clipped.
  ///
  /// Defaults to false.
  final bool enableChildOverflow;

  /// The content of the header, given [rectHeight] as its height plus the
  /// current stretch while the user pulls.
  ///
  /// Defaults to an empty [Text].
  final Widget child;

  /// The height of the shape before it stretches, in logical pixels, which is
  /// also the header's [height].
  ///
  /// Defaults to 70.
  final double rectHeight;

  /// Creates a header whose shape stretches as the user pulls.
  StretchHeader({
    super.key,
    this.child = const Text(""),
    this.onOffsetChange,
    this.onModeChange,
    this.readyRefresh,
    this.enableChildOverflow = false,
    this.endRefresh,
    this.onResetValue,
    this.dismissType = StretchDismissType.rectSpread,
    this.rectHeight = 70,
    this.stretchColor,
  }) : super(
          refreshStyle: RefreshStyle.unFollow,
          height: rectHeight,
        );

  @override
  State<StatefulWidget> createState() => _StretchHeaderState();
}

class _StretchHeaderState extends RefreshIndicatorState<StretchHeader>
    with TickerProviderStateMixin {
  late AnimationController _stretchBounceCtl, _stretchDismissCtl;

  @override
  void initState() {
    _stretchBounceCtl = AnimationController(
      vsync: this,
      lowerBound: -10,
      upperBound: 50,
      value: 0,
    );
    _stretchDismissCtl = AnimationController(vsync: this);
    super.initState();
  }

  @override
  void onOffsetChange(double offset) {
    if (widget.onOffsetChange != null) {
      widget.onOffsetChange!(offset);
    }
    if (!_stretchBounceCtl.isAnimating || (!floating)) {
      _stretchBounceCtl.value = math.max(0, offset - widget.rectHeight);
    }
  }

  @override
  void onModeChange(RefreshStatus? mode) {
    if (widget.onModeChange != null) {
      widget.onModeChange!(mode);
    }
    super.onModeChange(mode);
  }

  @override
  void dispose() {
    _stretchDismissCtl.dispose();
    _stretchBounceCtl.dispose();
    super.dispose();
  }

  @override
  Future<void> readyToRefresh() {
    final Simulation simulation = SpringSimulation(
      SpringDescription(
        mass: 3.4,
        stiffness: 10000.5,
        damping: 6,
      ),
      _stretchBounceCtl.value,
      0,
      1000,
    );
    _stretchBounceCtl.animateWith(simulation);
    if (widget.readyRefresh != null) {
      return widget.readyRefresh!();
    }
    return super.readyToRefresh();
  }

  @override
  Future<void> endRefresh() async {
    if (widget.endRefresh != null) {
      await widget.endRefresh!();
    }
    return _stretchDismissCtl.animateTo(
      1.0,
      duration: const Duration(milliseconds: 200),
    );
  }

  @override
  void resetValue() {
    _stretchDismissCtl.reset();
    _stretchBounceCtl.value = 0;
    if (widget.onResetValue != null) {
      widget.onResetValue!();
    }
    super.resetValue();
  }

  @override
  Widget buildContent(BuildContext context, RefreshStatus? mode) {
    final Color shapeColor = widget.stretchColor ?? themeShapeColor(context);
    return AnimatedBuilder(
      builder: (_, __) {
        return Stack(
          children: <Widget>[
            Positioned(
              child: AnimatedBuilder(
                builder: (_, __) {
                  return ClipPath(
                    child: ClipPath(
                      child: Container(
                        height: widget.rectHeight + 30,
                        color: shapeColor,
                      ),
                      clipper: _StretchClipper(
                        value: _stretchBounceCtl.value,
                        startOffsetY: widget.rectHeight,
                      ),
                    ),
                    clipper: _StretchDismissClipper(
                      value: _stretchDismissCtl.value,
                      dismissType: widget.dismissType,
                    ),
                  );
                },
                animation: _stretchDismissCtl,
              ),
              bottom: -50,
              top: 0,
              left: 0,
              right: 0,
            ),
            !widget.enableChildOverflow
                ? ClipRect(
                    child: Container(
                      height: (_stretchBounceCtl.isAnimating ||
                                  mode == RefreshStatus.refreshing
                              ? 0
                              : math.max(0, _stretchBounceCtl.value)) +
                          widget.rectHeight,
                      child: widget.child,
                    ),
                  )
                : Container(
                    height: (_stretchBounceCtl.isAnimating ||
                                mode == RefreshStatus.refreshing
                            ? 0
                            : math.max(0, _stretchBounceCtl.value)) +
                        widget.rectHeight,
                    child: widget.child,
                  ),
          ],
        );
      },
      animation: _stretchBounceCtl,
    );
  }
}

class _StretchDismissClipper extends CustomClipper<Path> {
  final StretchDismissType? dismissType;
  final double? value;

  _StretchDismissClipper({this.dismissType, this.value});

  @override
  Path getClip(Size size) {
    Path path = Path();
    if (dismissType == StretchDismissType.none || value == 0) {
      path.moveTo(0, 0);
      path.lineTo(size.width, 0);
      path.lineTo(size.width, size.height);
      path.lineTo(0, size.height);
      path.lineTo(0, 0);
    } else if (dismissType == StretchDismissType.rectSpread) {
      Path path1 = Path();
      Path path2 = Path();
      double halfWidth = size.width / 2;
      path1.moveTo(0, 0);
      path1.lineTo(halfWidth - value! * halfWidth, 0);
      path1.lineTo(halfWidth - value! * halfWidth, size.height);
      path1.lineTo(0, size.height);
      path1.lineTo(0, 0);

      path2.moveTo(size.width, 0);
      path2.lineTo(halfWidth + value! * halfWidth, 0);
      path2.lineTo(halfWidth + value! * halfWidth, size.height);
      path2.lineTo(size.width, size.height);
      path2.lineTo(size.width, 0);
      path.addPath(path1, Offset.zero);
      path.addPath(path2, Offset.zero);
    } else {
      final double maxExtent =
          math.max(size.width, size.height) * (1.0 - value!);
      final double centerX = size.width / 2;
      final double centerY = size.height / 2;
      path.addOval(Rect.fromCircle(
        center: Offset(centerX, centerY),
        radius: maxExtent / 2,
      ));
    }
    return path;
  }

  @override
  bool shouldReclip(_StretchDismissClipper oldClipper) {
    return dismissType != oldClipper.dismissType || value != oldClipper.value;
  }
}

class _StretchClipper extends CustomClipper<Path> {
  final double? startOffsetY;
  final double? value;

  _StretchClipper({this.value, this.startOffsetY});

  @override
  Path getClip(Size size) {
    Path path = Path();
    path.lineTo(0, startOffsetY!);
    path.quadraticBezierTo(
      size.width / 2,
      startOffsetY! + value! * 2,
      size.width,
      startOffsetY!,
    );
    path.moveTo(size.width, startOffsetY!);
    path.lineTo(size.width, 0);
    path.lineTo(0, 0);
    return path;
  }

  @override
  bool shouldReclip(_StretchClipper oldClipper) {
    return value != oldClipper.value;
  }
}

/// A [StretchHeader] with a circle indicator that moves from the bottom to
/// the middle of the shape when the refresh starts.
///
/// ```dart
/// header: StretchCircleHeader(
///   stretchColor: Colors.red,
///   circleColor: Colors.amber,
///   dismissType: StretchDismissType.scaleToCenter,
///   circleType: StretchCircleType.radial,
/// )
/// ```
class StretchCircleHeader extends StatefulWidget {
  /// The color of the shape.
  ///
  /// Defaults to the ambient `ThemeData.primaryColor`. Where that is
  /// Flutter's own default for a dark theme and as dark as the background
  /// (`ColorScheme.surface` in Material 3, `Colors.grey[900]` in Material 2),
  /// the default is `ColorScheme.primary` blended over the background instead:
  /// at the highest opacity, in 5% steps down from 60% in Material 3 and from
  /// 100% in Material 2, that gives the shape 3:1 against the background and
  /// keeps white at 3:1 on it. If no step does, `ThemeData.primaryColor`
  /// stays.
  final Color? stretchColor;

  /// The indicator drawn inside the shape.
  ///
  /// Defaults to [StretchCircleType.progress].
  final StretchCircleType circleType;

  /// The height of the shape before it stretches, in logical pixels.
  ///
  /// Defaults to 70.
  final double rectHeight;

  /// The color of the circle and of its spinner or ring.
  ///
  /// Defaults to white.
  final Color circleColor;

  /// The radius of the circle, in logical pixels.
  ///
  /// Defaults to 12.
  final double circleRadius;

  /// Whether the circle may paint outside the shape's box instead of being
  /// clipped.
  ///
  /// Defaults to false.
  final bool enableChildOverflow;

  /// How the shape is hidden after the refresh completes or fails.
  ///
  /// Defaults to [StretchDismissType.rectSpread].
  final StretchDismissType dismissType;

  /// How long one sweep of the [StretchCircleType.radial] indicator takes
  /// while refreshing.
  ///
  /// Defaults to 1500 milliseconds.
  final Duration radialRotationDuration;

  /// Creates a stretch header with a circle indicator.
  StretchCircleHeader({
    super.key,
    this.stretchColor,
    this.rectHeight = 70,
    this.circleColor = PullexColors.white,
    this.enableChildOverflow = false,
    this.dismissType = StretchDismissType.rectSpread,
    this.circleType = StretchCircleType.progress,
    this.circleRadius = 12,
    this.radialRotationDuration = const Duration(milliseconds: 1500),
  });

  @override
  State<StatefulWidget> createState() => _StretchCircleHeaderState();
}

class _StretchCircleHeaderState extends State<StretchCircleHeader>
    with TickerProviderStateMixin {
  static const double _rotationAngle = math.pi * 2;

  RefreshStatus mode = RefreshStatus.idle;
  late AnimationController _childMoveCtl;
  late Tween<Alignment> _childMoveTween;
  late AnimationController _dismissCtrl;
  late Tween<Offset> _dismissTween;
  late AnimationController _radialCtrl;

  @override
  void initState() {
    _dismissCtrl = AnimationController(vsync: this);
    _childMoveCtl = AnimationController(vsync: this);
    _radialCtrl = AnimationController(
      vsync: this,
      duration: widget.radialRotationDuration,
    );
    _childMoveTween = Tween<Alignment>(
      begin: Alignment.bottomCenter,
      end: Alignment.center,
    );
    _dismissTween = Tween<Offset>(
      begin: const Offset(0.0, 0.0),
      end: const Offset(0.0, 1.5),
    );
    super.initState();
  }

  @override
  void didUpdateWidget(StretchCircleHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.radialRotationDuration != oldWidget.radialRotationDuration) {
      _radialCtrl.duration = widget.radialRotationDuration;
      // A running repeat keeps the period it started with, so restart it from
      // the current value.
      if (_radialCtrl.isAnimating) {
        _radialCtrl.repeat();
      }
    }
  }

  @override
  void dispose() {
    _dismissCtrl.dispose();
    _childMoveCtl.dispose();
    _radialCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StretchHeader(
      stretchColor: widget.stretchColor,
      rectHeight: widget.rectHeight,
      dismissType: widget.dismissType,
      enableChildOverflow: widget.enableChildOverflow,
      readyRefresh: () async {
        await _childMoveCtl.animateTo(
          1.0,
          duration: const Duration(milliseconds: 300),
        );
      },
      onResetValue: () {
        _dismissCtrl.value = 0;
        _childMoveCtl.reset();
      },
      onModeChange: (m) {
        mode = m;
        if (m == RefreshStatus.refreshing) {
          _radialCtrl.repeat();
        }
        setState(() {});
      },
      endRefresh: () async {
        _radialCtrl.reset();
        await _dismissCtrl.animateTo(
          1,
          duration: const Duration(milliseconds: 550),
        );
      },
      child: SlideTransition(
        position: _dismissTween.animate(_dismissCtrl),
        child: AlignTransition(
          child: widget.circleType == StretchCircleType.progress
              ? Container(
                  height: widget.circleRadius * 2 + 5,
                  child: Stack(
                    children: <Widget>[
                      Center(
                        child: Container(
                          height: widget.circleRadius * 2,
                          decoration: BoxDecoration(
                            color: widget.circleColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      Center(
                        child: SizedBox(
                          child: circularSpinner(
                            valueColor: mode == RefreshStatus.refreshing
                                ? AlwaysStoppedAnimation(widget.circleColor)
                                : AlwaysStoppedAnimation(
                                    PullexColors.transparent),
                            strokeWidth: 2,
                          ),
                          height: widget.circleRadius * 2 + 5,
                          width: widget.circleRadius * 2 + 5,
                        ),
                      ),
                    ],
                  ),
                )
              : AnimatedBuilder(
                  builder: (_, __) {
                    return Container(
                      height: widget.circleRadius * 2,
                      child: CustomPaint(
                        painter: _RadialPainter(
                          value: _radialCtrl.value,
                          circleColor: widget.circleColor,
                          circleRadius: widget.circleRadius,
                          refreshing: mode == RefreshStatus.refreshing,
                          rotationAngle: _rotationAngle,
                        ),
                      ),
                    );
                  },
                  animation: _radialCtrl,
                ),
          alignment: _childMoveCtl.drive(_childMoveTween),
        ),
      ),
    );
  }
}

class _RadialPainter extends CustomPainter {
  final double? value;
  final Color? circleColor;
  final double? circleRadius;
  final bool? refreshing;
  final double rotationAngle;

  _RadialPainter({
    required this.value,
    required this.circleColor,
    required this.circleRadius,
    required this.refreshing,
    required this.rotationAngle,
  });

  @override
  void paint(Canvas canvas, Size size) {
    Paint paint = Paint();
    paint.color = circleColor!;
    paint.strokeWidth = 2;
    paint.strokeCap = StrokeCap.round;
    paint.style = PaintingStyle.stroke;
    if (refreshing!) {
      canvas.drawArc(
        Rect.fromCircle(
          center: Offset(size.width / 2, size.height / 2),
          radius: circleRadius! + 3,
        ),
        -math.pi / 2,
        rotationAngle,
        false,
        paint,
      );
    }
    paint.style = PaintingStyle.fill;
    canvas.drawArc(
      Rect.fromCircle(
        center: Offset(size.width / 2, size.height / 2),
        radius: circleRadius!,
      ),
      -math.pi / 2,
      rotationAngle,
      true,
      paint,
    );
    paint.color = const Color.fromRGBO(233, 233, 233, 0.8);
    canvas.drawArc(
      Rect.fromCircle(
        center: Offset(size.width / 2, size.height / 2),
        radius: circleRadius!,
      ),
      -math.pi / 2,
      rotationAngle * value!,
      true,
      paint,
    );
    paint.style = PaintingStyle.stroke;
    if (refreshing!) {
      canvas.drawArc(
        Rect.fromCircle(
          center: Offset(size.width / 2, size.height / 2),
          radius: circleRadius! + 3,
        ),
        -math.pi / 2,
        rotationAngle * value!,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_RadialPainter oldDelegate) {
    return value != oldDelegate.value ||
        rotationAngle != oldDelegate.rotationAngle;
  }
}
