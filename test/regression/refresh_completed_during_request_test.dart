import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// requestRefresh scrolls to the header first and only then reports
// refreshing. A result that arrives during that scroll wins: the header must
// not switch to refreshing afterwards or call onRefresh.

Future<RefreshHarness> _pumpAt(WidgetTester tester, double offset) async {
  final RefreshHarness harness =
      await pumpRefresher(tester, header: const BaseHeader());
  harness.position.jumpTo(offset);
  await tester.pump();
  return harness;
}

void main() {
  group('a refresh result during the requestRefresh scroll', () {
    for (final double offset in <double>[300, 0]) {
      testWidgets(
        'refreshCompleted during the requestRefresh scroll goes to completed '
        'and idle without calling onRefresh (from offset $offset)',
        (WidgetTester tester) async {
          final RefreshHarness harness = await _pumpAt(tester, offset);

          harness.controller.requestRefresh();
          await pumpFor(tester, const Duration(milliseconds: 200));
          harness.controller.refreshCompleted();
          await pumpFor(tester, const Duration(seconds: 2));

          harness.expectHeaderLog(<RefreshStatus>[
            RefreshStatus.completed,
            RefreshStatus.idle,
          ]);
          expect(harness.refreshCalls, 0);
        },
        variant: bothPlatforms,
      );
    }

    testWidgets(
      'refreshFailed during the requestRefresh scroll goes to failed and idle '
      'without calling onRefresh',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _pumpAt(tester, 300);

        harness.controller.requestRefresh();
        await pumpFor(tester, const Duration(milliseconds: 200));
        harness.controller.refreshFailed();
        await pumpFor(tester, const Duration(seconds: 2));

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
