/*
    Based on original work by Jpeng (peng8350@gmail.com)
    Original repository: https://github.com/xxzj990-game/flutter_pulltorefresh

    Modified and maintained by Drivecode Team
    Modifications include bug fixes, refactoring, enhancements
    This file is part of the pullex package.
 */

import 'package:flutter/widgets.dart';
import 'package:pullex/src/internal/indicator_wrap.dart';
import 'package:pullex/src/internal/theme_bridge.dart';
import 'package:pullex/pullex.dart';

/// direction that icon should place to the text
enum IconPosition { left, right, top, bottom }

/// wrap child in outside,mostly use in add background color and padding
typedef OuterBuilder = Widget Function(Widget child);

///the most common indicator,combine with a text and a icon
///
/// See also:
///
/// [BaseFooter]
class BaseHeader extends RefreshIndicator {
  /// a builder for re wrap child,If you need to change the boxExtent or background,padding etc.you need outerBuilder to reWrap child
  /// example:
  /// ```dart
  /// outerBuilder:(child){
  ///    return Container(
  ///       color:Colors.red,
  ///       child:child
  ///    );
  /// }
  /// ````
  /// In this example,it will help to add backgroundColor in indicator
  final OuterBuilder? outerBuilder;
  final String? releaseText,
      idleText,
      refreshingText,
      completeText,
      failedText,
      canTwoLevelText;
  final Widget? releaseIcon,
      idleIcon,
      refreshingIcon,
      completeIcon,
      failedIcon,
      canTwoLevelIcon,
      twoLevelView;

  /// icon and text middle margin
  final double spacing;
  final IconPosition iconPos;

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
    final Widget container = Wrap(
      spacing: widget.spacing,
      textDirection: widget.iconPos == IconPosition.left
          ? TextDirection.ltr
          : TextDirection.rtl,
      direction: widget.iconPos == IconPosition.bottom ||
              widget.iconPos == IconPosition.top
          ? Axis.vertical
          : Axis.horizontal,
      crossAxisAlignment: WrapCrossAlignment.center,
      verticalDirection: widget.iconPos == IconPosition.bottom
          ? VerticalDirection.up
          : VerticalDirection.down,
      alignment: WrapAlignment.center,
      children: children,
    );
    return widget.outerBuilder != null
        ? widget.outerBuilder!(container)
        : Container(
            child: Center(child: container),
            height: widget.height,
          );
  }
}

///the most common indicator,combine with a text and a icon
///
class BaseFooter extends LoadIndicator {
  final String? idleText, loadingText, noDataText, failedText, canLoadingText;

  /// a builder for re wrap child,If you need to change the boxExtent or background,padding etc.you need outerBuilder to reWrap child
  /// example:
  /// ```dart
  /// outerBuilder:(child){
  ///    return Container(
  ///       color:Colors.red,
  ///       child:child
  ///    );
  /// }
  /// ````
  /// In this example,it will help to add backgroundColor in indicator
  final OuterBuilder? outerBuilder;

  final Widget? idleIcon, loadingIcon, noMoreIcon, failedIcon, canLoadingIcon;

  /// icon and text middle margin
  final double spacing;

  final IconPosition iconPos;

  final TextStyle textStyle;

  /// notice that ,this attrs only works for LoadStyle.ShowWhenLoading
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
    final Widget container = Wrap(
      spacing: widget.spacing,
      textDirection: widget.iconPos == IconPosition.left
          ? TextDirection.ltr
          : TextDirection.rtl,
      direction: widget.iconPos == IconPosition.bottom ||
              widget.iconPos == IconPosition.top
          ? Axis.vertical
          : Axis.horizontal,
      crossAxisAlignment: WrapCrossAlignment.center,
      verticalDirection: widget.iconPos == IconPosition.bottom
          ? VerticalDirection.up
          : VerticalDirection.down,
      alignment: WrapAlignment.center,
      children: children,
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
