/*
    Based on original work by Jpeng (peng8350@gmail.com)
    Original repository: https://github.com/xxzj990-game/flutter_pulltorefresh

    Modified and maintained by Drivecode Team
    Modifications include bug fixes, refactoring, enhancements
    This file is part of the pullex package.
 */

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:pullex/pullex.dart';

/// The part of a refresher an async run drives.
enum RunSide {
  /// The header's refresh, started by `onRefreshAsync`.
  refresh,

  /// The footer's load, started by `onLoadingAsync`.
  load,
}

/// The async refresh and load runs of one [PullexRefreshState]: opens a run
/// per callback call and settles its side when the future completes, unless
/// the bound controller or a status change ended the run first.
class RefreshRuns {
  RefreshRuns._();

  static final Expando<RefreshRuns> _byOwner = Expando<RefreshRuns>();

  // The runs listening to each notifier, so that a write without a
  // notification can end a run too.
  static final Expando<RefreshRuns> _byNotifier = Expando<RefreshRuns>();

  // Runs opened per side on each controller, so that the idle scheduled for
  // an unmounted run can tell that a newer run has opened since.
  static final Expando<_OpenedRuns> _openedOn = Expando<_OpenedRuns>();

  RefreshController? _controller;

  // The notifiers listened to, kept so the listeners are removed from the
  // same objects even after the controller was disposed.
  RefreshNotifier<RefreshStatus>? _headerMode;
  RefreshNotifier<LoadStatus>? _footerMode;

  final Map<RunSide, _Run> _open = <RunSide, _Run>{};

  /// The runs of [owner], or null when it has never called an async callback.
  static RefreshRuns? maybeOf(State<StatefulWidget>? owner) =>
      owner == null ? null : _byOwner[owner];

  /// Calls the [side] callback of [widget] for [owner]: the async one through
  /// a run, otherwise the plain one.
  static void runCallback(
    PullexRefreshState? owner,
    PullexRefresh? widget,
    RunSide side,
  ) {
    final AsyncCallback? callback = switch (side) {
      RunSide.refresh => widget?.onRefreshAsync,
      RunSide.load => widget?.onLoadingAsync,
    };
    if (callback == null) {
      switch (side) {
        case RunSide.refresh:
          widget?.onRefresh?.call();
        case RunSide.load:
          widget?.onLoading?.call();
      }
      return;
    }
    if (owner == null || !owner.mounted) return;
    final RefreshRuns runs = _byOwner[owner] ??= RefreshRuns._();
    runs.bind(owner.widget.controller);
    runs._start(side, callback);
  }

  /// Closes the open [side] run of [owner] because a completion method of its
  /// bound controller was called.
  static void closeByController(PullexRefreshState? owner, RunSide side) {
    maybeOf(owner)?._open.remove(side);
  }

  /// Closes the open runs whose side [notifier] no longer holds busy after a
  /// write that notified no listener.
  static void noteSilentChange(Object notifier) {
    _byNotifier[notifier]?._closeLeftSides();
  }

  /// Applies results to [controller] from now on; open runs stay open while
  /// their side is busy there.
  void bind(RefreshController controller) {
    if (identical(_controller, controller)) return;
    _headerMode?.removeListener(_closeLeftSides);
    _footerMode?.removeListener(_closeLeftSides);
    _forgetNotifier(_headerMode);
    _forgetNotifier(_footerMode);
    _controller = controller;
    _headerMode = controller.headerMode?..addListener(_closeLeftSides);
    _footerMode = controller.footerMode?..addListener(_closeLeftSides);
    _rememberNotifier(_headerMode);
    _rememberNotifier(_footerMode);
    _closeLeftSides();
  }

  /// Closes the open [side] run because its indicator left the tree, and
  /// returns the side to idle after the frame.
  void unmountSide(RunSide side) {
    if (_open.remove(side) == null) return;
    final RefreshController? controller = _controller;
    if (controller != null) _idleAfterFrame(controller, side);
  }

  /// Closes every open run as [unmountSide] does and lets go of the
  /// controller.
  void dispose() {
    // Indicators close their own sides first; this returns a side to idle when
    // its indicator skipped super.dispose or moved to another PullexRefresh
    // with a GlobalKey.
    for (final RunSide side in <RunSide>[..._open.keys]) {
      unmountSide(side);
    }
    _headerMode?.removeListener(_closeLeftSides);
    _footerMode?.removeListener(_closeLeftSides);
    _forgetNotifier(_headerMode);
    _forgetNotifier(_footerMode);
    _controller = null;
    _headerMode = null;
    _footerMode = null;
  }

  void _start(RunSide side, AsyncCallback callback) {
    // Registered before the call, so a completion method called before the
    // first await already closes it; an older run of the side is superseded.
    final RefreshController? controller = _controller;
    if (controller == null) return;
    final _Run run = _Run(side);
    _open[side] = run;
    (_openedOn[controller] ??= _OpenedRuns()).add(side);
    unawaited(Future<void>.sync(callback).then<void>(
      (_) => _settle(run, null, null),
      onError: (Object error, StackTrace stack) => _settle(run, error, stack),
    ));
  }

  void _settle(_Run run, Object? error, StackTrace? stack) {
    if (identical(_open[run.side], run)) {
      // Closed first, so the completion method called below finds nothing
      // left to close.
      _open.remove(run.side);
      final RefreshController? controller = _controller;
      if (controller != null && _isBusy(controller, run.side)) {
        switch ((run.side, error == null)) {
          case (RunSide.refresh, true):
            controller.refreshCompleted();
          case (RunSide.refresh, false):
            controller.refreshFailed();
          case (RunSide.load, true):
            controller.loadComplete();
          case (RunSide.load, false):
            controller.loadFailed();
        }
      }
    }
    // A bug in the callback is reported even when its run no longer decides
    // the result.
    if (error != null && error is! Exception) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'pullex',
        context: ErrorDescription(switch (run.side) {
          RunSide.refresh => 'while running PullexRefresh.onRefreshAsync',
          RunSide.load => 'while running PullexRefresh.onLoadingAsync',
        }),
      ));
    }
  }

  void _closeLeftSides() {
    final RefreshController? controller = _controller;
    if (controller == null) return;
    _open.removeWhere((RunSide side, _) => !_isBusy(controller, side));
  }

  void _rememberNotifier(Object? notifier) {
    if (notifier != null) _byNotifier[notifier] = this;
  }

  void _forgetNotifier(Object? notifier) {
    if (notifier != null && identical(_byNotifier[notifier], this)) {
      _byNotifier[notifier] = null;
    }
  }

  // The tree is locked while it unmounts, so listeners that call setState hear
  // of the idle only after the frame. The closure holds the controller alone:
  // its notifiers are read when it runs, since an owner may dispose the
  // controller in the same frame.
  static void _idleAfterFrame(RefreshController controller, RunSide side) {
    final _OpenedRuns opened = _openedOn[controller] ??= _OpenedRuns();
    final int openedThen = opened.of(side);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (opened.of(side) != openedThen || !_isBusy(controller, side)) return;
      switch (side) {
        case RunSide.refresh:
          controller.headerMode?.value = RefreshStatus.idle;
        case RunSide.load:
          controller.footerMode?.value = LoadStatus.idle;
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  static bool _isBusy(RefreshController controller, RunSide side) {
    return switch (side) {
      RunSide.refresh => controller.headerStatus == RefreshStatus.refreshing,
      RunSide.load => controller.footerStatus == LoadStatus.loading,
    };
  }
}

class _Run {
  _Run(this.side);

  final RunSide side;
}

class _OpenedRuns {
  int _refresh = 0;
  int _load = 0;

  int of(RunSide side) => switch (side) {
        RunSide.refresh => _refresh,
        RunSide.load => _load,
      };

  void add(RunSide side) {
    switch (side) {
      case RunSide.refresh:
        _refresh++;
      case RunSide.load:
        _load++;
    }
  }
}
