@Tags(<String>['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

const String _component = 'water_drop_material_header';

// Stays below the 80 pixel trigger distance, so the drop is stretched but the
// header has not armed yet.
const double _pullBelowTrigger = 180;

// Covers the 550 ms bounce of the drop into its resting place and lands where
// the indeterminate arc is long enough to see.
const Duration _spinnerTime = Duration(milliseconds: 1200);

Future<RefreshHarness> _pumpHeader(
  WidgetTester tester,
  GoldenVariant variant,
) {
  return pumpForGolden(tester, variant,
      header: const WaterDropMaterialHeader());
}

void main() {
  goldenGroup('WaterDropMaterialHeader', () {
    for (final GoldenVariant variant in goldenMatrix(includeRtl: false)) {
      group('$variant', () {
        testWidgets('pulling stretches the drop under the progress arc',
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
          final RefreshHarness harness = await _pumpHeader(tester, variant);
          harness.controller.requestRefresh();
          await pumpFor(tester, kRequestRefreshSettle);
          expect(harness.headerStatus, RefreshStatus.refreshing);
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
