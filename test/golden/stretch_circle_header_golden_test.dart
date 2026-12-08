@Tags(<String>['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

const String _component = 'stretch_circle_header';

// Lets the circle move to the centre of the band (300 ms) and the spinner draw
// a visible arc before the capture.
const Duration _spinnerTime = Duration(milliseconds: 500);

Future<RefreshHarness> _pumpHeader(
  WidgetTester tester,
  GoldenVariant variant,
) {
  return pumpForGolden(tester, variant, header: StretchCircleHeader());
}

// A user pull runs the header's ready animation (the circle moves to the
// centre of the band) before the status becomes refreshing.
Future<void> _pullToRefreshing(RefreshHarness harness) async {
  final WidgetTester tester = harness.tester;
  final TestGesture gesture = await slowPull(tester, kGoldenPullToRefresh);
  expect(harness.headerStatus, RefreshStatus.canRefresh);
  await release(tester, gesture);
  await pumpUntil(
    tester,
    () => harness.headerStatus == RefreshStatus.refreshing,
    harness: harness,
  );
}

void main() {
  goldenGroup('StretchCircleHeader', () {
    for (final GoldenVariant variant in goldenMatrix(includeRtl: false)) {
      group('$variant', () {
        // The band stretches only past its 70 pixel height, so the pull goes
        // past the trigger distance to show the stretch.
        testWidgets('pulling stretches the band below the circle',
            (WidgetTester tester) async {
          final RefreshHarness harness = await _pumpHeader(tester, variant);
          final TestGesture gesture =
              await pullAndHold(tester, kGoldenPullToRefresh);
          expect(harness.headerStatus, RefreshStatus.canRefresh);

          await expectGolden(
            tester,
            goldenPath(_component, 'pulling', variant),
          );
          await release(tester, gesture);
          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.refreshing,
            harness: harness,
          );
          await completeRefresh(harness);
        });

        testWidgets('refreshing shows the spinner inside the circle',
            (WidgetTester tester) async {
          final RefreshHarness harness = await _pumpHeader(tester, variant);
          await _pullToRefreshing(harness);
          await pumpFor(tester, _spinnerTime);

          await expectGolden(
            tester,
            goldenPath(_component, 'refreshing', variant),
          );
          await completeRefresh(harness);
        });
      });
    }
  });
}
