import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/helpers.dart';

// The default TwoLevelHeader is 80 pixels tall, which caps a clamping pull at
// 140 pixels, short of twiceTriggerDistance (150); the example app uses 100.
const double kTwoLevelHeaderHeight = 100;

const double kPullToTwoLevel = 400;

Future<RefreshHarness> pumpTwoLevel(
  WidgetTester tester, {
  TwoLevelDisplayAlignment alignment = TwoLevelDisplayAlignment.fromBottom,
  bool enablePullDown = true,
  ConfigurationWrapper? configuration,
}) {
  return pumpRefresher(
    tester,
    header: TwoLevelHeader(
      height: kTwoLevelHeaderHeight,
      displayAlignment: alignment,
      twoLevelWidget: const Text('second floor'),
    ),
    enableTwoLevel: true,
    enablePullDown: enablePullDown,
    configuration: configuration,
  );
}

Future<void> openSecondFloor(
    WidgetTester tester, RefreshHarness harness) async {
  final TestGesture gesture =
      await slowPull(tester, kPullToTwoLevel, steps: 20);
  expect(harness.headerStatus, RefreshStatus.canTwoLevel,
      reason: harness.describe());
  await release(tester, gesture);
  await pumpUntil(
    tester,
    () => harness.headerStatus == RefreshStatus.twoLeveling,
    reason: 'the second floor did not open',
    harness: harness,
  );
}

Future<void> closeSecondFloor(WidgetTester tester, RefreshHarness harness) {
  harness.controller.twoLevelComplete();
  return pumpUntil(
    tester,
    () => harness.headerStatus == RefreshStatus.idle,
    reason: 'the second floor did not close',
    harness: harness,
  );
}

bool secondFloorShown() =>
    find.text('second floor', skipOffstage: false).evaluate().isNotEmpty;

void main() {
  group('two-level', () {
    testWidgets(
      'pulling past twiceTriggerDistance enters canTwoLevel',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpTwoLevel(tester);

        final TestGesture gesture =
            await slowPull(tester, kPullToTwoLevel, steps: 20);

        expect(-harness.position.pixels, greaterThanOrEqualTo(150));
        expect(harness.headerStatus, RefreshStatus.canTwoLevel);
        expect(harness.headerLog.first, RefreshStatus.canRefresh);
        expect(harness.headerLog, contains(RefreshStatus.canTwoLevel));
        expect(harness.twoLevelCalls, isEmpty);
        expect(harness.refreshCalls, 0);

        await release(tester, gesture);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.twoLeveling,
          harness: harness,
        );
        await closeSecondFloor(tester, harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'pulling past the trigger but not past twiceTriggerDistance enters '
      'canRefresh and refreshes on release',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpTwoLevel(tester);

        final TestGesture gesture = await slowPull(tester, kPullToRefresh);
        expect(-harness.position.pixels, lessThan(150));
        expect(harness.headerStatus, RefreshStatus.canRefresh);

        await release(tester, gesture);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.refreshing,
          harness: harness,
        );
        expect(harness.refreshCalls, 1);
        expect(harness.twoLevelCalls, isEmpty);
        await completeRefresh(harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'releasing in canTwoLevel goes through twoLevelOpening to twoLeveling '
      'and calls onTwoLevel with true',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpTwoLevel(tester);
        final TestGesture gesture =
            await slowPull(tester, kPullToTwoLevel, steps: 20);
        harness.clearLogs();

        await release(tester, gesture);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.twoLeveling,
          harness: harness,
        );
        await pumpFor(tester, const Duration(milliseconds: 500));

        harness.expectHeaderLog(<RefreshStatus>[
          RefreshStatus.twoLevelOpening,
          RefreshStatus.twoLeveling,
        ]);
        expect(harness.twoLevelCalls, <bool>[true]);
        expect(harness.refreshCalls, 0);
        expect(harness.controller.isTwoLevel, isTrue);
        expect(harness.position.pixels, 0);
        expect(find.text('item 0'), findsNothing,
            reason: 'the second floor should cover the viewport');
        await closeSecondFloor(tester, harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'dragging up past closeTwoLevelDistance while twoLeveling closes the '
      'second floor',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpTwoLevel(tester);
        await openSecondFloor(tester, harness);
        harness.clearLogs();

        final TestGesture gesture = await slowPullUp(tester, 600, steps: 20);
        expect(harness.position.pixels, greaterThan(80));
        await release(tester, gesture);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.idle,
          harness: harness,
        );

        harness.expectHeaderLog(<RefreshStatus>[
          RefreshStatus.twoLevelClosing,
          RefreshStatus.idle,
        ]);
        expect(harness.twoLevelCalls, <bool>[false]);
        await pumpFor(tester, const Duration(milliseconds: 500));
        expect(harness.position.pixels, 0);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'dragging up less than closeTwoLevelDistance while twoLeveling keeps '
      'the second floor open',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpTwoLevel(tester);
        await openSecondFloor(tester, harness);
        harness.clearLogs();

        final TestGesture gesture = await slowPullUp(tester, 100, steps: 5);
        expect(harness.position.pixels, inExclusiveRange(0, 80));
        await release(tester, gesture);
        await pumpUntil(
          tester,
          () => !harness.position.isScrollingNotifier.value,
          harness: harness,
        );

        expect(harness.headerStatus, RefreshStatus.twoLeveling);
        harness.expectHeaderLog(<RefreshStatus>[]);
        expect(harness.position.pixels, moreOrLessEquals(0, epsilon: 0.5));
        await closeSecondFloor(tester, harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'twoLevelComplete goes through twoLevelClosing to idle and calls '
      'onTwoLevel with false',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpTwoLevel(tester);
        await openSecondFloor(tester, harness);
        harness.clearLogs();

        harness.controller.twoLevelComplete();
        await tester.pump();
        expect(harness.headerStatus, RefreshStatus.twoLevelClosing);
        expect(harness.controller.isTwoLevel, isTrue);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.idle,
          harness: harness,
        );

        harness.expectHeaderLog(<RefreshStatus>[
          RefreshStatus.twoLevelClosing,
          RefreshStatus.idle,
        ]);
        expect(harness.twoLevelCalls, <bool>[false]);
        expect(harness.controller.isTwoLevel, isFalse);
        await pumpFor(tester, const Duration(milliseconds: 500));
        expect(harness.position.pixels, 0);
        expect(
          tester.getTopLeft(find.text('item 0')).dy,
          tester.getTopLeft(harness.scrollable).dy,
        );
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'enableTwoLevel without pull-down stays idle below '
      'twiceTriggerDistance',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpTwoLevel(tester, enablePullDown: false);
        expect(findHeader(), findsOneWidget);

        final TestGesture gesture = await slowPull(tester, kPullToRefresh);
        expect(-harness.position.pixels, inExclusiveRange(80, 150));
        expect(harness.headerStatus, RefreshStatus.idle);
        await release(tester, gesture);
        await pumpFor(tester, const Duration(seconds: 1));

        harness.expectHeaderLog(<RefreshStatus>[]);
        expect(harness.refreshCalls, 0);
        expect(harness.twoLevelCalls, isEmpty);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'enableTwoLevel without pull-down still opens the second floor past '
      'twiceTriggerDistance',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpTwoLevel(tester, enablePullDown: false);

        await openSecondFloor(tester, harness);

        expect(harness.headerLog, isNot(contains(RefreshStatus.canRefresh)));
        expect(harness.twoLevelCalls, <bool>[true]);
        await closeSecondFloor(tester, harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'enableScrollWhenTwoLevel false blocks scrolling while twoLeveling',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpTwoLevel(
          tester,
          configuration: (Widget child) => RefreshConfiguration(
              enableScrollWhenTwoLevel: false, child: child),
        );
        await openSecondFloor(tester, harness);

        await tester.drag(harness.scrollable, const Offset(0, -600));
        await tester.pump();
        expect(harness.position.pixels, 0);
        await pumpFor(tester, const Duration(seconds: 1));

        expect(harness.headerStatus, RefreshStatus.twoLeveling);
        expect(harness.position.pixels, 0);
        await closeSecondFloor(tester, harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'enableScrollWhenTwoLevel true lets the user drag while twoLeveling',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpTwoLevel(tester);
        await openSecondFloor(tester, harness);

        final TestGesture gesture = await slowPullUp(tester, 100, steps: 5);
        expect(harness.position.pixels, greaterThan(0));
        await release(tester, gesture);
        await pumpFor(tester, const Duration(seconds: 1));
        await closeSecondFloor(tester, harness);
      },
      variant: bothPlatforms,
    );

    for (final TwoLevelDisplayAlignment alignment in <TwoLevelDisplayAlignment>[
      TwoLevelDisplayAlignment.fromBottom,
      TwoLevelDisplayAlignment.fromTop,
    ]) {
      testWidgets(
        'TwoLevelHeader shows twoLevelWidget only in two-level states for '
        'fromBottom and fromTop (${alignment.toString().split('.').last})',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpTwoLevel(tester, alignment: alignment);
          final Map<RefreshStatus, Set<bool>> shown =
              <RefreshStatus, Set<bool>>{};
          void sample() {
            final RefreshStatus? status = harness.headerStatus;
            if (status != null) {
              shown.putIfAbsent(status, () => <bool>{}).add(secondFloorShown());
            }
          }

          sample();
          final TestGesture gesture =
              await slowPull(tester, kPullToRefresh, steps: 10);
          sample();
          for (int i = 0; i < 20; i++) {
            await gesture.moveBy(const Offset(0, 20));
            await tester.pump();
            sample();
          }
          expect(harness.headerStatus, RefreshStatus.canTwoLevel);
          await release(tester, gesture);
          await pumpUntil(
            tester,
            () {
              sample();
              return harness.headerStatus == RefreshStatus.twoLeveling;
            },
            harness: harness,
          );
          sample();
          harness.controller.twoLevelComplete();
          await pumpUntil(
            tester,
            () {
              sample();
              return harness.headerStatus == RefreshStatus.idle;
            },
            harness: harness,
          );
          await tester.pump();
          sample();

          expect(shown, <RefreshStatus, Set<bool>>{
            RefreshStatus.idle: <bool>{false},
            RefreshStatus.canRefresh: <bool>{false},
            RefreshStatus.canTwoLevel: <bool>{false},
            RefreshStatus.twoLevelOpening: <bool>{true},
            RefreshStatus.twoLeveling: <bool>{true},
            RefreshStatus.twoLevelClosing: <bool>{true},
          });
        },
        variant: bothPlatforms,
      );
    }
  });
}
