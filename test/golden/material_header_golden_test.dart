@Tags(<String>['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

const String _component = 'material_header';

// Stays below the 80 pixel trigger distance, so the progress arc is drawn
// partially and follows the pull.
const double _pullBelowTrigger = 180;

// Lets the indeterminate spinner draw a visible arc before the capture.
const Duration _spinnerTime = Duration(milliseconds: 300);

Future<RefreshHarness> _pumpHeader(
  WidgetTester tester,
  GoldenVariant variant,
) {
  return pumpForGolden(tester, variant, header: const MaterialHeader());
}

Future<void> _captureRefreshing(
  WidgetTester tester,
  GoldenVariant variant,
) async {
  final RefreshHarness harness = await _pumpHeader(tester, variant);
  harness.controller.requestRefresh();
  await pumpFor(tester, kRequestRefreshSettle);
  expect(harness.headerStatus, RefreshStatus.refreshing);
  await pumpFor(tester, _spinnerTime);

  await expectGolden(tester, goldenPath(_component, 'refreshing', variant));
  await completeRefresh(harness);
}

void main() {
  goldenGroup('MaterialHeader', () {
    for (final GoldenVariant variant in goldenMatrix(includeRtl: false)) {
      group('$variant', () {
        testWidgets('pulling shows the partial progress arc',
            (WidgetTester tester) async {
          final RefreshHarness harness = await _pumpHeader(tester, variant);
          final TestGesture gesture =
              await pullAndHold(tester, _pullBelowTrigger);
          expect(harness.headerStatus, RefreshStatus.idle);

          await expectGolden(
            tester,
            goldenPath(_component, 'pulling', variant),
          );
          await release(tester, gesture);
          await pumpFor(tester, const Duration(seconds: 1));
        });

        testWidgets('refreshing shows the spinning progress indicator',
            (WidgetTester tester) async {
          await _captureRefreshing(tester, variant);
        });
      });
    }
  });

  // Text direction does not move a header vertically, so only the refreshing
  // state is recorded in RTL.
  goldenGroup('MaterialHeader in RTL', () {
    for (final GoldenVariant variant in goldenMatrix()
        .where((GoldenVariant variant) => variant.directionName == 'rtl')) {
      testWidgets('$variant refreshing shows the spinning progress indicator',
          (WidgetTester tester) async {
        await _captureRefreshing(tester, variant);
      });
    }
  });
}
