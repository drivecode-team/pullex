/*
    Based on original work by Jpeng (peng8350@gmail.com)
    Original repository: https://github.com/xxzj990-game/flutter_pulltorefresh

    Modified and maintained by Drivecode Team
    Modifications include bug fixes, refactoring, enhancements
    This file is part of the pullex package.
 */

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'dart:math' as math;
import 'package:pullex/pullex.dart';
import 'package:pullex/src/internal/owned_delays.dart';
import 'package:pullex/src/internal/pending_refresh.dart';
import 'package:pullex/src/internal/refresh_runs.dart';
import 'package:pullex/src/internal/semantics_scroll.dart';
import 'slivers.dart';

/// A callback that returns a `Future<void>`.
typedef VoidFutureCallBack = Future<void> Function();

/// A callback that receives a scroll offset.
typedef OffsetCallBack = void Function(double offset);

/// A generic callback that reports mode changes.
typedef ModeChangeCallBack<T> = void Function(T? mode);

/// The base class of the headers a [PullexRefresh] places before its
/// content.
///
/// Extend it together with [RefreshIndicatorState] for a header with its own
/// animations; [CustomHeader] covers headers built from the status alone.
abstract class RefreshIndicator extends StatefulWidget {
  /// How the header is placed relative to the content.
  ///
  /// Each header chooses its own default.
  final RefreshStyle? refreshStyle;

  /// The extent, in logical pixels, of the header while it floats, for
  /// example while refreshing.
  ///
  /// Except with [RefreshStyle.front], the header takes this space before the
  /// content. Each header chooses its own default.
  final double height;

  /// The vertical offset, in logical pixels, at which the header is painted.
  ///
  /// Defaults to 0.
  final double offset;

  /// How long the completed or failed status stays visible before the header
  /// springs back.
  ///
  /// [RefreshIndicatorState.endRefresh] waits for it unless a subclass
  /// overrides that method. Each header chooses its own default.
  final Duration completeDuration;

  const RefreshIndicator(
      {super.key,
      this.height = 60.0,
      this.offset = 0.0,
      this.completeDuration = const Duration(milliseconds: 500),
      this.refreshStyle = RefreshStyle.follow});
}

/// The base class of the footers a [PullexRefresh] places after its content.
///
/// Extend it together with [LoadIndicatorState] for a footer with its own
/// animations; [CustomFooter] covers footers built from the status alone.
abstract class LoadIndicator extends StatefulWidget {
  /// When the footer is shown.
  ///
  /// Defaults to [LoadStyle.showAlways].
  final LoadStyle loadStyle;

  /// The space, in logical pixels, the footer takes after the content.
  ///
  /// Each footer chooses its own default.
  final double height;

  /// Called when the user taps the footer, whatever its status.
  ///
  /// A tap starts no load by itself; call [RefreshController.requestLoading]
  /// from here. Then users who cannot drag, including screen reader users who
  /// move focus onto the footer, can load more and retry after a failed load,
  /// which scrolling alone may not allow (see
  /// [RefreshConfiguration.enableBallisticLoad] and
  /// [RefreshConfiguration.enableLoadingWhenFailed]).
  ///
  /// When it is set, screen readers present the footer as a button labelled
  /// with what the footer shows; without it the footer offers no tap action.
  /// Widgets in the footer with semantics of their own, such as buttons, stay
  /// separate items. The package adds no label of its own, so give content
  /// without text a label, for example with [Icon.semanticLabel]. The idle
  /// text of [BaseFooter], "Pull up to load more", describes a gesture rather
  /// than the tap, so pass something like `idleText: 'Tap to load more'`.
  ///
  /// In statuses where a tap should do nothing, such as [LoadStatus.noMore],
  /// rebuild the footer with `onClick: null`: a tap then does nothing, screen
  /// readers find neither a button nor a tap action, and the footer content
  /// is not re-created.
  final VoidCallback? onClick;

  const LoadIndicator(
      {super.key,
      this.onClick,
      this.loadStyle = LoadStyle.showAlways,
      this.height = 60.0});
}

/// The state of a [RefreshIndicator], which turns the scroll position and
/// the controller into the header's status.
///
/// Extend it for a header with its own animations: build the content in
/// [buildContent] and override the [RefreshProcessor] methods to follow the
/// pull and the refresh.
///
/// ```dart
/// class RunningHeaderState extends RefreshIndicatorState<RunningHeader>
///     with TickerProviderStateMixin {
///   late final AnimationController _scaleController;
///   late final AnimationController _offsetController;
///   late final Animation<Offset> _offset;
///
///   @override
///   void initState() {
///     super.initState();
///     _scaleController = AnimationController(vsync: this);
///     _offsetController = AnimationController(
///       vsync: this,
///       duration: const Duration(milliseconds: 1000),
///     );
///     _offset = Tween<Offset>(begin: Offset.zero, end: const Offset(0.6, 0.0))
///         .animate(_offsetController);
///   }
///
///   @override
///   void onOffsetChange(double offset) {
///     if (!floating) {
///       _scaleController.value = offset / 80.0;
///     }
///     super.onOffsetChange(offset);
///   }
///
///   @override
///   void resetValue() {
///     _scaleController.value = 0.0;
///     _offsetController.value = 0.0;
///   }
///
///   @override
///   void dispose() {
///     _scaleController.dispose();
///     _offsetController.dispose();
///     super.dispose();
///   }
///
///   @override
///   Future<void> endRefresh() => _offsetController.animateTo(1.0);
///
///   @override
///   Widget buildContent(BuildContext context, RefreshStatus? mode) {
///     return SlideTransition(
///       position: _offset,
///       child: ScaleTransition(
///         scale: _scaleController,
///         child: mode == RefreshStatus.idle || mode == RefreshStatus.canRefresh
///             ? Image.asset('images/custom_1.jpg')
///             : Image.asset('images/custom_2.gif'),
///       ),
///     );
///   }
/// }
/// ```
abstract class RefreshIndicatorState<T extends RefreshIndicator>
    extends State<T>
    with IndicatorStateMixin<T, RefreshStatus>, RefreshProcessor {
  // Whether a completed or failed header has lost its layout extent and is
  // springing back. Before that frame the scroll position still counts the
  // floating extent, so a positive pixels value does not mean it is hidden.
  bool _springingBack = false;

  // Whether a header that stopped floating after its result still keeps its
  // layout extent until the next layout. It is fully on screen meanwhile, even
  // at pixels 0, so only the check after that layout may end the result.
  bool _collapsePending = false;

  // Whether readyToRefresh is running for a pull that has not reached
  // refreshing yet. The header floats meanwhile, so offsets change no status:
  // the next status is that refreshing, which does not run readyToRefresh
  // again, or a result or request that arrived first and cancels it.
  bool _readyToRefreshRunning = false;

  // Identifies the completed or failed status shown now, null in any other
  // status and once a pull starts a refresh over the result. A second equal
  // result gets its own object, so the end of the first one does not cut it
  // short.
  Object? _shownResult;

  @override
  void initState() {
    super.initState();
    // The mixin has already reset a re-created header to idle, so a status
    // still refreshing here is the controller's initialRefreshStatus: show the
    // header without calling onRefresh.
    if (PullexRefresh.of(context)?.controller.headerStatus !=
        RefreshStatus.refreshing) {
      return;
    }
    floating = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // An earlier post-frame callback may already have ended the refresh;
      // reporting refreshing then would undo the header's completion.
      if (!mounted || mode != RefreshStatus.refreshing) return;
      onModeChange(RefreshStatus.refreshing);
      update();
    });
  }

  bool _inVisual() {
    return _position!.pixels < 0.0;
  }

  @override
  double _calculateScrollOffset() {
    return (floating
            ? (mode == RefreshStatus.twoLeveling ||
                    mode == RefreshStatus.twoLevelOpening ||
                    mode == RefreshStatus.twoLevelClosing
                ? refresherState!.viewportExtent
                : widget.height)
            : 0.0) -
        (_position?.pixels as num);
  }

  @override
  void _handleOffsetChange() {
    super._handleOffsetChange();
    if (!mounted) return;
    final double overscrollPast = _calculateScrollOffset();
    // A fast scroll into the content can skip the frame at exactly 0.0 that
    // ends the completed or failed status in _dispatchModeByOffset.
    if (_springingBack && !floating && overscrollPast < 0.0 && _isSettling) {
      mode = RefreshStatus.idle;
    }
    onOffsetChange(overscrollPast);
  }

  // After completed or failed the header springs back while still visible;
  // only hiding it fully, or pulling past the trigger again, ends that status.
  bool get _isSettling =>
      mode == RefreshStatus.completed || mode == RefreshStatus.failed;

  // A spring-back away from the header, not a fling towards it that a
  // canRefresh left over from an earlier drag would turn into a refresh.
  bool get _isReleasedToRefresh =>
      mode == RefreshStatus.canRefresh &&
      activity is BallisticScrollActivity &&
      activity!.velocity >= 0.0;

  @override
  void _dispatchModeByOffset(double offset) {
    if (mode == RefreshStatus.twoLeveling) {
      if (_position!.pixels > configuration!.closeTwoLevelDistance &&
          activity is BallisticScrollActivity) {
        refresher!.controller.twoLevelComplete();
        return;
      }
    }
    if (RefreshStatus.twoLevelOpening == mode ||
        mode == RefreshStatus.twoLevelClosing) {
      return;
    }
    if (floating) return;
    // Whatever the activity, a header back at rest is idle, which also gives
    // back the drag a completed refresh may have locked. A released pull that
    // can refresh is the exception: after a long frame the spring-back can
    // reach rest before the header hears of the release. So is a result whose
    // header has not collapsed yet: the check after that layout ends it.
    if (offset == 0.0 &&
        !_isReleasedToRefresh &&
        !(_collapsePending && _isSettling)) {
      mode = RefreshStatus.idle;
    }

    // Pulling a front-style header at the top must not leave the Scrollable
    // ignoring pointers.
    if (_position!.extentBefore == 0.0 &&
        widget.refreshStyle == RefreshStyle.front) {
      _position!.context.setIgnorePointer(false);
    }
    if (SemanticsScroll.isRunning(refresherState)) return;
    // Devices report velocities differently and animateTo(0.0) does not
    // always end at zero velocity, so the activity type tells a drag or an
    // animation apart. A fling counts only with enableBallisticRefresh and
    // only toward the header (negative velocity).
    if ((configuration!.enableBallisticRefresh && activity!.velocity < 0.0) ||
        activity is DragScrollActivity ||
        activity is DrivenScrollActivity) {
      // Each drag frame sets one status: going through canRefresh on the way
      // to canTwoLevel would notify both on every frame.
      if (refresher!.enableTwoLevel &&
          offset >= configuration!.twiceTriggerDistance) {
        mode = RefreshStatus.canTwoLevel;
      } else if (refresher!.enablePullDown &&
          offset >= configuration!.headerTriggerDistance) {
        if (!configuration!.skipCanRefresh) {
          mode = RefreshStatus.canRefresh;
        } else {
          _readyThenRefresh();
        }
      } else if ((refresher!.enablePullDown || refresher!.enableTwoLevel) &&
          !_isSettling) {
        mode = RefreshStatus.idle;
      }
    } else if (activity is BallisticScrollActivity) {
      if (RefreshStatus.canRefresh == mode) {
        _restartSpringBackFromRest();
        _readyThenRefresh();
      }
      if (mode == RefreshStatus.canTwoLevel) {
        floating = true;
        update();
        if (!mounted) return;

        mode = RefreshStatus.twoLevelOpening;
      }
    }
  }

  // The layout extent a floating header takes corrects the scroll offset,
  // and that correction restarts the spring-back with its current velocity.
  // That velocity was gained on a longer way back to the edge, so it can carry
  // the list past the edge and the refreshing header partly or fully out of
  // view. The spring-back then restarts from rest.
  void _restartSpringBackFromRest() {
    final ScrollPosition? position = _position;
    // ScrollPosition offers no public way to restart a running spring-back.
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    final ScrollActivity? current = position?.activity;
    if (position == null ||
        widget.refreshStyle == RefreshStyle.front ||
        current is! BallisticScrollActivity) {
      return;
    }
    final double correctedPixels = position.pixels + widget.height;
    if (correctedPixels >= position.minScrollExtent) {
      // Nothing paints this offset: the header takes its extent in this
      // frame's layout, which corrects the offset to minScrollExtent.
      position.correctPixels(position.minScrollExtent - widget.height);
    } else if (!_passesEdge(position, correctedPixels, current.velocity)) {
      return;
    }
    current.delegate.goBallistic(0.0);
  }

  // Whether a spring-back from [pixels] at [velocity] would pass the leading
  // edge. Only the physics can tell: their spring depends on the app and on
  // the Flutter version.
  static bool _passesEdge(
    ScrollPosition position,
    double pixels,
    double velocity,
  ) {
    final double currentPixels = position.pixels;
    final Simulation? springBack;
    // Physics may cast the metrics to a ScrollPosition, so they get the
    // position itself. correctPixels tells no listener of the detour.
    position.correctPixels(pixels);
    try {
      springBack =
          position.physics.createBallisticSimulation(position, velocity);
    } finally {
      position.correctPixels(currentPixels);
    }
    if (springBack == null) return false;
    // An overshoot starts early, while the list is still fast, but can be
    // shorter than a 60 Hz frame and still show on a faster screen.
    for (int i = 1; i <= 240; i++) {
      if (springBack.x(i / 240) > position.minScrollExtent) return true;
    }
    return false;
  }

  void _readyThenRefresh() {
    floating = true;
    update();
    _readyToRefreshRunning = true;
    // With skipCanRefresh a pull goes from a result straight to refreshing, so
    // no canRefresh has reset what endRefresh animated.
    if (_shownResult != null) {
      _shownResult = null;
      resetValue();
    }
    readyToRefresh().then((_) {
      if (!mounted || !_readyToRefreshRunning) return;
      mode = RefreshStatus.refreshing;
    });
  }

  @override
  void _handleModeChange() {
    if (!mounted) {
      return;
    }
    update();
    final bool readyToRefreshRan = _readyToRefreshRunning;
    _readyToRefreshRunning = false;
    final bool resultWasShown = _shownResult != null;
    _shownResult = null;
    if (mode == RefreshStatus.idle || mode == RefreshStatus.canRefresh) {
      floating = false;

      resetValue();

      if (mode == RefreshStatus.idle) refresherState!.setCanDrag(true);
    }
    if (mode == RefreshStatus.completed || mode == RefreshStatus.failed) {
      _springingBack = false;
      final Object result = _shownResult = Object();
      endRefresh().then((_) => _collapseAfter(result));
    } else if (mode == RefreshStatus.refreshing) {
      floating = true;
      // No idle in between has reset what endRefresh animated.
      if (resultWasShown) resetValue();
      if (!readyToRefreshRan) readyToRefresh();
      if (configuration!.enableRefreshVibrate) {
        HapticFeedback.vibrate();
      }
      RefreshRuns.runCallback(refresherState, refresher, RunSide.refresh);
    } else if (mode == RefreshStatus.twoLevelOpening) {
      floating = true;
      refresherState!.setCanDrag(false);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        activity!.resetActivity();
        _reportTwoLevelingAfter(_position!.animateTo(0.0,
            duration: const Duration(milliseconds: 500), curve: Curves.linear));
        if (refresher!.onTwoLevel != null) refresher!.onTwoLevel!(true);
      });
    } else if (mode == RefreshStatus.twoLevelClosing) {
      floating = false;
      refresherState!.setCanDrag(false);
      update();
      if (refresher!.onTwoLevel != null) refresher!.onTwoLevel!(false);
    } else if (mode == RefreshStatus.twoLeveling) {
      refresherState!.setCanDrag(configuration!.enableScrollWhenTwoLevel);
    }
    onModeChange(mode);
  }

  void _collapseAfter(Object result) {
    if (!mounted || _isReplaced(result)) return;
    // The header floats for a request still scrolling to it. That request can
    // also end without a refresh, so the collapse is delayed, not dropped.
    final PendingRefresh? request = PendingRefresh.of(refresherState);
    if (request != null) {
      request.ended.then((_) => _collapseAfter(result));
      return;
    }
    floating = false;
    _collapsePending = true;
    if (_isSettling) {
      refresherState!
          .setCanDrag(configuration!.enableScrollWhenRefreshCompleted);
    }
    update();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _collapsePending = false;
      if (!mounted || _isReplaced(result)) return;
      // A request made in this frame has set the header floating again. The
      // field is read because a subclass may override the getter.
      if (_floating) {
        _collapseAfter(result);
        return;
      }
      _springBackOrIdle();
    });
  }

  // refreshing is checked too because requestRefresh with needCallback false
  // sets it without a notification. Any other status still collapses: after a
  // controller swap the header is idle but floats for the old result.
  bool _isReplaced(Object result) =>
      !identical(result, _shownResult) || mode == RefreshStatus.refreshing;

  // A header scrolled out of view during the refresh does not spring back, so
  // no offset change would end the completed or failed status, and a
  // front-style header dragged while refreshing has to be reset.
  void _springBackOrIdle() {
    if (widget.refreshStyle == RefreshStyle.front) {
      if (_inVisual()) {
        _position!.jumpTo(0.0);
      }
      mode = RefreshStatus.idle;
    } else if (!_inVisual()) {
      mode = RefreshStatus.idle;
    } else {
      _springingBack = true;
      activity!.delegate.goBallistic(0.0);
    }
  }

  // RefreshController.requestTwoLevel scrolls too and replaces the scroll
  // started here (or the other way round), so twoLeveling waits for the
  // scroll that runs last.
  void _reportTwoLevelingAfter(Future<void> scroll) {
    scroll.whenComplete(() {
      if (!mounted || mode != RefreshStatus.twoLevelOpening) return;
      // Only the current activity tells whether another scroll replaced this
      // one; ScrollPosition offers no public way to wait for it.
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      final ScrollActivity? current = _position?.activity;
      if (current is DrivenScrollActivity) {
        _reportTwoLevelingAfter(current.done);
      } else {
        mode = RefreshStatus.twoLeveling;
      }
    });
  }

  @override
  Future<void> readyToRefresh() {
    return Future.value();
  }

  /// Waits for [RefreshIndicator.completeDuration] so the completed or failed
  /// status stays visible before the header springs back.
  ///
  /// The returned future also completes as soon as the header is disposed,
  /// so check [mounted] after awaiting it.
  @override
  Future<void> endRefresh() {
    return OwnedDelays.waitAtMost(this, widget.completeDuration);
  }

  /// Whether [buildContent] is turned upside down when the scroll view grows
  /// upward ([AxisDirection.up]).
  ///
  /// Returns true; headers that lay out that direction themselves return
  /// false.
  bool needReverseAll() {
    return true;
  }

  @override
  void resetValue() {}

  @override
  Widget build(BuildContext context) {
    return SliverRefresh(
        paintOffsetY: widget.offset,
        child: RotatedBox(
          child: buildContent(context, mode),
          quarterTurns: needReverseAll() &&
                  Scrollable.of(context).axisDirection == AxisDirection.up
              ? 10
              : 0,
        ),
        floating: floating,
        refreshIndicatorLayoutExtent: mode == RefreshStatus.twoLeveling ||
                mode == RefreshStatus.twoLevelOpening ||
                mode == RefreshStatus.twoLevelClosing
            ? refresherState!.viewportExtent
            : widget.height,
        refreshStyle: widget.refreshStyle);
  }
}

/// The state of a [LoadIndicator], which turns the scroll position and the
/// controller into the footer's status.
///
/// Extend it for a footer with its own animations: build the content in
/// [buildContent] and override the [LoadingProcessor] methods to follow the
/// scroll and the load.
abstract class LoadIndicatorState<T extends LoadIndicator> extends State<T>
    with IndicatorStateMixin<T, LoadStatus>, LoadingProcessor {
  // Whether the footer is laid out with no extent along the scroll axis
  // because the content does not fill the viewport and hideFooterWhenNotFull
  // is set.
  bool _isHide = false;
  bool _enableLoading = false;
  LoadStatus? _lastMode = LoadStatus.idle;

  // Whether readyToLoad has run for the current load: loading that follows a
  // gesture does not run it again, loading set by the controller does.
  bool _readyToLoadRan = false;

  // Whether a screen reader focuses the footer. The footer then stays in the
  // semantics tree after a load moves it out of the cache area, where it
  // would otherwise be removed and lose the focus.
  bool _hasAccessibilityFocus = false;

  @override
  double _calculateScrollOffset() {
    final double overScrollPastEnd =
        math.max(_position!.pixels - _position!.maxScrollExtent, 0.0);
    return overScrollPastEnd;
  }

  /// Makes the footer float, runs [readyToLoad] and then sets the status to
  /// [LoadStatus.loading].
  void enterLoading() {
    setState(() {
      floating = true;
    });
    _enableLoading = false;
    _readyToLoadRan = true;
    readyToLoad().then((_) {
      if (!mounted) {
        return;
      }
      mode = LoadStatus.loading;
    });
  }

  /// Waits for a zero-length timer before a floating footer stops floating.
  ///
  /// The returned future also completes as soon as the footer is disposed,
  /// so check [mounted] after awaiting it.
  @override
  Future endLoading() {
    return OwnedDelays.waitAtMost(this, Duration.zero);
  }

  /// Stops a floating footer from floating once [endLoading] completes, and
  /// springs the content back if it is scrolled past its end.
  void finishLoading() {
    if (!floating) {
      return;
    }
    // A subclass may call this during a load, which then does collapse.
    final bool endsLoad = mode != LoadStatus.loading;
    endLoading().then((_) {
      // The footer floats for a load started since then, whose own end
      // collapses it.
      if (!mounted || (endsLoad && mode == LoadStatus.loading)) {
        return;
      }

      // The correction makes the next layout apply the new extent to the
      // running activity, so the footer springs back when it stops floating
      // instead of disappearing at once.
      if (mounted) Scrollable.of(context).position.correctBy(0.00001);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _position?.outOfRange == true) {
          activity!.delegate.goBallistic(0);
        }
      });
      setState(() {
        floating = false;
      });
    });
  }

  bool _checkIfCanLoading() {
    if (_position!.maxScrollExtent - _position!.pixels <=
            configuration!.footerTriggerDistance &&
        _position!.extentBefore > 2.0 &&
        _enableLoading) {
      if (!configuration!.enableLoadingWhenFailed &&
          mode == LoadStatus.failed) {
        return false;
      }
      if (!configuration!.enableLoadingWhenNoData &&
          mode == LoadStatus.noMore) {
        return false;
      }
      if (mode != LoadStatus.canLoading &&
          _position!.userScrollDirection == ScrollDirection.forward) {
        return false;
      }
      return true;
    }
    return false;
  }

  @override
  void _handleModeChange() {
    if (!mounted) return;
    // A hidden footer only takes the new status, so that noMore can show it
    // again; it neither loads nor moves the list. The exception is a load it
    // floats for, such as one RefreshController.requestLoading starts: that
    // load calls onLoading, and its end stops the floating.
    if (_isHide && !floating) {
      update();
      _rememberStableMode();
      onModeChange(mode);
      return;
    }

    update();
    if (mode == LoadStatus.idle || mode == LoadStatus.canLoading) {
      resetValue();
    }
    if (mode == LoadStatus.idle ||
        mode == LoadStatus.failed ||
        mode == LoadStatus.noMore) {
      _readyToLoadRan = false;
      // A load that ends quickly leaves a slow bounce running, which is
      // stopped here (upstream flutter_pulltorefresh issues #208, #265 and
      // #292). Only the running activity knows the scroll velocity.
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      if (_position!.activity!.velocity < 0 &&
          _lastMode == LoadStatus.loading &&
          !_position!.outOfRange &&
          _position is ScrollActivityDelegate) {
        _position!.beginActivity(
            IdleScrollActivity(_position as ScrollActivityDelegate));
      }

      finishLoading();
    }
    if (mode == LoadStatus.loading) {
      if (!floating) {
        enterLoading();
      } else if (!_readyToLoadRan) {
        // RefreshController.requestLoading makes the footer float itself.
        readyToLoad();
      }
      if (configuration!.enableLoadMoreVibrate) {
        HapticFeedback.vibrate();
      }
      RefreshRuns.runCallback(refresherState, refresher, RunSide.load);
      if (widget.loadStyle == LoadStyle.showWhenLoading) {
        floating = true;
      }
    } else {
      if (activity is! DragScrollActivity) _enableLoading = false;
    }
    _rememberStableMode();
    onModeChange(mode);
  }

  @override
  void _dispatchModeByOffset(double offset) {
    if (!mounted || _isHide || LoadStatus.loading == mode || floating) {
      return;
    }
    if (activity is DragScrollActivity) {
      if (_checkIfCanLoading()) {
        mode = LoadStatus.canLoading;
      } else {
        mode = _lastMode;
      }
    }
    if (activity is BallisticScrollActivity) {
      if (configuration!.enableBallisticLoad) {
        if (_checkIfCanLoading()) enterLoading();
      } else if (mode == LoadStatus.canLoading) {
        enterLoading();
      }
    }
  }

  @override
  void _handleOffsetChange() {
    if (_isHide) {
      return;
    }
    super._handleOffsetChange();
    final double overscrollPast = _calculateScrollOffset();
    onOffsetChange(overscrollPast);
  }

  void _listenScrollEnd() {
    if (!_position!.isScrollingNotifier.value) {
      // A scroll arms loading for its own end only. Left armed, a later scroll
      // end the user never caused would start a load. A scroll that a layout
      // ends (a header that starts floating moves the offset near the end) has
      // not been scrolled there either, and loading would rebuild mid-layout.
      if (_isHide ||
          mode == LoadStatus.loading ||
          mode == LoadStatus.noMore ||
          SchedulerBinding.instance.schedulerPhase ==
              SchedulerPhase.persistentCallbacks) {
        _enableLoading = false;
        return;
      }

      if (_checkIfCanLoading()) {
        if (activity is IdleScrollActivity) {
          if ((configuration!.enableBallisticLoad) ||
              ((!configuration!.enableBallisticLoad) &&
                  mode == LoadStatus.canLoading)) {
            enterLoading();
          }
        }
      }
      _enableLoading = false;
    } else {
      // The scroll of RefreshController.requestLoading starts with the footer
      // already floating; the request, not the scroll end, decides whether
      // to load.
      if (activity is DragScrollActivity ||
          (activity is DrivenScrollActivity && !floating)) {
        _enableLoading = true;
      }
    }
  }

  @override
  void _onPositionUpdated(ScrollPosition newPosition) {
    _position?.isScrollingNotifier.removeListener(_listenScrollEnd);
    newPosition.isScrollingNotifier.addListener(_listenScrollEnd);
    super._onPositionUpdated(newPosition);
  }

  @override
  void initState() {
    super.initState();
    SemanticsBinding.instance
        .addSemanticsEnabledListener(_handleSemanticsEnabledChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _rememberStableMode();
  }

  // canLoading is transient: dragging away from the end before the release
  // returns to the status the footer had before it.
  void _rememberStableMode() {
    if (mode != LoadStatus.canLoading) _lastMode = mode;
  }

  @override
  void dispose() {
    _position?.isScrollingNotifier.removeListener(_listenScrollEnd);
    SemanticsBinding.instance
        .removeSemanticsEnabledListener(_handleSemanticsEnabledChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SliverLoading(
        hideWhenNotFull: configuration!.hideFooterWhenNotFull,
        floating: widget.loadStyle == LoadStyle.showAlways
            ? true
            : widget.loadStyle == LoadStyle.hideAlways
                ? false
                : floating,
        shouldFollowContent:
            configuration!.shouldFooterFollowWhenNotFull != null
                ? configuration!.shouldFooterFollowWhenNotFull!(mode)
                : mode == LoadStatus.noMore,
        layoutExtent: widget.height,
        mode: mode,
        keepSemantics: _hasAccessibilityFocus,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double mainAxisExtent = switch (_position!.axis) {
              Axis.vertical => constraints.maxHeight,
              Axis.horizontal => constraints.maxWidth,
            };
            _isHide = mainAxisExtent == 0.0;
            if (constraints.biggest.isEmpty) _forgetAccessibilityFocus();
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              // Screen readers get the tap from the Semantics below, and only
              // when there is an onClick to run. Toggling
              // excludeFromSemantics instead would re-create the content
              // whenever onClick appears or goes.
              excludeFromSemantics: true,
              onTap: () {
                if (widget.onClick != null) {
                  widget.onClick!();
                }
              },
              // One node whatever the content holds (a spinner and a text, or
              // several texts), so the footer takes the one place the
              // refresher keeps for it in the item count of the scroll view.
              // Nested buttons stay separate nodes inside it.
              child: Semantics(
                container: true,
                button: widget.onClick != null ? true : null,
                onTap: widget.onClick != null ? _handleSemanticsTap : null,
                // Focus callbacks make a node a focus stop, and a footer
                // without onClick may have no label to read. A focused footer
                // keeps the lose callback after onClick goes, or it would
                // never hear that the focus moved on.
                onDidGainAccessibilityFocus: widget.onClick != null
                    ? _handleAccessibilityFocusGained
                    : null,
                onDidLoseAccessibilityFocus:
                    widget.onClick != null || _hasAccessibilityFocus
                        ? _handleAccessibilityFocusLost
                        : null,
                child: buildContent(context, mode),
              ),
            );
          },
        ));
  }

  void _handleSemanticsTap() => widget.onClick?.call();

  void _handleAccessibilityFocusGained() => _setAccessibilityFocus(true);

  void _handleAccessibilityFocusLost() => _setAccessibilityFocus(false);

  void _setAccessibilityFocus(bool hasFocus) {
    if (!mounted || hasFocus == _hasAccessibilityFocus) return;
    setState(() => _hasAccessibilityFocus = hasFocus);
  }

  void _handleSemanticsEnabledChanged() {
    if (!SemanticsBinding.instance.semanticsEnabled) {
      _forgetAccessibilityFocus();
    }
  }

  // A hidden footer leaves the semantics tree and, with semantics off, no
  // screen reader is left; either way no focus loss is reported, so the flag
  // is cleared here. Hiding is found during layout, where setState is not
  // allowed, so that case waits for the end of the frame.
  void _forgetAccessibilityFocus() {
    if (!_hasAccessibilityFocus) return;
    final SchedulerBinding scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase != SchedulerPhase.persistentCallbacks) {
      _setAccessibilityFocus(false);
      return;
    }
    scheduler.addPostFrameCallback((_) => _setAccessibilityFocus(false));
  }
}

/// The behavior [RefreshIndicatorState] and [LoadIndicatorState] share:
/// following the scroll position and the controller's status, and stopping
/// on dispose.
mixin IndicatorStateMixin<T extends StatefulWidget, V> on State<T> {
  // Controllers that already had a header. A header mounting for such a
  // controller is re-created (TabBarView, re-key) and starts idle; the first
  // header keeps the controller's initialRefreshStatus.
  static final Expando<bool> _controllersWithHeader = Expando<bool>();

  /// The nearest [PullexRefresh] above the indicator, as of its latest build.
  ///
  /// It is read from [refresherState] on every access, so callbacks and flags
  /// passed in a rebuild apply even when the indicator itself is not rebuilt,
  /// as with the default header and footer or a `const` one. A value assigned
  /// here is returned instead until the indicator's dependencies or widget
  /// change.
  PullexRefresh? get refresher => _assignedRefresher ?? refresherState?.widget;

  set refresher(PullexRefresh? refresher) => _assignedRefresher = refresher;

  PullexRefresh? _assignedRefresher;

  /// The nearest [RefreshConfiguration] above the indicator.
  RefreshConfiguration? configuration;

  /// The state of [refresher].
  PullexRefreshState? refresherState;

  bool _floating = false;

  set floating(bool floating) => _floating = floating;

  /// Whether the indicator takes its layout extent, for example while
  /// refreshing or loading.
  ///
  /// Setting it does not rebuild the indicator; call [update] for that.
  bool get floating => _floating;

  // A controller disposed while its refresher stays mounted drops its
  // notifiers; the status is then no longer reported to the one this state
  // still holds.
  set mode(V? mode) {
    final RefreshController? owner = _modeOwner;
    final Object? current =
        V == RefreshStatus ? owner?.headerMode : owner?.footerMode;
    if (!identical(current, _mode)) return;
    _mode?.value = mode;
  }

  /// The status of the indicator, kept in the controller's
  /// [RefreshController.headerMode] or [RefreshController.footerMode].
  ///
  /// Setting it to a new status notifies the controller's listeners.
  V? get mode => _mode?.value;

  RefreshNotifier<V?>? _mode;

  RefreshController? _modeOwner;

  // The status machines tell drags, flings and animateTo apart by the running
  // activity, which ScrollPosition exposes only to its subclasses.
  // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
  ScrollActivity? get activity => _position!.activity;

  // The offset comes from the ScrollPosition: a ScrollController of the
  // indicator's own would be attached to a second scroll view.
  ScrollPosition? _position;

  /// Rebuilds the indicator if it is still mounted.
  void update() {
    if (mounted) setState(() {});
  }

  void _handleOffsetChange() {
    if (!mounted) {
      return;
    }
    final double overscrollPast = _calculateScrollOffset();
    if (overscrollPast < 0.0) {
      return;
    }
    _dispatchModeByOffset(overscrollPast);
  }

  /// Stops following the scroll position and the controller's status.
  void disposeListener() {
    _mode?.removeListener(_handleModeChange);
    _position?.removeListener(_handleOffsetChange);
    _position = null;
    _mode = null;
  }

  void _updateListener() {
    configuration = RefreshConfiguration.of(context);
    refresherState = PullexRefresh.ofState(context);
    // States that override refresher still receive every update, as in 1.0.
    refresher = PullexRefresh.of(context);
    _assignedRefresher = null;
    if (V == RefreshStatus) {
      _controllersWithHeader[refresher!.controller] = true;
    }
    RefreshNotifier<V>? newMode = V == RefreshStatus
        ? refresher!.controller.headerMode as RefreshNotifier<V>?
        : refresher!.controller.footerMode as RefreshNotifier<V>?;
    final ScrollPosition newPosition = Scrollable.of(context).position;
    if (newMode != _mode) {
      _mode?.removeListener(_handleModeChange);
      _mode = newMode;
      _modeOwner = refresher!.controller;
      _mode?.addListener(_handleModeChange);
    }
    if (newPosition != _position) {
      _position?.removeListener(_handleOffsetChange);
      _onPositionUpdated(newPosition);
      _position = newPosition;
      _position?.addListener(_handleOffsetChange);
    }
  }

  @override
  void initState() {
    final RefreshController? controller = PullexRefresh.of(context)?.controller;
    final RefreshNotifier<RefreshStatus>? headerMode = controller?.headerMode;
    if (V == RefreshStatus &&
        controller != null &&
        headerMode != null &&
        _controllersWithHeader[controller] == true &&
        headerMode.value != RefreshStatus.idle) {
      // The header is being built, so listeners that call setState on an
      // ancestor hear of the reset after the frame.
      headerMode.setValueWithNoNotify(RefreshStatus.idle);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            identical(controller.headerMode, headerMode) &&
            headerMode.value == RefreshStatus.idle) {
          // The value was set without a notification, so assigning it again
          // would not notify either.
          // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
          headerMode.notifyListeners();
        }
      });
    }
    super.initState();
  }

  @override
  void dispose() {
    RefreshRuns.maybeOf(refresherState)
        ?.unmountSide(V == RefreshStatus ? RunSide.refresh : RunSide.load);
    OwnedDelays.cancel(this);
    disposeListener();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    _updateListener();
    super.didChangeDependencies();
  }

  @override
  void didUpdateWidget(T oldWidget) {
    _updateListener();
    super.didUpdateWidget(oldWidget);
  }

  void _onPositionUpdated(ScrollPosition newPosition) {
    refresher!.controller.onPositionUpdated(newPosition);
  }

  void _handleModeChange();

  double _calculateScrollOffset();

  void _dispatchModeByOffset(double offset);

  Widget buildContent(BuildContext context, V? mode);
}

/// The hooks through which a header follows the pull and the refresh.
///
/// [RefreshIndicatorState] mixes it in, and [HeaderLinkProxy] forwards these
/// calls to the [State] of the header it links to, which mixes it in too.
abstract mixin class RefreshProcessor {
  /// Called on every scroll update with how far, in logical pixels, the
  /// header is pulled into view.
  ///
  /// The value is negative once the content is scrolled past the header.
  void onOffsetChange(double offset) {}

  /// Called with the new status whenever the header status changes.
  void onModeChange(RefreshStatus? mode) {}

  /// Called when the header is about to refresh.
  ///
  /// After a pull, the status becomes [RefreshStatus.refreshing] and
  /// [PullexRefresh.onRefresh] or [PullexRefresh.onRefreshAsync] is called
  /// once the returned future completes.
  /// A refresh started by [RefreshController.requestRefresh] does not wait
  /// for it. The default completes at once.
  Future readyToRefresh() {
    return Future.value();
  }

  /// Called when the refresh completes or fails; the header springs back once
  /// the returned future completes.
  ///
  /// The default completes at once; [RefreshIndicatorState] waits for
  /// [RefreshIndicator.completeDuration] instead.
  Future endRefresh() {
    return Future.value();
  }

  /// Resets the values the header's animations use.
  ///
  /// Called whenever the status becomes [RefreshStatus.idle] or
  /// [RefreshStatus.canRefresh]. Also called before [readyToRefresh] when a
  /// new refresh starts while a completed or failed result is still shown,
  /// except for `requestRefresh(needCallback: false)`.
  void resetValue() {}
}

/// The hooks through which a footer follows the scroll and the load.
///
/// [LoadIndicatorState] mixes it in, and [FooterLinkProxy] forwards these
/// calls to the [State] of the footer it links to, which mixes it in too.
abstract mixin class LoadingProcessor {
  /// Called on every scroll update with how far, in logical pixels, the
  /// content is scrolled past its end.
  ///
  /// Not called while the footer is hidden because the content does not fill
  /// the viewport.
  void onOffsetChange(double offset) {}

  /// Called with the new status whenever the footer status changes, also
  /// while the footer is hidden because the content does not fill the
  /// viewport.
  void onModeChange(LoadStatus? mode) {}

  /// Called when the footer is about to load.
  ///
  /// After a scroll to the end, the status becomes [LoadStatus.loading] and
  /// [PullexRefresh.onLoading] or [PullexRefresh.onLoadingAsync] is called
  /// once the returned future completes.
  /// A load started by [RefreshController.requestLoading] does not wait for
  /// it. The default completes at once.
  Future readyToLoad() {
    return Future.value();
  }

  /// Called when a load ends; a floating footer stops floating once the
  /// returned future completes.
  ///
  /// The default completes at once.
  Future endLoading() {
    return Future.value();
  }

  /// Resets the values the footer's animations use.
  ///
  /// Called whenever the status becomes [LoadStatus.idle] or
  /// [LoadStatus.canLoading], except while the footer is hidden because the
  /// content does not fill the viewport.
  void resetValue() {}
}
