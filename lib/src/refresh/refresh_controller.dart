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
import 'package:pullex/src/internal/owned_delays.dart';
import 'package:pullex/src/internal/pending_refresh.dart';
import 'package:pullex/src/internal/refresh_runs.dart';

/// Controls the header and footer of a [PullexRefresh].
///
/// The app reports the outcome of a refresh or a load through it, and can
/// also start a refresh, a load or the second floor from code.
///
/// See also:
/// * [PullexRefresh], which adds the header and footer to a scroll view.
class RefreshController {
  // The latest requestLoading still scrolling on each refresher, so a request
  // that lost its refresher to a controller swap leaves alone what a newer
  // request on that refresher relies on. PendingRefresh is the same for
  // requestRefresh.
  static final Expando<Object> _loadRequests = Expando<Object>();

  // How long a request waits before it scrolls to the indicator. The wait
  // ends early when the refresher is disposed, so the request's future still
  // completes and no timer outlives the refresher.
  static const Duration _requestDelay = Duration(milliseconds: 50);

  PullexRefreshState? _refresherState;

  // Incremented by refreshCompleted, refreshFailed and refreshToIdle, so a
  // requestRefresh that is still scrolling to the header can tell that the
  // refresh was ended before it started.
  int _refreshResults = 0;

  // Incremented by loadComplete, loadFailed and loadNoData for the same check
  // in requestLoading.
  int _loadResults = 0;

  /// The header status, which the header follows.
  ///
  /// Listen to it to follow the refresh and the second floor. Null after
  /// [dispose].
  RefreshNotifier<RefreshStatus>? headerMode;

  /// The footer status, which the footer follows.
  ///
  /// Listen to it to follow loading. Null after [dispose].
  RefreshNotifier<LoadStatus>? footerMode;

  /// The position of the scroll view that holds the header and footer.
  ///
  /// Null until a header or footer of a [PullexRefresh] using this controller
  /// has been built. Removing them does not clear it, so it can belong to a
  /// scroll view that is no longer mounted.
  ScrollPosition? position;

  /// The current value of [headerMode], or null after [dispose].
  RefreshStatus? get headerStatus => headerMode?.value;

  /// The current value of [footerMode], or null after [dispose].
  ///
  /// [loadComplete], [loadFailed] and [loadNoData] change it only after the
  /// frame.
  LoadStatus? get footerStatus => footerMode?.value;

  /// Whether the header is [RefreshStatus.refreshing].
  bool get isRefresh => headerMode?.value == RefreshStatus.refreshing;

  /// Whether the second floor is open, opening or closing.
  bool get isTwoLevel =>
      headerMode?.value == RefreshStatus.twoLeveling ||
      headerMode?.value == RefreshStatus.twoLevelOpening ||
      headerMode?.value == RefreshStatus.twoLevelClosing;

  /// Whether the footer is [LoadStatus.loading].
  ///
  /// After [loadComplete], [loadFailed] or [loadNoData] it stays true until
  /// the frame ends.
  bool get isLoading => footerMode?.value == LoadStatus.loading;

  /// Whether each [PullexRefresh] created with this controller starts a
  /// refresh after its first frame, as [requestRefresh] with its defaults
  /// does.
  ///
  /// A refresher created again, for example when a `TabBarView` rebuilds its
  /// page, refreshes again. Defaults to false.
  final bool initialRefresh;

  /// Creates a controller for one [PullexRefresh] at a time.
  ///
  /// [initialRefreshStatus] and [initialLoadStatus] are the statuses the
  /// header and footer start with; both default to idle. With
  /// [RefreshStatus.refreshing], the first header built for the controller
  /// shows a refresh without calling [PullexRefresh.onRefresh] or
  /// [PullexRefresh.onRefreshAsync], so the app ends it with
  /// [refreshCompleted], [refreshFailed] or [refreshToIdle]. To start a
  /// refresh that calls them, use [initialRefresh].
  RefreshController({
    this.initialRefresh = false,
    RefreshStatus? initialRefreshStatus,
    LoadStatus? initialLoadStatus,
  }) {
    headerMode = RefreshNotifier(initialRefreshStatus ?? RefreshStatus.idle);
    footerMode = RefreshNotifier(initialLoadStatus ?? LoadStatus.idle);
  }

  // The state that currently owns this controller, or null when it was
  // disposed, switched to another controller or never mounted. A state being
  // disposed has an unmounted context: Flutter unmounts the element before it
  // calls State.dispose.
  PullexRefreshState? get _boundState {
    final PullexRefreshState? state = _refresherState;
    if (state == null || !state.mounted || !state.context.mounted) {
      return null;
    }
    return identical(state.widget.controller, this) ? state : null;
  }

  /// Attaches the controller to [state], the state of the [PullexRefresh]
  /// that uses it.
  ///
  /// Called by [PullexRefresh]; apps don't call it. Debug builds fail an
  /// assert when the previous refresher still uses the controller after the
  /// frame.
  void bindState(PullexRefreshState state) {
    final PullexRefreshState? previous = _boundState;
    _refresherState = state;
    if (previous == null || identical(previous, state)) return;
    // A re-keyed PullexRefresh binds before the replaced one is disposed, so
    // two owners are a misuse only if the previous one survives the frame.
    assert(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        assert(
          !previous.mounted || !identical(previous.widget.controller, this),
          "Don't use one RefreshController with multiple PullexRefresh widgets. It may cause unexpected bugs, especially in TabBarView.",
        );
      });
      return true;
    }());
  }

  // Indicators set position and nothing clears it, so after the indicators
  // are gone it can belong to an unmounted Scrollable. That case is treated
  // like a refresher without indicators.
  ScrollPosition? get _livePosition {
    final ScrollPosition? position = this.position;
    return position?.context.notificationContext == null ? null : position;
  }

  /// Sets [position] to [newPosition], the position of the scroll view that
  /// holds the header or footer.
  ///
  /// Called by the header and footer; apps don't call it.
  void onPositionUpdated(ScrollPosition newPosition) {
    position?.isScrollingNotifier.removeListener(_listenScrollEnd);
    position = newPosition;
    position!.isScrollingNotifier.addListener(_listenScrollEnd);
  }

  /// Detaches the controller from its [PullexRefresh], unless a mounted
  /// refresher still uses it.
  ///
  /// Called by [PullexRefresh] when it is disposed or switches to another
  /// controller; apps don't call it. [position] keeps its value.
  void detachPosition() {
    if (_boundState != null) return;
    _refresherState = null;
    position?.isScrollingNotifier.removeListener(_listenScrollEnd);
  }

  StatefulElement? _findIndicator(BuildContext context, Type elementType) {
    StatefulElement? result;
    context.visitChildElements((Element e) {
      if (elementType == RefreshIndicator && e.widget is RefreshIndicator) {
        result = e as StatefulElement?;
      } else if (elementType == LoadIndicator && e.widget is LoadIndicator) {
        result = e as StatefulElement?;
      }
      result ??= _findIndicator(e, elementType);
    });
    return result;
  }

  void _listenScrollEnd() {
    if (position != null && position!.outOfRange) {
      // Only the running activity can start the spring-back, and
      // ScrollPosition exposes it only to its subclasses.
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      position?.activity?.applyNewDimensions();
    }
  }

  // Waits the request delay and, when no frame has run since the request
  // (a slow device, a heavy first frame), the next frame too: the indicator
  // takes its layout extent only in a frame after floating is set, and a
  // scroll that starts earlier ends where the indicator is hidden.
  Future<void> _waitForIndicatorLayout(PullexRefreshState state) {
    bool hadFrame = false;
    WidgetsBinding.instance.addPostFrameCallback((_) => hadFrame = true);
    return OwnedDelays.waitAtMost(state, _requestDelay)
        .then((_) => hadFrame ? null : WidgetsBinding.instance.endOfFrame);
  }

  /// Starts a refresh from code, as a pull past the trigger distance would.
  ///
  /// With [needMove] true, the default, the list stops taking drags and
  /// scrolls to the header over [duration] with [curve]; then the status
  /// becomes [RefreshStatus.refreshing]. With [needMove] false the list does
  /// not scroll, so the reading position stays, and the status becomes
  /// refreshing a microtask later. The header then takes its height above the
  /// viewport, so the scroll offset grows by that height while it refreshes,
  /// and a Material 3 `AppBar` shows its scrolled-under color until the
  /// header is idle again. [needCallback] false starts the refresh
  /// without calling [PullexRefresh.onRefresh] or
  /// [PullexRefresh.onRefreshAsync], so the app has to end it; it applies
  /// only with [needMove] true.
  ///
  /// The returned future completes once the header is refreshing, not when
  /// the refresh ends. If [refreshCompleted], [refreshFailed] or
  /// [refreshToIdle] is called first, it completes without starting the
  /// refresh, and if the [PullexRefresh] is removed before then, it completes
  /// right away. While the header is refreshing, or the second floor is open,
  /// opening or closing, an already completed future is returned and nothing
  /// changes.
  ///
  /// Returns null and does nothing when the controller is not attached to a
  /// mounted [PullexRefresh] or that refresher has no header, for example
  /// with [PullexRefresh.enablePullDown] and [PullexRefresh.enableTwoLevel]
  /// false. Call it after the first frame: until a header or footer has been
  /// laid out, which never happens on a refresher with neither, debug builds
  /// fail an assert.
  Future<void>? requestRefresh({
    bool needMove = true,
    bool needCallback = true,
    Duration duration = const Duration(milliseconds: 500),
    Curve curve = Curves.linear,
  }) {
    assert(position != null,
        'requestRefresh() should be called after UI is rendered.');
    final PullexRefreshState? state = _boundState;
    final ScrollPosition? current = _livePosition;
    if (state == null || current == null) return null;
    // Like requestTwoLevel during a refresh, a refresh requested while the
    // second floor is open or moving is ignored.
    if (isRefresh || isTwoLevel) return Future.value();

    final indicatorElement =
        _findIndicator(current.context.storageContext, RefreshIndicator);
    if (indicatorElement == null) return null;

    (indicatorElement.state as RefreshIndicatorState).floating = true;

    final int results = _refreshResults;
    if (!needMove) {
      return Future.value().then((_) {
        if (results != _refreshResults) {
          _collapseIdleHeader(state, indicatorElement);
          return;
        }
        headerMode?.value = RefreshStatus.refreshing;
      });
    }
    indicatorElement.markNeedsBuild();
    state.setCanDrag(false);
    final PendingRefresh request = PendingRefresh.start(state);
    return _waitForIndicatorLayout(state).then((_) async {
      // setCanDrag replaced the physics, so the position is read again.
      final ScrollPosition? live = _livePosition;
      try {
        if (identical(_boundState, state) && live != null) {
          await live.animateTo(live.minScrollExtent - 0.0001,
              duration: duration, curve: curve);
        }
      } finally {
        // animateTo throws on a zero duration in debug builds, and the header
        // keeps every result shown while a request is pending.
        request.end();
      }
      if (!identical(_boundState, state)) {
        _releaseAfterSwap(state, indicatorElement);
        return;
      }
      state.setCanDrag(true);
      // The header left, alone or with its scroll view, so nothing would call
      // onRefresh for a refreshing status.
      if (_livePosition == null || !indicatorElement.mounted) return;
      final RefreshNotifier<RefreshStatus>? mode = headerMode;
      if (mode == null) return;
      if (results != _refreshResults) {
        _collapseIdleHeader(state, indicatorElement);
        return;
      }
      if (needCallback) {
        mode.value = RefreshStatus.refreshing;
      } else {
        mode.setValueWithNoNotify(RefreshStatus.refreshing);
        (indicatorElement.state as RefreshIndicatorState).update();
      }
    });
  }

  // refreshToIdle leaves the header idle without a status change, so nothing
  // else collapses the header that requestRefresh made floating. A newer
  // request still needs it floating.
  static void _collapseIdleHeader(
    PullexRefreshState state,
    StatefulElement indicatorElement,
  ) {
    if (PendingRefresh.of(state) != null || !indicatorElement.mounted) return;
    final State<StatefulWidget> header = indicatorElement.state;
    if (header is RefreshIndicatorState && header.mode == RefreshStatus.idle) {
      header.floating = false;
      header.update();
    }
  }

  /// Opens the second floor from code, as a pull past
  /// [RefreshConfiguration.twiceTriggerDistance] would, for a refresher with
  /// [PullexRefresh.enableTwoLevel].
  ///
  /// The status becomes [RefreshStatus.twoLevelOpening] at once, and after
  /// the frame the header calls [PullexRefresh.onTwoLevel] with true. The
  /// list then scrolls over [duration] with [curve], and the status becomes
  /// [RefreshStatus.twoLeveling] once the second floor is fully open. If the
  /// header is removed before that, the status returns to
  /// [RefreshStatus.idle].
  ///
  /// The returned future completes when the scroll ends, or right away if
  /// the [PullexRefresh] is removed before then. An already completed future
  /// is returned and nothing changes when the controller is not attached to a
  /// mounted [PullexRefresh], the refresher has no header, or the header is
  /// refreshing, shows a completed or failed refresh, or its second floor is
  /// already open, opening or closing. Call it after the first frame: until
  /// a header or footer has been laid out, debug builds fail an assert.
  Future<void> requestTwoLevel({
    Duration duration = const Duration(milliseconds: 300),
    Curve curve = Curves.linear,
  }) {
    assert(position != null,
        'requestTwoLevel() should be called after UI is rendered.');
    final PullexRefreshState? state = _boundState;
    final ScrollPosition? current = _livePosition;
    final RefreshStatus? status = headerStatus;
    if (state == null ||
        current == null ||
        isRefresh ||
        isTwoLevel ||
        status == RefreshStatus.completed ||
        status == RefreshStatus.failed) {
      return Future.value();
    }
    // A footer binds the position too, so a live position doesn't mean there
    // is a header to move the second floor on from opening.
    final StatefulElement? indicatorElement =
        _findIndicator(current.context.storageContext, RefreshIndicator);
    if (indicatorElement == null) return Future.value();

    headerMode?.value = RefreshStatus.twoLevelOpening;
    return OwnedDelays.waitAtMost(state, _requestDelay).then((_) async {
      final ScrollPosition? live = _livePosition;
      if (live != null &&
          indicatorElement.mounted &&
          identical(_boundState, state)) {
        await live.animateTo(live.minScrollExtent,
            duration: duration, curve: curve);
      }
      // The header left, alone or with its scroll view, before or during the
      // scroll, so the second floor would otherwise stay opening.
      if ((_livePosition == null || !indicatorElement.mounted) &&
          headerStatus == RefreshStatus.twoLevelOpening) {
        headerMode?.value = RefreshStatus.idle;
      }
    });
  }

  /// Starts a load from code, as a scroll to the end of the list would.
  ///
  /// With [needMove] true, the default, the list stops taking drags and
  /// scrolls to its end over [duration] with [curve]; then the status becomes
  /// [LoadStatus.loading]. With [needMove] false the list does not scroll and
  /// the status becomes loading a microtask later. [needCallback] false
  /// starts the load without calling [PullexRefresh.onLoading] or
  /// [PullexRefresh.onLoadingAsync], so the app has to end it; it applies
  /// only with [needMove] true. A load starts from any footer status other
  /// than loading, including [LoadStatus.failed] and [LoadStatus.noMore].
  ///
  /// The returned future completes once the footer is loading, not when the
  /// load ends. If [loadComplete], [loadFailed] or [loadNoData] is called
  /// first, it completes without starting the load, and if the
  /// [PullexRefresh] is removed before then, it completes right away. While
  /// the footer is loading, an already completed future is returned and
  /// nothing changes.
  ///
  /// Returns null and does nothing when the controller is not attached to a
  /// mounted [PullexRefresh] or that refresher has no footer, for example
  /// with [PullexRefresh.enablePullUp] false. Call it after the first frame:
  /// until a header or footer has been laid out, which never happens on a
  /// refresher with neither, debug builds fail an assert.
  Future<void>? requestLoading({
    bool needMove = true,
    bool needCallback = true,
    Duration duration = const Duration(milliseconds: 300),
    Curve curve = Curves.linear,
  }) {
    assert(position != null,
        'requestLoading() should be called after UI is rendered.');
    final PullexRefreshState? state = _boundState;
    final ScrollPosition? current = _livePosition;
    if (state == null || current == null) return null;
    if (isLoading) return Future.value();

    final indicatorElement =
        _findIndicator(current.context.storageContext, LoadIndicator);
    if (indicatorElement == null) return null;

    (indicatorElement.state as LoadIndicatorState).floating = true;

    final int results = _loadResults;
    if (!needMove) {
      return Future.value().then((_) {
        if (results != _loadResults) {
          // The result is applied after this frame, so only then is it known
          // whether the footer stays idle.
          WidgetsBinding.instance.addPostFrameCallback(
              (_) => _collapseIdleFooter(indicatorElement));
          return;
        }
        footerMode?.value = LoadStatus.loading;
      });
    }
    indicatorElement.markNeedsBuild();
    state.setCanDrag(false);
    final Object request = Object();
    _loadRequests[state] = request;
    return _waitForIndicatorLayout(state).then((_) async {
      // setCanDrag replaced the physics, so the position is read again.
      final ScrollPosition? live = _livePosition;
      if (identical(_boundState, state) && live != null) {
        await live.animateTo(live.maxScrollExtent,
            duration: duration, curve: curve);
      }
      _forgetRequest(_loadRequests, state, request);
      if (!identical(_boundState, state)) {
        _releaseAfterSwap(state, indicatorElement);
        return;
      }
      state.setCanDrag(true);
      // The footer left with its scroll view, so nothing would call onLoading
      // for a loading status.
      if (_livePosition == null) return;
      final RefreshNotifier<LoadStatus>? mode = footerMode;
      if (mode == null) return;
      if (results != _loadResults) {
        _collapseIdleFooter(indicatorElement);
        return;
      }
      if (needCallback) {
        mode.value = LoadStatus.loading;
      } else {
        mode.setValueWithNoNotify(LoadStatus.loading);
        (indicatorElement.state as LoadIndicatorState).update();
      }
    });
  }

  // loadComplete leaves the footer idle without a status change, so nothing
  // else collapses the footer that requestLoading made floating.
  void _collapseIdleFooter(StatefulElement indicatorElement) {
    if (!indicatorElement.mounted) return;
    final State<StatefulWidget> footer = indicatorElement.state;
    if (footerMode?.value == LoadStatus.idle && footer is LoadIndicatorState) {
      footer.finishLoading();
    }
  }

  static void _forgetRequest(
    Expando<Object> requests,
    PullexRefreshState state,
    Object request,
  ) {
    if (identical(requests[state], request)) requests[state] = null;
  }

  // The refresher switched to another controller while a request of this one
  // was scrolling. The new controller never sees that request end, so the
  // drag lock and the floating indicator it took are given back here, unless
  // a newer request or the indicator's own status still needs them.
  static void _releaseAfterSwap(
    PullexRefreshState state,
    StatefulElement indicatorElement,
  ) {
    if (!state.mounted) return;
    final bool refreshPending = PendingRefresh.of(state) != null;
    final bool loadPending = _loadRequests[state] != null;
    final RefreshStatus? headerStatus = state.widget.controller.headerStatus;
    if (!refreshPending &&
        !loadPending &&
        (headerStatus == RefreshStatus.idle ||
            headerStatus == RefreshStatus.refreshing)) {
      state.setCanDrag(true);
    }
    final State<StatefulWidget> indicator = indicatorElement.state;
    if (!indicator.mounted) return;
    if (indicator is RefreshIndicatorState) {
      if (!refreshPending && indicator.mode == RefreshStatus.idle) {
        indicator.floating = false;
        indicator.update();
      }
    } else if (indicator is LoadIndicatorState) {
      if (!loadPending && indicator.mode != LoadStatus.loading) {
        indicator.finishLoading();
      }
    }
  }

  /// Ends the refresh as successful.
  ///
  /// The status becomes [RefreshStatus.completed] at once, and the header
  /// shows it before it returns to idle. With [resetFooterState] true, a
  /// footer in [LoadStatus.noMore] also returns to idle at once, as with
  /// [resetNoData].
  ///
  /// While [PullexRefresh.onRefreshAsync] is pending, this call decides the
  /// result: the future's outcome no longer changes the header. A
  /// [requestRefresh] that has not started its refresh yet no longer does.
  /// When the controller is not attached to a mounted [PullexRefresh], only
  /// the status changes; after [dispose], nothing does.
  void refreshCompleted({bool resetFooterState = false}) {
    RefreshRuns.closeByController(_boundState, RunSide.refresh);
    _refreshResults++;
    headerMode?.value = RefreshStatus.completed;
    if (resetFooterState) {
      resetNoData();
    }
  }

  /// Closes the second floor opened by a pull or by [requestTwoLevel].
  ///
  /// The status becomes [RefreshStatus.twoLevelClosing] at once and the
  /// header calls [PullexRefresh.onTwoLevel] with false. After the frame the
  /// list scrolls back over [duration] with [curve], and the status becomes
  /// [RefreshStatus.idle] when that scroll ends, or after the frame when the
  /// refresher has no header or footer left to scroll.
  ///
  /// Always returns null; the closing goes on after this call returns, so
  /// listen to [headerMode] to learn when it ends. Does nothing when the
  /// controller is not attached to a mounted [PullexRefresh].
  Future<void>? twoLevelComplete({
    Duration duration = const Duration(milliseconds: 500),
    Curve curve = Curves.linear,
  }) {
    if (_boundState == null) return null;
    headerMode?.value = RefreshStatus.twoLevelClosing;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_boundState == null) return;
      final ScrollPosition? live = _livePosition;
      if (live == null) {
        // Nothing is left to scroll back, so the closing ends here as it
        // would when the scroll does.
        if (headerStatus == RefreshStatus.twoLevelClosing) {
          headerMode?.value = RefreshStatus.idle;
        }
        return;
      }
      live.animateTo(0.0, duration: duration, curve: curve).whenComplete(() {
        headerMode?.value = RefreshStatus.idle;
      });
    });
    // Without a header nothing redraws on the status change, so the frame
    // that runs the callback is requested here.
    WidgetsBinding.instance.ensureVisualUpdate();
    return null;
  }

  /// Ends the refresh as failed.
  ///
  /// The status becomes [RefreshStatus.failed] at once, and the header shows
  /// it before it returns to idle. The footer is left as it is.
  ///
  /// While [PullexRefresh.onRefreshAsync] is pending, this call decides the
  /// result: the future's outcome no longer changes the header. A
  /// [requestRefresh] that has not started its refresh yet no longer does.
  /// When the controller is not attached to a mounted [PullexRefresh], only
  /// the status changes; after [dispose], nothing does.
  void refreshFailed() {
    RefreshRuns.closeByController(_boundState, RunSide.refresh);
    _refreshResults++;
    headerMode?.value = RefreshStatus.failed;
  }

  /// Ends the refresh without a result.
  ///
  /// The status becomes [RefreshStatus.idle] at once, and the header hides
  /// without showing a completed or failed state.
  ///
  /// While [PullexRefresh.onRefreshAsync] is pending, this call decides the
  /// result: the future's outcome no longer changes the header. A
  /// [requestRefresh] that has not started its refresh yet no longer does.
  /// When the controller is not attached to a mounted [PullexRefresh], only
  /// the status changes; after [dispose], nothing does.
  void refreshToIdle() {
    RefreshRuns.closeByController(_boundState, RunSide.refresh);
    _refreshResults++;
    headerMode?.value = RefreshStatus.idle;
  }

  /// Ends the load with more data to come.
  ///
  /// The status becomes [LoadStatus.idle] at the end of the current frame, or
  /// of the next one, which this call schedules; until then [footerStatus]
  /// keeps its value.
  ///
  /// While [PullexRefresh.onLoadingAsync] is pending, this call decides the
  /// result at once: the future's outcome no longer changes the footer, even
  /// if it settles before the status changes. A [requestLoading] that has not
  /// started its load yet no longer does. When the controller is not attached
  /// to a mounted [PullexRefresh], only the status changes; after [dispose],
  /// nothing does.
  void loadComplete() => _endLoad(LoadStatus.idle);

  /// Ends the load as failed.
  ///
  /// The status becomes [LoadStatus.failed] after the frame. Pending futures
  /// and requests, an unattached controller and [dispose] are handled as for
  /// [loadComplete]. Whether a scroll retries is set by
  /// [RefreshConfiguration.enableLoadingWhenFailed].
  void loadFailed() => _endLoad(LoadStatus.failed);

  /// Ends the load and marks that there is no more data.
  ///
  /// The status becomes [LoadStatus.noMore] after the frame. Pending futures
  /// and requests, an unattached controller and [dispose] are handled as for
  /// [loadComplete]. Scrolling then starts no load unless
  /// [RefreshConfiguration.enableLoadingWhenNoData] is true;
  /// [requestLoading] still does. [resetNoData] returns the footer to idle.
  void loadNoData() => _endLoad(LoadStatus.noMore);

  // The status applies after the current frame, and that frame is requested
  // here: a footer with nothing animating would otherwise keep showing
  // loading until something unrelated redraws the app.
  void _endLoad(LoadStatus status) {
    // Closed now, not with the status: an async load settling before the
    // frame would otherwise overwrite this result.
    RefreshRuns.closeByController(_boundState, RunSide.load);
    _loadResults++;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      footerMode?.value = status;
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// Returns a footer in [LoadStatus.noMore] to idle, so it can load again.
  ///
  /// The status changes at once; in any other status nothing changes, so a
  /// [loadNoData] whose frame has not ended yet is not undone. Where
  /// [PullexRefresh.onRefresh] called
  /// `refreshCompleted(resetFooterState: true)`, call this in
  /// [PullexRefresh.onRefreshAsync] once the new data is in place. When the
  /// controller is not attached to a mounted [PullexRefresh], only the status
  /// changes; after [dispose], nothing does.
  void resetNoData() {
    if (footerMode?.value == LoadStatus.noMore) {
      footerMode!.value = LoadStatus.idle;
    }
  }

  /// Disposes [headerMode] and [footerMode] and sets them to null.
  ///
  /// Afterwards [headerStatus] and [footerStatus] return null and the methods
  /// that end a refresh or load change no status. Call it once no
  /// [PullexRefresh] uses the controller, for example in the `dispose` of the
  /// [State] that created both.
  void dispose() {
    headerMode?.dispose();
    footerMode?.dispose();
    headerMode = null;
    footerMode = null;
  }
}
