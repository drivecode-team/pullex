import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';
import '../helpers/indicator_visuals.dart' show kStatusFadeSettle;

// GitHub issue #10: the header text and icon stay on the idle prompt while
// the controller moves through canRefresh, refreshing and completed.

Finder inHeader(Finder matching) =>
    find.descendant(of: findHeader(), matching: matching, skipOffstage: false);

Finder headerIcon(IconData icon) =>
    inHeader(find.byIcon(icon, skipOffstage: false));

Finder platformSpinner() => inHeader(
      find.byType(
        defaultTargetPlatform == TargetPlatform.iOS
            ? CupertinoActivityIndicator
            : CircularProgressIndicator,
        skipOffstage: false,
      ),
    );

void expectHeader(
  WidgetTester tester,
  RefreshHarness harness, {
  required RefreshStatus status,
  required String text,
  required Finder icon,
}) {
  expect(harness.headerStatus, status, reason: harness.describe());
  expect(
    headerText(tester),
    text,
    reason: 'The header status is $status but the header shows '
        '"${headerText(tester)}".',
  );
  expect(icon, findsOneWidget, reason: 'The header icon for $status.');
}

Future<TestGesture> pullToCanRefresh(
  WidgetTester tester,
  RefreshHarness harness,
) async {
  final TestGesture gesture = await slowPull(tester, kPullToRefresh);
  expect(harness.headerStatus, RefreshStatus.canRefresh,
      reason: harness.describe());
  await tester.pump(kStatusFadeSettle);
  return gesture;
}

Future<void> releaseToRefreshing(
  WidgetTester tester,
  RefreshHarness harness,
  TestGesture gesture,
) async {
  await release(tester, gesture);
  await pumpUntil(
    tester,
    () => harness.headerStatus == RefreshStatus.refreshing,
    harness: harness,
  );
  await tester.pump();
  await tester.pump(kStatusFadeSettle);
}

Future<void> finishRefresh(
  WidgetTester tester,
  RefreshHarness harness, {
  bool failed = false,
}) async {
  if (failed) {
    harness.controller.refreshFailed();
  } else {
    harness.controller.refreshCompleted();
  }
  await tester.pump();
  await tester.pump(kStatusFadeSettle);
}

Future<void> waitForIdle(WidgetTester tester, RefreshHarness harness) async {
  await pumpUntil(
    tester,
    () => harness.headerStatus == RefreshStatus.idle,
    harness: harness,
  );
  await tester.pump();
  await tester.pump(kStatusFadeSettle);
}

void main() {
  group('issue #10: refresh indicator not updating', () {
    testWidgets(
      'BaseHeader text and icon follow idle, canRefresh, refreshing, '
      'completed and idle',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());
        expectHeader(
          tester,
          harness,
          status: RefreshStatus.idle,
          text: 'Pull down to refresh',
          icon: headerIcon(Icons.arrow_downward),
        );

        final TestGesture gesture = await pullToCanRefresh(tester, harness);
        expectHeader(
          tester,
          harness,
          status: RefreshStatus.canRefresh,
          text: 'Release to refresh',
          icon: headerIcon(Icons.refresh),
        );

        await releaseToRefreshing(tester, harness, gesture);
        expectHeader(
          tester,
          harness,
          status: RefreshStatus.refreshing,
          text: 'Refreshing…',
          icon: platformSpinner(),
        );

        await finishRefresh(tester, harness);
        expectHeader(
          tester,
          harness,
          status: RefreshStatus.completed,
          text: 'Refresh completed',
          icon: headerIcon(Icons.done),
        );

        await waitForIdle(tester, harness);
        expectHeader(
          tester,
          harness,
          status: RefreshStatus.idle,
          text: 'Pull down to refresh',
          icon: headerIcon(Icons.arrow_downward),
        );
        expect(harness.refreshCalls, 1);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'custom texts and icons are shown in each state',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(
            idleText: 'Swipe for news',
            releaseText: 'Let go for news',
            refreshingText: 'Fetching news',
            completeText: 'News is fresh',
            failedText: 'News is stale',
            idleIcon: Icon(Icons.south),
            releaseIcon: Icon(Icons.north),
            refreshingIcon: Icon(Icons.hourglass_top),
            completeIcon: Icon(Icons.check_circle),
            failedIcon: Icon(Icons.cancel),
          ),
        );
        expectHeader(
          tester,
          harness,
          status: RefreshStatus.idle,
          text: 'Swipe for news',
          icon: headerIcon(Icons.south),
        );

        TestGesture gesture = await pullToCanRefresh(tester, harness);
        expectHeader(
          tester,
          harness,
          status: RefreshStatus.canRefresh,
          text: 'Let go for news',
          icon: headerIcon(Icons.north),
        );

        await releaseToRefreshing(tester, harness, gesture);
        expectHeader(
          tester,
          harness,
          status: RefreshStatus.refreshing,
          text: 'Fetching news',
          icon: headerIcon(Icons.hourglass_top),
        );

        await finishRefresh(tester, harness);
        expectHeader(
          tester,
          harness,
          status: RefreshStatus.completed,
          text: 'News is fresh',
          icon: headerIcon(Icons.check_circle),
        );

        await waitForIdle(tester, harness);
        expectHeader(
          tester,
          harness,
          status: RefreshStatus.idle,
          text: 'Swipe for news',
          icon: headerIcon(Icons.south),
        );

        gesture = await pullToCanRefresh(tester, harness);
        await releaseToRefreshing(tester, harness, gesture);
        await finishRefresh(tester, harness, failed: true);
        expectHeader(
          tester,
          harness,
          status: RefreshStatus.failed,
          text: 'News is stale',
          icon: headerIcon(Icons.cancel),
        );

        await waitForIdle(tester, harness);
        expectHeader(
          tester,
          harness,
          status: RefreshStatus.idle,
          text: 'Swipe for news',
          icon: headerIcon(Icons.south),
        );
      },
    );

    testWidgets(
      'texts changed by a parent rebuild are shown',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(
            idleText: 'Old idle',
            refreshingText: 'Old refreshing',
          ),
        );
        expect(headerText(tester), 'Old idle');

        await harness.rebuild(
          header: const BaseHeader(
            idleText: 'New idle',
            refreshingText: 'Old refreshing',
          ),
        );
        expect(headerText(tester), 'New idle');

        final TestGesture gesture = await pullToCanRefresh(tester, harness);
        await releaseToRefreshing(tester, harness, gesture);
        expect(headerText(tester), 'Old refreshing');

        await harness.rebuild(
          header: const BaseHeader(
            idleText: 'New idle',
            refreshingText: 'New refreshing',
          ),
        );
        expect(harness.headerStatus, RefreshStatus.refreshing);
        expect(headerText(tester), 'New refreshing');

        await finishRefresh(tester, harness);
        await waitForIdle(tester, harness);
        expect(headerText(tester), 'New idle');
      },
    );

    testWidgets(
      'a header from RefreshConfiguration.headerBuilder updates its text',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          configuration: (Widget child) => RefreshConfiguration(
            headerBuilder: () => const BaseHeader(),
            child: child,
          ),
        );
        expect(find.byType(BaseHeader, skipOffstage: false), findsOneWidget);
        expect(headerText(tester), 'Pull down to refresh');

        final TestGesture gesture = await pullToCanRefresh(tester, harness);
        expect(headerText(tester), 'Release to refresh');

        await releaseToRefreshing(tester, harness, gesture);
        expect(headerText(tester), 'Refreshing…');

        await finishRefresh(tester, harness);
        expect(headerText(tester), 'Refresh completed');

        await waitForIdle(tester, harness);
        expect(headerText(tester), 'Pull down to refresh');
      },
    );
  });
}
