import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// requestRefresh waits for the header to be laid out before it scrolls to it
// and reports refreshing. refreshCompleted and refreshFailed called during
// that wait cancel the request; refreshToIdle asks for the same thing without
// a result, so it must cancel it too instead of letting the refresh start.

Future<RefreshHarness> _pumpAt(
  WidgetTester tester,
  double offset, {
  ControlledCallback? onRefreshAsync,
}) async {
  final RefreshHarness harness = await pumpRefresher(
    tester,
    header: const BaseHeader(),
    onRefreshAsync: onRefreshAsync?.call,
  );
  harness.position.jumpTo(offset);
  await tester.pump();
  return harness;
}

// Starts a request and records when its future completes.
ValueGetter<bool> _request(RefreshHarness harness) {
  bool completed = false;
  harness.controller.requestRefresh()!.then((_) => completed = true);
  return () => completed;
}

void _expectStillWaiting(RefreshHarness harness) {
  expect(harness.headerStatus, RefreshStatus.idle,
      reason: 'the request left its wait too early\n${harness.describe()}');
  expect(harness.refreshCalls, 0, reason: harness.describe());
}

void main() {
  group('refreshToIdle while requestRefresh waits for the header', () {
    for (final double offset in <double>[300, 0]) {
      testWidgets(
        'refreshToIdle in the same frame keeps the header idle without '
        'calling onRefresh (from offset $offset)',
        (WidgetTester tester) async {
          final RefreshHarness harness = await _pumpAt(tester, offset);

          final ValueGetter<bool> requestCompleted = _request(harness);
          harness.controller.refreshToIdle();
          await pumpFor(tester, const Duration(seconds: 1));

          expect(tester.takeException(), isNull);
          expect(harness.refreshCalls, 0, reason: harness.describe());
          expect(harness.headerStatus, RefreshStatus.idle,
              reason: harness.describe());
          harness.expectHeaderLog(<RefreshStatus>[]);
          expect(requestCompleted(), isTrue,
              reason: 'the requestRefresh future never completed');
        },
        variant: bothPlatforms,
      );
    }

    testWidgets(
      'refreshToIdle one frame into the wait keeps the header idle without '
      'calling onRefresh',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _pumpAt(tester, 300);

        final ValueGetter<bool> requestCompleted = _request(harness);
        await tester.pump(kFrame);
        _expectStillWaiting(harness);
        harness.controller.refreshToIdle();
        await pumpFor(tester, const Duration(seconds: 1));

        expect(tester.takeException(), isNull);
        expect(harness.refreshCalls, 0, reason: harness.describe());
        expect(harness.headerStatus, RefreshStatus.idle,
            reason: harness.describe());
        harness.expectHeaderLog(<RefreshStatus>[]);
        expect(requestCompleted(), isTrue,
            reason: 'the requestRefresh future never completed');
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'refreshToIdle in the same frame never calls onRefreshAsync',
      (WidgetTester tester) async {
        final ControlledCallback onRefreshAsync = ControlledCallback();
        final RefreshHarness harness =
            await _pumpAt(tester, 300, onRefreshAsync: onRefreshAsync);

        final ValueGetter<bool> requestCompleted = _request(harness);
        harness.controller.refreshToIdle();
        await pumpFor(tester, const Duration(seconds: 1));

        expect(tester.takeException(), isNull);
        expect(onRefreshAsync.count, 0, reason: harness.describe());
        expect(harness.headerStatus, RefreshStatus.idle,
            reason: harness.describe());
        harness.expectHeaderLog(<RefreshStatus>[]);
        expect(requestCompleted(), isTrue,
            reason: 'the requestRefresh future never completed');
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'after refreshToIdle cancels the request the header collapses and the '
      'list scrolls again',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _pumpAt(tester, 300);

        _request(harness);
        harness.controller.refreshToIdle();
        await pumpFor(tester, const Duration(seconds: 1));
        expect(harness.headerStatus, RefreshStatus.idle,
            reason: harness.describe());

        await pumpUntil(
          tester,
          () => visibleHeaderExtent(tester) == 0,
          reason: 'the header stayed visible after refreshToIdle',
          harness: harness,
        );
        final double before = harness.position.pixels;
        await tester.drag(find.byType(Scrollable), const Offset(0, -200));
        await pumpFor(tester, const Duration(seconds: 1));

        expect(harness.position.pixels, greaterThan(before),
            reason: 'the list does not take drags after refreshToIdle');
        expect(harness.refreshCalls, 0, reason: harness.describe());
        expect(tester.takeException(), isNull);
      },
      variant: bothPlatforms,
    );
  });

  group('a requestRefresh after refreshToIdle cancelled an earlier one', () {
    testWidgets(
      'refreshes with the header shown',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _pumpAt(tester, 300);

        _request(harness);
        harness.controller.refreshToIdle();
        await tester.pump(kFrame);
        final ValueGetter<bool> requestCompleted = _request(harness);
        await pumpFor(tester, const Duration(seconds: 1));

        expect(harness.headerStatus, RefreshStatus.refreshing,
            reason: harness.describe());
        expect(harness.refreshCalls, 1, reason: harness.describe());
        expect(requestCompleted(), isTrue,
            reason: 'the second requestRefresh future never completed');
        expect(visibleHeaderExtent(tester),
            moreOrLessEquals(headerRect(tester).height),
            reason: 'the cancelled request collapsed the header the newer '
                'one is refreshing with');
        await completeRefresh(harness);
        expect(tester.takeException(), isNull);
      },
      variant: bothPlatforms,
    );
  });

  group('requestRefresh and the refresh results around its wait', () {
    testWidgets(
      'refreshToIdle after a requested refresh has started ends it and '
      'collapses the header',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _pumpAt(tester, 300);

        final ValueGetter<bool> requestCompleted = _request(harness);
        await pumpFor(tester, kRequestRefreshSettle);
        expect(harness.headerStatus, RefreshStatus.refreshing,
            reason: harness.describe());
        expect(harness.refreshCalls, 1);
        expect(requestCompleted(), isTrue);

        harness.controller.refreshToIdle();

        expect(harness.headerStatus, RefreshStatus.idle);
        await pumpUntil(
          tester,
          () => visibleHeaderExtent(tester) == 0,
          reason: 'the header did not collapse after refreshToIdle',
          harness: harness,
        );
        await pumpFor(tester, const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
        expect(harness.headerStatus, RefreshStatus.idle);
        expect(harness.refreshCalls, 1);
        harness.expectHeaderLog(<RefreshStatus>[
          RefreshStatus.refreshing,
          RefreshStatus.idle,
        ]);
      },
      variant: bothPlatforms,
    );

    final Map<String, Duration> waits = <String, Duration>{
      'in the same frame': Duration.zero,
      'one frame into the wait': kFrame,
    };
    waits.forEach((String when, Duration wait) {
      testWidgets(
        'refreshCompleted $when cancels the request and goes to completed '
        'and idle without calling onRefresh',
        (WidgetTester tester) async {
          final RefreshHarness harness = await _pumpAt(tester, 300);

          final ValueGetter<bool> requestCompleted = _request(harness);
          if (wait > Duration.zero) {
            await tester.pump(wait);
            _expectStillWaiting(harness);
          }
          harness.controller.refreshCompleted();
          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.idle,
            harness: harness,
          );
          await pumpFor(tester, const Duration(seconds: 1));

          expect(tester.takeException(), isNull);
          expect(harness.refreshCalls, 0, reason: harness.describe());
          harness.expectHeaderLog(<RefreshStatus>[
            RefreshStatus.completed,
            RefreshStatus.idle,
          ]);
          expect(requestCompleted(), isTrue,
              reason: 'the requestRefresh future never completed');
        },
        variant: bothPlatforms,
      );
    });
  });
}
