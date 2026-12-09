import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// requestTwoLevel opens the second floor only from a resting header. While a
// refresh is running or finishing, or the second floor is already open, it
// leaves the status alone, does not call onTwoLevel and still completes its
// future.

const double _headerHeight = 100;

Future<RefreshHarness> _pumpTwoLevel(WidgetTester tester) {
  return pumpRefresher(
    tester,
    header: const TwoLevelHeader(
      height: _headerHeight,
      twoLevelWidget: Text('second floor'),
    ),
    enableTwoLevel: true,
  );
}

Future<void> _pullToRefreshing(RefreshHarness harness) async {
  final WidgetTester tester = harness.tester;
  final TestGesture gesture = await slowPull(tester, kPullToRefresh);
  expect(harness.headerStatus, RefreshStatus.canRefresh,
      reason: harness.describe());
  await release(tester, gesture);
  await pumpUntil(
    tester,
    () => harness.headerStatus == RefreshStatus.refreshing,
    harness: harness,
  );
  harness.clearLogs();
}

// Calls requestTwoLevel, checks that nothing changed for 600 ms and that the
// returned future completed.
Future<void> _requestTwoLevelChangesNothing(
  RefreshHarness harness,
  RefreshStatus status,
) async {
  final WidgetTester tester = harness.tester;
  bool completed = false;
  harness.controller.requestTwoLevel().then((_) => completed = true);

  expect(harness.headerStatus, status, reason: harness.describe());
  await pumpFor(tester, const Duration(milliseconds: 600));

  expect(harness.headerStatus, status, reason: harness.describe());
  harness.expectHeaderLog(<RefreshStatus>[]);
  expect(harness.twoLevelCalls, isEmpty);
  expect(completed, isTrue, reason: 'the returned future did not complete');
}

void main() {
  group('requestTwoLevel while the header is busy', () {
    testWidgets(
      'requestTwoLevel while refreshing keeps refreshing and a later '
      'refreshCompleted still goes to completed and idle',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _pumpTwoLevel(tester);
        await _pullToRefreshing(harness);

        await _requestTwoLevelChangesNothing(harness, RefreshStatus.refreshing);

        await completeRefresh(harness);
        harness.expectHeaderLog(<RefreshStatus>[
          RefreshStatus.completed,
          RefreshStatus.idle,
        ]);
        expect(harness.twoLevelCalls, isEmpty);
        expect(harness.refreshCalls, 1);
      },
      variant: bothPlatforms,
    );

    final Map<String, RefreshStatus> finishing = <String, RefreshStatus>{
      'completed': RefreshStatus.completed,
      'failed': RefreshStatus.failed,
    };
    finishing.forEach((String name, RefreshStatus status) {
      testWidgets(
        'requestTwoLevel while $name keeps $name until the header is idle',
        (WidgetTester tester) async {
          final RefreshHarness harness = await _pumpTwoLevel(tester);
          await _pullToRefreshing(harness);
          if (status == RefreshStatus.completed) {
            harness.controller.refreshCompleted();
          } else {
            harness.controller.refreshFailed();
          }
          await tester.pump();
          harness.clearLogs();

          await _requestTwoLevelChangesNothing(harness, status);

          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.idle,
            harness: harness,
          );
          harness.expectHeaderLog(<RefreshStatus>[RefreshStatus.idle]);
          expect(harness.twoLevelCalls, isEmpty);
        },
        variant: bothPlatforms,
      );
    });

    testWidgets(
      'requestTwoLevel while the second floor is open keeps twoLeveling',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _pumpTwoLevel(tester);
        harness.controller.requestTwoLevel();
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.twoLeveling,
          harness: harness,
        );
        await pumpFor(tester, const Duration(milliseconds: 600));
        harness.clearLogs();

        await _requestTwoLevelChangesNothing(
          harness,
          RefreshStatus.twoLeveling,
        );

        harness.controller.twoLevelComplete();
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
      },
      variant: bothPlatforms,
    );
  });
}
