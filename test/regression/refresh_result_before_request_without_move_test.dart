import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// requestRefresh(needMove: false) switches to refreshing in a microtask. A
// result reported before that microtask runs (data served from a cache in the
// same call stack) must win: the header shows the result and onRefresh is not
// called for a refresh that already finished.

void main() {
  group('a refresh result right after requestRefresh(needMove: false)', () {
    final Map<String, RefreshStatus> results = <String, RefreshStatus>{
      'refreshCompleted': RefreshStatus.completed,
      'refreshFailed': RefreshStatus.failed,
    };
    results.forEach((String method, RefreshStatus status) {
      testWidgets(
        '$method in the same call stack goes to ${status.toString().split('.').last} and idle '
        'without calling onRefresh',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, header: const BaseHeader());

          harness.controller.requestRefresh(needMove: false);
          if (status == RefreshStatus.completed) {
            harness.controller.refreshCompleted();
          } else {
            harness.controller.refreshFailed();
          }
          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.idle,
            harness: harness,
          );

          harness.expectHeaderLog(<RefreshStatus>[status, RefreshStatus.idle]);
          expect(harness.refreshCalls, 0);
        },
        variant: bothPlatforms,
      );
    });

    testWidgets(
      'refreshToIdle in the same call stack stays idle without calling '
      'onRefresh, and a later pull still refreshes',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());

        harness.controller.requestRefresh(needMove: false);
        harness.controller.refreshToIdle();
        await pumpFor(tester, const Duration(seconds: 1));

        expect(harness.headerStatus, RefreshStatus.idle,
            reason: harness.describe());
        expect(harness.refreshCalls, 0, reason: harness.describe());
        harness.expectHeaderLog(<RefreshStatus>[]);

        // The cancelled request must not leave the header floating, which
        // would ignore every later pull.
        await pull(tester, kPullToRefresh);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.refreshing,
          reason: 'a pull after the cancelled request did not refresh',
          harness: harness,
        );
        expect(harness.refreshCalls, 1, reason: harness.describe());
        await completeRefresh(harness);
        expect(tester.takeException(), isNull);
      },
      variant: bothPlatforms,
    );
  });
}
