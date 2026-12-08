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

// ignore_for_file: INVALID_USE_OF_PROTECTED_MEMBER
// ignore_for_file: INVALID_USE_OF_VISIBLE_FOR_TESTING_MEMBER
// ignore_for_file: DEPRECATED_MEMBER_USE

/// Controller for managing header and footer state.
/// Provides methods to trigger refresh, loading and two-level interactions.
///
/// See also:
/// * [PullexRefresh] — a widget to easily integrate pull-to-refresh and load-more functionality.
class RefreshController {
  // The latest requestRefresh and requestLoading still scrolling on each
  // refresher, so a request that lost its refresher to a controller swap
  // leaves alone what a newer request on that refresher relies on.
  static final Expando<Object> _refreshRequests = Expando<Object>();
  static final Expando<Object> _loadRequests = Expando<Object>();

  PullexRefreshState? _refresherState;

  // Incremented by refreshCompleted and refreshFailed, so a requestRefresh
  // that is still scrolling to the header can tell that a result arrived.
  int _refreshResults = 0;

  // Incremented by loadComplete, loadFailed and loadNoData for the same check
  // in requestLoading.
  int _loadResults = 0;

  RefreshNotifier<RefreshStatus>? headerMode;
  RefreshNotifier<LoadStatus>? footerMode;

  ScrollPosition? position;

  RefreshStatus? get headerStatus => headerMode?.value;
  LoadStatus? get footerStatus => footerMode?.value;

  bool get isRefresh => headerMode?.value == RefreshStatus.refreshing;

  bool get isTwoLevel =>
      headerMode?.value == RefreshStatus.twoLeveling ||
      headerMode?.value == RefreshStatus.twoLevelOpening ||
      headerMode?.value == RefreshStatus.twoLevelClosing;

  bool get isLoading => footerMode?.value == LoadStatus.loading;

  final bool initialRefresh;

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
          "Don't use one PullexRefreshController with multiple PullexRefresh widgets. It may cause unexpected bugs, especially in TabBarView.",
        );
      });
      return true;
    }());
  }

  void onPositionUpdated(ScrollPosition newPosition) {
    position?.isScrollingNotifier.removeListener(_listenScrollEnd);
    position = newPosition;
    position!.isScrollingNotifier.addListener(_listenScrollEnd);
  }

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
      position?.activity?.applyNewDimensions();
    }
  }

  // Waits the request delay and, when no frame has run since the request
  // (a slow device, a heavy first frame), the next frame too: the indicator
  // takes its layout extent only in a frame after floating is set, and a
  // scroll that starts earlier ends where the indicator is hidden.
  Future<void> _waitForIndicatorLayout() {
    bool hadFrame = false;
    WidgetsBinding.instance.addPostFrameCallback((_) => hadFrame = true);
    return Future<void>.delayed(const Duration(milliseconds: 50))
        .then((_) => hadFrame ? null : WidgetsBinding.instance.endOfFrame);
  }

  Future<void>? requestRefresh({
    bool needMove = true,
    bool needCallback = true,
    Duration duration = const Duration(milliseconds: 500),
    Curve curve = Curves.linear,
  }) {
    assert(position != null,
        'requestRefresh() should be called after UI is rendered.');
    final PullexRefreshState? state = _boundState;
    final ScrollPosition? current = position;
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
        if (results != _refreshResults) return;
        headerMode?.value = RefreshStatus.refreshing;
      });
    }
    indicatorElement.markNeedsBuild();
    state.setCanDrag(false);
    final Object request = Object();
    _refreshRequests[state] = request;
    return _waitForIndicatorLayout().then((_) async {
      // setCanDrag replaced the physics, so the position is read again.
      final ScrollPosition? live = position;
      if (identical(_boundState, state) && live != null) {
        await live.animateTo(live.minScrollExtent - 0.0001,
            duration: duration, curve: curve);
      }
      _forgetRequest(_refreshRequests, state, request);
      if (!identical(_boundState, state)) {
        _releaseAfterSwap(state, indicatorElement);
        return;
      }
      state.setCanDrag(true);
      final RefreshNotifier<RefreshStatus>? mode = headerMode;
      if (mode == null || results != _refreshResults) return;
      if (needCallback) {
        mode.value = RefreshStatus.refreshing;
      } else {
        mode.setValueWithNoNotify(RefreshStatus.refreshing);
        if (indicatorElement.state.mounted) {
          (indicatorElement.state as RefreshIndicatorState).setState(() {});
        }
      }
    });
  }

  Future<void> requestTwoLevel({
    Duration duration = const Duration(milliseconds: 300),
    Curve curve = Curves.linear,
  }) {
    assert(position != null,
        'requestTwoLevel() should be called after UI is rendered.');
    final PullexRefreshState? state = _boundState;
    final RefreshStatus? status = headerStatus;
    if (state == null ||
        isRefresh ||
        isTwoLevel ||
        status == RefreshStatus.completed ||
        status == RefreshStatus.failed) {
      return Future.value();
    }
    headerMode?.value = RefreshStatus.twoLevelOpening;
    return Future<void>.delayed(const Duration(milliseconds: 50))
        .then((_) async {
      final ScrollPosition? live = position;
      if (!identical(_boundState, state) || live == null) return;
      await live.animateTo(live.minScrollExtent,
          duration: duration, curve: curve);
    });
  }

  Future<void>? requestLoading({
    bool needMove = true,
    bool needCallback = true,
    Duration duration = const Duration(milliseconds: 300),
    Curve curve = Curves.linear,
  }) {
    assert(position != null,
        'requestLoading() should be called after UI is rendered.');
    final PullexRefreshState? state = _boundState;
    final ScrollPosition? current = position;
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
    return _waitForIndicatorLayout().then((_) async {
      // setCanDrag replaced the physics, so the position is read again.
      final ScrollPosition? live = position;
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
        if (indicatorElement.state.mounted) {
          (indicatorElement.state as LoadIndicatorState).setState(() {});
        }
      }
    });
  }

  // loadComplete leaves the footer idle without a status change, so nothing
  // else collapses the footer that requestLoading made floating.
  void _collapseIdleFooter(StatefulElement indicatorElement) {
    final State<StatefulWidget> footer = indicatorElement.state;
    if (footerMode?.value == LoadStatus.idle &&
        footer is LoadIndicatorState &&
        footer.mounted) {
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
    final bool refreshPending = _refreshRequests[state] != null;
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

  void refreshCompleted({bool resetFooterState = false}) {
    _refreshResults++;
    headerMode?.value = RefreshStatus.completed;
    if (resetFooterState) {
      resetNoData();
    }
  }

  Future<void>? twoLevelComplete({
    Duration duration = const Duration(milliseconds: 500),
    Curve curve = Curves.linear,
  }) {
    if (_boundState == null) return null;
    headerMode?.value = RefreshStatus.twoLevelClosing;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ScrollPosition? live = position;
      if (_boundState == null || live == null) return;
      live.animateTo(0.0, duration: duration, curve: curve).whenComplete(() {
        headerMode?.value = RefreshStatus.idle;
      });
    });
    return null;
  }

  void refreshFailed() {
    _refreshResults++;
    headerMode?.value = RefreshStatus.failed;
  }

  void refreshToIdle() {
    headerMode?.value = RefreshStatus.idle;
  }

  void loadComplete() => _endLoad(LoadStatus.idle);

  void loadFailed() => _endLoad(LoadStatus.failed);

  void loadNoData() => _endLoad(LoadStatus.noMore);

  // The status applies after the current frame, and that frame is requested
  // here: a footer with nothing animating would otherwise keep showing
  // loading until something unrelated redraws the app.
  void _endLoad(LoadStatus status) {
    _loadResults++;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      footerMode?.value = status;
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void resetNoData() {
    if (footerMode?.value == LoadStatus.noMore) {
      footerMode!.value = LoadStatus.idle;
    }
  }

  void dispose() {
    headerMode?.dispose();
    footerMode?.dispose();
    headerMode = null;
    footerMode = null;
  }
}
