@Tags(<String>['golden'])
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

const String _component = 'base_header';

// Holds the 60 pixel header fully in view while staying below the 80 pixel
// trigger distance on the golden surface (about 70 pixels of overscroll).
const double _pullBelowTrigger = 180;

// Lets the indeterminate spinner draw a visible arc before the capture.
const Duration _spinnerTime = Duration(milliseconds: 300);

// The completed and failed rows stay for `completeDuration` (600 ms); the
// capture happens well inside that window, after the 200 ms status
// cross-fade.
const Duration _resultTime = Duration(milliseconds: 250);

// At text scale 2.0 this wraps onto more lines than the 60 pixel header
// holds, so the header scales its content down to fit.
const String _overflowingText = 'Pull down to refresh the whole list of items';

Future<RefreshHarness> _pumpHeader(
  WidgetTester tester,
  GoldenVariant variant, {
  double textScale = 1.0,
  BaseHeader header = const BaseHeader(),
}) {
  return pumpForGolden(
    tester,
    variant,
    header: header,
    textScale: textScale,
  );
}

Future<void> _startRefresh(RefreshHarness harness) async {
  harness.controller.requestRefresh();
  await pumpFor(harness.tester, kRequestRefreshSettle);
  expect(harness.headerStatus, RefreshStatus.refreshing);
}

Future<void> _releaseIdlePull(WidgetTester tester, TestGesture gesture) async {
  await release(tester, gesture);
  await pumpFor(tester, const Duration(seconds: 1));
}

void main() {
  goldenGroup('BaseHeader', () {
    for (final GoldenVariant variant in goldenMatrix()) {
      group('$variant', () {
        testWidgets('idle shows the down arrow and the pull hint',
            (WidgetTester tester) async {
          final RefreshHarness harness = await _pumpHeader(tester, variant);
          final TestGesture gesture =
              await pullAndHold(tester, _pullBelowTrigger);
          expect(harness.headerStatus, RefreshStatus.idle);

          await expectGolden(tester, goldenPath(_component, 'idle', variant));
          await _releaseIdlePull(tester, gesture);
        });

        testWidgets('canRefresh shows the refresh icon and the release hint',
            (WidgetTester tester) async {
          final RefreshHarness harness = await _pumpHeader(tester, variant);
          final TestGesture gesture =
              await pullAndHold(tester, kGoldenPullToRefresh);
          expect(harness.headerStatus, RefreshStatus.canRefresh);

          await expectGolden(
            tester,
            goldenPath(_component, 'canRefresh', variant),
          );
          await release(tester, gesture);
          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.refreshing,
            harness: harness,
          );
          await completeRefresh(harness);
        });

        testWidgets(
          'refreshing shows the Cupertino activity indicator on iOS',
          (WidgetTester tester) async {
            final RefreshHarness harness = await _pumpHeader(tester, variant);
            await _startRefresh(harness);
            await pumpFor(tester, _spinnerTime);

            await expectGolden(
              tester,
              goldenPath(
                _component,
                'refreshing',
                variant,
                platform: TargetPlatform.iOS,
              ),
            );
            await completeRefresh(harness);
          },
          variant: TargetPlatformVariant.only(TargetPlatform.iOS),
        );

        testWidgets(
          'refreshing shows the circular progress indicator on Android',
          (WidgetTester tester) async {
            final RefreshHarness harness = await _pumpHeader(tester, variant);
            await _startRefresh(harness);
            await pumpFor(tester, _spinnerTime);

            await expectGolden(
              tester,
              goldenPath(
                _component,
                'refreshing',
                variant,
                platform: TargetPlatform.android,
              ),
            );
            await completeRefresh(harness);
          },
          variant: TargetPlatformVariant.only(TargetPlatform.android),
        );

        testWidgets('completed shows the check mark and the done text',
            (WidgetTester tester) async {
          final RefreshHarness harness = await _pumpHeader(tester, variant);
          await _startRefresh(harness);
          harness.controller.refreshCompleted();
          await tester.pump();
          await pumpFor(tester, _resultTime);
          expect(harness.headerStatus, RefreshStatus.completed);

          await expectGolden(
            tester,
            goldenPath(_component, 'completed', variant),
          );
          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.idle,
            harness: harness,
          );
        });

        testWidgets('failed shows the error icon and the failure text',
            (WidgetTester tester) async {
          final RefreshHarness harness = await _pumpHeader(tester, variant);
          await _startRefresh(harness);
          harness.controller.refreshFailed();
          await tester.pump();
          await pumpFor(tester, _resultTime);
          expect(harness.headerStatus, RefreshStatus.failed);

          await expectGolden(tester, goldenPath(_component, 'failed', variant));
          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.idle,
            harness: harness,
          );
        });

        testWidgets('an idle text that overflows is scaled down to fit',
            (WidgetTester tester) async {
          final RefreshHarness harness = await _pumpHeader(
            tester,
            variant,
            textScale: 2.0,
            header: const BaseHeader(idleText: _overflowingText),
          );
          final TestGesture gesture =
              await pullAndHold(tester, _pullBelowTrigger);
          expect(harness.headerStatus, RefreshStatus.idle);

          await expectGolden(
            tester,
            goldenPath(_component, 'idle_scaledToFit', variant),
          );
          await _releaseIdlePull(tester, gesture);
        });
      });
    }

    testWidgets('idle at text scale 2.0 keeps the row inside the header',
        (WidgetTester tester) async {
      final RefreshHarness harness =
          await _pumpHeader(tester, lightLtr, textScale: 2.0);
      final TestGesture gesture = await pullAndHold(tester, _pullBelowTrigger);
      expect(harness.headerStatus, RefreshStatus.idle);

      await expectGolden(
        tester,
        goldenPath(_component, 'idle_textScale2', lightLtr),
      );
      await _releaseIdlePull(tester, gesture);
    });
  });
}
