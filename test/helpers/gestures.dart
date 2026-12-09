import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'finders.dart';

/// A pull distance that arms refresh with the default configuration on both
/// bouncing (iOS) and clamping (Android) physics, on the default 400x800
/// surface.
///
/// Overscroll friction depends on the viewport extent; on shorter surfaces
/// use a longer pull (see `kGoldenPullToRefresh`).
///
/// Clamping physics cap the overscroll at 120 logical pixels (60 of
/// `maxOverScrollExtent` plus the 60 pixel header), so assert the status the
/// pull reached instead of the distance travelled.
const double kPullToRefresh = 200;

/// A pull distance that stays below the default header trigger distance (80)
/// on both platforms.
const double kPullBelowTrigger = 60;

/// The drag offset that pulls the header into view for [distance] logical
/// pixels on a list with the given geometry.
Offset towardsHeader(
  double distance, {
  Axis axis = Axis.vertical,
  bool reverse = false,
  TextDirection textDirection = TextDirection.ltr,
}) {
  return dragTowardsHeader(
    _axisDirection(axis, reverse, textDirection),
    distance,
  );
}

/// The drag offset that pulls the footer into view for [distance] logical
/// pixels on a list with the given geometry.
Offset towardsFooter(
  double distance, {
  Axis axis = Axis.vertical,
  bool reverse = false,
  TextDirection textDirection = TextDirection.ltr,
}) {
  return -towardsHeader(
    distance,
    axis: axis,
    reverse: reverse,
    textDirection: textDirection,
  );
}

/// The drag offset that pulls the header into view for [distance] logical
/// pixels on a scrollable growing in [axisDirection].
Offset dragTowardsHeader(AxisDirection axisDirection, double distance) {
  switch (axisDirection) {
    case AxisDirection.down:
      return Offset(0, distance);
    case AxisDirection.up:
      return Offset(0, -distance);
    case AxisDirection.right:
      return Offset(distance, 0);
    case AxisDirection.left:
      return Offset(-distance, 0);
  }
}

/// The axis direction of the refresher's scrollable, which already accounts
/// for `scrollDirection`, `reverse` and the ambient text direction.
AxisDirection scrollAxisDirection(WidgetTester tester, {Finder? scrollable}) {
  return tester
      .widget<Scrollable>(scrollable ?? refresherScrollable())
      .axisDirection;
}

/// Drags the header into view by [distance] in one quick move, releases and
/// pumps one frame.
///
/// The first 18 to 20 pixels are consumed by touch slop.
Future<void> pull(
  WidgetTester tester,
  double distance, {
  Finder? scrollable,
}) async {
  final Finder target = scrollable ?? refresherScrollable();
  await tester.drag(
    target,
    dragTowardsHeader(
        scrollAxisDirection(tester, scrollable: target), distance),
  );
  await tester.pump();
}

/// Drags the header into view by [distance] in [steps] moves with a frame
/// after each, and returns the gesture still pressed.
///
/// Assert the intermediate state (for example `canRefresh`), then call
/// [release].
Future<TestGesture> slowPull(
  WidgetTester tester,
  double distance, {
  int steps = 10,
  Finder? scrollable,
}) {
  return _dragInSteps(
    tester,
    distance,
    towardsHeader: true,
    steps: steps,
    scrollable: scrollable,
  );
}

/// Like [slowPull], then pumps [hold] so indicator animations driven by the
/// offset, and the 200 ms status cross-fade of `BaseHeader`, settle before a
/// golden capture.
Future<TestGesture> pullAndHold(
  WidgetTester tester,
  double distance, {
  int steps = 10,
  Duration hold = const Duration(milliseconds: 250),
  Finder? scrollable,
}) async {
  final TestGesture gesture =
      await slowPull(tester, distance, steps: steps, scrollable: scrollable);
  await tester.pump(hold);
  return gesture;
}

/// Drags the footer into view by [distance] in [steps] moves and returns the
/// gesture still pressed.
///
/// Loading is armed only after a user drag and only when the list scrolled
/// more than 2 pixels, so scroll to the end first (for example with a large
/// [distance]).
Future<TestGesture> slowPullUp(
  WidgetTester tester,
  double distance, {
  int steps = 10,
  Finder? scrollable,
}) {
  return _dragInSteps(
    tester,
    distance,
    towardsHeader: false,
    steps: steps,
    scrollable: scrollable,
  );
}

/// Drags the footer into view by [distance] in [steps] moves, releases and
/// pumps one frame.
Future<void> pullUp(
  WidgetTester tester,
  double distance, {
  int steps = 10,
  Finder? scrollable,
}) async {
  final TestGesture gesture = await slowPullUp(
    tester,
    distance,
    steps: steps,
    scrollable: scrollable,
  );
  await release(tester, gesture);
}

/// Lifts [gesture] and pumps one frame.
Future<void> release(WidgetTester tester, TestGesture gesture) async {
  await gesture.up();
  await tester.pump();
}

/// Flings towards the footer and pumps [settle] in 50 ms steps, which is
/// enough for the default list to reach its end and start loading.
Future<void> flingToEnd(
  WidgetTester tester, {
  double velocity = 3000,
  double distance = 3000,
  Duration settle = const Duration(seconds: 1),
  Finder? scrollable,
}) async {
  final Finder target = scrollable ?? refresherScrollable();
  await tester.fling(
    target,
    -dragTowardsHeader(
        scrollAxisDirection(tester, scrollable: target), distance),
    velocity,
  );
  const Duration step = Duration(milliseconds: 50);
  Duration elapsed = Duration.zero;
  while (elapsed < settle) {
    await tester.pump(step);
    elapsed += step;
  }
}

Future<TestGesture> _dragInSteps(
  WidgetTester tester,
  double distance, {
  required bool towardsHeader,
  required int steps,
  Finder? scrollable,
}) async {
  assert(steps > 0);
  final Finder target = scrollable ?? refresherScrollable();
  final Offset towardsStart = dragTowardsHeader(
    scrollAxisDirection(tester, scrollable: target),
    distance / steps,
  );
  final Offset step = towardsHeader ? towardsStart : -towardsStart;
  final TestGesture gesture =
      await tester.startGesture(tester.getCenter(target));
  addTearDown(gesture.removePointer);
  for (int i = 0; i < steps; i++) {
    await gesture.moveBy(step);
    await tester.pump();
  }
  return gesture;
}

AxisDirection _axisDirection(
  Axis axis,
  bool reverse,
  TextDirection textDirection,
) {
  final AxisDirection forward;
  if (axis == Axis.vertical) {
    forward = AxisDirection.down;
  } else {
    forward = textDirectionToAxisDirection(textDirection);
  }
  return reverse ? flipAxisDirection(forward) : forward;
}
