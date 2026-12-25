import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';
// Footers with their own animations extend these; the barrel does not export
// them.
import 'package:pullex/src/internal/indicator_wrap.dart'
    show LoadIndicator, LoadIndicatorState;

import '../helpers/helpers.dart';

// A footer with LoadStyle.showWhenLoading keeps its space for
// completeDuration after a load and then collapses. A load requested during
// that wait needs the space again, so the end of the old load must not
// collapse the footer under it.

class _SelfFinishingFooter extends LoadIndicator {
  const _SelfFinishingFooter({super.key})
      : super(loadStyle: LoadStyle.showWhenLoading);

  @override
  State<_SelfFinishingFooter> createState() => _SelfFinishingFooterState();
}

class _SelfFinishingFooterState
    extends LoadIndicatorState<_SelfFinishingFooter> {
  @override
  Widget buildContent(BuildContext context, LoadStatus? mode) =>
      const SizedBox(height: 60);
}

Future<RefreshHarness> _loadingAtEnd(
  WidgetTester tester, {
  LoadStyle loadStyle = LoadStyle.showWhenLoading,
  Widget? footer,
}) async {
  final RefreshHarness harness = await pumpRefresher(
    tester,
    enablePullUp: true,
    footer: footer ?? BaseFooter(loadStyle: loadStyle),
  );
  harness.position.jumpTo(harness.position.maxScrollExtent);
  await tester.pump();
  unawaited(harness.controller.requestLoading());
  await _pumpUntilLoading(harness);
  await pumpFor(tester, const Duration(milliseconds: 500));
  expect(visibleFooterExtent(tester), greaterThan(59));
  return harness;
}

Future<void> _pumpUntilLoading(RefreshHarness harness) => pumpUntil(
      harness.tester,
      () => harness.footerStatus == LoadStatus.loading,
      harness: harness,
    );

Future<void> _expectSecondLoadInView(RefreshHarness harness) async {
  final WidgetTester tester = harness.tester;
  await _pumpUntilLoading(harness);
  await pumpFor(tester, const Duration(milliseconds: 1500));
  expect(harness.loadCalls, 2, reason: harness.describe());
  expect(harness.footerStatus, LoadStatus.loading, reason: harness.describe());
  expect(
    visibleFooterExtent(tester),
    greaterThan(59),
    reason: 'the footer must stay in view while onLoading runs.\n'
        '${harness.describe()}',
  );
}

void main() {
  group('requestLoading() while the footer of the last load collapses', () {
    for (final bool failed in <bool>[false, true]) {
      for (final bool needMove in <bool>[true, false]) {
        testWidgets(
          'needMove: $needMove, after ${failed ? 'loadFailed' : 'loadComplete'}'
          ', keeps the footer in view until its own result',
          (WidgetTester tester) async {
            final RefreshHarness harness = await _loadingAtEnd(tester);
            if (failed) {
              harness.controller.loadFailed();
            } else {
              harness.controller.loadComplete();
            }
            await pumpUntil(
              tester,
              () => harness.footerStatus != LoadStatus.loading,
              harness: harness,
            );
            await pumpFor(tester, const Duration(milliseconds: 100));

            unawaited(harness.controller.requestLoading(needMove: needMove));

            await _expectSecondLoadInView(harness);
            await completeLoad(harness);
            expect(visibleFooterExtent(tester), lessThan(1));
          },
          variant: bothPlatforms,
        );
      }
    }
  });

  testWidgets(
    'a footer with LoadStyle.showWhenLoading collapses after a load with no '
    'new request',
    (WidgetTester tester) async {
      final RefreshHarness harness = await _loadingAtEnd(tester);
      await completeLoad(harness);
      await pumpFor(tester, const Duration(seconds: 1));
      expect(visibleFooterExtent(tester), lessThan(1));
      expect(harness.footerStatus, LoadStatus.idle);
      expect(harness.loadCalls, 1);
    },
    variant: bothPlatforms,
  );

  testWidgets(
    'a footer with LoadStyle.showWhenLoading stays in view for a load '
    'requested after it collapsed',
    (WidgetTester tester) async {
      final RefreshHarness harness = await _loadingAtEnd(tester);
      await completeLoad(harness);
      await pumpFor(tester, const Duration(seconds: 1));
      unawaited(harness.controller.requestLoading());
      await _expectSecondLoadInView(harness);
    },
    variant: bothPlatforms,
  );

  testWidgets(
    'a footer with LoadStyle.showAlways stays in view for a load requested '
    'right after the last one',
    (WidgetTester tester) async {
      final RefreshHarness harness =
          await _loadingAtEnd(tester, loadStyle: LoadStyle.showAlways);
      harness.controller.loadComplete();
      await pumpUntil(
        tester,
        () => harness.footerStatus != LoadStatus.loading,
        harness: harness,
      );
      unawaited(harness.controller.requestLoading(needMove: false));
      await _expectSecondLoadInView(harness);
    },
    variant: bothPlatforms,
  );

  testWidgets(
    'finishLoading() called by a footer during its load collapses it',
    (WidgetTester tester) async {
      final GlobalKey<_SelfFinishingFooterState> footerKey =
          GlobalKey<_SelfFinishingFooterState>();
      final RefreshHarness harness = await _loadingAtEnd(
        tester,
        footer: _SelfFinishingFooter(key: footerKey),
      );

      footerKey.currentState!.finishLoading();
      await pumpFor(tester, const Duration(seconds: 1));

      expect(visibleFooterExtent(tester), lessThan(1));
      expect(harness.footerStatus, LoadStatus.loading);
      expect(harness.loadCalls, 1);

      harness.controller.loadComplete();
      await pumpFor(tester, const Duration(seconds: 1));
      expect(harness.footerStatus, LoadStatus.idle);
      expect(harness.position.outOfRange, isFalse);
    },
    variant: bothPlatforms,
  );
}
