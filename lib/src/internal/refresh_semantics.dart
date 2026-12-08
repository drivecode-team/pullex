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

/// The screen reader layer of [PullexRefresh]: the "Refresh" action node A
/// and the live region status node S.
///
/// Node S is the bottom child of a [Stack] that fills the body, so it never
/// takes touches or explore-by-touch focus from the list above it. Both nodes
/// are always in the widget tree and switch on through their properties only,
/// so toggling a flag never rebuilds the scroll view. An inactive node adds
/// nothing to the semantics tree, not even an empty node.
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

  /// The refresher's [PullexRefresh.enablePullUp].
  final bool enablePullUp;

  /// The refresher's [PullexRefresh.enableTwoLevel].
  final bool enableTwoLevel;

  /// The [RefreshConfiguration.enableSemanticsRefreshAction] in effect.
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

class _RefreshSemanticsState extends State<RefreshSemantics> {
  final ValueNotifier<SemanticsText> _status =
      ValueNotifier<SemanticsText>(SemanticsText.empty);
  late RefreshSemanticsTexts _texts;
  RefreshNotifier<RefreshStatus>? _headerMode;
  RefreshNotifier<LoadStatus>? _footerMode;
  bool _isSubscribed = false;
  RefreshStatus? _lastHeaderStatus;
  bool _refreshRequested = false;

  bool get _isActionNodeActive =>
      widget.enablePullDown &&
      widget.enableRefreshAction &&
      RefreshSemantics.platformSupportsRefreshAction();

  // Node S joins the tree inactive and is switched on together with the
  // status handling that announces through it.
  bool get _isStatusNodeActive => false;

  // With neither node active nothing listens to the controller, so opting
  // out leaves the behaviour of 1.0.x as well as its tree.
  bool get _needsStatuses => _isActionNodeActive || _isStatusNodeActive;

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
    // PullexRefresh has already copied the old controller's statuses into a
    // new one; subscribing reads them as the starting point, not as news.
    if (!identical(oldWidget.controller, widget.controller) ||
        _needsStatuses != _isSubscribed) {
      _unsubscribe();
      if (_needsStatuses) {
        _subscribe(widget.controller);
      }
    } else {
      _followDetachedSides();
    }
  }

  @override
  void dispose() {
    _unsubscribe();
    _status.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isActionActive = _isActionNodeActive;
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
              return Semantics(
                container: isStatusActive,
                liveRegion: isStatusActive ? true : null,
                attributedLabel: isStatusActive ? status.attributed : null,
                textDirection: isStatusActive ? status.direction : null,
                sortKey: isStatusActive ? _statusSortKey : null,
                child: child,
              );
            },
            child: const SizedBox.expand(),
          ),
        ),
        Semantics(
          container: isActionActive,
          // Keeps content of a PullexRefresh.builder that is no semantics
          // boundary, such as a title above the list, out of the label.
          explicitChildNodes: isActionActive,
          attributedLabel: isActionActive ? label.attributed : null,
          textDirection: isActionActive ? label.direction : null,
          sortKey: isActionActive ? _actionSortKey : null,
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
  // canRefresh or completed would otherwise force a refresh. The controller
  // keeps its last position after a PullexRefresh.builder drops the scroll
  // view, and nothing tells this layer, so liveness is checked on each call.
  void _handleRefreshAction() {
    final RefreshController controller = widget.controller;
    final ScrollPosition? position = controller.position;
    if (_refreshRequested ||
        controller.headerStatus != RefreshStatus.idle ||
        position == null ||
        position.context.notificationContext == null) {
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

  void _subscribe(RefreshController controller) {
    _isSubscribed = true;
    _headerMode = controller.headerMode?..addListener(_onHeaderChanged);
    _footerMode = controller.footerMode?..addListener(_onFooterChanged);
    _lastHeaderStatus = controller.headerStatus;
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
    }
    final RefreshNotifier<LoadStatus>? footerMode = _footerMode;
    if (footerMode != null && controller.footerMode == null) {
      footerMode.removeListener(_onFooterChanged);
      _footerMode = null;
    }
  }

  void _onHeaderChanged() {
    final RefreshNotifier<RefreshStatus>? mode = _headerMode;
    if (mode == null) {
      return;
    }
    final RefreshStatus status = mode.value;
    _whenBuildAllows(() => _handleHeaderStatus(mode, status));
  }

  void _onFooterChanged() {
    if (_footerMode != null) {
      _whenBuildAllows(_followDetachedSides);
    }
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
    if ((status == RefreshStatus.idle) != (previous == RefreshStatus.idle)) {
      // The custom action comes and goes with the idle header.
      setState(() {});
    }
  }
}
