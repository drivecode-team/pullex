import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// In a horizontal list the header gets unbounded width, so the completed and
// failed rows must lay out without a width limit.

void main() {
  group('WaterDropHeader in a horizontal list', () {
    for (final bool failed in <bool>[false, true]) {
      final String rowName = failed ? 'failed' : 'completed';
      testWidgets(
        'reaches $rowName and returns to idle without exceptions',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const WaterDropHeader(),
            scrollDirection: Axis.horizontal,
          );

          await pull(tester, kPullToRefresh);
          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.refreshing,
            reason: 'the pull did not start a refresh',
            harness: harness,
          );
          if (failed) {
            harness.controller.refreshFailed();
          } else {
            harness.controller.refreshCompleted();
          }
          await tester.pump();
          await tester.pump(kFrame);

          expect(
            harness.headerStatus,
            failed ? RefreshStatus.failed : RefreshStatus.completed,
            reason: harness.describe(),
          );
          expect(
            find.text(
              failed ? 'Refresh failed' : 'Refresh completed',
              skipOffstage: false,
            ),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);

          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.idle,
            reason: 'the header did not return to idle',
            harness: harness,
          );
          expect(tester.takeException(), isNull);
        },
        variant: bothPlatforms,
      );
    }
  });
}
