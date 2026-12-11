/*
    Based on original work by Jpeng (peng8350@gmail.com)
    Original repository: https://github.com/xxzj990-game/flutter_pulltorefresh

    Modified and maintained by Drivecode Team
    Modifications include bug fixes, refactoring, enhancements
    This file is part of the pullex package.
 */

import 'package:flutter/widgets.dart';
import 'package:pullex/src/refresh/pullex_refresh.dart';

/// Configures the [PullexRefresh] widgets in its subtree.
///
/// Like [ScrollConfiguration], it provides shared defaults, here for the
/// indicators and their behavior.
///
/// See also:
/// * [PullexRefresh], which adds pull-to-refresh and load-more to a scroll
///   view.
class RefreshConfiguration extends InheritedWidget {
  /// Builds the header of every [PullexRefresh] below that sets none.
  final IndicatorBuilder? headerBuilder;

  /// Builds the footer of every [PullexRefresh] below that sets none.
  final IndicatorBuilder? footerBuilder;

  /// The spring that returns an open second floor to fully open.
  ///
  /// It applies only while the second floor is open
  /// ([RefreshStatus.twoLeveling]) and [enableScrollWhenTwoLevel] lets the
  /// user drag it: when the content is pushed toward closing by no more than
  /// [closeTwoLevelDistance] and released without a fling back toward open,
  /// this spring settles it at fully open.
  ///
  /// Nothing else uses it. The spring-back after a pull is released, after a
  /// refresh completes or fails, and after a load follows the platform scroll
  /// physics; opening and closing the second floor are timed animations.
  ///
  /// Defaults to `SpringDescription(mass: 2.2, stiffness: 150, damping: 16)`.
  final SpringDescription springDescription;

  /// Whether a pull starts the refresh as soon as it reaches
  /// [headerTriggerDistance], without waiting for the release.
  final bool skipCanRefresh;

  /// Decides, from the footer status, whether a footer below content that does
  /// not fill the viewport sits right after the content.
  ///
  /// When null, only a footer in [LoadStatus.noMore] does.
  final ShouldFollowContent? shouldFooterFollowWhenNotFull;

  /// Whether the footer is hidden, and does not load on scroll, while the
  /// content does not fill the viewport and the status is not
  /// [LoadStatus.noMore].
  final bool hideFooterWhenNotFull;

  /// Whether the user can scroll while the second floor is open.
  final bool enableScrollWhenTwoLevel;

  /// Whether the user can scroll while the header springs back after a
  /// completed or failed refresh.
  ///
  /// When false, scrolling is locked from the moment the header's
  /// `endRefresh` finishes, by default after its `completeDuration`, until the
  /// header is idle again. While the completed or failed status is shown
  /// before that, the user can scroll either way.
  ///
  /// Defaults to false.
  final bool enableScrollWhenRefreshCompleted;

  /// Whether a fling can start a refresh.
  final bool enableBallisticRefresh;

  /// Whether a scroll that reaches the end without being dragged there can
  /// start a load.
  ///
  /// When true, a load starts once a fling comes within
  /// [footerTriggerDistance] of the end, or a drag or a scroll animation ends
  /// there. Scroll animations include keyboard scrolling and
  /// [ScrollController.animateTo]. When false, only a drag that comes within
  /// [footerTriggerDistance] of the end, so that the footer shows
  /// [LoadStatus.canLoading], starts a load when it is released. Screen
  /// reader scroll actions count as drags.
  ///
  /// With false, keyboard users cannot load more by scrolling; give the
  /// footer an `onClick`, such as [BaseFooter.onClick], that calls
  /// [RefreshController.requestLoading].
  ///
  /// Defaults to true.
  final bool enableBallisticLoad;

  /// Whether scrolling to the end again starts a load after a failed one
  /// ([LoadStatus.failed]).
  ///
  /// When true, a drag toward the end retries. Screen readers and the
  /// keyboard offer no scroll toward the end while the list is already there,
  /// so their users have to scroll away from the end and back. When false,
  /// scrolling never retries; only [RefreshController.requestLoading] does,
  /// for example from the footer's `onClick`, such as [BaseFooter.onClick].
  ///
  /// Defaults to true.
  final bool enableLoadingWhenFailed;

  /// Whether a footer in the no-more-data state can start a load.
  final bool enableLoadingWhenNoData;

  /// The pull distance, in logical pixels, that arms a refresh.
  final double headerTriggerDistance;

  /// The pull distance, in logical pixels, that arms the second floor.
  final double twiceTriggerDistance;

  /// How far, in logical pixels, the user must push an open second floor
  /// toward closing for it to close on release; applies only when
  /// [enableScrollWhenTwoLevel] is true.
  final double closeTwoLevelDistance;

  /// The distance, in logical pixels, from the end of the content that arms a
  /// load.
  final double footerTriggerDistance;

  /// The factor applied to drag distances while overscrolling.
  final double dragSpeedRatio;

  /// How far, in logical pixels, the content can move past the header.
  final double? maxOverScrollExtent;

  /// How far, in logical pixels, the content can move past its end and the
  /// footer.
  final double? maxUnderScrollExtent;

  /// How far, in logical pixels, a fling can carry the content past the top
  /// edge before it stops there.
  final double? topHitBoundary;

  /// How far, in logical pixels, a fling can carry the content past its end
  /// before it stops there.
  final double? bottomHitBoundary;

  /// Whether the device vibrates when a refresh starts.
  final bool enableRefreshVibrate;

  /// Whether the device vibrates when a load starts.
  final bool enableLoadMoreVibrate;

  /// Whether [PullexRefresh] widgets below expose a "Refresh" custom semantics
  /// action, so screen reader users can refresh without the pull gesture.
  ///
  /// Defaults to true. Android and iOS apps only: on the web and on desktop the
  /// Flutter engine cannot run custom semantics actions, so nothing is added
  /// there. The action is offered only by a refresher with
  /// [PullexRefresh.onRefresh] or [PullexRefresh.onRefreshAsync], while
  /// pull-down is enabled and the header is idle; a double tap while the list
  /// itself has screen reader focus runs the same refresh.
  final bool enableSemanticsRefreshAction;

  /// Whether [PullexRefresh] widgets below announce refresh and load progress
  /// and results to screen readers through a polite live region.
  ///
  /// Defaults to true. Android, iOS and web apps only: on macOS, Windows and
  /// Linux the Flutter engine does not pass live regions to screen readers, so
  /// nothing is added there.
  ///
  /// Each refresher gets one status node behind its body, so it never takes
  /// touches from the list, and screen readers read it just before the list.
  /// It reads "Refreshing…", then "Refresh completed" or "Refresh failed",
  /// and "Loading…", then "Load failed" or "No more data". The texts come
  /// from the [RefreshString] of [PullexLocalizations], never from texts
  /// passed to a header or footer: with `BaseHeader(refreshingText:
  /// 'Syncing…')` the screen shows "Syncing…" while "Refreshing…" is
  /// announced. A load that ends with more data to come clears "Loading…"
  /// without an announcement. A result stays on the node for 2 seconds, and
  /// the empty node is no focus stop. On Android and iOS a result stays
  /// longer while a screen reader focuses the node, but never more than 10
  /// seconds.
  ///
  /// A result is announced only if the refresh or load it ends was seen in
  /// progress, either starting or already running when the refresher began
  /// listening to its controller. So `refreshCompleted()` with no refresh
  /// running and `loadNoData()` on a short first page stay silent, and so
  /// does a refresh or load requested with `needCallback: false` while
  /// scrolling to the indicator, even though its indicator is visible.
  ///
  /// While a status is on the node, a semantics finder for that text, such as
  /// `find.bySemanticsLabel('Refresh completed')`, also matches the node, so
  /// widget tests that expect one match find two. Turn it off if the app
  /// announces these results itself, or if its header or footer shows its
  /// own status texts and the announcements would not match them.
  final bool enableSemanticsAnnouncements;

  const RefreshConfiguration({
    super.key,
    required super.child,
    this.headerBuilder,
    this.footerBuilder,
    this.dragSpeedRatio = 1.0,
    this.shouldFooterFollowWhenNotFull,
    this.enableScrollWhenTwoLevel = true,
    this.enableLoadingWhenNoData = false,
    this.enableBallisticRefresh = false,
    this.springDescription = const SpringDescription(
      mass: 2.2,
      stiffness: 150,
      damping: 16,
    ),
    this.enableScrollWhenRefreshCompleted = false,
    this.enableLoadingWhenFailed = true,
    this.twiceTriggerDistance = 150.0,
    this.closeTwoLevelDistance = 80.0,
    this.skipCanRefresh = false,
    this.maxOverScrollExtent,
    this.enableBallisticLoad = true,
    this.maxUnderScrollExtent,
    this.headerTriggerDistance = 80.0,
    this.footerTriggerDistance = 15.0,
    this.hideFooterWhenNotFull = false,
    this.enableRefreshVibrate = false,
    this.enableLoadMoreVibrate = false,
    this.topHitBoundary,
    this.bottomHitBoundary,
    this.enableSemanticsRefreshAction = true,
    this.enableSemanticsAnnouncements = true,
  })  : assert(headerTriggerDistance > 0),
        assert(twiceTriggerDistance > 0),
        assert(closeTwoLevelDistance > 0),
        assert(dragSpeedRatio > 0);

  /// Constructs a RefreshConfiguration by copying attributes from ancestor nodes.
  ///
  /// Useful when a specific subtree needs a slightly different configuration.
  RefreshConfiguration.copyAncestor({
    super.key,
    required BuildContext context,
    required super.child,
    IndicatorBuilder? headerBuilder,
    IndicatorBuilder? footerBuilder,
    double? dragSpeedRatio,
    ShouldFollowContent? shouldFooterFollowWhenNotFull,
    bool? enableScrollWhenTwoLevel,
    bool? enableBallisticRefresh,
    bool? enableBallisticLoad,
    bool? enableLoadingWhenNoData,
    SpringDescription? springDescription,
    bool? enableScrollWhenRefreshCompleted,
    bool? enableLoadingWhenFailed,
    double? twiceTriggerDistance,
    double? closeTwoLevelDistance,
    bool? skipCanRefresh,
    double? maxOverScrollExtent,
    double? maxUnderScrollExtent,
    double? topHitBoundary,
    double? bottomHitBoundary,
    double? headerTriggerDistance,
    double? footerTriggerDistance,
    bool? enableRefreshVibrate,
    bool? enableLoadMoreVibrate,
    bool? hideFooterWhenNotFull,
    bool? enableSemanticsRefreshAction,
    bool? enableSemanticsAnnouncements,
  })  : assert(
          RefreshConfiguration.of(context) != null,
          "No ancestor RefreshConfiguration found. Please ensure that RefreshConfiguration is an ancestor of this widget.",
        ),
        headerBuilder =
            headerBuilder ?? RefreshConfiguration.of(context)!.headerBuilder,
        footerBuilder =
            footerBuilder ?? RefreshConfiguration.of(context)!.footerBuilder,
        dragSpeedRatio =
            dragSpeedRatio ?? RefreshConfiguration.of(context)!.dragSpeedRatio,
        twiceTriggerDistance = twiceTriggerDistance ??
            RefreshConfiguration.of(context)!.twiceTriggerDistance,
        headerTriggerDistance = headerTriggerDistance ??
            RefreshConfiguration.of(context)!.headerTriggerDistance,
        footerTriggerDistance = footerTriggerDistance ??
            RefreshConfiguration.of(context)!.footerTriggerDistance,
        springDescription = springDescription ??
            RefreshConfiguration.of(context)!.springDescription,
        hideFooterWhenNotFull = hideFooterWhenNotFull ??
            RefreshConfiguration.of(context)!.hideFooterWhenNotFull,
        maxOverScrollExtent = maxOverScrollExtent ??
            RefreshConfiguration.of(context)!.maxOverScrollExtent,
        maxUnderScrollExtent = maxUnderScrollExtent ??
            RefreshConfiguration.of(context)!.maxUnderScrollExtent,
        topHitBoundary =
            topHitBoundary ?? RefreshConfiguration.of(context)!.topHitBoundary,
        bottomHitBoundary = bottomHitBoundary ??
            RefreshConfiguration.of(context)!.bottomHitBoundary,
        skipCanRefresh =
            skipCanRefresh ?? RefreshConfiguration.of(context)!.skipCanRefresh,
        enableScrollWhenRefreshCompleted = enableScrollWhenRefreshCompleted ??
            RefreshConfiguration.of(context)!.enableScrollWhenRefreshCompleted,
        enableScrollWhenTwoLevel = enableScrollWhenTwoLevel ??
            RefreshConfiguration.of(context)!.enableScrollWhenTwoLevel,
        enableBallisticRefresh = enableBallisticRefresh ??
            RefreshConfiguration.of(context)!.enableBallisticRefresh,
        enableBallisticLoad = enableBallisticLoad ??
            RefreshConfiguration.of(context)!.enableBallisticLoad,
        enableLoadingWhenNoData = enableLoadingWhenNoData ??
            RefreshConfiguration.of(context)!.enableLoadingWhenNoData,
        enableLoadingWhenFailed = enableLoadingWhenFailed ??
            RefreshConfiguration.of(context)!.enableLoadingWhenFailed,
        closeTwoLevelDistance = closeTwoLevelDistance ??
            RefreshConfiguration.of(context)!.closeTwoLevelDistance,
        enableRefreshVibrate = enableRefreshVibrate ??
            RefreshConfiguration.of(context)!.enableRefreshVibrate,
        enableLoadMoreVibrate = enableLoadMoreVibrate ??
            RefreshConfiguration.of(context)!.enableLoadMoreVibrate,
        shouldFooterFollowWhenNotFull = shouldFooterFollowWhenNotFull ??
            RefreshConfiguration.of(context)!.shouldFooterFollowWhenNotFull,
        enableSemanticsRefreshAction = enableSemanticsRefreshAction ??
            RefreshConfiguration.of(context)!.enableSemanticsRefreshAction,
        enableSemanticsAnnouncements = enableSemanticsAnnouncements ??
            RefreshConfiguration.of(context)!.enableSemanticsAnnouncements;

  static RefreshConfiguration? of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<RefreshConfiguration>();
  }

  // Builders, callbacks and SpringDescription compare by identity, so an
  // inline closure or a non-const spring notifies on every rebuild.
  @override
  bool updateShouldNotify(covariant RefreshConfiguration oldWidget) {
    return headerBuilder != oldWidget.headerBuilder ||
        footerBuilder != oldWidget.footerBuilder ||
        springDescription != oldWidget.springDescription ||
        shouldFooterFollowWhenNotFull !=
            oldWidget.shouldFooterFollowWhenNotFull ||
        enableBallisticLoad != oldWidget.enableBallisticLoad ||
        enableLoadingWhenNoData != oldWidget.enableLoadingWhenNoData ||
        skipCanRefresh != oldWidget.skipCanRefresh ||
        hideFooterWhenNotFull != oldWidget.hideFooterWhenNotFull ||
        dragSpeedRatio != oldWidget.dragSpeedRatio ||
        enableScrollWhenRefreshCompleted !=
            oldWidget.enableScrollWhenRefreshCompleted ||
        enableBallisticRefresh != oldWidget.enableBallisticRefresh ||
        enableScrollWhenTwoLevel != oldWidget.enableScrollWhenTwoLevel ||
        closeTwoLevelDistance != oldWidget.closeTwoLevelDistance ||
        footerTriggerDistance != oldWidget.footerTriggerDistance ||
        headerTriggerDistance != oldWidget.headerTriggerDistance ||
        twiceTriggerDistance != oldWidget.twiceTriggerDistance ||
        maxUnderScrollExtent != oldWidget.maxUnderScrollExtent ||
        oldWidget.maxOverScrollExtent != maxOverScrollExtent ||
        enableLoadingWhenFailed != oldWidget.enableLoadingWhenFailed ||
        topHitBoundary != oldWidget.topHitBoundary ||
        enableRefreshVibrate != oldWidget.enableRefreshVibrate ||
        enableLoadMoreVibrate != oldWidget.enableLoadMoreVibrate ||
        bottomHitBoundary != oldWidget.bottomHitBoundary ||
        enableSemanticsRefreshAction !=
            oldWidget.enableSemanticsRefreshAction ||
        enableSemanticsAnnouncements != oldWidget.enableSemanticsAnnouncements;
  }
}
