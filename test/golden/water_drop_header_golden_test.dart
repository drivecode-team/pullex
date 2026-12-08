@Tags(<String>['golden'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

const String _component = 'water_drop_header';

// Stays below the 80 pixel trigger distance with the drop already stretched
// (it starts growing after 44 pixels of overscroll).
const double _pullBelowTrigger = 180;

// Lets the indeterminate spinner draw a visible arc before the capture.
const Duration _spinnerTime = Duration(milliseconds: 300);

// The completed and failed rows stay for `completeDuration` (600 ms); the
// capture happens well inside that window.
const Duration _resultTime = Duration(milliseconds: 100);

// A common phone width. At text scale 2.0 the German completed text fits next
// to the icon at full size, while the failed text has to shrink to fit.
const Size _narrowPhoneStrip = Size(360, 200);

// The override would otherwise reset the variant's text direction to the one
// of German.
Widget _german(Widget child) {
  return Builder(
    builder: (BuildContext context) => Localizations.override(
      context: context,
      locale: const Locale('de'),
      child: Directionality(
        textDirection: Directionality.of(context),
        child: child,
      ),
    ),
  );
}

Future<RefreshHarness> _pumpHeader(
  WidgetTester tester,
  GoldenVariant variant, {
  bool largeGermanText = false,
}) {
  return pumpForGolden(
    tester,
    variant,
    header: const WaterDropHeader(),
    configuration: largeGermanText ? _german : null,
    textScale: largeGermanText ? 2.0 : 1.0,
    surfaceSize: largeGermanText ? _narrowPhoneStrip : kGoldenSurfaceSize,
  );
}

Future<RefreshHarness> _pumpRefreshing(
  WidgetTester tester,
  GoldenVariant variant, {
  bool largeGermanText = false,
}) async {
  final RefreshHarness harness = await _pumpHeader(
    tester,
    variant,
    largeGermanText: largeGermanText,
  );
  harness.controller.requestRefresh();
  await pumpFor(tester, kRequestRefreshSettle);
  expect(harness.headerStatus, RefreshStatus.refreshing);
  return harness;
}

Future<void> _captureResult(
  WidgetTester tester,
  GoldenVariant variant, {
  required bool failed,
  bool largeGermanText = false,
}) async {
  final RefreshHarness harness = await _pumpRefreshing(
    tester,
    variant,
    largeGermanText: largeGermanText,
  );
  if (failed) {
    harness.controller.refreshFailed();
  } else {
    harness.controller.refreshCompleted();
  }
  await tester.pump();
  await pumpFor(tester, _resultTime);
  expect(
    harness.headerStatus,
    failed ? RefreshStatus.failed : RefreshStatus.completed,
  );

  final String state = failed ? 'failed' : 'completed';
  await expectGolden(
    tester,
    goldenPath(
      _component,
      largeGermanText ? '${state}_textScale2_de' : state,
      variant,
    ),
  );
  await pumpUntil(
    tester,
    () => harness.headerStatus == RefreshStatus.idle,
    harness: harness,
  );
}

void main() {
  goldenGroup('WaterDropHeader', () {
    for (final GoldenVariant variant in goldenMatrix(includeRtl: false)) {
      group('$variant', () {
        testWidgets('pulling stretches the drop around the idle icon',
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

        testWidgets('refreshing shows the platform spinner',
            (WidgetTester tester) async {
          final RefreshHarness harness = await _pumpRefreshing(tester, variant);
          await pumpFor(tester, _spinnerTime);

          await expectGolden(
            tester,
            goldenPath(_component, 'refreshing', variant),
          );
          await completeRefresh(harness);
        });

        testWidgets('completed shows the check mark and the done text',
            (WidgetTester tester) async {
          await _captureResult(tester, variant, failed: false);
        });

        testWidgets('failed shows the close icon and the failure text',
            (WidgetTester tester) async {
          await _captureResult(tester, variant, failed: true);
        });
      });
    }

    testWidgets('light_rtl completed keeps the icon and text row readable',
        (WidgetTester tester) async {
      await _captureResult(tester, lightRtl, failed: false);
    });

    for (final GoldenVariant variant in goldenMatrix()) {
      for (final bool failed in <bool>[false, true]) {
        testWidgets(
            '$variant ${failed ? 'failed' : 'completed'} at text scale 2.0 '
            'fits the German text next to the icon',
            (WidgetTester tester) async {
          await _captureResult(
            tester,
            variant,
            failed: failed,
            largeGermanText: true,
          );
        });
      }
    }
  });
}
