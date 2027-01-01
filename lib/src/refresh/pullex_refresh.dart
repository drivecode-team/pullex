/*
    Based on original work by Jpeng (peng8350@gmail.com)
    Original repository: https://github.com/xxzj990-game/flutter_pulltorefresh

    Modified and maintained by Drivecode Team
    Modifications include bug fixes, refactoring, enhancements
    This file is part of the pullex package.
 */

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:pullex/pullex.dart';
import 'package:pullex/src/internal/indicator_wrap.dart';
import 'package:pullex/src/internal/owned_delays.dart';
import 'package:pullex/src/internal/refresh_physics.dart';
import 'package:pullex/src/internal/refresh_runs.dart';
import 'package:pullex/src/internal/refresh_semantics.dart';
import 'package:pullex/src/internal/semantics_scroll.dart';
import 'package:pullex/src/internal/slivers.dart';

/// Callback, fired when two-level refresh is opened or closed.
typedef OnTwoLevel = void Function(bool isOpen);

/// Determines whether footer should follow content based on load status.
typedef ShouldFollowContent = bool Function(LoadStatus? status);

/// Global default indicator builder.
typedef IndicatorBuilder = Widget Function();

/// Builder for attaching refresh behavior with custom scroll physics.
typedef RefresherBuilder = Widget Function(
    BuildContext context, RefreshPhysics physics);

/// Status of the header indicator.
enum RefreshStatus {
  idle,
  canRefresh,
  refreshing,
  completed,
  failed,
  canTwoLevel,
  twoLevelOpening,
  twoLeveling,
  twoLevelClosing
}

/// Status of the footer indicator.
enum LoadStatus { idle, canLoading, loading, noMore, failed }

/// Display style of the header indicator.
enum RefreshStyle { follow, unFollow, behind, front }

/// Display style of the footer indicator.
enum LoadStyle { showAlways, hideAlways, showWhenLoading }

/// Main component providing pull-to-refresh and load-more functionality.
///
/// The [RefreshController] manages header and footer state.
/// Supports both pull-down refresh and pull-up load.
///
/// Header examples: [BaseHeader], [MaterialHeader], [WaterDropMaterialHeader],
/// [WaterDropHeader], [StretchHeader], [TwoLevelHeader].
/// Footer example: [BaseFooter].
/// For custom headers or footers, use [CustomHeader] or [CustomFooter].
///
/// See also:
/// * [RefreshConfiguration] — global configuration for PullexRefresh widgets.
/// * [RefreshController] — controller for managing header and footer state.
class PullexRefresh extends StatefulWidget {
  /// Content widget. If child is a [ScrollView], internal slivers will be used.
  /// If not, content will be wrapped in [SliverToBoxAdapter].
  ///
  /// A [Scrollable] child keeps its own `viewportBuilder`, which must return a
  /// [Viewport] or a [ShrinkWrappingViewport]; the header and footer are added
  /// to its slivers. When that slivers list cannot grow (a `const` or
  /// fixed-length list), the viewport is rebuilt around a new list with the
  /// default cache extent. With a [ShrinkWrappingViewport] the header can be
  /// pulled only with bouncing scroll physics.
  final Widget? child;

  /// Header indicator widget displayed before content (top, bottom, left or right depending on scroll direction).
  final Widget? header;

  /// Footer indicator widget displayed after content (bottom, top, left or right depending on scroll direction).
  final Widget? footer;

  /// Enables pull-up to load more.
  final bool enablePullUp;

  /// Enables second-level pull interaction.
  final bool enableTwoLevel;

  /// Enables pull-down to refresh.
  final bool enablePullDown;

  /// Called when header triggers refresh.
  final VoidCallback? onRefresh;

  /// Called when the header starts refreshing, instead of [onRefresh].
  ///
  /// Pass only one of the two. If both are passed, debug builds fail an
  /// assert; profile and release builds call this callback and ignore
  /// [onRefresh].
  ///
  /// The refresh result is decided by whichever happens first:
  ///
  /// * a call to [RefreshController.refreshCompleted],
  ///   [RefreshController.refreshFailed] or [RefreshController.refreshToIdle]
  ///   while the future is pending. That call wins, so calling
  ///   `refreshFailed()` in a `catch` block shows failed.
  /// * the future's outcome: a value completes the header, an error fails it.
  ///
  /// An [Exception] fails the header without being reported; any other error
  /// also reaches [FlutterError.onError]. After a controller call, or if the
  /// header leaves the refreshing state another way or is removed, the
  /// future's outcome no longer changes the header, but an error that is not
  /// an [Exception] is still reported.
  ///
  /// A completed future leaves the footer status as it is. Where an
  /// [onRefresh] callback called `refreshCompleted(resetFooterState: true)`,
  /// call [RefreshController.resetNoData] in this callback once the new data
  /// is in place, so a footer showing [LoadStatus.noMore] can load again.
  ///
  /// If you catch an exception and neither rethrow it nor call the
  /// controller, the refresh completes. Some headers, such as
  /// [MaterialHeader], look the same in the failed and completed states; to
  /// show a message, catch the exception, show the message, then rethrow.
  ///
  /// This callback adds no visuals or announcements of its own: the header
  /// and screen readers present the same refresh states as with manual
  /// completion.
  ///
  /// Await all the work the refresh depends on: a future started without
  /// `await` does not keep the header refreshing. The `unawaited_futures` lint
  /// catches this; enable it in `analysis_options.yaml`, since `package:lints`
  /// and `flutter_lints` do not include it.
  ///
  /// Read the controller after `await` rather than capturing it before. A
  /// future that never completes keeps the header refreshing; use
  /// [Future.timeout] to bound it. `requestRefresh(needCallback: false)`
  /// with the default `needMove: true` does not call this callback, so the
  /// header stays refreshing until a controller call completes it.
  final AsyncCallback? onRefreshAsync;

  /// Called when footer triggers load more.
  final VoidCallback? onLoading;

  /// Called when the footer starts loading, instead of [onLoading].
  ///
  /// Passing both and error reporting are handled as for [onRefreshAsync].
  /// The result is decided the same way: a call to
  /// [RefreshController.loadComplete], [RefreshController.loadFailed] or
  /// [RefreshController.loadNoData] while the future is pending wins;
  /// otherwise a value returns the footer to idle and an error fails it. Call
  /// [RefreshController.loadNoData] before the future completes to show the
  /// "no more data" state.
  final AsyncCallback? onLoadingAsync;

  /// Called when header triggers two-level interaction.
  final OnTwoLevel? onTwoLevel;

  /// Controller managing inner state.
  final RefreshController controller;

  /// Builder for advanced use cases requiring full control of slivers.
  final RefresherBuilder? builder;

  /// The scroll direction of the scroll view built around [child].
  ///
  /// When [child] is a [ScrollView], null keeps its own value; otherwise null
  /// means [Axis.vertical]. Ignored when [child] is a [Scrollable].
  final Axis? scrollDirection;

  /// Whether the scroll view built around [child] scrolls against the
  /// reading direction.
  ///
  /// When [child] is a [ScrollView], null keeps its own value; otherwise null
  /// means false. Ignored when [child] is a [Scrollable].
  final bool? reverse;

  /// The controller of the scroll view built around [child].
  ///
  /// When [child] is a [ScrollView], null keeps its own controller. Ignored
  /// when [child] is a [Scrollable].
  final ScrollController? scrollController;

  /// Whether the scroll view built around [child] is the primary scroll view
  /// associated with the parent [PrimaryScrollController].
  ///
  /// When [child] is a [ScrollView], null keeps its own value. Ignored when
  /// [child] is a [Scrollable].
  final bool? primary;

  /// The physics of the scroll view built around [child], wrapped in the
  /// refresh physics.
  ///
  /// When [child] is a [ScrollView], null keeps its own physics; otherwise
  /// null means [AlwaysScrollableScrollPhysics]. Ignored when [child] is a
  /// [Scrollable].
  final ScrollPhysics? physics;

  /// The cache extent of the scroll view built around [child].
  ///
  /// When [child] is a [ScrollView], null keeps its own value. Ignored when
  /// [child] is a [Scrollable].
  final double? cacheExtent;

  /// The number of children that contribute semantic information in the
  /// scroll view built around [child].
  ///
  /// When [child] is a [ScrollView], null keeps its own value, plus one place
  /// for the footer when [enablePullUp] is true. A value given here is used as
  /// is, so it should count the footer too. Ignored when [child] is a
  /// [Scrollable], whose own value also gets the place for the footer.
  final int? semanticChildCount;

  /// How drag start behavior is handled by the scroll view built around
  /// [child].
  ///
  /// When [child] is a [ScrollView], null keeps its own value; otherwise null
  /// means [DragStartBehavior.start]. Ignored when [child] is a [Scrollable].
  final DragStartBehavior? dragStartBehavior;

  /// The label of the screen reader "Refresh" action and of the list node
  /// that carries it.
  ///
  /// The action is offered only when [onRefresh] or [onRefreshAsync] is set,
  /// so without either this label is not used.
  ///
  /// Null or empty uses a built-in translation of "Refresh" in the app's
  /// language, or English for a language [PullexLocalizations] does not
  /// ship. Give each refresher its own label when a screen shows more than
  /// one. Screen readers read it in the ambient [Directionality].
  final String? semanticsRefreshActionLabel;

  /// Creates a PullexRefresh widget for common use cases.
  PullexRefresh({
    super.key,
    required this.controller,
    this.child,
    this.header,
    this.footer,
    this.enablePullDown = true,
    this.enablePullUp = false,
    this.enableTwoLevel = false,
    this.onRefresh,
    this.onLoading,
    this.onRefreshAsync,
    this.onLoadingAsync,
    this.onTwoLevel,
    this.dragStartBehavior,
    this.primary,
    this.cacheExtent,
    this.semanticChildCount,
    this.reverse,
    this.physics,
    this.scrollDirection,
    this.scrollController,
    this.semanticsRefreshActionLabel,
  })  : assert(onRefresh == null || onRefreshAsync == null,
            'PullexRefresh: pass either onRefresh or onRefreshAsync, not both.'),
        assert(onLoading == null || onLoadingAsync == null,
            'PullexRefresh: pass either onLoading or onLoadingAsync, not both.'),
        builder = null;

  /// Creates a PullexRefresh widget whose scroll view [builder] builds.
  ///
  /// Useful when integrating with advanced widgets like [NestedScrollView].
  /// The scroll view has to use the physics passed to [builder] and hold the
  /// header and footer among its slivers, for example a [MaterialHeader]
  /// first and a [BaseFooter] last: [enablePullDown] and [enablePullUp] do
  /// not add them here.
  ///
  /// Without a header, a pull refreshes nothing and
  /// [RefreshController.requestRefresh] does nothing: it returns null when the
  /// scroll view has a footer, and debug builds fail an assert when it has
  /// neither. Screen readers on Android and iOS are still offered the
  /// "Refresh" action while [enablePullDown] is true and [onRefresh] or
  /// [onRefreshAsync] is set, and it does nothing, so pass
  /// `enablePullDown: false` for a scroll view without a header.
  PullexRefresh.builder({
    super.key,
    required this.controller,
    required this.builder,
    this.enablePullDown = true,
    this.enablePullUp = false,
    this.enableTwoLevel = false,
    this.onRefresh,
    this.onLoading,
    this.onRefreshAsync,
    this.onLoadingAsync,
    this.onTwoLevel,
    this.semanticsRefreshActionLabel,
  })  : assert(onRefresh == null || onRefreshAsync == null,
            'PullexRefresh: pass either onRefresh or onRefreshAsync, not both.'),
        assert(onLoading == null || onLoadingAsync == null,
            'PullexRefresh: pass either onLoading or onLoadingAsync, not both.'),
        header = null,
        footer = null,
        child = null,
        scrollController = null,
        scrollDirection = null,
        physics = null,
        reverse = null,
        semanticChildCount = null,
        dragStartBehavior = null,
        cacheExtent = null,
        primary = null;

  /// Finds the nearest ancestor [PullexRefresh] widget.
  static PullexRefresh? of(BuildContext? context) {
    return context!.findAncestorWidgetOfExactType<PullexRefresh>();
  }

  /// Finds the nearest ancestor [PullexRefreshState].
  static PullexRefreshState? ofState(BuildContext? context) {
    return context!.findAncestorStateOfType<PullexRefreshState>();
  }

  @override
  State<StatefulWidget> createState() => PullexRefreshState();
}

class PullexRefreshState extends State<PullexRefresh> {
  RefreshPhysics? _physics;
  RefreshConfiguration? _physicsConfiguration;
  bool _updatePhysics = false;
  double viewportExtent = 0;
  bool _canDrag = true;

  final RefreshIndicator defaultHeader =
      defaultTargetPlatform == TargetPlatform.iOS
          ? BaseHeader()
          : MaterialHeader();

  final LoadIndicator defaultFooter = BaseFooter();

  List<Widget>? _buildSliversByChild(BuildContext context, Widget? child,
      RefreshConfiguration? configuration) {
    List<Widget>? slivers;
    if (child is ScrollView) {
      if (child is BoxScrollView) {
        // BoxScrollView.buildSlivers pads a list that has no padding with the
        // MediaQuery insets, which would move the header away from the edge,
        // so only an explicit padding is applied. ScrollView offers no public
        // way to get its slivers.
        // ignore: invalid_use_of_protected_member
        Widget sliver = child.buildChildLayout(context);
        if (child.padding != null) {
          slivers = [SliverPadding(sliver: sliver, padding: child.padding!)];
        } else {
          slivers = [sliver];
        }
      } else {
        // Same reason as buildChildLayout above.
        // ignore: invalid_use_of_protected_member
        slivers = List.from(child.buildSlivers(context), growable: true);
      }
    } else if (child is! Scrollable) {
      slivers = [
        SliverRefreshBody(
          child: child ?? Container(),
        )
      ];
    }
    if (widget.enablePullDown || widget.enableTwoLevel) {
      slivers?.insert(0, _resolveHeader(configuration));
    }
    if (widget.enablePullUp) {
      slivers?.add(_resolveFooter(configuration));
    }

    return slivers;
  }

  Widget _resolveHeader(RefreshConfiguration? configuration) {
    return widget.header ??
        configuration?.headerBuilder?.call() ??
        defaultHeader;
  }

  Widget _resolveFooter(RefreshConfiguration? configuration) {
    return widget.footer ??
        configuration?.footerBuilder?.call() ??
        defaultFooter;
  }

  Widget _addIndicatorsToViewport(
      Widget viewport, RefreshConfiguration? configuration) {
    if (viewport is! Viewport && viewport is! ShrinkWrappingViewport) {
      assert(
        false,
        'PullexRefresh supports a Scrollable child whose viewportBuilder '
        'returns a Viewport or a ShrinkWrappingViewport, got '
        '${viewport.runtimeType}.',
      );
      return viewport;
    }
    final List<Widget> slivers =
        (viewport as MultiChildRenderObjectWidget).children;
    final Widget? header = widget.enablePullDown || widget.enableTwoLevel
        ? _resolveHeader(configuration)
        : null;
    final Widget? footer =
        widget.enablePullUp ? _resolveFooter(configuration) : null;
    try {
      if (header != null) slivers.insert(0, header);
      if (footer != null) slivers.add(footer);
      return viewport;
    } on UnsupportedError {
      // Dart cannot tell whether a list is growable, so a const or
      // fixed-length slivers list is only detected when growing it fails.
      return _rebuildViewport(viewport, <Widget>[
        if (header != null) header,
        ...slivers,
        if (footer != null) footer,
      ]);
    }
  }

  // Copies only the parameters Flutter 3.27 offers without deprecation, so
  // cacheExtent, cacheExtentStyle and paintOrder fall back to their defaults.
  Widget _rebuildViewport(Widget viewport, List<Widget> slivers) {
    if (viewport is ShrinkWrappingViewport) {
      return ShrinkWrappingViewport(
        key: viewport.key,
        axisDirection: viewport.axisDirection,
        crossAxisDirection: viewport.crossAxisDirection,
        offset: viewport.offset,
        clipBehavior: viewport.clipBehavior,
        slivers: slivers,
      );
    }
    final Viewport source = viewport as Viewport;
    return Viewport(
      key: source.key,
      axisDirection: source.axisDirection,
      crossAxisDirection: source.crossAxisDirection,
      anchor: source.anchor,
      offset: source.offset,
      center: source.center,
      clipBehavior: source.clipBehavior,
      slivers: slivers,
    );
  }

  ScrollPhysics _getScrollPhysics(
      RefreshConfiguration? conf, ScrollPhysics physics) {
    final bool isBouncingPhysics = physics is BouncingScrollPhysics ||
        (physics is AlwaysScrollableScrollPhysics &&
            ScrollConfiguration.of(context)
                    .getScrollPhysics(context)
                    .runtimeType ==
                BouncingScrollPhysics);
    _physicsConfiguration = conf;
    return _physics = RefreshPhysics(
            dragSpeedRatio: conf?.dragSpeedRatio ?? 1,
            springDescription: conf?.springDescription ??
                const SpringDescription(
                  mass: 2.2,
                  stiffness: 150,
                  damping: 16,
                ),
            controller: widget.controller,
            enableScrollWhenTwoLevel: conf?.enableScrollWhenTwoLevel ?? true,
            updateFlag: _updatePhysics ? 0 : 1,
            enableScrollWhenRefreshCompleted:
                conf?.enableScrollWhenRefreshCompleted ?? false,
            maxUnderScrollExtent: conf?.maxUnderScrollExtent ??
                (isBouncingPhysics ? double.infinity : 0.0),
            maxOverScrollExtent: conf?.maxOverScrollExtent ??
                (isBouncingPhysics ? double.infinity : 60.0),
            topHitBoundary: conf?.topHitBoundary ??
                (isBouncingPhysics ? double.infinity : 0.0),
            bottomHitBoundary: conf?.bottomHitBoundary ??
                (isBouncingPhysics ? double.infinity : 0.0))
        .applyTo(!_canDrag ? NeverScrollableScrollPhysics() : physics);
  }

  Widget? _buildBodyBySlivers(
      Widget? childView, List<Widget>? slivers, RefreshConfiguration? conf) {
    Widget? body;
    if (childView is! Scrollable) {
      bool? primary = widget.primary;
      Key? key;
      double? cacheExtent = widget.cacheExtent;

      Axis? scrollDirection = widget.scrollDirection;
      int? semanticChildCount = widget.semanticChildCount;
      bool? reverse = widget.reverse;
      ScrollController? scrollController = widget.scrollController;
      DragStartBehavior? dragStartBehavior = widget.dragStartBehavior;
      ScrollPhysics? physics = widget.physics;
      Key? center;
      double? anchor;
      ScrollViewKeyboardDismissBehavior? keyboardDismissBehavior;
      String? restorationId;
      Clip? clipBehavior;

      if (childView is ScrollView) {
        primary = primary ?? childView.primary;
        // scrollCacheExtent replaces cacheExtent only from Flutter 3.41, above
        // the 3.27 floor.
        // ignore: deprecated_member_use
        cacheExtent = cacheExtent ?? childView.cacheExtent;
        key = key ?? childView.key;
        semanticChildCount =
            semanticChildCount ?? _withFooterSlot(childView.semanticChildCount);
        reverse = reverse ?? childView.reverse;
        dragStartBehavior = dragStartBehavior ?? childView.dragStartBehavior;
        scrollDirection = scrollDirection ?? childView.scrollDirection;
        physics = physics ?? childView.physics;
        center = center ?? childView.center;
        anchor = anchor ?? childView.anchor;
        keyboardDismissBehavior =
            keyboardDismissBehavior ?? childView.keyboardDismissBehavior;
        restorationId = restorationId ?? childView.restorationId;
        clipBehavior = clipBehavior ?? childView.clipBehavior;
        scrollController = scrollController ?? childView.controller;
      }
      body = CustomScrollView(
        controller: scrollController,
        // Same reason as childView.cacheExtent above.
        // ignore: deprecated_member_use
        cacheExtent: cacheExtent,
        key: key,
        scrollDirection: scrollDirection ?? Axis.vertical,
        semanticChildCount: semanticChildCount,
        primary: primary,
        clipBehavior: clipBehavior ?? Clip.hardEdge,
        keyboardDismissBehavior:
            keyboardDismissBehavior ?? ScrollViewKeyboardDismissBehavior.manual,
        anchor: anchor ?? 0.0,
        restorationId: restorationId,
        center: center,
        physics:
            _getScrollPhysics(conf, physics ?? AlwaysScrollableScrollPhysics()),
        slivers: slivers!,
        dragStartBehavior: dragStartBehavior ?? DragStartBehavior.start,
        reverse: reverse ?? false,
      );
    } else {
      body = Scrollable(
        physics: _getScrollPhysics(
            conf, childView.physics ?? AlwaysScrollableScrollPhysics()),
        controller: childView.controller,
        axisDirection: childView.axisDirection,
        semanticChildCount: _withFooterSlot(childView.semanticChildCount),
        dragStartBehavior: childView.dragStartBehavior,
        viewportBuilder: (context, offset) => _addIndicatorsToViewport(
            childView.viewportBuilder(context, offset), conf),
      );
    }

    return body;
  }

  // The footer is one more child of the scroll view's semantics node, after
  // the items, so TalkBack reads it as a list item; without a place in the
  // count it is an item past the end ("5 of 4"). The place stays while the
  // footer is hidden: counting it only while shown would need a rebuild after
  // each layout and leave a frame with the footer outside the count.
  int? _withFooterSlot(int? childCount) =>
      childCount != null && widget.enablePullUp ? childCount + 1 : childCount;

  // Compares against the configuration rather than _physics, which holds
  // platform defaults for unset fields and would differ on every check.
  // Springs compare by value because SpringDescription has no ==, and an equal
  // spring built inline must not replace the scroll position on each rebuild.
  bool _ifNeedUpdatePhysics() {
    final RefreshConfiguration? conf = RefreshConfiguration.of(context);
    if (conf == null || _physics == null) {
      return false;
    }
    final RefreshConfiguration? built = _physicsConfiguration;
    if (built == null) {
      return true;
    }
    final SpringDescription spring = conf.springDescription;
    final SpringDescription builtSpring = built.springDescription;
    return conf.topHitBoundary != built.topHitBoundary ||
        conf.bottomHitBoundary != built.bottomHitBoundary ||
        conf.maxOverScrollExtent != built.maxOverScrollExtent ||
        conf.maxUnderScrollExtent != built.maxUnderScrollExtent ||
        conf.dragSpeedRatio != built.dragSpeedRatio ||
        conf.enableScrollWhenTwoLevel != built.enableScrollWhenTwoLevel ||
        conf.enableScrollWhenRefreshCompleted !=
            built.enableScrollWhenRefreshCompleted ||
        spring.mass != builtSpring.mass ||
        spring.stiffness != builtSpring.stiffness ||
        spring.damping != builtSpring.damping;
  }

  void setCanDrag(bool canDrag) {
    if (_canDrag == canDrag) {
      return;
    }
    setState(() {
      _canDrag = canDrag;
    });
  }

  @override
  void didUpdateWidget(PullexRefresh oldWidget) {
    super.didUpdateWidget(oldWidget);
    final RefreshController oldController = oldWidget.controller;
    final RefreshController newController = widget.controller;
    if (identical(oldController, newController)) return;
    final RefreshStatus? headerStatus = oldController.headerStatus;
    final LoadStatus? footerStatus = oldController.footerStatus;
    if (headerStatus != null) newController.headerMode?.value = headerStatus;
    if (footerStatus != null) newController.footerMode?.value = footerStatus;
    oldController.detachPosition();
    newController.bindState(this);
    // After the copy above: the new controller would otherwise still be idle,
    // and binding to it would close the open runs.
    RefreshRuns.maybeOf(this)?.bind(newController);
    // RefreshPhysics holds the controller, and Scrollable replaces physics and
    // position only when the physics type chain changes. The new position
    // also makes every indicator subscribe to the new controller through its
    // Scrollable.of dependency.
    _updatePhysics = !_updatePhysics;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ifNeedUpdatePhysics()) {
      _updatePhysics = !_updatePhysics;
    }
  }

  @override
  void initState() {
    if (widget.controller.initialRefresh) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // A TabBarView can dispose the refresher before its first frame ends.
        if (mounted) widget.controller.requestRefresh();
      });
    }
    widget.controller.bindState(this);
    super.initState();
  }

  @override
  void dispose() {
    RefreshRuns.maybeOf(this)?.dispose();
    OwnedDelays.cancel(this);
    widget.controller.detachPosition();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final RefreshConfiguration? configuration =
        RefreshConfiguration.of(context);
    Widget? body;
    if (widget.builder != null) {
      body = widget.builder!(
          context,
          _getScrollPhysics(configuration, AlwaysScrollableScrollPhysics())
              as RefreshPhysics);
    } else {
      List<Widget>? slivers =
          _buildSliversByChild(context, widget.child, configuration);
      body = _buildBodyBySlivers(widget.child, slivers, configuration);
    }
    if (configuration == null) {
      body = RefreshConfiguration(child: body!);
    }
    return RefreshSemantics(
      controller: widget.controller,
      enablePullDown: widget.enablePullDown,
      enablePullUp: widget.enablePullUp,
      enableTwoLevel: widget.enableTwoLevel,
      // Without a refresh callback, no callback tells the app to end a refresh
      // the action starts.
      enableRefreshAction:
          (configuration?.enableSemanticsRefreshAction ?? true) &&
              (widget.onRefresh != null || widget.onRefreshAsync != null),
      enableAnnouncements: configuration?.enableSemanticsAnnouncements ?? true,
      refreshActionLabel: widget.semanticsRefreshActionLabel,
      child: NotificationListener<ScrollStartNotification>(
        onNotification: (ScrollStartNotification notification) {
          SemanticsScroll.handleScrollStart(this, notification);
          return false;
        },
        child: LayoutBuilder(
          builder: (_, constraints) {
            viewportExtent = constraints.biggest.height;
            return body!;
          },
        ),
      ),
    );
  }
}
