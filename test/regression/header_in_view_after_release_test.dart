import 'dart:math' as math;

import 'package:flutter/material.dart' hide RefreshIndicator;
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// When a released pull starts a refresh, the header takes its layout extent
// and the list has a shorter way back to the edge. The speed of the
// spring-back must not carry the list past the edge: the header would slide
// partly out of view, and an app bar above the list would change its color.

// Bouncing physics that return a list released at rest the way iOS does:
// fast from the first frame, slowing down towards the edge.
//
// Flutter does this by default from 3.50 on. With these physics the tests
// cover it on every Flutter version.
class _RubberBandPhysics extends BouncingScrollPhysics {
  const _RubberBandPhysics({super.parent});

  // The distance to the edge halves every 70 ms.
  static final double _rate = math.log(2) / 0.07;

  // Overdamped so far that only the slow root, -_rate, is visible.
  static final SpringDescription _spring = SpringDescription(
    mass: 1,
    stiffness: 1e5 * _rate * _rate,
    damping: (1e5 + 1) * _rate,
  );

  @override
  _RubberBandPhysics applyTo(ScrollPhysics? ancestor) =>
      _RubberBandPhysics(parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    final Tolerance tolerance = toleranceFor(position);
    if (velocity.abs() >= tolerance.velocity || !position.outOfRange) {
      return super.createBallisticSimulation(position, velocity);
    }
    return BouncingScrollSimulation(
      spring: _spring,
      position: position.pixels,
      velocity: velocity,
      leadingExtent: position.minScrollExtent,
      trailingExtent: position.maxScrollExtent,
      tolerance: tolerance,
    );
  }
}

// Bouncing physics with a spring that swings past the edge by itself.
class _SwingingPhysics extends BouncingScrollPhysics {
  const _SwingingPhysics({super.parent});

  @override
  _SwingingPhysics applyTo(ScrollPhysics? ancestor) =>
      _SwingingPhysics(parent: buildParent(ancestor));

  @override
  SpringDescription get spring =>
      const SpringDescription(mass: 0.5, stiffness: 100, damping: 6);
}

// Bouncing physics that need the ScrollPosition itself, as an app's own may.
class _PositionPhysics extends BouncingScrollPhysics {
  const _PositionPhysics({super.parent});

  @override
  _PositionPhysics applyTo(ScrollPhysics? ancestor) =>
      _PositionPhysics(parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) =>
      super.createBallisticSimulation(position as ScrollPosition, velocity);
}

// A pull in moves of 10 pixels, one per frame, until the list is [distance]
// past its edge, then [movesBack] moves back and a [rest] before the finger
// lifts.
class _Pull {
  const _Pull(this.distance, {this.movesBack = 0, this.rest = Duration.zero});

  // Just past the trigger distance of 80, lifted without moving.
  static const _Pull still = _Pull(82, rest: Duration(milliseconds: 300));

  // Lifted while the finger moves back towards the edge.
  static const _Pull rolledBack = _Pull(115, movesBack: 8);

  final double distance;
  final int movesBack;
  final Duration rest;

  _Pull to(double distance) =>
      _Pull(distance, movesBack: movesBack, rest: rest);

  // Pulls and lifts the finger; no frame follows the release.
  Future<void> perform(RefreshHarness harness) async {
    final WidgetTester tester = harness.tester;
    final TestGesture gesture =
        await tester.startGesture(tester.getCenter(refresherScrollable()));
    addTearDown(gesture.removePointer);
    final Offset step = dragTowardsHeader(scrollAxisDirection(tester), 10);
    Duration time = Duration.zero;
    Future<void> move(Offset offset) async {
      time += kFrame;
      await gesture.moveBy(offset, timeStamp: time);
      await tester.pump(kFrame);
    }

    for (int i = 0; i < 100 && _pastEdge(tester) > -distance; i++) {
      await move(step);
    }
    for (int i = 0; i < movesBack; i++) {
      await move(-step);
    }
    await tester.pump(rest);
    expect(harness.headerStatus, RefreshStatus.canRefresh,
        reason: 'pulled to ${_pastEdge(tester)} px; ${harness.describe()}');
    await gesture.up(timeStamp: time + rest);
  }
}

// A floating header replaces the ScrollPosition, so it is looked up on every
// read.
ScrollPosition _position(WidgetTester tester) =>
    tester.state<ScrollableState>(refresherScrollable()).position;

// How far the list is scrolled past its leading edge; negative while pulled.
double _pastEdge(WidgetTester tester) {
  final ScrollPosition position = _position(tester);
  return position.pixels - position.minScrollExtent;
}

// Watches every frame for 1.5 s after the release.
Future<void> _expectHeaderStaysInView(
  RefreshHarness harness, {
  required double extent,
  Duration frame = kFrame,
}) async {
  final WidgetTester tester = harness.tester;
  double farthest = double.negativeInfinity;
  double leastVisible = double.infinity;
  for (Duration time = Duration.zero;
      time < const Duration(milliseconds: 1500);
      time += frame) {
    await tester.pump(frame);
    farthest = math.max(farthest, _pastEdge(tester));
    leastVisible = math.min(leastVisible, visibleHeaderExtent(tester));
  }
  expect(harness.headerStatus, RefreshStatus.refreshing,
      reason: harness.describe());
  expect(harness.refreshCalls, 1, reason: harness.describe());
  expect(farthest, 0, reason: 'the list must stop at its edge');
  expect(leastVisible, moreOrLessEquals(extent, epsilon: 0.01),
      reason: 'the header must stay fully in view');
}

// Where the platform's own physics take the list in the 60 frames after the
// one that starts its spring-back. In the first of them the header takes
// [extent] of the way, and the list goes on at the speed it has. Call it right
// after the release.
List<double> _platformSpringBack(WidgetTester tester, double extent) {
  final BuildContext context = tester.element(refresherScrollable());
  final ScrollPhysics platform =
      ScrollConfiguration.of(context).getScrollPhysics(context);
  final ScrollPosition released = _position(tester);
  // ScrollPosition does not expose the velocity of a release.
  // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
  final double velocity = released.activity!.velocity;
  final double frame = kFrame.inMicroseconds / Duration.microsecondsPerSecond;

  final Simulation whole =
      platform.createBallisticSimulation(released, velocity)!;
  if (extent == 0) {
    return <double>[for (int i = 1; i <= 60; i++) whole.x(i * frame)];
  }
  final Simulation shortened = platform.createBallisticSimulation(
    released.copyWith(pixels: whole.x(frame) + extent),
    whole.dx(frame),
  )!;
  return <double>[for (int i = 0; i < 60; i++) shortened.x(i * frame)];
}

Widget _belowAppBar(Widget child) =>
    Scaffold(appBar: AppBar(title: const Text('title')), body: child);

Color? _appBarColor(WidgetTester tester) => tester
    .widget<Material>(find
        .descendant(of: find.byType(AppBar), matching: find.byType(Material))
        .first)
    .color;

class _Case {
  const _Case(
    this.name, {
    this.header = const BaseHeader(),
    this.extent = 60,
    this.pull = _Pull.still,
    this.physics = const _RubberBandPhysics(),
    this.frame = kFrame,
    this.axis = Axis.vertical,
    this.reverse = false,
    this.textDirection = TextDirection.ltr,
  }) : platforms = bothPlatforms;

  // With the physics the platform gives every list.
  const _Case.platformPhysics(
    this.name, {
    this.header = const BaseHeader(),
    this.extent = 60,
    this.pull = _Pull.still,
    this.platforms = bothPlatforms,
  })  : physics = null,
        frame = kFrame,
        axis = Axis.vertical,
        reverse = false,
        textDirection = TextDirection.ltr;

  final String name;
  final Widget header;
  // The layout extent the header takes while it refreshes.
  final double extent;
  final _Pull pull;
  final ScrollPhysics? physics;
  final Duration frame;
  final Axis axis;
  final bool reverse;
  final TextDirection textDirection;
  final TargetPlatformVariant platforms;
}

final TargetPlatformVariant _iOS =
    TargetPlatformVariant.only(TargetPlatform.iOS);
final TargetPlatformVariant _android =
    TargetPlatformVariant.only(TargetPlatform.android);

final List<_Case> _inViewCases = <_Case>[
  const _Case('BaseHeader'),
  const _Case('BaseHeader, unFollow',
      header: BaseHeader(refreshStyle: RefreshStyle.unFollow)),
  const _Case('BaseHeader, behind',
      header: BaseHeader(refreshStyle: RefreshStyle.behind)),
  _Case('StretchHeader',
      header: StretchHeader(), extent: 70, pull: _Pull.still.to(95)),
  _Case('TwoLevelHeader',
      header: const TwoLevelHeader(), extent: 80, pull: _Pull.still.to(115)),
  _Case('33 ms frames',
      frame: const Duration(milliseconds: 33), pull: _Pull.still.to(95)),
  _Case('50 ms frames',
      frame: const Duration(milliseconds: 50), pull: _Pull.still.to(115)),
  // The list would pass the edge for a single frame, between two frames of a
  // 60 Hz screen.
  _Case('120 Hz frames',
      header: const BaseHeader(height: 51),
      extent: 51,
      frame: const Duration(microseconds: 8333),
      pull: _Pull.still.to(90)),
  const _Case('physics that need the ScrollPosition',
      physics: _PositionPhysics(), pull: _Pull.rolledBack),
  const _Case('a reversed list', reverse: true),
  const _Case('a horizontal list', axis: Axis.horizontal),
  const _Case('a horizontal list, right to left',
      axis: Axis.horizontal, textDirection: TextDirection.rtl),
  // Went past the edge only from Flutter 3.50 on.
  _Case.platformPhysics('platform physics', platforms: _iOS),
  _Case.platformPhysics('platform physics, finger rolled back',
      pull: _Pull.rolledBack, platforms: _iOS),
];

// Releases that never carried the list past the edge.
final List<_Case> _unchangedCases = <_Case>[
  const _Case.platformPhysics('finger moving', pull: _Pull(90)),
  _Case.platformPhysics('finger still after a long pull',
      pull: _Pull.still.to(150), platforms: _iOS),
  _Case.platformPhysics('finger still', platforms: _android),
  _Case.platformPhysics('finger rolled back',
      pull: const _Pull(115, movesBack: 2), platforms: _android),
  _Case.platformPhysics('a front header, which takes no extent',
      header: const BaseHeader(refreshStyle: RefreshStyle.front),
      extent: 0,
      pull: _Pull.rolledBack,
      platforms: _iOS),
];

void main() {
  group('a header that starts to refresh stays fully in view:', () {
    for (final _Case c in _inViewCases) {
      testWidgets(c.name, (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: c.header,
          physics: c.physics,
          scrollDirection: c.axis,
          reverse: c.reverse,
          textDirection: c.textDirection,
        );
        await c.pull.perform(harness);
        await _expectHeaderStaysInView(harness,
            extent: c.extent, frame: c.frame);
      }, variant: c.platforms);
    }
  });

  group('a Material 3 app bar above the list', () {
    const Map<String, (_Pull, ScrollPhysics)> releases =
        <String, (_Pull, ScrollPhysics)>{
      'finger still': (_Pull.still, _RubberBandPhysics()),
      'finger rolled back': (_Pull.rolledBack, BouncingScrollPhysics()),
    };
    releases.forEach((String name, (_Pull, ScrollPhysics) release) {
      final (_Pull pull, ScrollPhysics physics) = release;
      testWidgets('keeps its color when a refresh starts, $name',
          (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          physics: physics,
          configuration: _belowAppBar,
        );
        final Color? resting = _appBarColor(tester);
        await pull.perform(harness);
        int changedFrames = 0;
        for (int i = 0; i < 90; i++) {
          await tester.pump(kFrame);
          if (_appBarColor(tester) != resting) changedFrames++;
        }
        expect(harness.headerStatus, RefreshStatus.refreshing,
            reason: harness.describe());
        expect(changedFrames, 0);
      }, variant: bothPlatforms);
    });

    testWidgets('changes its color when the list is scrolled',
        (WidgetTester tester) async {
      await pumpRefresher(tester,
          header: const BaseHeader(), configuration: _belowAppBar);
      final Color? resting = _appBarColor(tester);
      _position(tester).jumpTo(100);
      await tester.pump();
      expect(_appBarColor(tester), isNot(resting));
    }, variant: bothPlatforms);
  });

  // Offsets differ between Flutter versions, so they are compared with what
  // the platform's own physics do, not with recorded numbers.
  group('a release that stays short of the edge follows the platform:', () {
    for (final _Case c in _unchangedCases) {
      testWidgets(c.name, (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: c.header, physics: c.physics);
        await c.pull.perform(harness);
        final List<double> expected = _platformSpringBack(tester, c.extent);
        await tester.pump(kFrame);
        for (int i = 0; i < expected.length; i++) {
          await tester.pump(kFrame);
          expect(
              _pastEdge(tester), moreOrLessEquals(expected[i], epsilon: 0.01),
              reason: 'frame ${i + 1} of the spring-back');
        }
        expect(harness.headerStatus, RefreshStatus.refreshing,
            reason: harness.describe());
        expect(harness.refreshCalls, 1);
      }, variant: c.platforms);
    }
  });

  testWidgets('a spring that swings past the edge still comes to rest there',
      (WidgetTester tester) async {
    final RefreshHarness harness = await pumpRefresher(tester,
        header: const BaseHeader(), physics: const _SwingingPhysics());
    await _Pull.still.perform(harness);
    await pumpFor(tester, const Duration(seconds: 3));
    expect(harness.headerStatus, RefreshStatus.refreshing,
        reason: harness.describe());
    expect(harness.refreshCalls, 1);
    expect(_pastEdge(tester), 0);
    expect(_position(tester).isScrollingNotifier.value, isFalse);
  }, variant: bothPlatforms);

  group('while the released list springs back', () {
    // Ends one frame after the header took its extent.
    Future<RefreshHarness> releasePull(WidgetTester tester) async {
      final RefreshHarness harness = await pumpRefresher(
        tester,
        header: const BaseHeader(),
        physics: const _RubberBandPhysics(),
      );
      await _Pull.still.perform(harness);
      await pumpFor(tester, kFrame * 3);
      expect(_pastEdge(tester), isNot(0));
      return harness;
    }

    testWidgets('the refresher can be removed', (WidgetTester tester) async {
      final RefreshHarness harness = await releasePull(tester);
      await harness.unmount();
      await pumpFor(tester, const Duration(seconds: 1));
      expect(harness.refreshCalls, 1);
    }, variant: bothPlatforms);

    testWidgets('the controller can be replaced', (WidgetTester tester) async {
      final RefreshHarness harness = await releasePull(tester);
      final RefreshController other = RefreshController();
      addTearDown(other.dispose);
      await harness.rebuild(controller: other);
      await pumpFor(tester, const Duration(seconds: 1));
      printOnFailure(harness.describe());
      expect(other.headerStatus, RefreshStatus.refreshing);
      expect(harness.refreshCalls, 1);
      expect(_pastEdge(tester), 0);
    }, variant: bothPlatforms);

    testWidgets('a new drag moves the list at once',
        (WidgetTester tester) async {
      final RefreshHarness harness = await releasePull(tester);
      final double start = _pastEdge(tester);
      final TestGesture drag = await slowPull(tester, -200);
      final double end = _pastEdge(tester);
      await drag.up();
      expect(end - start, greaterThan(150));
      expect(harness.headerStatus, RefreshStatus.refreshing,
          reason: harness.describe());
    }, variant: bothPlatforms);
  });

  testWidgets('refreshCompleted() inside onRefresh ends the refresh',
      (WidgetTester tester) async {
    final RefreshController controller = RefreshController();
    addTearDown(controller.dispose);
    final RefreshHarness harness = await pumpRefresher(
      tester,
      controller: controller,
      header: const BaseHeader(),
      physics: const _RubberBandPhysics(),
      onRefresh: controller.refreshCompleted,
    );
    await _Pull.still.perform(harness);
    await pumpFor(tester, kResultSettle);
    harness.expectHeaderLog(<RefreshStatus>[
      RefreshStatus.canRefresh,
      RefreshStatus.refreshing,
      RefreshStatus.completed,
      RefreshStatus.idle,
    ]);
    expect(harness.refreshCalls, 1);
    expect(_pastEdge(tester), 0);
    expect(visibleHeaderExtent(tester), 0);
  }, variant: bothPlatforms);

  testWidgets(
      'inside a NestedScrollView the header stays in view and the outer '
      'view collapses with the next scroll', (WidgetTester tester) async {
    final RefreshHarness harness = await pumpRefresher(
      tester,
      header: const BaseHeader(),
      configuration: (Widget child) => NestedScrollView(
        headerSliverBuilder: (_, __) => const <Widget>[
          SliverAppBar(pinned: true, expandedHeight: 160),
        ],
        body: child,
      ),
    );
    final ScrollPosition outer =
        tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    await _Pull.still.perform(harness);
    await _expectHeaderStaysInView(harness, extent: 60);
    expect(outer.pixels, 0);

    final TestGesture drag = await slowPull(tester, -200);
    expect(outer.pixels, outer.maxScrollExtent);
    await drag.up();
  }, variant: bothPlatforms);
}
