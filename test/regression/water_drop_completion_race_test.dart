import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// WaterDropHeader runs a ready animation between the release and refreshing.
// A completion that arrives during that animation wins: the header must not
// switch to refreshing afterwards or call onRefresh.

void main() {
  group('completing during the WaterDropHeader ready animation', () {
    testWidgets(
      'refreshCompleted during the ready animation goes to completed and '
      'idle without calling onRefresh',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const WaterDropHeader());
        final TestGesture gesture = await slowPull(tester, kPullToRefresh);
        expect(harness.headerStatus, RefreshStatus.canRefresh,
            reason: harness.describe());
        await release(tester, gesture);
        await pumpFor(tester, const Duration(milliseconds: 100));
        expect(harness.headerStatus, RefreshStatus.canRefresh,
            reason: 'the ready animation should still be running.\n'
                '${harness.describe()}');
        harness.clearLogs();

        harness.controller.refreshCompleted();
        await pumpFor(tester, const Duration(seconds: 3));

        harness.expectHeaderLog(<RefreshStatus>[
          RefreshStatus.completed,
          RefreshStatus.idle,
        ]);
        expect(harness.refreshCalls, 0);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'refreshFailed during the ready animation goes to failed and idle '
      'without calling onRefresh',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const WaterDropHeader());
        final TestGesture gesture = await slowPull(tester, kPullToRefresh);
        await release(tester, gesture);
        await pumpFor(tester, const Duration(milliseconds: 100));
        expect(harness.headerStatus, RefreshStatus.canRefresh,
            reason: harness.describe());
        harness.clearLogs();

        harness.controller.refreshFailed();
        await pumpFor(tester, const Duration(seconds: 3));

        harness.expectHeaderLog(<RefreshStatus>[
          RefreshStatus.failed,
          RefreshStatus.idle,
        ]);
        expect(harness.refreshCalls, 0);
      },
      variant: bothPlatforms,
    );
  });
}
