import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// requestRefresh while the second floor is open must leave the second floor
// alone, the way requestTwoLevel leaves a running refresh alone: the status
// stays twoLeveling, onRefresh is not called and the returned future
// completes. Otherwise the second floor disappears without onTwoLevel(false).

void main() {
  group('requestRefresh while the second floor is open', () {
    testWidgets(
      'requestRefresh while twoLeveling keeps the second floor open without '
      'calling onRefresh',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const TwoLevelHeader(
            height: 100,
            twoLevelWidget: Text('second floor'),
          ),
          enableTwoLevel: true,
        );
        harness.controller.requestTwoLevel();
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.twoLeveling,
          harness: harness,
        );
        await pumpFor(tester, const Duration(milliseconds: 600));
        harness.clearLogs();

        bool completed = false;
        harness.controller.requestRefresh()?.then((_) => completed = true);
        await pumpFor(tester, const Duration(seconds: 1));

        expect(harness.headerStatus, RefreshStatus.twoLeveling,
            reason: harness.describe());
        harness.expectHeaderLog(<RefreshStatus>[]);
        expect(harness.refreshCalls, 0);
        expect(find.text('second floor'), findsOneWidget);
        expect(completed, isTrue,
            reason: 'the returned future did not complete');

        harness.controller.twoLevelComplete();
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.idle,
          harness: harness,
        );
        expect(harness.twoLevelCalls, <bool>[false]);
      },
      variant: bothPlatforms,
    );
  });
}
