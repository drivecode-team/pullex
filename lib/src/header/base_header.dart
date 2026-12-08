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
  /// Defaults to a grey refresh icon.
  final Widget? releaseIcon;

  /// The icon shown at rest and while pulling short of the trigger
  /// ([RefreshStatus.idle]).
  ///
  /// Defaults to a grey downward arrow.
  final Widget? idleIcon;

  /// The icon shown while refreshing ([RefreshStatus.refreshing]).
  ///
  /// Defaults to a Cupertino spinner on iOS and a Material one elsewhere.
  final Widget? refreshingIcon;

  /// The icon shown after a successful refresh ([RefreshStatus.completed]).
  ///
  /// Defaults to a grey check mark.
  final Widget? completeIcon;

  /// The icon shown after a failed refresh ([RefreshStatus.failed]).
  ///
  /// Defaults to a grey error icon.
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
  /// Defaults to grey.
  final TextStyle textStyle;

  const BaseHeader({
    super.key,
    RefreshStyle super.refreshStyle = RefreshStyle.follow,
    super.height = 60.0,
    super.completeDuration = const Duration(milliseconds: 600),
    this.outerBuilder,
    this.textStyle = const TextStyle(color: PullexColors.grey),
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
    this.failedIcon = const Icon(PullexIcons.error, color: PullexColors.grey),
    this.completeIcon = const Icon(PullexIcons.done, color: PullexColors.grey),
    this.idleIcon =
        const Icon(PullexIcons.arrowDownward, color: PullexColors.grey),
    this.releaseIcon =
        const Icon(PullexIcons.refresh, color: PullexColors.grey),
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
        style: widget.textStyle);
  }

  Widget _buildIcon(RefreshStatus? mode) {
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
    return icon ?? Container();
  }

  @override
  bool needReverseAll() {
    return false;
  }

  @override
  Widget buildContent(BuildContext context, RefreshStatus? mode) {
    Widget textWidget = _buildText(mode);
    Widget iconWidget = _buildIcon(mode);
    List<Widget> children = <Widget>[iconWidget, textWidget];
    final Axis direction = widget.iconPos == IconPosition.bottom ||
            widget.iconPos == IconPosition.top
        ? Axis.vertical
        : Axis.horizontal;
    final Widget container = _ScaleDownToFit(
      unboundedAxis: flipAxis(direction),
      fitHeight: widget.height,
      child: Wrap(
        spacing: widget.spacing,
        textDirection: widget.iconPos == IconPosition.left
            ? TextDirection.ltr
            : TextDirection.rtl,
        direction: direction,
        crossAxisAlignment: WrapCrossAlignment.center,
        verticalDirection: widget.iconPos == IconPosition.bottom
            ? VerticalDirection.up
            : VerticalDirection.down,
        alignment: WrapAlignment.center,
        children: children,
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
  /// Defaults to a grey upward arrow.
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
  /// Defaults to a grey error icon.
  final Widget? failedIcon;

  /// The icon shown while releasing would start a load
  /// ([LoadStatus.canLoading]).
  ///
  /// Defaults to a grey autorenew icon.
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
  /// Defaults to grey.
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
    this.textStyle = const TextStyle(color: PullexColors.grey),
    this.loadingText,
    this.noDataText,
    this.noMoreIcon,
    this.idleText,
    this.failedText,
    this.canLoadingText,
    this.failedIcon = const Icon(PullexIcons.error, color: PullexColors.grey),
    this.iconPos = IconPosition.left,
    this.spacing = 15.0,
    this.completeDuration = const Duration(milliseconds: 300),
    this.loadingIcon,
    this.canLoadingIcon =
        const Icon(PullexIcons.autorenew, color: PullexColors.grey),
    this.idleIcon =
        const Icon(PullexIcons.arrowUpward, color: PullexColors.grey),
  });

  @override
  State<BaseFooter> createState() => _BaseFooterState();
}

class _BaseFooterState extends LoadIndicatorState<BaseFooter> {
  // The idle prompt would flash while a footer that only appears for loading
  // collapses after loadComplete, so it stays hidden until the footer is gone.
  bool _hidingAfterLoad = false;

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
      setState(() => _hidingAfterLoad = false);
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
        style: widget.textStyle);
  }

  Widget _buildIcon(LoadStatus? mode) {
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
    return icon ?? Container();
  }

  @override
  Future endLoading() {
    return Future.delayed(widget.completeDuration)
        .whenComplete(_showIdleOnceSettled);
  }

  // Without a spring back (short list, or new items fill the gap) no offset
  // change follows the collapse, so check once it has been laid out.
  void _showIdleOnceSettled() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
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
    Widget textWidget = _buildText(mode);
    Widget iconWidget = _buildIcon(mode);
    List<Widget> children = <Widget>[iconWidget, textWidget];
    final Axis direction = widget.iconPos == IconPosition.bottom ||
            widget.iconPos == IconPosition.top
        ? Axis.vertical
        : Axis.horizontal;
    final Widget container = _ScaleDownToFit(
      unboundedAxis: flipAxis(direction),
      fitHeight: widget.height,
      child: Wrap(
        spacing: widget.spacing,
        textDirection: widget.iconPos == IconPosition.left
            ? TextDirection.ltr
            : TextDirection.rtl,
        direction: direction,
        crossAxisAlignment: WrapCrossAlignment.center,
        verticalDirection: widget.iconPos == IconPosition.bottom
            ? VerticalDirection.up
            : VerticalDirection.down,
        alignment: WrapAlignment.center,
        children: children,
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

// At large text scales the status text wraps onto more lines than the
// indicator is tall, and the indicator clipped them. The Wrap keeps its
// constraints along its main axis, so its runs break as before and every
// layout that fits is unchanged; only content that overflows is scaled down.
class _ScaleDownToFit extends SingleChildRenderObjectWidget {
  const _ScaleDownToFit({
    required this.unboundedAxis,
    required this.fitHeight,
    required super.child,
  });

  // The cross axis of the Wrap: its runs break the same way with or without
  // a limit along it, and only along it can the runs overflow.
  final Axis unboundedAxis;

  // The height of the indicator. With RefreshStyle.behind the sliver lays
  // the indicator out only as tall as the pull so far; content that fits
  // this height keeps its size while the indicator is partly revealed.
  final double fitHeight;

  @override
  _RenderScaleDownToFit createRenderObject(BuildContext context) {
    return _RenderScaleDownToFit(unboundedAxis, fitHeight);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderScaleDownToFit renderObject,
  ) {
    renderObject
      ..unboundedAxis = unboundedAxis
      ..fitHeight = fitHeight;
  }
}

class _RenderScaleDownToFit extends RenderProxyBox {
  _RenderScaleDownToFit(this._unboundedAxis, this._fitHeight);

  Axis get unboundedAxis => _unboundedAxis;
  Axis _unboundedAxis;
  set unboundedAxis(Axis value) {
    if (value == _unboundedAxis) {
      return;
    }
    _unboundedAxis = value;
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

  // Null while the child fits.
  Matrix4? _transform;

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final RenderBox? child = this.child;
    if (child == null) {
      return constraints.smallest;
    }
    return constraints.constrain(
      child.getDryLayout(_childConstraints(constraints)),
    );
  }

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    return child?.getDryBaseline(_childConstraints(constraints), baseline);
  }

  @override
  void performLayout() {
    _transform = null;
    final RenderBox? child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(_childConstraints(constraints), parentUsesSize: true);
    size = constraints.constrain(child.size);
    final Size childSize = child.size;
    final double availableHeight = math.max(size.height, _fitHeight);
    if (childSize.width <= size.width && childSize.height <= availableHeight) {
      return;
    }
    final double scale = math.min(
      childSize.width > size.width ? size.width / childSize.width : 1.0,
      childSize.height > availableHeight
          ? availableHeight / childSize.height
          : 1.0,
    );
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

  BoxConstraints _childConstraints(BoxConstraints constraints) {
    return switch (_unboundedAxis) {
      Axis.horizontal => constraints.copyWith(maxWidth: double.infinity),
      Axis.vertical => constraints.copyWith(maxHeight: double.infinity),
    };
  }
}
