import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import 'helpers/helpers.dart';
import 'helpers/indicator_visuals.dart' show kStatusFadeSettle;

void main() {
  group('test helpers', () {
    testWidgets(
      'a slow pull arms refresh, release refreshes and completion returns '
      'the header to idle',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());
        expect(visibleHeaderExtent(tester), 0);

        final TestGesture gesture = await slowPull(tester, kPullToRefresh);
        expect(harness.headerStatus, RefreshStatus.canRefresh);
        await tester.pump(kStatusFadeSettle);
        expect(headerText(tester), 'Release to refresh');
        expect(visibleHeaderExtent(tester), greaterThan(0));

        await release(tester, gesture);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.refreshing,
          harness: harness,
        );
        expect(harness.refreshCalls, 1);
        await tester.pump(kStatusFadeSettle);
        expect(headerText(tester), 'Refreshing…');
        await pumpFor(tester, const Duration(milliseconds: 500));
        expect(visibleHeaderExtent(tester), moreOrLessEquals(60, epsilon: 1));

        await completeRefresh(harness);
        harness.expectHeaderLog(<RefreshStatus>[
          RefreshStatus.canRefresh,
          RefreshStatus.refreshing,
          RefreshStatus.completed,
          RefreshStatus.idle,
        ]);
        await pumpFor(tester, const Duration(milliseconds: 500));
        expect(visibleHeaderExtent(tester), 0);
        expect(harness.refreshCalls, 1);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a pull below the trigger distance springs back without refreshing',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());

        final TestGesture gesture = await slowPull(tester, kPullBelowTrigger);
        expect(harness.headerStatus, RefreshStatus.idle);
        await release(tester, gesture);
        await pumpFor(tester, const Duration(seconds: 1));

        expect(harness.refreshCalls, 0);
        harness.expectHeaderLog(<RefreshStatus>[]);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a fling to the end loads more and completeLoad collapses the footer',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          footer: const BaseFooter(),
          enablePullUp: true,
        );

        await flingToEnd(tester);
        expect(harness.footerStatus, LoadStatus.loading);
        expect(harness.loadCalls, 1);
        expect(footerText(tester), 'Loading…');
        expect(visibleFooterExtent(tester), greaterThan(0));

        await completeLoad(harness);
        expect(harness.footerLog.last, LoadStatus.idle);
        expect(harness.footerLog, contains(LoadStatus.loading));
        expect(footerText(tester), 'Pull up to load more');
        expect(harness.loadCalls, 1);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'completeLoad with noMore leaves the footer in noMore',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, enablePullUp: true);

        await flingToEnd(tester);
        await completeLoad(harness, to: LoadStatus.noMore);

        expect(harness.footerStatus, LoadStatus.noMore);
        expect(footerText(tester), 'No more data');
      },
    );

    testWidgets(
      'requestRefresh reaches refreshing within kRequestRefreshSettle',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());

        harness.controller.requestRefresh();
        await pumpFor(tester, kRequestRefreshSettle);

        expect(harness.headerStatus, RefreshStatus.refreshing);
        expect(harness.refreshCalls, 1);
        await completeRefresh(harness, failed: true);
        expect(harness.headerLog, contains(RefreshStatus.failed));
      },
      variant: bothPlatforms,
    );

    for (final Axis axis in Axis.values) {
      for (final bool reverse in <bool>[false, true]) {
        for (final TextDirection direction in TextDirection.values) {
          testWidgets(
            'slowPull arms refresh on a ${axis.toString().split('.').last} '
            '${reverse ? 'reversed ' : ''}list in '
            '${direction.toString().split('.').last}',
            (WidgetTester tester) async {
              final RefreshHarness harness = await pumpRefresher(
                tester,
                header: const BaseHeader(),
                scrollDirection: axis,
                reverse: reverse,
                textDirection: direction,
              );

              final TestGesture gesture =
                  await slowPull(tester, kPullToRefresh);
              expect(harness.headerStatus, RefreshStatus.canRefresh);
              expect(
                dragTowardsHeader(scrollAxisDirection(tester), 1),
                towardsHeader(
                  1,
                  axis: axis,
                  reverse: reverse,
                  textDirection: direction,
                ),
              );
              await release(tester, gesture);
              await pumpUntil(
                tester,
                () => harness.headerStatus == RefreshStatus.refreshing,
                harness: harness,
              );
              await completeRefresh(harness);
            },
          );
        }
      }
    }

    testWidgets(
      'rebuild keeps the refresher state and applies new flags',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());
        final ScrollPosition position = harness.position;
        expect(findFooter(), findsNothing);

        await harness.rebuild(enablePullUp: true);

        expect(findFooter(), findsOneWidget);
        expect(harness.position, same(position));
      },
    );

    testWidgets(
      'rebuild with a new controller moves the logs to it',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());
        final RefreshController next = RefreshController();
        addTearDown(next.dispose);

        await harness.rebuild(controller: next);
        next.refreshFailed();
        await tester.pump();

        expect(harness.controller, same(next));
        expect(harness.headerLog, <RefreshStatus>[RefreshStatus.failed]);
        // Not waiting for idle: after a controller swap the header currently
        // stays in the failed state. This smoke test only checks that
        // rebuild() rebinds the harness, so it drains the completion timer.
        await pumpFor(tester, const Duration(seconds: 1));
      },
    );

    testWidgets(
      'unmount removes the refresher and keeps the app shell',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(tester);

        await harness.unmount();

        expect(findRefresher().evaluate(), isEmpty);
        expect(find.byType(Scaffold), findsOneWidget);
      },
    );

    testWidgets(
      'the platform call recorder sees the refresh haptic',
      (WidgetTester tester) async {
        final PlatformCallRecorder calls = recordPlatformCalls(tester);
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          configuration: (Widget child) =>
              RefreshConfiguration(enableRefreshVibrate: true, child: child),
        );

        harness.controller.requestRefresh();
        await pumpFor(tester, kRequestRefreshSettle);

        expect(calls.hapticTypes, <String?>[null]);
        await completeRefresh(harness);
      },
    );

    testWidgets(
      'locale switches the pullex strings without flutter_localizations',
      (WidgetTester tester) async {
        await pumpRefresher(
          tester,
          header: const BaseHeader(),
          locale: const Locale('uk'),
        );

        expect(headerText(tester), 'Потягніть вниз, щоб оновити');
      },
    );

    for (final RefresherHost host in RefresherHost.values) {
      testWidgets(
        'the ${host.toString().split('.').last} host builds a BaseHeader '
        'refresher without errors',
        (WidgetTester tester) async {
          await pumpRefresher(
            tester,
            host: host,
            header: const BaseHeader(),
          );

          expect(tester.takeException(), isNull);
          expect(headerText(tester), 'Pull down to refresh');
        },
      );
    }

    testWidgets(
      'pumpUntil fails with the reason and the harness logs on timeout',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(tester);

        TestFailure? failure;
        try {
          await pumpUntil(
            tester,
            () => false,
            timeout: const Duration(milliseconds: 100),
            reason: 'never true',
            harness: harness,
          );
        } on TestFailure catch (error) {
          failure = error;
        }

        expect(
          failure?.message,
          allOf(contains('never true'), contains('header: ')),
        );
      },
    );

    test('goldenPath follows goldens/<component>/<state>_<theme>_<dir>', () {
      expect(
        goldenPath('base_header', 'refreshing', lightLtr,
            platform: TargetPlatform.iOS),
        'goldens/base_header/refreshing_light_ltr_ios.png',
      );
      expect(
        goldenMatrix().map((GoldenVariant variant) => '$variant'),
        <String>['light_ltr', 'light_rtl', 'dark_ltr', 'dark_rtl'],
      );
      expect(goldenMatrix(includeRtl: false), hasLength(2));
    });
  });
}
