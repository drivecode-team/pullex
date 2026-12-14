/*
    Based on original work by Jpeng (peng8350@gmail.com)
    Original repository: https://github.com/xxzj990-game/flutter_pulltorefresh

    Modified and maintained by Drivecode Team
    Modifications include bug fixes, refactoring, enhancements
    This file is part of the pullex package.
 */

import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:pullex/src/internal/indicator_wrap.dart';
import 'package:pullex/src/internal/owned_delays.dart';
import 'package:pullex/src/internal/pullex_motion.dart';
import 'package:pullex/src/internal/theme_bridge.dart';
import 'package:pullex/pullex.dart';

/// Where the icon of a [BaseHeader] or [BaseFooter] sits relative to its
/// text.
enum IconPosition {
  /// The icon is to the left of the text.
  left,

  /// The icon is to the right of the text.
  right,

  /// The icon is above the text.
  top,

  /// The icon is below the text.
  bottom,
}

/// Wraps the icon and text of a [BaseHeader] or [BaseFooter], for example
/// to give them a background or padding.
typedef OuterBuilder = Widget Function(Widget child);

/// A header that shows an icon and a text for each status.
///
/// See also:
///
/// * [BaseFooter], the matching footer.
class BaseHeader extends RefreshIndicator {
  /// Wraps the icon and text instead of the default box that centers them
  /// in [height].
  ///
  /// Use it to change the size, background or padding of the header:
  ///
  /// ```dart
  /// outerBuilder: (child) {
  ///   return Container(color: Colors.red, child: child);
  /// },
  /// ```
  final OuterBuilder? outerBuilder;

  /// The text shown while releasing would start a refresh
  /// ([RefreshStatus.canRefresh]).
  ///
  /// Defaults to the [PullexLocalizations] text for the current locale, or
  /// English without them.
  final String? releaseText;

  /// The text shown at rest and while pulling short of the trigger
  /// ([RefreshStatus.idle]).
  ///
  /// Defaults to the [PullexLocalizations] text for the current locale, or
  /// English without them.
  final String? idleText;

  /// The text shown while refreshing ([RefreshStatus.refreshing]).
  ///
  /// Defaults to the [PullexLocalizations] text for the current locale, or
  /// English without them.
  final String? refreshingText;

  /// The text shown after a successful refresh ([RefreshStatus.completed]).
  ///
  /// Defaults to the [PullexLocalizations] text for the current locale, or
  /// English without them.
  final String? completeText;

  /// The text shown after a failed refresh ([RefreshStatus.failed]).
  ///
  /// Defaults to the [PullexLocalizations] text for the current locale, or
  /// English without them.
  final String? failedText;

  /// The text shown while releasing would open the second floor
  /// ([RefreshStatus.canTwoLevel]).
  ///
  /// Defaults to the [PullexLocalizations] text for the current locale, or
  /// English without them.
  final String? canTwoLevelText;

  /// The icon shown while releasing would start a refresh
  /// ([RefreshStatus.canRefresh]).
  ///
  /// Defaults to a refresh icon in the grey of the default [textStyle].
  final Widget? releaseIcon;

  /// The icon shown at rest and while pulling short of the trigger
  /// ([RefreshStatus.idle]).
  ///
  /// Defaults to a downward arrow in the grey of the default [textStyle].
  final Widget? idleIcon;

  /// The icon shown while refreshing ([RefreshStatus.refreshing]).
  ///
  /// Defaults to a Cupertino spinner on iOS and a Material one elsewhere.
  final Widget? refreshingIcon;

  /// The icon shown after a successful refresh ([RefreshStatus.completed]).
  ///
  /// Defaults to a check mark in the grey of the default [textStyle].
  final Widget? completeIcon;

  /// The icon shown after a failed refresh ([RefreshStatus.failed]).
  ///
  /// Defaults to an error icon in the grey of the default [textStyle].
  final Widget? failedIcon;

  /// The icon shown while releasing would open the second floor
  /// ([RefreshStatus.canTwoLevel]).
  ///
  /// Defaults to no icon.
  final Widget? canTwoLevelIcon;

  /// The widget shown in place of the icon while the second floor opens, is
  /// open or closes.
  ///
  /// Defaults to nothing.
  final Widget? twoLevelView;

  /// The gap between the icon and the text, in logical pixels.
  ///
  /// Defaults to 15.
  final double spacing;

  /// Where the icon sits relative to the text.
  ///
  /// Defaults to [IconPosition.left].
  final IconPosition iconPos;

  /// The style of the status text.
  ///
  /// Defaults to a grey that follows the ambient brightness:
  /// `Color(0xFF616161)` on light themes and `Color(0xFF9E9E9E)` on dark ones.
  /// A style derived from the default, such as
  /// `const BaseHeader().textStyle.copyWith(fontSize: 18)`, keeps following
  /// the brightness; any color you set is painted as it is.
  final TextStyle textStyle;

  const BaseHeader({
    super.key,
    RefreshStyle super.refreshStyle = RefreshStyle.follow,
    super.height = 60.0,
    super.completeDuration = const Duration(milliseconds: 600),
    this.outerBuilder,
    this.textStyle = const TextStyle(color: PullexColors.indicatorForeground),
    this.releaseText,
    this.refreshingText,
    this.canTwoLevelIcon,
    this.twoLevelView,
    this.canTwoLevelText,
    this.completeText,
    this.failedText,
    this.idleText,
    this.iconPos = IconPosition.left,
    this.spacing = 15.0,
    this.refreshingIcon,
    this.failedIcon =
        const Icon(PullexIcons.error, color: PullexColors.indicatorForeground),
    this.completeIcon =
        const Icon(PullexIcons.done, color: PullexColors.indicatorForeground),
    this.idleIcon = const Icon(PullexIcons.arrowDownward,
        color: PullexColors.indicatorForeground),
    this.releaseIcon = const Icon(PullexIcons.refresh,
        color: PullexColors.indicatorForeground),
  });

  @override
  State<BaseHeader> createState() => _BaseHeaderState();
}

class _BaseHeaderState extends RefreshIndicatorState<BaseHeader> {
  Widget _buildText(RefreshStatus? mode) {
    RefreshString strings =
        PullexLocalizations.of(context)?.currentLocalization ??
            EnRefreshString();
    return Text(
        mode == RefreshStatus.canRefresh
            ? widget.releaseText ?? strings.canRefreshText!
            : mode == RefreshStatus.completed
                ? widget.completeText ?? strings.refreshCompleteText!
                : mode == RefreshStatus.failed
                    ? widget.failedText ?? strings.refreshFailedText!
                    : mode == RefreshStatus.refreshing
                        ? widget.refreshingText ?? strings.refreshingText!
                        : mode == RefreshStatus.idle
                            ? widget.idleText ?? strings.idleRefreshText!
                            : mode == RefreshStatus.canTwoLevel
                                ? widget.canTwoLevelText ??
                                    strings.canTwoLevelText!
                                : "",
        textAlign: TextAlign.center,
        style: _resolveTextStyle(context, widget.textStyle));
  }

  Widget? _buildIcon(RefreshStatus? mode) {
    Widget? icon = mode == RefreshStatus.canRefresh
        ? widget.releaseIcon
        : mode == RefreshStatus.idle
            ? widget.idleIcon
            : mode == RefreshStatus.completed
                ? widget.completeIcon
                : mode == RefreshStatus.failed
                    ? widget.failedIcon
                    : mode == RefreshStatus.canTwoLevel
                        ? widget.canTwoLevelIcon
                        : mode == RefreshStatus.refreshing
                            ? widget.refreshingIcon ??
                                SizedBox(
                                  width: 25.0,
                                  height: 25.0,
                                  child: platformSpinner(),
                                )
                            : widget.twoLevelView;
    return _resolveIcon(context, icon);
  }

  @override
  bool needReverseAll() {
    return false;
  }

  @override
  Widget buildContent(BuildContext context, RefreshStatus? mode) {
    // The cross-fade builds every status in a new subtree. Without a node of
    // its own around it, each status label would get a new semantics node,
    // and a screen reader focused on the header would lose its focus at
    // every status change. A footer already has one: LoadIndicator puts its
    // content in a node that carries the label.
    final Widget container = Semantics(
      container: true,
      child: _StatusCrossFade(
        // The second floor keeps one slot from opening to closing, so a
        // stateful twoLevelView is not created again between these statuses.
        status: switch (mode) {
          RefreshStatus.twoLevelOpening ||
          RefreshStatus.twoLeveling ||
          RefreshStatus.twoLevelClosing =>
            RefreshStatus.twoLeveling,
          _ => mode,
        },
        child: _buildStatus(
          icon: _buildIcon(mode),
          text: _buildText(mode),
          iconPos: widget.iconPos,
          spacing: widget.spacing,
          height: widget.height,
        ),
      ),
    );
    return widget.outerBuilder != null
        ? widget.outerBuilder!(container)
        : Container(
            child: Center(child: container),
            height: widget.height,
          );
  }
}

/// A footer that shows an icon and a text for each status.
///
/// See also:
///
/// * [BaseHeader], the matching header.
class BaseFooter extends LoadIndicator {
  /// The text shown at rest ([LoadStatus.idle]).
  ///
  /// Defaults to the [PullexLocalizations] text for the current locale, or
  /// English without them.
  final String? idleText;

  /// The text shown while loading ([LoadStatus.loading]).
  ///
  /// Defaults to the [PullexLocalizations] text for the current locale, or
  /// English without them.
  final String? loadingText;

  /// The text shown when there is no more data ([LoadStatus.noMore]).
  ///
  /// Defaults to the [PullexLocalizations] text for the current locale, or
  /// English without them.
  final String? noDataText;

  /// The text shown after a failed load ([LoadStatus.failed]).
  ///
  /// Defaults to the [PullexLocalizations] text for the current locale, or
  /// English without them.
  final String? failedText;

  /// The text shown while releasing would start a load
  /// ([LoadStatus.canLoading]).
  ///
  /// Defaults to the [PullexLocalizations] text for the current locale, or
  /// English without them.
  final String? canLoadingText;

  /// Wraps the icon and text instead of the default box that centers them
  /// in [height].
  ///
  /// Use it to change the size, background or padding of the footer:
  ///
  /// ```dart
  /// outerBuilder: (child) {
  ///   return Container(color: Colors.red, child: child);
  /// },
  /// ```
  final OuterBuilder? outerBuilder;

  /// The icon shown at rest ([LoadStatus.idle]).
  ///
  /// Defaults to an upward arrow in the grey of the default [textStyle].
  final Widget? idleIcon;

  /// The icon shown while loading ([LoadStatus.loading]).
  ///
  /// Defaults to a Cupertino spinner on iOS and a Material one elsewhere.
  final Widget? loadingIcon;

  /// The icon shown when there is no more data ([LoadStatus.noMore]).
  ///
  /// Defaults to no icon.
  final Widget? noMoreIcon;

  /// The icon shown after a failed load ([LoadStatus.failed]).
  ///
  /// Defaults to an error icon in the grey of the default [textStyle].
  final Widget? failedIcon;

  /// The icon shown while releasing would start a load
  /// ([LoadStatus.canLoading]).
  ///
  /// Defaults to an autorenew icon in the grey of the default [textStyle].
  final Widget? canLoadingIcon;

  /// The gap between the icon and the text, in logical pixels.
  ///
  /// Defaults to 15.
  final double spacing;

  /// Where the icon sits relative to the text.
  ///
  /// Defaults to [IconPosition.left].
  final IconPosition iconPos;

  /// The style of the status text.
  ///
  /// Defaults to a grey that follows the ambient brightness:
  /// `Color(0xFF616161)` on light themes and `Color(0xFF9E9E9E)` on dark ones.
  /// A style derived from the default, such as
  /// `const BaseFooter().textStyle.copyWith(fontSize: 18)`, keeps following
  /// the brightness; any color you set is painted as it is.
  final TextStyle textStyle;

  /// How long the footer stays open after a load ends before it collapses.
  ///
  /// Only a footer with [LoadStyle.showWhenLoading] collapses. Defaults to
  /// 300 milliseconds.
  final Duration completeDuration;

  const BaseFooter({
    super.key,
    super.onClick,
    super.loadStyle = LoadStyle.showAlways,
    super.height = 60.0,
    this.outerBuilder,
    this.textStyle = const TextStyle(color: PullexColors.indicatorForeground),
    this.loadingText,
    this.noDataText,
    this.noMoreIcon,
    this.idleText,
    this.failedText,
    this.canLoadingText,
    this.failedIcon =
        const Icon(PullexIcons.error, color: PullexColors.indicatorForeground),
    this.iconPos = IconPosition.left,
    this.spacing = 15.0,
    this.completeDuration = const Duration(milliseconds: 300),
    this.loadingIcon,
    this.canLoadingIcon = const Icon(PullexIcons.autorenew,
        color: PullexColors.indicatorForeground),
    this.idleIcon = const Icon(PullexIcons.arrowUpward,
        color: PullexColors.indicatorForeground),
  });

  @override
  State<BaseFooter> createState() => _BaseFooterState();
}

class _BaseFooterState extends LoadIndicatorState<BaseFooter> {
  // The idle prompt would flash while a footer that only appears for loading
  // collapses after loadComplete, so it stays hidden until the footer is gone.
  bool _hidingAfterLoad = false;

  bool _revealScheduled = false;

  @override
  void onModeChange(LoadStatus? mode) {
    // Still floating means this idle comes from loading, so the footer is
    // about to collapse.
    _hidingAfterLoad = mode == LoadStatus.idle &&
        floating &&
        widget.loadStyle != LoadStyle.showAlways;
    super.onModeChange(mode);
  }

  @override
  void onOffsetChange(double offset) {
    if (_hidingAfterLoad && !floating && offset == 0.0) {
      _showIdleOnceSettled();
    }
    super.onOffsetChange(offset);
  }

  Widget _buildText(LoadStatus? mode) {
    RefreshString strings =
        PullexLocalizations.of(context)?.currentLocalization ??
            EnRefreshString();
    return Text(
        mode == LoadStatus.loading
            ? widget.loadingText ?? strings.loadingText!
            : LoadStatus.noMore == mode
                ? widget.noDataText ?? strings.noMoreText!
                : LoadStatus.failed == mode
                    ? widget.failedText ?? strings.loadFailedText!
                    : LoadStatus.canLoading == mode
                        ? widget.canLoadingText ?? strings.canLoadingText!
                        : widget.idleText ?? strings.idleLoadingText!,
        textAlign: TextAlign.center,
        style: _resolveTextStyle(context, widget.textStyle));
  }

  Widget? _buildIcon(LoadStatus? mode) {
    Widget? icon = mode == LoadStatus.loading
        ? widget.loadingIcon ??
            SizedBox(
              width: 25.0,
              height: 25.0,
              child: platformSpinner(),
            )
        : mode == LoadStatus.noMore
            ? widget.noMoreIcon
            : mode == LoadStatus.failed
                ? widget.failedIcon
                : mode == LoadStatus.canLoading
                    ? widget.canLoadingIcon
                    : widget.idleIcon;
    return _resolveIcon(context, icon);
  }

  @override
  Future endLoading() {
    return OwnedDelays.waitAtMost(this, widget.completeDuration)
        .whenComplete(_showIdleOnceSettled);
  }

  // A scroll tick can report no overscroll before the layout that collapses
  // the footer, while the footer is still on screen, and without a spring
  // back (short list, or new items fill the gap) no offset change follows the
  // collapse at all. So the prompt waits until a layout shows the footer gone.
  void _showIdleOnceSettled() {
    if (!mounted || _revealScheduled) return;
    _revealScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _revealScheduled = false;
      if (!mounted || !_hidingAfterLoad) {
        return;
      }
      final ScrollPosition position = Scrollable.of(context).position;
      if (position.pixels <= position.maxScrollExtent) {
        setState(() => _hidingAfterLoad = false);
      }
    });
  }

  @override
  Widget buildContent(BuildContext context, LoadStatus? mode) {
    final Widget container = _StatusCrossFade(
      status: mode,
      child: _buildStatus(
        icon: _buildIcon(mode),
        text: _buildText(mode),
        iconPos: widget.iconPos,
        spacing: widget.spacing,
        height: widget.height,
      ),
    );
    // Hidden content keeps its size, so an outerBuilder background does not
    // jump, and its semantics, so the tappable footer keeps a label.
    final Widget content = Visibility(
      visible: !_hidingAfterLoad,
      maintainSize: true,
      maintainAnimation: true,
      maintainState: true,
      maintainSemantics: true,
      child: container,
    );
    return widget.outerBuilder != null
        ? widget.outerBuilder!(content)
        : Container(
            height: widget.height,
            child: Center(
              child: content,
            ),
          );
  }
}

// The icon and text of one status, scaled down if they overflow the
// indicator. A missing icon is left out rather than kept as an empty box, so
// it neither takes a run of its own nor adds a gap.
Widget _buildStatus({
  required Widget? icon,
  required Widget text,
  required IconPosition iconPos,
  required double spacing,
  required double height,
}) {
  final Axis direction =
      iconPos == IconPosition.bottom || iconPos == IconPosition.top
          ? Axis.vertical
          : Axis.horizontal;
  return _ScaleDownToFit(
    direction: direction,
    fitHeight: height,
    spacing: spacing,
    child: Wrap(
      spacing: spacing,
      textDirection:
          iconPos == IconPosition.left ? TextDirection.ltr : TextDirection.rtl,
      direction: direction,
      crossAxisAlignment: WrapCrossAlignment.center,
      verticalDirection: iconPos == IconPosition.bottom
          ? VerticalDirection.up
          : VerticalDirection.down,
      alignment: WrapAlignment.center,
      children: <Widget>[if (icon != null) icon, text],
    ),
  );
}

TextStyle _resolveTextStyle(BuildContext context, TextStyle style) {
  final Color? color = resolveIndicatorColor(context, style.color);
  return identical(color, style.color) ? style : style.copyWith(color: color);
}

// Only an Icon can carry the default color, so other widgets pass through.
// The copy keeps every Icon property available on the Flutter 3.27 floor.
Widget? _resolveIcon(BuildContext context, Widget? icon) {
  if (icon is! Icon) {
    return icon;
  }
  final Color? color = resolveIndicatorColor(context, icon.color);
  if (identical(color, icon.color)) {
    return icon;
  }
  return Icon(
    icon.icon,
    key: icon.key,
    size: icon.size,
    fill: icon.fill,
    weight: icon.weight,
    grade: icon.grade,
    opticalSize: icon.opticalSize,
    color: color,
    shadows: icon.shadows,
    semanticLabel: icon.semanticLabel,
    textDirection: icon.textDirection,
    applyTextScaling: icon.applyTextScaling,
    blendMode: icon.blendMode,
  );
}

// Cross-fades the content of the indicator when its status changes. Text
// changes within one status, such as a new locale, update in place.
class _StatusCrossFade extends StatelessWidget {
  const _StatusCrossFade({required this.status, required this.child});

  final Object? status;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    // The switcher stays in the tree with reduced motion too, so turning the
    // setting on or off keeps the state of a spinner or a twoLevelView.
    final bool reduceMotion =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return AnimatedSwitcher(
      duration: reduceMotion ? Duration.zero : PullexMotion.statusFadeIn,
      reverseDuration:
          reduceMotion ? Duration.zero : PullexMotion.statusFadeOut,
      switchInCurve: PullexMotion.emphasizedDecelerate,
      transitionBuilder: _fade,
      layoutBuilder: _stack,
      child: KeyedSubtree(key: ValueKey<Object?>(status), child: child),
    );
  }

  // The incoming status is in the semantics tree from its first frame, even
  // while it is still transparent, so a screen reader never loses the node.
  static Widget _fade(Widget child, Animation<double> animation) {
    return FadeTransition(
      opacity: animation,
      alwaysIncludeSemantics: true,
      child: child,
    );
  }

  // Each wrapper takes the key of the entry it wraps, so an entry that starts
  // fading out keeps its element and state; only its semantics are dropped,
  // and a screen reader never reads the previous status. The constraints are
  // passed through, so a single status is laid out exactly as without the
  // switcher.
  static Widget _stack(Widget? current, List<Widget> previous) {
    return Stack(
      alignment: Alignment.center,
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: <Widget>[
        for (final Widget child in previous)
          ExcludeSemantics(key: child.key, child: child),
        if (current != null)
          ExcludeSemantics(key: current.key, excluding: false, child: current),
      ],
    );
  }
}

// At large text scales the status no longer fits the indicator, which used
// to clip it. A status that fits keeps exactly the layout of the plain Wrap.
// One that overflows is laid out as readably as the indicator allows and
// then scaled down to fit:
// * with the icon to the left or right, the Wrap tries a few wider widths,
//   so a long text breaks into fewer lines and shrinks less;
// * with the icon above or below, the Wrap stays a single column (a bounded
//   Wrap would start a second column and put the icon beside the text), and
//   the gap between the icon and the text narrows.
class _ScaleDownToFit extends SingleChildRenderObjectWidget {
  const _ScaleDownToFit({
    required this.direction,
    required this.fitHeight,
    required this.spacing,
    required super.child,
  });

  final Axis direction;

  // The height of the indicator. With RefreshStyle.behind the sliver lays
  // the indicator out only as tall as the pull so far; content that fits
  // this height keeps its size while the indicator is partly revealed.
  final double fitHeight;

  final double spacing;

  @override
  _RenderScaleDownToFit createRenderObject(BuildContext context) {
    return _RenderScaleDownToFit(direction, fitHeight, spacing);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderScaleDownToFit renderObject,
  ) {
    renderObject
      ..direction = direction
      ..fitHeight = fitHeight
      ..spacing = spacing;
  }
}

class _RenderScaleDownToFit extends RenderProxyBox {
  _RenderScaleDownToFit(this._direction, this._fitHeight, this._spacing);

  // Multiples of the indicator width that an overflowing horizontal status
  // tries before it is scaled down. Each one costs one more layout of a
  // two-child Wrap, and only while the status overflows.
  static const List<double> _widthFactors = <double>[1.25, 1.5, 2, 2.5, 3, 4];

  // The widest gap of an overflowing vertical status: every pixel of the
  // gap that it keeps is taken from the text when the column is scaled down.
  static const double _overflowSpacing = 4;

  // The space an overflowing status keeps on each side. Scaled to the full
  // width, it reads as clipped and its glyphs reach under the rounded corners
  // of an edge-to-edge screen.
  static const double _overflowInset = 8;

  Axis get direction => _direction;
  Axis _direction;
  set direction(Axis value) {
    if (value == _direction) {
      return;
    }
    _direction = value;
    markNeedsLayout();
  }

  double get fitHeight => _fitHeight;
  double _fitHeight;
  set fitHeight(double value) {
    if (value == _fitHeight) {
      return;
    }
    _fitHeight = value;
    markNeedsLayout();
  }

  double get spacing => _spacing;
  double _spacing;
  set spacing(double value) {
    if (value == _spacing) {
      return;
    }
    _spacing = value;
    markNeedsLayout();
  }

  // Null while the child fits.
  Matrix4? _transform;

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    if (child == null) {
      return constraints.smallest;
    }
    return constraints.constrain(_fitChild(constraints, _dryLayoutChild));
  }

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    return child?.getDryBaseline(_wrapConstraints(constraints), baseline);
  }

  @override
  void performLayout() {
    _transform = null;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    final Size childSize = _fitChild(constraints, _layoutChild);
    size = constraints.constrain(childSize);
    final double scale = _scaleToFit(constraints, childSize);
    if (scale == 1.0) {
      return;
    }
    final double availableHeight = math.max(size.height, _fitHeight);
    final Size scaledSize = childSize * scale;
    _transform = Matrix4.diagonal3Values(scale, scale, 1)
      ..setTranslationRaw(
        (size.width - scaledSize.width) / 2,
        (availableHeight - scaledSize.height) / 2,
        0,
      );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final Matrix4? transform = _transform;
    if (transform == null) {
      layer = null;
      super.paint(context, offset);
      return;
    }
    layer = context.pushTransform(
      needsCompositing,
      offset,
      transform,
      super.paint,
      oldLayer: layer as TransformLayer?,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final Matrix4? transform = _transform;
    if (transform == null) {
      return super.hitTestChildren(result, position: position);
    }
    return result.addWithPaintTransform(
      transform: transform,
      position: position,
      hitTest: (BoxHitTestResult result, Offset position) {
        return super.hitTestChildren(result, position: position);
      },
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final Matrix4? paintTransform = _transform;
    if (paintTransform == null) {
      super.applyPaintTransform(child, transform);
    } else {
      transform.multiply(paintTransform);
    }
  }

  // The constraints the Wrap had before any overflow handling: bounded
  // along its main axis, so its runs break as they always did, and unbounded
  // across it, where only the runs can overflow.
  BoxConstraints _wrapConstraints(BoxConstraints constraints) {
    return switch (_direction) {
      Axis.horizontal => constraints.copyWith(maxHeight: double.infinity),
      Axis.vertical => constraints.copyWith(maxWidth: double.infinity),
    };
  }

  // Lays the child out the way that leaves its text the largest once it is
  // scaled to fit, and returns its size. [layoutChild] is a real or a dry
  // layout, so both paths take the same decisions.
  Size _fitChild(BoxConstraints constraints, _LayoutChild layoutChild) {
    final BoxConstraints wrapConstraints = _wrapConstraints(constraints);
    switch (_direction) {
      case Axis.horizontal:
        final Size childSize = layoutChild(wrapConstraints, _spacing);
        double bestScale = _scaleToFit(constraints, childSize);
        if (bestScale == 1.0 || !constraints.hasBoundedWidth) {
          return childSize;
        }
        BoxConstraints best = wrapConstraints;
        Size bestSize = childSize;
        bool isLaidOutAtBest = true;
        for (final double factor in _widthFactors) {
          final BoxConstraints wider =
              wrapConstraints.copyWith(maxWidth: constraints.maxWidth * factor);
          final Size widerSize = layoutChild(wider, _spacing);
          final double scale = _scaleToFit(constraints, widerSize);
          isLaidOutAtBest = scale > bestScale;
          if (isLaidOutAtBest) {
            best = wider;
            bestSize = widerSize;
            bestScale = scale;
          }
          if (bestScale == 1.0) {
            break;
          }
        }
        return isLaidOutAtBest ? bestSize : layoutChild(best, _spacing);
      case Axis.vertical:
        // With both axes unbounded a vertical Wrap is a single column.
        final BoxConstraints column = constraints.copyWith(
          maxWidth: double.infinity,
          maxHeight: double.infinity,
        );
        final Size columnSize = layoutChild(column, _spacing);
        if (columnSize.height <= constraints.maxHeight) {
          return layoutChild(wrapConstraints, _spacing);
        }
        final double overflowSpacing = math.min(_spacing, _overflowSpacing);
        if (columnSize.height <= _fitHeight || overflowSpacing == _spacing) {
          return columnSize;
        }
        return layoutChild(column, overflowSpacing);
    }
  }

  Size _layoutChild(BoxConstraints constraints, double spacing) {
    final RenderBox child = this.child!;
    if (child is RenderWrap && child.spacing != spacing) {
      // A layout callback lets this box change its child while it is being
      // laid out, as a LayoutBuilder rebuilds its subtree.
      invokeLayoutCallback<BoxConstraints>((_) => child.spacing = spacing);
    }
    child.layout(constraints, parentUsesSize: true);
    return child.size;
  }

  Size _dryLayoutChild(BoxConstraints constraints, double spacing) {
    final RenderBox child = this.child!;
    final Size size = child.getDryLayout(constraints);
    if (child is! RenderWrap ||
        child.spacing == spacing ||
        _direction == Axis.horizontal) {
      return size;
    }
    // Only a vertical status changes its spacing, and only as one column, in
    // which every gap changes the height by the same amount.
    final int gaps = math.max(child.childCount - 1, 0);
    return Size(size.width, size.height + (spacing - child.spacing) * gaps);
  }

  // The scale at which a child of [childSize] fits [constraints], or 1 if it
  // fits as it is. A child that does not fit also keeps [_overflowInset] from
  // each side of the indicator.
  double _scaleToFit(BoxConstraints constraints, Size childSize) {
    final Size size = constraints.constrain(childSize);
    final double availableHeight = math.max(size.height, _fitHeight);
    if (childSize.width <= size.width && childSize.height <= availableHeight) {
      return 1.0;
    }
    final double availableWidth = constraints.maxWidth > 2 * _overflowInset
        ? constraints.maxWidth - 2 * _overflowInset
        : constraints.maxWidth;
    return math.min(
      childSize.width > availableWidth ? availableWidth / childSize.width : 1.0,
      childSize.height > availableHeight
          ? availableHeight / childSize.height
          : 1.0,
    );
  }
}

typedef _LayoutChild = Size Function(
  BoxConstraints constraints,
  double spacing,
);
