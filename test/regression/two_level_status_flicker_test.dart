import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// A pull past twiceTriggerDistance passes canRefresh once and then stays in
// canTwoLevel; the status must not alternate on every drag frame.

// The default TwoLevelHeader height cannot reach twiceTriggerDistance with
// clamping physics, so a taller header keeps this test about notifications.
const double _headerHeight = 100;

void main() {
  group('holding a pull past twiceTriggerDistance', () {
    testWidgets(
      'one pull past twiceTriggerDistance notifies canRefresh and canTwoLevel '
      'once each',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const TwoLevelHeader(
            height: _headerHeight,
            twoLevelWidget: Text('second floor'),
          ),
          enableTwoLevel: true,
        );

        final TestGesture gesture = await slowPull(tester, 400, steps: 20);
        expect(harness.headerStatus, RefreshStatus.canTwoLevel,
            reason: harness.describe());
        for (int i = 0; i < 4; i++) {
          await gesture.moveBy(const Offset(0, 5));
          await tester.pump();
        }

        harness.expectHeaderLog(<RefreshStatus>[
          RefreshStatus.canRefresh,
          RefreshStatus.canTwoLevel,
        ]);

        await release(tester, gesture);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.twoLeveling,
          harness: harness,
        );
        harness.controller.twoLevelComplete();
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.idle,
          harness: harness,
        );
      },
      variant: bothPlatforms,
    );
  });
}
