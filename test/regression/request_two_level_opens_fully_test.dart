import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// twoLeveling means the second floor is open: when the status changes to
// twoLeveling, the header covers the whole viewport.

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

Future<void> _expectOpenWhenTwoLeveling(RefreshHarness harness) async {
  final WidgetTester tester = harness.tester;
  await pumpUntil(
    tester,
    () => harness.headerStatus == RefreshStatus.twoLeveling,
    harness: harness,
  );
  final double viewport = tester.getSize(refresherScrollable()).height;

  expect(visibleHeaderExtent(tester), moreOrLessEquals(viewport, epsilon: 1),
      reason: 'twoLeveling was reported with '
          '${visibleHeaderExtent(tester).toStringAsFixed(1)} of '
          '$viewport px open');

  harness.controller.twoLevelComplete();
  await pumpUntil(
    tester,
    () => harness.headerStatus == RefreshStatus.idle,
    harness: harness,
  );
}

void main() {
  group('the second floor is open when twoLeveling is reported', () {
    testWidgets(
      'requestTwoLevel reports twoLeveling only when the second floor is '
      'fully open',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _pumpTwoLevel(tester);

        harness.controller.requestTwoLevel();

        await _expectOpenWhenTwoLeveling(harness);
        expect(harness.twoLevelCalls.first, isTrue);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'releasing in canTwoLevel reports twoLeveling only when the second '
      'floor is fully open',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _pumpTwoLevel(tester);
        final TestGesture gesture = await slowPull(tester, 400, steps: 20);
        expect(harness.headerStatus, RefreshStatus.canTwoLevel,
            reason: harness.describe());

        await release(tester, gesture);

        await _expectOpenWhenTwoLeveling(harness);
      },
      variant: bothPlatforms,
    );
  });
}
