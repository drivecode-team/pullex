import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';
import '../helpers/indicator_visuals.dart' show kStatusFadeSettle;

String _directionName(TextDirection direction) =>
    direction.toString().split('.').last;

void main() {
  group('reverse list', () {
    testWidgets(
      'reverse list: the header is at the bottom and pulling up refreshes',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          reverse: true,
        );
        expect(scrollAxisDirection(tester), AxisDirection.up);
        expect(towardsHeader(1, reverse: true), const Offset(0, -1));

        final TestGesture gesture = await slowPull(tester, kPullToRefresh);
        expect(harness.headerStatus, RefreshStatus.canRefresh);
        await tester.pump(kStatusFadeSettle);
        expect(headerText(tester), 'Release to refresh');
        expect(visibleHeaderExtent(tester), greaterThan(0));
        final Rect header = headerRect(tester);
        expect(header.top, greaterThan(kDefaultSurfaceSize.height / 2));
        expect(header.bottom, lessThanOrEqualTo(kDefaultSurfaceSize.height));

        await release(tester, gesture);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.refreshing,
          harness: harness,
        );
        expect(harness.refreshCalls, 1);
        await completeRefresh(harness);
        harness.expectHeaderLog(<RefreshStatus>[
          RefreshStatus.canRefresh,
          RefreshStatus.refreshing,
          RefreshStatus.completed,
          RefreshStatus.idle,
        ]);
      },
      variant: bothPlatforms,
    );
  });

  group('horizontal list', () {
    for (final TextDirection direction in TextDirection.values) {
      testWidgets(
        'horizontal list: pulling toward the leading edge refreshes and '
        'flinging to the end loads (${_directionName(direction)})',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(),
            footer: const BaseFooter(),
            enablePullUp: true,
            scrollDirection: Axis.horizontal,
            textDirection: direction,
          );
          final bool rtl = direction == TextDirection.rtl;
          expect(
            scrollAxisDirection(tester),
            rtl ? AxisDirection.left : AxisDirection.right,
          );

          final TestGesture gesture = await slowPull(tester, kPullToRefresh);
          expect(harness.headerStatus, RefreshStatus.canRefresh);
          expect(visibleHeaderExtent(tester), greaterThan(0));
          final Rect header = headerRect(tester);
          if (rtl) {
            expect(header.left, greaterThan(kDefaultSurfaceSize.width / 2));
          } else {
            expect(header.right, lessThan(kDefaultSurfaceSize.width / 2));
          }
          await release(tester, gesture);
          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.refreshing,
            harness: harness,
          );
          await completeRefresh(harness);
          expect(harness.refreshCalls, 1);

          await flingToEnd(tester);
          expect(harness.footerStatus, LoadStatus.loading);
          expect(harness.loadCalls, 1);
          expect(visibleFooterExtent(tester), greaterThan(0));
          await completeLoad(harness);
          expect(harness.footerStatus, LoadStatus.idle);
          expect(harness.loadCalls, 1);
        },
        variant: bothPlatforms,
      );
    }
  });
}
