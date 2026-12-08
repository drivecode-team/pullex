@Tags(<String>['golden'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

const String _component = 'two_level_header';

// Overscroll friction on the 200 pixel golden surface is steep, so reaching
// the 150 pixel twiceTriggerDistance takes a long pull (about 170 pixels).
const double _pullToTwoLevel = 2000;

// Lets the 200 ms status cross-fade end before the capture.
const Duration _hold = Duration(milliseconds: 250);

// Extra settle time after twoLeveling, so the capture never depends on the
// exact frame in which the opening scroll ends.
const Duration _openSettle = Duration(milliseconds: 500);

const Widget _secondFloor = ColoredBox(
  color: Color(0xFF3F51B5),
  child: Center(
    child: Text(
      'Second floor',
      style: TextStyle(color: Color(0xFFFFFFFF)),
    ),
  ),
);

Future<RefreshHarness> _pumpHeader(
  WidgetTester tester,
  GoldenVariant variant,
) {
  return pumpForGolden(
    tester,
    variant,
    header: const TwoLevelHeader(twoLevelWidget: _secondFloor),
    enableTwoLevel: true,
  );
}

Future<void> _closeTwoLevel(RefreshHarness harness) async {
  harness.controller.twoLevelComplete();
  await pumpUntil(
    harness.tester,
    () => harness.headerStatus == RefreshStatus.idle,
    harness: harness,
  );
}

void main() {
  // Recorded with iOS physics only. Android reaches canTwoLevel too, but its
  // goldens are not recorded yet.
  goldenGroup('TwoLevelHeader (iOS physics)', () {
    for (final GoldenVariant variant in goldenMatrix(includeRtl: false)) {
      group('$variant', () {
        testWidgets(
          'canTwoLevel shows the second-floor hint on the decoration',
          (WidgetTester tester) async {
            final RefreshHarness harness = await _pumpHeader(tester, variant);
            final TestGesture gesture = await pullAndHold(
              tester,
              _pullToTwoLevel,
              steps: 20,
              hold: _hold,
            );
            expect(harness.headerStatus, RefreshStatus.canTwoLevel);

            await expectGolden(
              tester,
              goldenPath(_component, 'canTwoLevel', variant),
            );
            await release(tester, gesture);
            await pumpUntil(
              tester,
              () => harness.headerStatus == RefreshStatus.twoLeveling,
              harness: harness,
            );
            await _closeTwoLevel(harness);
          },
          variant: TargetPlatformVariant.only(TargetPlatform.iOS),
        );

        testWidgets(
          'twoLeveling shows the second-floor widget over the viewport',
          (WidgetTester tester) async {
            final RefreshHarness harness = await _pumpHeader(tester, variant);
            harness.controller.requestTwoLevel();
            await pumpUntil(
              tester,
              () => harness.headerStatus == RefreshStatus.twoLeveling,
              harness: harness,
            );
            await pumpFor(tester, _openSettle);
            expect(visibleHeaderExtent(tester), kGoldenSurfaceSize.height);

            await expectGolden(
              tester,
              goldenPath(_component, 'twoLeveling', variant),
            );
            await _closeTwoLevel(harness);
          },
          variant: TargetPlatformVariant.only(TargetPlatform.iOS),
        );
      });
    }
  });
}
