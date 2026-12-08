@Tags(<String>['golden'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

const String _component = 'base_footer';

// A default requestLoading() reaches loading after its 50 ms delay and the
// 300 ms animation to the end of the list.
const Duration _requestLoadingSettle = Duration(milliseconds: 400);

// Lets the indeterminate spinner draw a visible arc before the capture.
const Duration _spinnerTime = Duration(milliseconds: 300);

// Lets the 200 ms status cross-fade end before the capture.
const Duration _fadeTime = Duration(milliseconds: 250);

// A showWhenLoading footer stays for `completeDuration` (300 ms) after
// loadComplete before it collapses; the capture happens inside that window,
// after the 200 ms status cross-fade.
const Duration _afterLoadTime = Duration(milliseconds: 250);

// At text scale 2.0 this wraps onto more lines than the 60 pixel footer
// holds, so the footer scales its content down to fit.
const String _overflowingText = 'Pull up to load the next page of items';

Future<RefreshHarness> _pumpFooter(
  WidgetTester tester,
  GoldenVariant variant, {
  double textScale = 1.0,
  LoadStyle loadStyle = LoadStyle.showAlways,
  String? idleText,
}) {
  return pumpForGolden(
    tester,
    variant,
    footer: BaseFooter(loadStyle: loadStyle, idleText: idleText),
    enablePullUp: true,
    textScale: textScale,
  );
}

// A jump is not a user drag, so the footer comes into view without arming
// loading.
Future<void> _jumpToEnd(RefreshHarness harness) async {
  final ScrollPosition position = harness.position;
  position.jumpTo(position.maxScrollExtent);
  await harness.tester.pump();
  expect(harness.footerStatus, LoadStatus.idle);
}

Future<void> _startLoading(RefreshHarness harness) async {
  harness.controller.requestLoading();
  await pumpFor(harness.tester, _requestLoadingSettle);
  expect(harness.footerStatus, LoadStatus.loading);
}

void main() {
  goldenGroup('BaseFooter', () {
    for (final GoldenVariant variant in goldenMatrix()) {
      group('$variant', () {
        testWidgets('idle shows the up arrow and the load hint',
            (WidgetTester tester) async {
          final RefreshHarness harness = await _pumpFooter(tester, variant);
          await _jumpToEnd(harness);

          await expectGolden(tester, goldenPath(_component, 'idle', variant));
        });

        testWidgets('canLoading shows the autorenew icon and the release hint',
            (WidgetTester tester) async {
          final RefreshHarness harness = await _pumpFooter(tester, variant);
          final ScrollPosition position = harness.position;
          position.jumpTo(position.maxScrollExtent - 100);
          await tester.pump();
          final TestGesture gesture = await slowPullUp(tester, 150);
          await tester.pump(_fadeTime);
          expect(harness.footerStatus, LoadStatus.canLoading);

          await expectGolden(
            tester,
            goldenPath(_component, 'canLoading', variant),
          );
          await release(tester, gesture);
          await pumpUntil(
            tester,
            () => harness.footerStatus == LoadStatus.loading,
            harness: harness,
          );
          await completeLoad(harness);
        });

        testWidgets(
          'loading shows the Cupertino activity indicator on iOS',
          (WidgetTester tester) async {
            final RefreshHarness harness = await _pumpFooter(tester, variant);
            await _startLoading(harness);
            await pumpFor(tester, _spinnerTime);

            await expectGolden(
              tester,
              goldenPath(
                _component,
                'loading',
                variant,
                platform: TargetPlatform.iOS,
              ),
            );
            await completeLoad(harness);
          },
          variant: TargetPlatformVariant.only(TargetPlatform.iOS),
        );

        testWidgets(
          'loading shows the circular progress indicator on Android',
          (WidgetTester tester) async {
            final RefreshHarness harness = await _pumpFooter(tester, variant);
            await _startLoading(harness);
            await pumpFor(tester, _spinnerTime);

            await expectGolden(
              tester,
              goldenPath(
                _component,
                'loading',
                variant,
                platform: TargetPlatform.android,
              ),
            );
            await completeLoad(harness);
          },
          variant: TargetPlatformVariant.only(TargetPlatform.android),
        );

        testWidgets('noMore shows the no-more-data text without an icon',
            (WidgetTester tester) async {
          final RefreshHarness harness = await _pumpFooter(tester, variant);
          await _startLoading(harness);
          await completeLoad(harness, to: LoadStatus.noMore);

          await expectGolden(tester, goldenPath(_component, 'noMore', variant));
        });

        testWidgets('failed shows the error icon and the failure text',
            (WidgetTester tester) async {
          final RefreshHarness harness = await _pumpFooter(tester, variant);
          await _startLoading(harness);
          await completeLoad(harness, to: LoadStatus.failed);

          await expectGolden(tester, goldenPath(_component, 'failed', variant));
        });

        testWidgets(
            'showWhenLoading keeps the footer blank while it collapses after '
            'loadComplete', (WidgetTester tester) async {
          final RefreshHarness harness = await _pumpFooter(
            tester,
            variant,
            loadStyle: LoadStyle.showWhenLoading,
          );
          await _startLoading(harness);
          harness.controller.loadComplete();
          await tester.pump();
          await tester.pump();
          await pumpFor(tester, _afterLoadTime);
          expect(harness.footerStatus, LoadStatus.idle);

          await expectGolden(
            tester,
            goldenPath(_component, 'idleAfterLoad', variant),
          );
          await pumpFor(tester, const Duration(seconds: 1));
        });

        testWidgets('an idle text that overflows is scaled down to fit',
            (WidgetTester tester) async {
          final RefreshHarness harness = await _pumpFooter(
            tester,
            variant,
            textScale: 2.0,
            idleText: _overflowingText,
          );
          await _jumpToEnd(harness);

          await expectGolden(
            tester,
            goldenPath(_component, 'idle_scaledToFit', variant),
          );
        });
      });
    }

    testWidgets('idle at text scale 2.0 keeps the row inside the footer',
        (WidgetTester tester) async {
      final RefreshHarness harness =
          await _pumpFooter(tester, lightLtr, textScale: 2.0);
      await _jumpToEnd(harness);

      await expectGolden(
        tester,
        goldenPath(_component, 'idle_textScale2', lightLtr),
      );
    });
  });
}
