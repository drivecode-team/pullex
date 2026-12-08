/*
    Based on original work by Jpeng (peng8350@gmail.com)
    Original repository: https://github.com/xxzj990-game/flutter_pulltorefresh

    Modified and maintained by Drivecode Team
    Modifications include bug fixes, refactoring, enhancements
    This file is part of the pullex package.
*/

import 'package:flutter/widgets.dart';
import 'package:pullex/pullex.dart';
import 'package:pullex/src/internal/indicator_wrap.dart';
import 'package:pullex/src/internal/theme_bridge.dart';

const double _kDragSizeFactorLimit = 1.5;
const double _defaultHeaderHeight = 80.0;
const double _waterDropHeight = 100.0;

/// A header in the style of the Material refresh indicator: a spinner on a
/// raised disc that slides down in front of the content.
class MaterialHeader extends RefreshIndicator {
  /// The semantics label of the spinner.
  ///
  /// Defaults to the localized label of the Material refresh indicator, or
  /// English without `MaterialLocalizations`.
  final String? semanticsLabel;

  /// The semantics value of the spinner.
  final String? semanticsValue;

  /// The color of the spinner, which fades in as the user pulls.
  ///
  /// Defaults to the ambient `ThemeData.primaryColor`; [WaterDropMaterialHeader]
  /// defaults it to white.
  final Color? color;

  /// Where the disc rests while refreshing: `distance / height` of the way
  /// along its slide into view.
  ///
  /// Defaults to 50; [WaterDropMaterialHeader] defaults it to 60.
  final double distance;

  /// The color of the disc.
  ///
  /// Defaults to white. [WaterDropMaterialHeader] defaults it to the ambient
  /// `ThemeData.primaryColor` and paints the drop with it too. Where that is
  /// Flutter's own default for a dark theme and as dark as the background
  /// (`ColorScheme.surface` in Material 3, `Colors.grey[900]` in Material 2),
  /// it uses `ColorScheme.primary` blended over the background instead: at
  /// the highest opacity, in 5% steps down from 60% in Material 3 and from
  /// 100% in Material 2, that gives the drop 3:1 against the background and
  /// keeps the default white spinner at 3:1 on it. If no step does,
  /// `ThemeData.primaryColor` stays.
  final Color? backgroundColor;

  const MaterialHeader({
    super.key,
    super.height = _defaultHeaderHeight,
    this.semanticsLabel,
    this.semanticsValue,
    this.color,
    super.offset = 0,
    this.distance = 50.0,
    this.backgroundColor,
  }) : super(
          refreshStyle: RefreshStyle.front,
        );

  @override
  State<StatefulWidget> createState() => _MaterialHeaderState();
}

class _MaterialHeaderState extends RefreshIndicatorState<MaterialHeader>
    with TickerProviderStateMixin {
  ScrollPosition? _position;
  Animation<Offset>? _positionFactor;
  Animation<Color?>? _valueColor;
  late AnimationController _scaleFactor;
  late AnimationController _positionController;
  late AnimationController _valueAni;

  @override
  void initState() {
    super.initState();
    _valueAni = AnimationController(
      vsync: this,
      value: 0.0,
      lowerBound: 0.0,
      upperBound: 1.0,
      duration: const Duration(milliseconds: 500),
    )..addListener(() {
        if (mounted && _position != null && _position!.pixels <= 0) {
          setState(() {});
        }
      });

    _positionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );

    _scaleFactor = AnimationController(
      vsync: this,
      value: 1.0,
      lowerBound: 0.0,
      upperBound: 1.0,
      duration: const Duration(milliseconds: 300),
    );

    _positionFactor = _positionController.drive(
      Tween<Offset>(
        begin: const Offset(0.0, -1.0),
        end: Offset(0.0, widget.height / 44.0),
      ),
    );
  }

  @override
  void didUpdateWidget(covariant MaterialHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    _position = Scrollable.of(context).position;
  }

  @override
  Widget buildContent(BuildContext context, RefreshStatus? mode) {
    return _buildIndicator(widget.backgroundColor ?? PullexColors.white);
  }

  Widget _buildIndicator(Color outerColor) {
    return SlideTransition(
      position: _positionFactor!,
      child: ScaleTransition(
        scale: _scaleFactor,
        child: Align(
          alignment: Alignment.topCenter,
          child: refreshProgressIndicator(
            semanticsLabel:
                widget.semanticsLabel ?? refreshIndicatorSemanticLabel(context),
            semanticsValue: widget.semanticsValue,
            value: floating ? null : _valueAni.value,
            valueColor: _valueColor,
            backgroundColor: outerColor,
          ),
        ),
      ),
    );
  }

  @override
  void onOffsetChange(double offset) {
    if (!floating) {
      _valueAni.value = offset / configuration!.headerTriggerDistance;
      _positionController.value = offset / configuration!.headerTriggerDistance;
    }
  }

  @override
  void onModeChange(RefreshStatus? mode) {
    if (mode == RefreshStatus.refreshing) {
      _positionController.value = widget.distance / widget.height;
      _scaleFactor.value = 1;
    }
    super.onModeChange(mode);
  }

  @override
  void resetValue() {
    _scaleFactor.value = 1.0;
    _positionController.value = 0.0;
    _valueAni.value = 0.0;
    super.resetValue();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final Color primaryColor = themePrimaryColor(context);
    _position = Scrollable.of(context).position;

    _valueColor = _positionController.drive(
      ColorTween(
        begin: (widget.color ?? primaryColor).withValues(alpha: 0.0),
        end: (widget.color ?? primaryColor).withValues(alpha: 1.0),
      ).chain(
        CurveTween(
          curve: const Interval(0.0, 1.0 / _kDragSizeFactorLimit),
        ),
      ),
    );
  }

  @override
  Future<void> readyToRefresh() {
    return _positionController.animateTo(widget.distance / widget.height);
  }

  @override
  Future<void> endRefresh() {
    return _scaleFactor.animateTo(0.0);
  }

  @override
  void dispose() {
    _valueAni.dispose();
    _scaleFactor.dispose();
    _positionController.dispose();
    super.dispose();
  }
}

/// A [MaterialHeader] whose disc is pulled out of a stretching drop of
/// [backgroundColor].
class WaterDropMaterialHeader extends MaterialHeader {
  const WaterDropMaterialHeader({
    super.key,
    super.semanticsLabel,
    super.distance = 60.0,
    super.offset = 0,
    super.semanticsValue,
    Color super.color = PullexColors.white,
    super.backgroundColor,
  }) : super(
          height: _defaultHeaderHeight,
        );

  @override
  State<StatefulWidget> createState() => _WaterDropMaterialHeaderState();
}

class _WaterDropMaterialHeaderState extends _MaterialHeaderState {
  late AnimationController _bezierController;
  bool _showWater = false;

  @override
  void initState() {
    super.initState();

    _bezierController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
      upperBound: 1.5,
      lowerBound: 0.0,
      value: 0.0,
    );

    _positionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
      upperBound: 1.0,
      lowerBound: 0.0,
      value: 0.0,
    );

    _positionFactor = _positionController.drive(
      Tween<Offset>(
        begin: const Offset(0.0, -0.5),
        end: const Offset(0.0, 1.5),
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final Color primaryColor = themePrimaryColor(context);
    _valueColor = _positionController.drive(
      ColorTween(
        begin: (widget.color ?? primaryColor).withValues(alpha: 0.0),
        end: (widget.color ?? primaryColor).withValues(alpha: 1.0),
      ).chain(
        CurveTween(
          curve: const Interval(0.0, 1.0 / _kDragSizeFactorLimit),
        ),
      ),
    );
  }

  @override
  Future<void> readyToRefresh() {
    _bezierController.value = 1.01;
    _showWater = true;

    _bezierController.animateTo(
      1.5,
      curve: Curves.bounceOut,
      duration: const Duration(milliseconds: 550),
    );

    return _positionController
        .animateTo(
      widget.distance / widget.height,
      curve: Curves.bounceOut,
      duration: const Duration(milliseconds: 550),
    )
        .then((_) {
      _showWater = false;
    });
  }

  @override
  Future<void> endRefresh() {
    _showWater = false;
    return super.endRefresh();
  }

  @override
  void resetValue() {
    _bezierController.reset();
    super.resetValue();
  }

  @override
  void dispose() {
    _bezierController.dispose();
    super.dispose();
  }

  @override
  void onOffsetChange(double offset) {
    offset = offset > _defaultHeaderHeight ? _defaultHeaderHeight : offset;

    if (!floating) {
      _bezierController.value = offset / configuration!.headerTriggerDistance;
      _valueAni.value = _bezierController.value;
      _positionController.value = _bezierController.value * 0.3;
      _scaleFactor.value =
          offset < 40.0 ? 0.0 : (_bezierController.value - 0.5) * 2 + 0.5;
    }
  }

  @override
  Widget buildContent(BuildContext context, RefreshStatus? mode) {
    final Color color = widget.backgroundColor ?? themeShapeColor(context);

    return SizedBox(
      height: _waterDropHeight,
      child: Stack(
        children: <Widget>[
          CustomPaint(
            painter: _StretchPainter(
              listener: _bezierController,
              color: color,
            ),
            child: Container(),
          ),
          CustomPaint(
            painter: _showWater
                ? _WaterPainter(
                    ratio: widget.distance / widget.height,
                    color: color,
                    listener: _positionFactor,
                  )
                : null,
            child: _buildIndicator(color),
          ),
        ],
      ),
    );
  }
}

class _WaterPainter extends CustomPainter {
  final Color? color;
  final Animation<Offset>? listener;
  final double? ratio;

  Offset get offset => listener!.value;

  _WaterPainter({this.color, this.listener, this.ratio})
      : super(repaint: listener);

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()..color = color!;
    final Path path = Path();

    path.moveTo(size.width / 2 - 20.0, offset.dy * 100.0 + 20.0);
    path.conicTo(
      size.width / 2,
      offset.dy * 100.0 - 70.0 * (ratio! - offset.dy),
      size.width / 2 + 20.0,
      offset.dy * 100.0 + 20.0,
      10.0 * (ratio! - offset.dy),
    );

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_WaterPainter oldDelegate) {
    return oldDelegate.offset != offset || oldDelegate.color != color;
  }
}

class _StretchPainter extends CustomPainter {
  final AnimationController? listener;
  final Color? color;

  double get value => listener!.value;

  _StretchPainter({this.listener, this.color}) : super(repaint: listener);

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()..color = color!;
    final Path path = Path();
    final double middleX = size.width / 2;

    if (value < 0.5) {
      path.moveTo(0.0, 0.0);
      path.quadraticBezierTo(middleX, 70.0 * value, size.width, 0.0);
    } else if (value <= 1.0) {
      final double offsetY = 60.0 * (value - 0.5) + 20.0;
      path.moveTo(0.0, 0.0);
      path.quadraticBezierTo(
        middleX + 40.0 * (value - 0.5),
        40.0 - 40.0 * value,
        middleX - 10.0,
        offsetY,
      );
      path.lineTo(middleX + 10.0, offsetY);
      path.quadraticBezierTo(
        middleX - 40.0 * (value - 0.5),
        40.0 - 40.0 * value,
        size.width,
        0.0,
      );
      path.lineTo(0.0, 0.0);
    } else {
      path.moveTo(0.0, 0.0);
      path.conicTo(
        middleX,
        60.0 * (1.5 - value),
        size.width,
        0.0,
        5.0,
      );
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_StretchPainter oldDelegate) {
    return oldDelegate.value != value || oldDelegate.color != color;
  }
}
