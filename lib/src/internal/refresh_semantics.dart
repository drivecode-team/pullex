/*
    Based on original work by Jpeng (peng8350@gmail.com)
    Original repository: https://github.com/xxzj990-game/flutter_pulltorefresh

    Modified and maintained by Drivecode Team
    Modifications include bug fixes, refactoring, enhancements
    This file is part of the pullex package.
 */

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:pullex/pullex.dart';
import 'package:pullex/src/internal/semantics_labels.dart';

// Both nodes cover the same rect, so geometric sorting reads node S first in
// left-to-right apps only. Keys named `pullex` are compared with each other
// only and leave the app's own sort keys alone.
const OrdinalSortKey _statusSortKey = OrdinalSortKey(0, name: 'pullex');
const OrdinalSortKey _actionSortKey = OrdinalSortKey(1, name: 'pullex');

// A result left on node S would be read again whenever the screen reader
// passes over it, long after it stopped being news.
const Duration _resultHold = Duration(milliseconds: 2000);

// A screen reader focusing node S keeps a result there until the focus moves
// on. Android reports no focus loss when the node goes away with its route,
// so the result is cleared at this age at the latest.
const Duration _focusedResultHold = Duration(milliseconds: 10000);

/// The screen reader layer of [PullexRefresh]: the "Refresh" action node A
/// and the live region status node S.
///
/// Node S is the bottom child of a [Stack] that fills the body, so it never
/// takes touches or explore-by-touch focus from the list above it. Both nodes
/// are always in the widget tree and switch on through their properties only,
/// so toggling a flag never rebuilds the scroll view. An inactive node adds
/// nothing to the semantics tree, not even an empty node.
///
/// While node S is active without node A in a right-to-left app, the wrapper
/// of node A stays a node as an anchor: no label and no actions, so no focus
/// stop, but it carries the sort key that keeps node S read just before the
/// list. Sort keys order only siblings with keys of one kind and name, so
/// without the anchor node S would sort against the unkeyed scroll node and
/// be read after the last row.
class RefreshSemantics extends StatefulWidget {
  /// Creates the semantics layer for the body [child] of a refresher driven
  /// by [controller].
  const RefreshSemantics({
    super.key,
    required this.controller,
    required this.enablePullDown,
    required this.enablePullUp,
    required this.enableTwoLevel,
    required this.enableRefreshAction,
    required this.enableAnnouncements,
    required this.refreshActionLabel,
    required this.child,
  });

  /// The controller of the refresher.
  final RefreshController controller;

  /// The refresher's [PullexRefresh.enablePullDown]; node A needs it.
  final bool enablePullDown;

  /// The refresher's [PullexRefresh.enablePullUp]; footer events are
  /// announced only with it.
  final bool enablePullUp;

  /// The refresher's [PullexRefresh.enableTwoLevel], which keeps the header
  /// in the tree without pull-down.
  final bool enableTwoLevel;

  /// The [RefreshConfiguration.enableSemanticsRefreshAction] in effect, false
  /// for a refresher without a refresh callback.
  final bool enableRefreshAction;

  /// The [RefreshConfiguration.enableSemanticsAnnouncements] in effect.
  final bool enableAnnouncements;

  /// The refresher's [PullexRefresh.semanticsRefreshActionLabel].
  final String? refreshActionLabel;

  /// The body of the refresher.
  final Widget child;

  /// Whether the current platform runs custom semantics actions: Android and
  /// iOS apps only.
  ///
  /// The web engine drops custom actions, the macOS and Windows embedders do
  /// not forward them to the framework, and on Linux invoking one throws.
  /// [defaultTargetPlatform] keeps `TargetPlatformVariant` working; [kIsWeb]
  /// is checked too because mobile web reports android.
  static bool platformSupportsRefreshAction() =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Whether the current platform passes live regions to screen readers:
  /// Android, iOS and web apps.
  ///
  /// The desktop embedders of the Flutter engine turn neither the live region
  /// flag nor its label changes into platform events, so node S would be
  /// static text that never speaks.
  static bool platformSupportsAnnouncements() =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  @override
  State<RefreshSemantics> createState() => _RefreshSemanticsState();
}

enum _StatusOwner { refresh, load }

class _RefreshSemanticsState extends State<RefreshSemantics> {
  final ValueNotifier<SemanticsText> _status =
      ValueNotifier<SemanticsText>(SemanticsText.empty);
  late RefreshSemanticsTexts _texts;
  RefreshNotifier<RefreshStatus>? _headerMode;
  RefreshNotifier<LoadStatus>? _footerMode;
  bool _isSubscribed = false;
  RefreshStatus? _lastHeaderStatus;
  LoadStatus? _lastFooterStatus;
  bool _headerWasBusy = false;
  bool _footerWasBusy = false;
  _StatusOwner? _statusOwner;
  bool _statusIsResult = false;
  int _statusEvents = 0;
  Timer? _resultTimer;
  bool _isStatusFocused = false;
  bool _clearsOnFocusLoss = false;
  SemanticsText _builtStatus = SemanticsText.empty;
  bool _refreshRequested = false;

  bool get _isActionNodeActive =>
      widget.enablePullDown &&
      widget.enableRefreshAction &&
      RefreshSemantics.platformSupportsRefreshAction();

  bool get _isStatusNodeActive =>
      widget.enableAnnouncements &&
      RefreshSemantics.platformSupportsAnnouncements();

  // Left-to-right geometric order reads node S first anyway.
  bool get _isAnchorNode =>
      !_isActionNodeActive &&
      _isStatusNodeActive &&
      _texts.appDirection == TextDirection.rtl;

  // With neither node active nothing listens to the controller, so opting
  // out leaves the behaviour of 1.0.x as well as its tree.
  bool get _needsStatuses => _isActionNodeActive || _isStatusNodeActive;

  // PullexRefreshState.build inserts the header under the same condition.
  bool get _isHeaderInTree => widget.enablePullDown || widget.enableTwoLevel;

  @override
  void initState() {
    super.initState();
    // initState runs while the refresher builds, before the indicators
    // subscribe during layout, so this layer hears each status first.
    if (_needsStatuses) {
      _subscribe(widget.controller);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _texts = RefreshSemanticsTexts.of(context);
  }

  @override
  void didUpdateWidget(RefreshSemantics oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bool isNewController =
        !identical(oldWidget.controller, widget.controller);
    // PullexRefresh has already copied the old controller's statuses into a
    // new one; subscribing reads them as the starting point, not as news.
    if (isNewController || _needsStatuses != _isSubscribed) {
      _unsubscribe();
      if (_needsStatuses) {
        _subscribe(widget.controller, keepsSeenBusy: isNewController);
      }
    } else {
      _followDetachedSides();
    }
    if (!_isStatusNodeActive) {
      _clearStatus();
    }
    // Without its indicator a side never leaves refreshing or loading, so its
    // label would stay on node S as an endless, false "Loading…".
    if ((oldWidget.enablePullDown || oldWidget.enableTwoLevel) &&
        !_isHeaderInTree) {
      _clearLabelOf(_StatusOwner.refresh);
    }
    if (oldWidget.enablePullUp && !widget.enablePullUp) {
      _clearLabelOf(_StatusOwner.load);
    }
  }

  @override
  void dispose() {
    _resultTimer?.cancel();
    _unsubscribe();
    _status.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isActionActive = _isActionNodeActive;
    final bool isActionWrapperNode = isActionActive || _isAnchorNode;
    final SemanticsText label = _texts.actionLabel(widget.refreshActionLabel);
    final bool isStatusActive = _isStatusNodeActive;
    return Stack(
      fit: StackFit.passthrough,
      // Directional defaults would need a Directionality ancestor.
      alignment: Alignment.topLeft,
      clipBehavior: Clip.none,
      children: <Widget>[
        Positioned.fill(
          child: ValueListenableBuilder<SemanticsText>(
            valueListenable: _status,
            builder:
                (BuildContext context, SemanticsText status, Widget? child) {
              // The label this frame sends to the platform, which a repeated
              // label has to differ from to be spoken.
              _builtStatus = isStatusActive ? status : SemanticsText.empty;
              // Any action would make the empty node S a focus stop.
              final bool tracksFocus = isStatusActive && status.text.isNotEmpty;
              return Semantics(
                container: isStatusActive,
                liveRegion: isStatusActive ? true : null,
                attributedLabel: isStatusActive ? status.attributed : null,
                textDirection: isStatusActive ? status.direction : null,
                sortKey: isStatusActive ? _statusSortKey : null,
                onDidGainAccessibilityFocus:
                    tracksFocus ? _handleStatusFocusGained : null,
                onDidLoseAccessibilityFocus:
                    tracksFocus ? _handleStatusFocusLost : null,
                child: child,
              );
            },
            child: const SizedBox.expand(),
          ),
        ),
        Semantics(
          container: isActionWrapperNode,
          // Keeps content of a PullexRefresh.builder that is no semantics
          // boundary, such as a title above the list, out of the label.
          explicitChildNodes: isActionWrapperNode,
          attributedLabel: isActionActive ? label.attributed : null,
          textDirection: isActionActive ? label.direction : null,
          sortKey: isActionWrapperNode ? _actionSortKey : null,
          // Without a tap action VoiceOver answers a double tap by touching
          // the centre of the node, opening whatever row happens to be there.
          onTap: isActionActive ? _handleRefreshAction : null,
          customSemanticsActions: isActionActive &&
                  widget.controller.headerStatus == RefreshStatus.idle
              ? <CustomSemanticsAction, VoidCallback>{
                  CustomSemanticsAction(label: label.text):
                      _handleRefreshAction,
                }
              : null,
          child: widget.child,
        ),
      ],
    );
  }

  // RefreshController.requestRefresh only checks for refreshing and the
  // second floor, so an action from a menu opened while idle that arrives in
  // canRefresh or completed would otherwise force a refresh.
  void _handleRefreshAction() {
    final RefreshController controller = widget.controller;
    if (_refreshRequested ||
        controller.headerStatus != RefreshStatus.idle ||
        controller.position == null) {
      return;
    }
    final Future<void>? request = controller.requestRefresh(needMove: false);
    if (request == null) {
      return;
    }
    // The header turns refreshing a microtask later; a second call before
    // then must not request again.
    _refreshRequested = true;
    unawaited(request.whenComplete(() => _refreshRequested = false));
  }

  // A side busy when the subscription starts counts as seen busy, so its
  // result is announced. A new controller takes over the old one's statuses
  // and with them what was seen of its sides.
  void _subscribe(RefreshController controller, {bool keepsSeenBusy = false}) {
    _isSubscribed = true;
    _headerMode = controller.headerMode?..addListener(_onHeaderChanged);
    _footerMode = controller.footerMode?..addListener(_onFooterChanged);
    _lastHeaderStatus = controller.headerStatus;
    _lastFooterStatus = controller.footerStatus;
    final bool isHeaderBusy =
        controller.headerStatus == RefreshStatus.refreshing;
    final bool isFooterBusy = controller.footerStatus == LoadStatus.loading;
    _headerWasBusy = isHeaderBusy || (keepsSeenBusy && _headerWasBusy);
    _footerWasBusy = isFooterBusy || (keepsSeenBusy && _footerWasBusy);
  }

  void _unsubscribe() {
    _isSubscribed = false;
    _headerMode?.removeListener(_onHeaderChanged);
    _footerMode?.removeListener(_onFooterChanged);
    _headerMode = null;
    _footerMode = null;
  }

  // RefreshController.dispose notifies nobody, so a side whose notifier the
  // controller dropped is noticed only on the next update or event.
  void _followDetachedSides() {
    final RefreshController controller = widget.controller;
    final RefreshNotifier<RefreshStatus>? headerMode = _headerMode;
    if (headerMode != null && controller.headerMode == null) {
      headerMode.removeListener(_onHeaderChanged);
      _headerMode = null;
      _lastHeaderStatus = null;
      _clearLabelOf(_StatusOwner.refresh);
    }
    final RefreshNotifier<LoadStatus>? footerMode = _footerMode;
    if (footerMode != null && controller.footerMode == null) {
      footerMode.removeListener(_onFooterChanged);
      _footerMode = null;
      _lastFooterStatus = null;
      _clearLabelOf(_StatusOwner.load);
    }
  }

  // A busy side is noted at once, even when handling its status waits for
  // the end of the frame, so a result in the same frame still finds it.
  // Only an idle that lasts until the end of its frame forgets it.
  void _onHeaderChanged() {
    final RefreshNotifier<RefreshStatus>? mode = _headerMode;
    if (mode == null) {
      return;
    }
    final RefreshStatus status = mode.value;
    if (status == RefreshStatus.refreshing) {
      _headerWasBusy = true;
    } else if (status == RefreshStatus.idle) {
      _afterFrame(() {
        if (identical(mode, _headerMode) && mode.value == RefreshStatus.idle) {
          _headerWasBusy = false;
        }
      });
    }
    _whenBuildAllows(() => _handleHeaderStatus(mode, status));
  }

  void _onFooterChanged() {
    final RefreshNotifier<LoadStatus>? mode = _footerMode;
    if (mode == null) {
      return;
    }
    final LoadStatus status = mode.value;
    if (status == LoadStatus.loading) {
      _footerWasBusy = true;
    } else if (status == LoadStatus.idle) {
      _afterFrame(() {
        if (identical(mode, _footerMode) && mode.value == LoadStatus.idle) {
          _footerWasBusy = false;
        }
      });
    }
    _whenBuildAllows(() => _handleFooterStatus(mode, status));
  }

  // The controller applies load results after the frame, one after the
  // other: `loadComplete(); loadNoData();` turns the footer idle and then
  // noMore. Running at the end of the frame, or of the next one once the
  // post-frame callbacks have started, lets that "No more data" end the load
  // seen. The frame is requested, as an idle from a timer may come with no
  // frame of its own.
  void _afterFrame(VoidCallback callback) {
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted) {
          callback();
        }
      })
      ..ensureVisualUpdate();
  }

  // A header mounted again while the controller is not idle (a tab without
  // keep-alive coming back, another header type) may write its status while
  // the refresher lays it out. Rebuilding this widget then would throw, as it
  // is no descendant of the header being built. Deferred handlers run in
  // their original order and skip a status that has changed again since.
  void _whenBuildAllows(VoidCallback handle) {
    final SchedulerBinding scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase != SchedulerPhase.persistentCallbacks) {
      handle();
      return;
    }
    scheduler.addPostFrameCallback((_) {
      if (mounted) {
        handle();
      }
    });
  }

  void _handleHeaderStatus(
    RefreshNotifier<RefreshStatus> mode,
    RefreshStatus status,
  ) {
    _followDetachedSides();
    if (!identical(mode, _headerMode) || mode.value != status) {
      return;
    }
    final RefreshStatus? previous = _lastHeaderStatus;
    _lastHeaderStatus = status;
    if (status == previous) {
      return;
    }
    if ((status == RefreshStatus.idle) != (previous == RefreshStatus.idle)) {
      // The custom action comes and goes with the idle header.
      setState(() {});
    }
    // Without a header refreshCompleted() leaves completed for good, the
    // result of a refresh nobody saw.
    if (!_isStatusNodeActive || !_isHeaderInTree) {
      return;
    }
    switch (status) {
      case RefreshStatus.refreshing:
        _announce(
          _texts.status((RefreshString strings) => strings.refreshingText),
          _StatusOwner.refresh,
        );
      // A result without a refresh seen since the last idle stays silent, as
      // in 1.0.x: refreshCompleted() after a first load, or a refresh started
      // with requestRefresh(needCallback: false).
      case RefreshStatus.completed when _headerWasBusy:
        _announce(
          _texts.status((RefreshString strings) => strings.refreshCompleteText),
          _StatusOwner.refresh,
          isResult: true,
        );
      case RefreshStatus.failed when _headerWasBusy:
        _announce(
          _texts.status((RefreshString strings) => strings.refreshFailedText),
          _StatusOwner.refresh,
          isResult: true,
        );
      case RefreshStatus.idle:
        _endProcess(_StatusOwner.refresh);
      case RefreshStatus.completed ||
            RefreshStatus.failed ||
            RefreshStatus.canRefresh ||
            RefreshStatus.canTwoLevel ||
            RefreshStatus.twoLevelOpening ||
            RefreshStatus.twoLeveling ||
            RefreshStatus.twoLevelClosing:
        break;
    }
  }

  void _handleFooterStatus(
    RefreshNotifier<LoadStatus> mode,
    LoadStatus status,
  ) {
    _followDetachedSides();
    if (!identical(mode, _footerMode) || mode.value != status) {
      return;
    }
    final LoadStatus? previous = _lastFooterStatus;
    _lastFooterStatus = status;
    if (status == previous || !widget.enablePullUp || !_isStatusNodeActive) {
      return;
    }
    switch (status) {
      case LoadStatus.loading:
        _announce(
          _texts.status((RefreshString strings) => strings.loadingText),
          _StatusOwner.load,
        );
      // As for the header: loadNoData() on a short first page stays silent.
      case LoadStatus.failed when _footerWasBusy:
        _announce(
          _texts.status((RefreshString strings) => strings.loadFailedText),
          _StatusOwner.load,
          isResult: true,
        );
      case LoadStatus.noMore when _footerWasBusy:
        _announce(
          _texts.status((RefreshString strings) => strings.noMoreText),
          _StatusOwner.load,
          isResult: true,
        );
      case LoadStatus.idle:
        _endProcess(_StatusOwner.load);
      case LoadStatus.failed || LoadStatus.noMore || LoadStatus.canLoading:
        break;
    }
  }

  // The platform gets the semantics tree once a frame and speaks a label only
  // when it differs from the last frame's. Text equal to that label, such as
  // the result of a second refresh that completed within one frame, goes on
  // the node a frame after an empty label instead, unless another event has
  // changed node S by then.
  void _announce(
    SemanticsText text,
    _StatusOwner owner, {
    bool isResult = false,
  }) {
    final int event = _startStatusEvent();
    _statusOwner = owner;
    _statusIsResult = isResult;
    if (text.text.isEmpty || text.text != _builtStatus.text) {
      _showStatus(text, isResult: isResult);
      return;
    }
    _setStatus(SemanticsText.empty);
    _afterFrame(() {
      if (event == _statusEvents) {
        _showStatus(text, isResult: isResult);
      }
    });
  }

  void _showStatus(SemanticsText text, {required bool isResult}) {
    if (isResult) {
      _resultTimer = Timer(_resultHold, _endResultHold);
    }
    _setStatus(text);
  }

  // A result stays while a screen reader reads it from node S; an ended
  // progress label is no longer true, so it is never held this way.
  void _endResultHold() {
    if (!_isStatusFocused) {
      _clearStatus();
      return;
    }
    _clearsOnFocusLoss = true;
    _resultTimer = Timer(_focusedResultHold - _resultHold, _clearStatus);
  }

  // Clears a progress label of [owner] without announcing a result, so
  // loadComplete() during a refresh leaves "Refreshing…" alone.
  void _endProcess(_StatusOwner owner) {
    if (_statusOwner == owner && !_statusIsResult) {
      _clearStatus();
    }
  }

  void _clearLabelOf(_StatusOwner owner) {
    if (_statusOwner == owner) {
      _clearStatus();
    }
  }

  void _clearStatus() {
    _startStatusEvent();
    _statusOwner = null;
    _statusIsResult = false;
    _setStatus(SemanticsText.empty);
  }

  // Every change of node S ends the hold of the label before it. Focus stays:
  // a screen reader keeps it on the node while the label changes under it.
  int _startStatusEvent() {
    _resultTimer?.cancel();
    _resultTimer = null;
    _clearsOnFocusLoss = false;
    return ++_statusEvents;
  }

  void _setStatus(SemanticsText text) {
    if (text.text.isEmpty) {
      // The empty node drops its focus callbacks, so no focus loss would
      // ever be reported for it.
      _isStatusFocused = false;
    }
    _status.value = text;
  }

  void _handleStatusFocusGained() {
    _isStatusFocused = true;
  }

  void _handleStatusFocusLost() {
    if (!mounted) {
      return;
    }
    _isStatusFocused = false;
    if (_clearsOnFocusLoss) {
      _clearStatus();
    }
  }
}
