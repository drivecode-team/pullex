/*
    Based on original work by Jpeng (peng8350@gmail.com)
    Original repository: https://github.com/xxzj990-game/flutter_pulltorefresh

    Modified and maintained by Drivecode Team
    Modifications include bug fixes, refactoring, enhancements
    This file is part of the pullex package.
*/

import 'package:flutter/widgets.dart';
import 'package:pullex/src/internal/indicator_wrap.dart';
import 'package:pullex/pullex.dart';

/// Custom header builder. You can use the second parameter to know what header state is.
typedef HeaderBuilder = Widget Function(
    BuildContext context, RefreshStatus? mode);

/// Custom footer builder. You can use the second parameter to know what footer state is.
typedef FooterBuilder = Widget Function(BuildContext context, LoadStatus? mode);

/// A custom Indicator for header.
///
/// Here is a simple usage:
///
/// ```dart
/// CustomHeader(
///   builder: (context, mode) {
///     Widget body;
///     if (mode == RefreshStatus.idle) {
///       body = Text("pull down refresh");
///     } else if (mode == RefreshStatus.refreshing) {
///       body = CupertinoActivityIndicator();
///     } else if (mode == RefreshStatus.canRefresh) {
///       body = Text("release to refresh");
///     } else if (mode == RefreshStatus.completed) {
///       body = Text("refreshCompleted!");
///     }
///     return Container(
///       height: 60.0,
///       child: Center(child: body),
///     );
///   },
/// )
/// ```
///
/// If you need to listen to overScroll event and perform animations, use [onOffsetChange] callback.
/// For more complex indicators, extend [RefreshIndicator].
///
/// See also:
/// - [CustomFooter], a custom Indicator for footer.
class CustomHeader extends RefreshIndicator {
  final HeaderBuilder builder;

  /// Called when the header is about to refresh.
  ///
  /// After a pull, [PullexRefresh.onRefresh] or
  /// [PullexRefresh.onRefreshAsync] is called once the returned future
  /// completes.
  final VoidFutureCallBack? readyToRefresh;

  final VoidFutureCallBack? endRefresh;
  final OffsetCallBack? onOffsetChange;
  final ModeChangeCallBack<RefreshStatus>? onModeChange;
  final VoidCallback? onResetValue;

  const CustomHeader({
    super.key,
    required this.builder,
    this.readyToRefresh,
    this.endRefresh,
    this.onOffsetChange,
    this.onModeChange,
    this.onResetValue,
    super.height = 60.0,
    super.completeDuration = const Duration(milliseconds: 600),
    RefreshStyle super.refreshStyle = RefreshStyle.follow,
  });

  @override
  State<StatefulWidget> createState() => _CustomHeaderState();
}

class _CustomHeaderState extends RefreshIndicatorState<CustomHeader> {
  @override
  void onOffsetChange(double offset) {
    widget.onOffsetChange?.call(offset);
    super.onOffsetChange(offset);
  }

  @override
  void onModeChange(RefreshStatus? mode) {
    widget.onModeChange?.call(mode);
    super.onModeChange(mode);
  }

  @override
  Future<void> readyToRefresh() {
    if (widget.readyToRefresh != null) {
      return widget.readyToRefresh!();
    }
    return super.readyToRefresh();
  }

  @override
  Future<void> endRefresh() {
    if (widget.endRefresh != null) {
      return widget.endRefresh!();
    }
    return super.endRefresh();
  }

  @override
  void resetValue() {
    widget.onResetValue?.call();
    super.resetValue();
  }

  @override
  Widget buildContent(BuildContext context, RefreshStatus? mode) {
    return widget.builder(context, mode);
  }
}

/// A custom Indicator for footer.
/// Usage is similar to [CustomHeader].
///
/// With [LoadIndicator.onClick] set, screen readers present the footer as a
/// button labelled with what [builder] returns; widgets in it with semantics
/// of their own, such as buttons, stay separate items. Keep some of the
/// content outside such widgets, otherwise the footer button has no label.
/// The package adds no label of its own, so label content without text, for
/// example an icon with [Icon.semanticLabel]:
///
/// ```dart
/// CustomFooter(
///   onClick: () => controller.requestLoading(),
///   builder: (context, mode) => const SizedBox(
///     height: 60,
///     child: Icon(Icons.expand_more, semanticLabel: 'Load more'),
///   ),
/// )
/// ```
///
/// See also:
/// - [CustomHeader], a custom Indicator for header.
class CustomFooter extends LoadIndicator {
  final FooterBuilder builder;
  final OffsetCallBack? onOffsetChange;
  final ModeChangeCallBack<LoadStatus>? onModeChange;

  /// Called when the footer is about to load.
  ///
  /// After a scroll to the end, [PullexRefresh.onLoading] or
  /// [PullexRefresh.onLoadingAsync] is called once the returned future
  /// completes.
  final VoidFutureCallBack? readyLoading;

  final VoidFutureCallBack? endLoading;
  final VoidCallback? onResetValue;

  const CustomFooter({
    super.key,
    required this.builder,
    this.onOffsetChange,
    this.onModeChange,
    this.readyLoading,
    this.endLoading,
    this.onResetValue,
    super.onClick,
    super.height = 60.0,
    super.loadStyle = LoadStyle.showAlways,
  });

  @override
  State<StatefulWidget> createState() => _CustomFooterState();
}

class _CustomFooterState extends LoadIndicatorState<CustomFooter> {
  @override
  void onOffsetChange(double offset) {
    widget.onOffsetChange?.call(offset);
    super.onOffsetChange(offset);
  }

  @override
  void onModeChange(LoadStatus? mode) {
    widget.onModeChange?.call(mode);
    super.onModeChange(mode);
  }

  @override
  Future<void> readyToLoad() {
    if (widget.readyLoading != null) {
      return widget.readyLoading!();
    }
    return super.readyToLoad();
  }

  @override
  Future<void> endLoading() {
    if (widget.endLoading != null) {
      return widget.endLoading!();
    }
    return super.endLoading();
  }

  @override
  void resetValue() {
    widget.onResetValue?.call();
    super.resetValue();
  }

  @override
  Widget buildContent(BuildContext context, LoadStatus? mode) {
    return widget.builder(context, mode);
  }
}
