import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// Edges of the frame between the end of completeDuration, when the header
// stops floating, and the next layout, which takes its extent away. Within
// that frame the header is still fully on screen even at the top edge, so
// only the check after the layout may end the result. These cases cover the
// header kinds, axes and controller calls around that frame.

const String idlePrompt = 'Pull down to refresh';

const double minVisibleExtent = 1;

const double baseHeaderHeight = 60;

const double twoLevelHeaderHeight = 80;

ScrollPosition freshPosition(WidgetTester tester) =>
    tester.state<ScrollableState>(refresherScrollable()).position;

Future<RefreshHarness> refreshingAtRest(
  WidgetTester tester, {
  required Widget header,
  RefreshController? controller,
  Widget? footer,
  bool enablePullUp = false,
  bool enableTwoLevel = false,
  Axis? scrollDirection,
  bool? reverse,
  TextDirection textDirection = TextDirection.ltr,
}) async {
  final RefreshHarness harness = await pumpRefresher(
    tester,
    controller: controller,
    header: header,
    footer: footer,
    enablePullUp: enablePullUp,
    enableTwoLevel: enableTwoLevel,
    scrollDirection: scrollDirection,
    reverse: reverse,
    textDirection: textDirection,
  );
  final TestGesture pull = await slowPull(tester, kPullToRefresh);
  expect(harness.headerStatus, RefreshStatus.canRefresh,
      reason: harness.describe());
  await release(tester, pull);
  await pumpUntil(
    tester,
    () => harness.headerStatus == RefreshStatus.refreshing,
    harness: harness,
  );
  await pumpFor(tester, const Duration(milliseconds: 800));
  expect(freshPosition(tester).pixels, 0,
      reason: 'the header must rest fully in view while refreshing');
  return harness;
}

// Sends the result with a finger holding the list [scrolled] pixels into the
// content, then lets completeDuration end without a frame, as a touch event
// that arrives between two frames would. The finger is still down.
Future<TestGesture> holdFingerUntilTheHeaderStopsFloating(
  WidgetTester tester,
  RefreshHarness harness, {
  required Duration completeDuration,
  double scrolled = 40,
  bool resetFooterState = false,
}) async {
  final TestGesture finger =
      await tester.startGesture(tester.getCenter(refresherScrollable()));
  addTearDown(finger.removePointer);
  await finger
      .moveBy(dragTowardsHeader(scrollAxisDirection(tester), -scrolled));
  await tester.pump(kFrame);
  expect(freshPosition(tester).pixels, greaterThan(minVisibleExtent),
      reason: 'the finger must hold the list scrolled into the content');
  harness.controller.refreshCompleted(resetFooterState: resetFooterState);
  expect(harness.headerStatus, RefreshStatus.completed);
  Duration elapsed = Duration.zero;
  while (completeDuration - elapsed > kFrame) {
    await tester.pump(kFrame);
    elapsed += kFrame;
  }
  await tester.binding.delayed(
    completeDuration - elapsed + const Duration(milliseconds: 1),
  );
  return finger;
}

// Brings the list back to the top edge before the next frame and pumps that
// frame, which must be the one that took the header's extent away.
Future<void> returnToTheTopEdge(
  WidgetTester tester,
  RefreshHarness harness,
  TestGesture finger, {
  required double headerHeight,
}) async {
  await finger.moveBy(
    dragTowardsHeader(
        scrollAxisDirection(tester), freshPosition(tester).pixels),
  );
  await tester.pump(kFrame);
  expect(
    freshPosition(tester).pixels,
    closeTo(-headerHeight, 0.01),
    reason: 'the header must stop floating in the frame in which the list '
        'reaches the top edge, otherwise this test checks nothing.\n'
        '${harness.describe()}',
  );
  expect(visibleHeaderExtent(tester),
      greaterThanOrEqualTo(headerHeight - minVisibleExtent));
}

Future<void> expectCompletedUntilHidden(
  WidgetTester tester,
  RefreshHarness harness,
) async {
  final List<String> violations = <String>[];
  Duration elapsed = Duration.zero;
  while (visibleHeaderExtent(tester) >= minVisibleExtent) {
    if (elapsed > const Duration(milliseconds: 1500)) {
      fail('the header never sprang back');
    }
    final bool promptShown = find.text(idlePrompt).evaluate().isNotEmpty;
    if (harness.headerStatus != RefreshStatus.completed || promptShown) {
      violations.add('${elapsed.inMilliseconds} ms: visible '
          '${visibleHeaderExtent(tester).toStringAsFixed(1)} px, status '
          '${harness.headerStatus?.name}'
          '${promptShown ? ', idle prompt shown' : ''}');
    }
    await tester.pump(kFrame);
    elapsed += kFrame;
  }
  expect(violations, isEmpty,
      reason: 'The header left completed while it was still on screen');
}

// The header must end idle and refresh again on the next pull: nothing may
// stay locked or stuck after the frame.
Future<void> expectIdleAndRefreshesAgain(
  WidgetTester tester,
  RefreshHarness harness,
) async {
  await pumpUntil(
    tester,
    () => harness.headerStatus == RefreshStatus.idle,
    reason: 'the header must become idle',
    harness: harness,
  );
  freshPosition(tester).jumpTo(0);
  await tester.pump(kFrame);
  final int calls = harness.refreshCalls;
  final TestGesture pull = await slowPull(tester, kPullToRefresh);
  expect(harness.headerStatus, RefreshStatus.canRefresh,
      reason: harness.describe());
  await release(tester, pull);
  await pumpUntil(
    tester,
    () => harness.headerStatus == RefreshStatus.refreshing,
    harness: harness,
  );
  expect(harness.refreshCalls, calls + 1);
  harness.controller.refreshCompleted();
  await pumpFor(tester, const Duration(seconds: 2));
  expect(harness.headerStatus, RefreshStatus.idle);
}

void main() {
  group('A held finger at the top edge just as the header stops floating', () {
    testWidgets(
      'keeps TwoLevelHeader completed while it is visible',
      (WidgetTester tester) async {
        final RefreshHarness harness = await refreshingAtRest(
          tester,
          header: const TwoLevelHeader(),
          enableTwoLevel: true,
        );
        final TestGesture finger = await holdFingerUntilTheHeaderStopsFloating(
          tester,
          harness,
          completeDuration: kBaseHeaderCompleteDuration,
        );
        await returnToTheTopEdge(tester, harness, finger,
            headerHeight: twoLevelHeaderHeight);
        await finger.up();
        await expectCompletedUntilHidden(tester, harness);
        await expectIdleAndRefreshesAgain(tester, harness);
      },
      variant: bothPlatforms,
    );

    for (final (String name, Axis axis, bool reverse, TextDirection direction)
        in <(String, Axis, bool, TextDirection)>[
      ('a reversed list', Axis.vertical, true, TextDirection.ltr),
      ('a horizontal list', Axis.horizontal, false, TextDirection.ltr),
      ('a horizontal list in RTL', Axis.horizontal, false, TextDirection.rtl),
    ]) {
      testWidgets(
        'keeps the header completed while it is visible on $name',
        (WidgetTester tester) async {
          final RefreshHarness harness = await refreshingAtRest(
            tester,
            header: const BaseHeader(),
            scrollDirection: axis,
            reverse: reverse,
            textDirection: direction,
          );
          final TestGesture finger =
              await holdFingerUntilTheHeaderStopsFloating(
            tester,
            harness,
            completeDuration: kBaseHeaderCompleteDuration,
          );
          await returnToTheTopEdge(tester, harness, finger,
              headerHeight: baseHeaderHeight);
          await finger.up();
          await expectCompletedUntilHidden(tester, harness);
          await expectIdleAndRefreshesAgain(tester, harness);
        },
        variant: bothPlatforms,
      );
    }

    testWidgets(
      'keeps the header completed while it is visible with a zero '
      'completeDuration',
      (WidgetTester tester) async {
        final RefreshHarness harness = await refreshingAtRest(
          tester,
          header: const BaseHeader(completeDuration: Duration.zero),
        );
        final TestGesture finger = await holdFingerUntilTheHeaderStopsFloating(
          tester,
          harness,
          completeDuration: Duration.zero,
        );
        await returnToTheTopEdge(tester, harness, finger,
            headerHeight: baseHeaderHeight);
        await finger.up();
        await expectCompletedUntilHidden(tester, harness);
        await expectIdleAndRefreshesAgain(tester, harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'keeps the header completed while it is visible after '
      'refreshCompleted(resetFooterState: true), and the footer is idle',
      (WidgetTester tester) async {
        final RefreshHarness harness = await refreshingAtRest(
          tester,
          header: const BaseHeader(),
          footer: const BaseFooter(),
          enablePullUp: true,
        );
        harness.controller.loadNoData();
        await tester.pump();
        await tester.pump();
        expect(harness.footerStatus, LoadStatus.noMore);

        final TestGesture finger = await holdFingerUntilTheHeaderStopsFloating(
          tester,
          harness,
          completeDuration: kBaseHeaderCompleteDuration,
          resetFooterState: true,
        );
        expect(harness.footerStatus, LoadStatus.idle);
        await returnToTheTopEdge(tester, harness, finger,
            headerHeight: baseHeaderHeight);
        await finger.up();
        await expectCompletedUntilHidden(tester, harness);
        await expectIdleAndRefreshesAgain(tester, harness);
      },
      variant: bothPlatforms,
    );

    for (final (String name, Widget header) in <(String, Widget)>[
      ('BaseHeader front', const BaseHeader(refreshStyle: RefreshStyle.front)),
      ('MaterialHeader', const MaterialHeader()),
    ]) {
      testWidgets(
        'leaves $name idle and refreshing again',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await refreshingAtRest(tester, header: header);
          final TestGesture finger =
              await holdFingerUntilTheHeaderStopsFloating(
            tester,
            harness,
            completeDuration: header is MaterialHeader
                ? const Duration(milliseconds: 300)
                : kBaseHeaderCompleteDuration,
          );
          await finger.moveBy(const Offset(0, 40));
          await tester.pump(kFrame);
          await finger.up();
          await expectIdleAndRefreshesAgain(tester, harness);
        },
        variant: bothPlatforms,
      );
    }
  });

  group('Just after the header stops floating, before the next frame', () {
    testWidgets(
      'a header scrolled out of view becomes idle in that frame',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await refreshingAtRest(tester, header: const BaseHeader());
        final TestGesture finger = await holdFingerUntilTheHeaderStopsFloating(
          tester,
          harness,
          completeDuration: kBaseHeaderCompleteDuration,
          scrolled: 200,
        );
        await tester.pump(kFrame);
        expect(
            freshPosition(tester).pixels, closeTo(200 - baseHeaderHeight, 0.01),
            reason: 'the header must have given up its extent in that frame');
        expect(harness.headerStatus, RefreshStatus.idle);
        await finger.up();
        await expectIdleAndRefreshesAgain(tester, harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'removing the refresher leaves no error and no pending timer',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await refreshingAtRest(tester, header: const BaseHeader());
        final TestGesture finger = await holdFingerUntilTheHeaderStopsFloating(
          tester,
          harness,
          completeDuration: kBaseHeaderCompleteDuration,
        );
        await harness.unmount();
        await finger.up();
        await pumpFor(tester, const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a new controller ends idle and refreshes again',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await refreshingAtRest(tester, header: const BaseHeader());
        final TestGesture finger = await holdFingerUntilTheHeaderStopsFloating(
          tester,
          harness,
          completeDuration: kBaseHeaderCompleteDuration,
        );
        await finger.up();
        final RefreshController replacement = RefreshController();
        addTearDown(replacement.dispose);
        await harness.rebuild(controller: replacement);
        expect(tester.takeException(), isNull);
        await expectIdleAndRefreshesAgain(tester, harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'twoLevelComplete() on TwoLevelHeader ends idle and it refreshes again',
      (WidgetTester tester) async {
        final RefreshHarness harness = await refreshingAtRest(
          tester,
          header: const TwoLevelHeader(),
          enableTwoLevel: true,
        );
        final TestGesture finger = await holdFingerUntilTheHeaderStopsFloating(
          tester,
          harness,
          completeDuration: kBaseHeaderCompleteDuration,
        );
        await finger.up();
        harness.controller.twoLevelComplete();
        await pumpFor(tester, const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
        await expectIdleAndRefreshesAgain(tester, harness);
      },
      variant: bothPlatforms,
    );
  });
}
