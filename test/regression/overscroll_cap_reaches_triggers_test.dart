import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';
import '../src/header_cases.dart' show LinkedHeader, LinkedHeaderState;

// With the default configuration every built-in header must be able to reach
// its triggers by a gesture on both platforms. Clamping physics cap the
// overscroll at maxOverScrollExtent plus the header height, which must not end
// below headerTriggerDistance or twiceTriggerDistance.

ScrollPosition _freshPosition(WidgetTester tester) =>
    tester.state<ScrollableState>(refresherScrollable()).position;

void main() {
  group('the overscroll limit leaves the triggers reachable', () {
    testWidgets(
      'the default TwoLevelHeader reaches canTwoLevel with a long pull',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const TwoLevelHeader(twoLevelWidget: Text('second floor')),
          enableTwoLevel: true,
        );

        final TestGesture gesture = await slowPull(tester, 400, steps: 20);

        expect(harness.headerStatus, RefreshStatus.canTwoLevel,
            reason: 'overscroll ${-_freshPosition(tester).pixels} px\n'
                '${harness.describe()}');
        await release(tester, gesture);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.twoLeveling,
          harness: harness,
        );
        expect(harness.twoLevelCalls, <bool>[true]);
        harness.controller.twoLevelComplete();
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.idle,
          harness: harness,
        );
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'HeaderLinkProxy with the default configuration reaches canRefresh '
      'and refreshes',
      (WidgetTester tester) async {
        final GlobalKey<LinkedHeaderState> linkKey =
            GlobalKey<LinkedHeaderState>();
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: HeaderLinkProxy(linkKey: linkKey),
          configuration: (Widget child) => Column(
            children: <Widget>[
              LinkedHeader(key: linkKey),
              Expanded(child: child),
            ],
          ),
        );

        final TestGesture gesture = await slowPull(tester, 400, steps: 20);

        expect(harness.headerStatus, RefreshStatus.canRefresh,
            reason: 'overscroll ${-_freshPosition(tester).pixels} px\n'
                '${harness.describe()}');
        await release(tester, gesture);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.refreshing,
          harness: harness,
        );
        expect(harness.refreshCalls, 1);
        await completeRefresh(harness);
      },
      variant: bothPlatforms,
    );
  });
}
