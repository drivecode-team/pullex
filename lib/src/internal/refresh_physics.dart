/*
    Based on original work by Jpeng (peng8350@gmail.com)
    Original repository: https://github.com/xxzj990-game/flutter_pulltorefresh

    Modified and maintained by Drivecode Team
    Modifications include bug fixes, refactoring, enhancements
    This file is part of the pullex package.
 */

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'dart:math' as math;

import 'package:pullex/pullex.dart';
import 'package:pullex/src/internal/slivers.dart';

/// Scroll physics that let the viewport overscroll its edges so the refresh
/// header and load footer can be pulled into view.
///
/// Overscroll is allowed even when the parent physics would clamp, as
/// [ClampingScrollPhysics] does; the parent still supplies the platform feel
/// (bouncing on iOS, clamping on Android). The physics also limit scrolling
/// while a refresh is running and while the second floor opens or closes.
///
/// [springDescription] drives only the ballistic simulation on an open second
/// floor ([RefreshStatus.twoLeveling], draggable when
/// [enableScrollWhenTwoLevel] is true). The spring-back after a pull, a
/// refresh or a load ignores it and follows the parent physics.
///
/// See also:
///
/// * [RefreshConfiguration], which configures how [PullexRefresh] widgets
///   behave in a subtree.
// ScrollPhysics is @immutable, but viewportRender caches the viewport lookup
// so it runs once per physics instance instead of on every scroll update.
// ignore: must_be_immutable
class RefreshPhysics extends ScrollPhysics {
  /// How far, in logical pixels, the content can move past the header
  /// ([maxOverScrollExtent]) or past the end of the content and the footer
  /// ([maxUnderScrollExtent]).
  ///
  /// `double.infinity` means no limit. Must not be null. [PullexRefresh]
  /// passes the [RefreshConfiguration] values or, when they are null, no limit
  /// with bouncing parent physics and 60 and 0 otherwise. In that last case
  /// the limit past the header grows when it would stop a pull short of the
  /// header's trigger distance.
  final double? maxOverScrollExtent, maxUnderScrollExtent;

  /// How far, in logical pixels, a fling can carry the content past the top
  /// edge ([topHitBoundary]) or past the end of the content
  /// ([bottomHitBoundary]) before it stops there.
  ///
  /// `double.infinity` disables the stop. Applies only while the content
  /// moves ballistically, not while it is dragged.
  final double? topHitBoundary, bottomHitBoundary;

  /// The spring that settles an open second floor after a drag.
  ///
  /// See the class description for when it applies. When null, the parent's
  /// spring is used.
  final SpringDescription? springDescription;

  /// The factor applied to drag distances while the content is overscrolled
  /// or the second floor is open.
  ///
  /// Defaults to 1 when null.
  final double? dragSpeedRatio;

  /// The [RefreshConfiguration.enableScrollWhenTwoLevel] and
  /// [RefreshConfiguration.enableScrollWhenRefreshCompleted] values the
  /// physics were built with.
  ///
  /// The physics only carry them; the header reads the configuration itself.
  final bool? enableScrollWhenTwoLevel, enableScrollWhenRefreshCompleted;

  /// The controller whose header and footer statuses and scroll position
  /// decide where the content may scroll.
  ///
  /// Must be attached to the scroll position these physics apply to.
  final RefreshController? controller;

  /// A value that alternates between 0 and 1 to make [Scrollable] adopt new
  /// physics.
  ///
  /// [Scrollable] replaces its physics and position when the [runtimeType]
  /// of the physics changes, and this value selects which type is reported.
  final int? updateFlag;

  /// The viewport that holds the header and footer slivers, looked up on
  /// first use and then reused.
  RenderViewport? viewportRender;

  /// Creates scroll physics that bounce back from the edge.
  RefreshPhysics(
      {super.parent,
      this.updateFlag,
      this.maxUnderScrollExtent,
      this.springDescription,
      this.controller,
      this.dragSpeedRatio,
      this.topHitBoundary,
      this.bottomHitBoundary,
      this.enableScrollWhenRefreshCompleted,
      this.enableScrollWhenTwoLevel,
      this.maxOverScrollExtent});

  @override
  RefreshPhysics applyTo(ScrollPhysics? ancestor) {
    return RefreshPhysics(
        parent: buildParent(ancestor),
        updateFlag: updateFlag,
        springDescription: springDescription,
        dragSpeedRatio: dragSpeedRatio,
        enableScrollWhenTwoLevel: enableScrollWhenTwoLevel,
        topHitBoundary: topHitBoundary,
        bottomHitBoundary: bottomHitBoundary,
        controller: controller,
        enableScrollWhenRefreshCompleted: enableScrollWhenRefreshCompleted,
        maxUnderScrollExtent: maxUnderScrollExtent,
        maxOverScrollExtent: maxOverScrollExtent);
  }

  /// Searches the elements below [context], depth first, for a
  /// [RenderViewport] and returns the first one found.
  ///
  /// Returns null when [context] is null or has no viewport below it.
  RenderViewport? findViewport(BuildContext? context) {
    if (context == null) {
      return null;
    }
    RenderViewport? result;
    context.visitChildElements((Element e) {
      if (result != null) return;
      final RenderObject? renderObject = e.findRenderObject();
      if (renderObject is RenderViewport) {
        result = renderObject;
      } else {
        result = findViewport(e);
      }
    });
    return result;
  }

  // The controller keeps the position of its last indicators, which can
  // belong to a Scrollable that is gone, so the position these physics were
  // called with is preferred. NestedScrollView passes ballistic metrics that
  // are not a position; only then the controller's position is used, and only
  // while its Scrollable is mounted.
  BuildContext? _storageContextOf(ScrollMetrics position) {
    if (position is ScrollPosition) return position.context.storageContext;
    final ScrollContext? context = controller?.position?.context;
    if (context == null || context.notificationContext == null) return null;
    return context.storageContext;
  }

  // The header may come first or follow leading pinned headers, such as a
  // pinned SliverAppBar, which hold the top edge during an overscroll (a
  // stretching one also fills the pulled space and hides the header). Any
  // other sliver before the header moves with the content, so a pull there
  // would overscroll with no indicator. Slivers before the viewport's center
  // grow in reverse: a pinned header there sits at the far end, not at the
  // top edge.
  RenderSliverRefresh? get _headerSliver {
    final RenderViewport? viewport = viewportRender;
    RenderSliver? child = viewport?.firstChild;
    if (child is RenderSliverRefresh) return child;
    if (child != viewport?.center) return null;
    while (child is RenderSliverPinnedPersistentHeader ||
        child is RenderSliverFloatingPinnedPersistentHeader) {
      child = viewport!.childAfter(child!);
    }
    return child is RenderSliverRefresh ? child : null;
  }

  @override
  bool shouldAcceptUserOffset(ScrollMetrics position) {
    if (parent is NeverScrollableScrollPhysics) {
      return false;
    }
    return true;
  }

  // Scrollable replaces its physics and scroll position only when the
  // runtimeType of a physics in the chain changes, and offers no other hook.
  // Alternating the reported type lets PullexRefresh force that replacement
  // when its controller or the RefreshConfiguration changes.
  @override
  Type get runtimeType {
    if (updateFlag == 0) {
      return RefreshPhysics;
    } else {
      return BouncingScrollPhysics;
    }
  }

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    viewportRender ??= findViewport(_storageContextOf(position));

    if (controller?.headerStatus == RefreshStatus.twoLeveling) {
      if (offset > 0.0) {
        return parent!.applyPhysicsToUserOffset(position, offset);
      }
    } else {
      if ((offset > 0.0 && _headerSliver == null) ||
          (offset < 0 && viewportRender?.lastChild is! RenderSliverLoading)) {
        return parent!.applyPhysicsToUserOffset(position, offset);
      }
    }
    if (position.outOfRange ||
        controller?.headerStatus == RefreshStatus.twoLeveling) {
      final double overscrollPastStart =
          math.max(position.minScrollExtent - position.pixels, 0.0);
      final double overscrollPastEnd = math.max(
          position.pixels -
              (controller?.headerStatus == RefreshStatus.twoLeveling
                  ? 0.0
                  : position.maxScrollExtent),
          0.0);
      final double overscrollPast =
          math.max(overscrollPastStart, overscrollPastEnd);
      final bool easing = (overscrollPastStart > 0.0 && offset < 0.0) ||
          (overscrollPastEnd > 0.0 && offset > 0.0);

      final double friction = easing
          // Apply less resistance when easing the overscroll vs tensioning.
          ? frictionFactor(
              (overscrollPast - offset.abs()) / position.viewportDimension)
          : frictionFactor(overscrollPast / position.viewportDimension);
      final double direction = offset.sign;
      return direction *
          _applyFriction(overscrollPast, offset.abs(), friction) *
          (dragSpeedRatio ?? 1.0);
    }
    return super.applyPhysicsToUserOffset(position, offset);
  }

  static double _applyFriction(
      double extentOutside, double absDelta, double gamma) {
    assert(absDelta > 0);
    double total = 0.0;
    if (extentOutside > 0) {
      final double deltaToLimit = extentOutside / gamma;
      if (absDelta < deltaToLimit) return absDelta * gamma;
      total += extentOutside;
      absDelta -= deltaToLimit;
    }
    return total + absDelta;
  }

  /// The share of a drag applied when the content is overscrolled by
  /// [overscrollFraction] of the viewport, falling from 0.52 to 0.
  double frictionFactor(double overscrollFraction) =>
      0.52 * math.pow(1 - overscrollFraction, 2);

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) {
    final ScrollPosition scrollPosition = position as ScrollPosition;

    viewportRender ??= findViewport(_storageContextOf(position));

    bool notFull = position.minScrollExtent == position.maxScrollExtent;
    final RenderSliverRefresh? sliverHeader = _headerSliver;
    final bool enablePullDown = sliverHeader != null;
    final bool enablePullUp = viewportRender == null
        ? false
        : viewportRender!.lastChild is RenderSliverLoading;
    if (controller?.headerStatus == RefreshStatus.twoLeveling) {
      if (position.pixels - value > 0.0) {
        return parent!.applyBoundaryConditions(position, value);
      }
    } else {
      if ((position.pixels - value > 0.0 && !enablePullDown) ||
          (position.pixels - value < 0 && !enablePullUp)) {
        return parent!.applyBoundaryConditions(position, value);
      }
    }
    double topExtra = 0.0;
    double? bottomExtra = 0.0;
    bool isHeaderResting = false;
    if (sliverHeader != null) {
      topExtra = sliverHeader.hasLayoutExtent
          ? 0.0
          : sliverHeader.refreshIndicatorLayoutExtent;
      isHeaderResting = !sliverHeader.hasLayoutExtent;
    }
    if (enablePullUp) {
      final RenderSliverLoading? sliverFooter =
          viewportRender!.lastChild as RenderSliverLoading?;
      bottomExtra = (!notFull && sliverFooter!.geometry!.scrollExtent != 0) ||
              (notFull &&
                  controller!.footerStatus == LoadStatus.noMore &&
                  !_configurationOf(scrollPosition.context.storageContext)!
                      .enableLoadingWhenNoData) ||
              (notFull &&
                  (_configurationOf(scrollPosition.context.storageContext)
                          ?.hideFooterWhenNotFull ??
                      false))
          ? 0.0
          : sliverFooter!.layoutExtent;
    }
    double overScrollExtent = maxOverScrollExtent! + topExtra;
    if (isHeaderResting) {
      overScrollExtent = _reachTriggers(scrollPosition, overScrollExtent);
    }
    final double topBoundary = position.minScrollExtent - overScrollExtent;
    final double bottomBoundary =
        position.maxScrollExtent + maxUnderScrollExtent! + bottomExtra!;

    // ScrollMetrics does not tell a drag from a fling; only the activity,
    // which ScrollPosition exposes only to its subclasses, does.
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    if (scrollPosition.activity is BallisticScrollActivity) {
      if (topHitBoundary != double.infinity) {
        if (value < -topHitBoundary! && -topHitBoundary! <= position.pixels) {
          return value + topHitBoundary!;
        }
      }
      if (bottomHitBoundary != double.infinity) {
        if (position.pixels < bottomHitBoundary! + position.maxScrollExtent &&
            bottomHitBoundary! + position.maxScrollExtent < value) {
          return value - bottomHitBoundary! - position.maxScrollExtent;
        }
      }
    }
    if (maxOverScrollExtent != double.infinity &&
        value < topBoundary &&
        topBoundary < position.pixels) {
      return value - topBoundary;
    }
    if (maxUnderScrollExtent != double.infinity &&
        position.pixels < bottomBoundary &&
        bottomBoundary < value) {
      return value - bottomBoundary;
    }

    // A position already past a boundary is held there only while the user
    // drags; a fling or a spring-back is left to bounce. Velocities depend on
    // the device's frame timing, so the activity, not the velocity, tells
    // them apart.
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    if (scrollPosition.activity is DragScrollActivity) {
      if (maxOverScrollExtent != double.infinity &&
          value < position.pixels &&
          position.pixels <= topBoundary) {
        return value - position.pixels;
      }
      if (maxUnderScrollExtent != double.infinity &&
          bottomBoundary <= position.pixels &&
          position.pixels < value) {
        return value - position.pixels;
      }
    }
    return 0.0;
  }

  // The default limit of a non-bouncing parent allows maxOverScrollExtent
  // past the resting header, which ends short of the trigger when the header
  // is shorter than the trigger distance (HeaderLinkProxy has no height,
  // TwoLevelHeader is shorter than twiceTriggerDistance). Only then, and only
  // while the app leaves maxOverScrollExtent unset, the allowance is measured
  // from the farthest enabled trigger instead; a limit that already reaches
  // the trigger is kept.
  double _reachTriggers(ScrollPosition position, double overScrollExtent) {
    if (overScrollExtent == double.infinity) return overScrollExtent;
    final BuildContext context = position.context.storageContext;
    final RefreshConfiguration? configuration = _configurationOf(context);
    if (configuration == null ||
        configuration.maxOverScrollExtent != null ||
        overScrollExtent >=
            math.max(configuration.headerTriggerDistance,
                configuration.twiceTriggerDistance)) {
      return overScrollExtent;
    }
    final PullexRefresh? refresher = PullexRefresh.of(context);
    if (refresher == null) return overScrollExtent;
    final double trigger = math.max(
      refresher.enablePullDown ? configuration.headerTriggerDistance : 0.0,
      refresher.enableTwoLevel ? configuration.twiceTriggerDistance : 0.0,
    );
    return overScrollExtent < trigger
        ? trigger + maxOverScrollExtent!
        : overScrollExtent;
  }

  // The context belongs to the Scrollable, which replaces its scroll position
  // whenever a dependency notifies, so the configuration is read without
  // subscribing to it.
  static RefreshConfiguration? _configurationOf(BuildContext context) {
    return context.getInheritedWidgetOfExactType<RefreshConfiguration>();
  }

  @override
  Simulation? createBallisticSimulation(
      ScrollMetrics position, double velocity) {
    final controller = this.controller;

    viewportRender ??= findViewport(_storageContextOf(position));

    final currentMode = controller?.headerMode?.value;

    final bool enablePullDown = _headerSliver != null;
    final bool enablePullUp = viewportRender == null
        ? false
        : viewportRender!.lastChild is RenderSliverLoading;

    if (currentMode == RefreshStatus.twoLeveling) {
      if (velocity < 0.0) {
        return parent!.createBallisticSimulation(position, velocity);
      }
    } else if (!position.outOfRange) {
      if ((velocity < 0.0 && !enablePullDown) ||
          (velocity > 0 && !enablePullUp)) {
        return parent!.createBallisticSimulation(position, velocity);
      }
    }

    if (position.pixels > 0 && currentMode == RefreshStatus.twoLeveling) {
      return BouncingScrollSimulation(
        spring: springDescription ?? spring,
        position: position.pixels,
        velocity: velocity * 0.91,
        leadingExtent: position.minScrollExtent,
        trailingExtent: 0.0,
        tolerance: toleranceFor(position),
      );
    }

    return super.createBallisticSimulation(position, velocity);
  }
}
