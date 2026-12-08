import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/helpers.dart';
import '../../helpers/status_node.dart';

// A result on the status live region, node S, stays while a screen reader
// focuses it: otherwise TalkBack keeps an empty focus frame over the whole
// list once the label is cleared. The result is cleared when the focus
// leaves, and at the latest 10 seconds after it was set, because the focus
// can also end without a report, for example when another route covers the
// list. Progress labels are cleared at once, focused or not, because they
// stop being true. A focus that came on a progress label counts for the
// result that replaces it, and a new label keeps the focus; only the focus
// leaving or an empty label ends it.

const String _refresh = 'Refresh';
const String _refreshing = 'Refreshing…';
const String _refreshCompleted = 'Refresh completed';
const String _loading = 'Loading…';
const String _loadFailed = 'Load failed';
const String _noMoreData = 'No more data';

// requestRefresh(needMove: false), requestLoading(needMove: false) and the
// refresh action set the status in a microtask, which pump() without a
// duration runs only after the frame it builds; a zero duration runs it
// first.
const Duration _afterMicrotasks = Duration.zero;

Future<RefreshHarness> _pumpWithHeldResult(WidgetTester tester) async {
  final RefreshHarness harness =
      await pumpRefresher(tester, header: const BaseHeader());
  harness.controller.requestRefresh(needMove: false);
  await tester.pump(_afterMicrotasks);
  expect(statusLabel(tester), _refreshing);
  harness.controller.refreshCompleted();
  await tester.pump();
  expect(statusLabel(tester), _refreshCompleted);
  return harness;
}

void _expectEmptyAndInert(WidgetTester tester) {
  final SemanticsNode status = requireStatusNode(tester);
  expect(status.label, '');
  expect(status.getSemanticsData().actions, 0,
      reason: 'an empty status node must offer no action, not even the '
          'focus reports, or it becomes a focus stop');
  expect(isFocusStop(tester, status), isFalse);
}

// Leaves Refresh completed focused past its 2000 ms hold, with the header
// idle again, so the refresh action works.
Future<void> _focusResultPastItsHold(
  WidgetTester tester,
  RefreshController controller,
) async {
  controller.requestRefresh(needMove: false);
  await tester.pump(_afterMicrotasks);
  controller.refreshCompleted();
  await tester.pump();
  expect(statusLabel(tester), _refreshCompleted);
  performAccessibilityFocus(tester, requireStatusNode(tester));
  await tester.pump(kStatusResultHold);
  await tester.pump();
  expect(statusLabel(tester), _refreshCompleted,
      reason: 'the focused result must still be held');
  expect(controller.headerStatus, RefreshStatus.idle);
}

Future<void> _settle(WidgetTester tester) =>
    pumpFor(tester, const Duration(seconds: 1), step: kSlowFrame);

void main() {
  group('Status node focus reports', () {
    testWidgets(
      'a labelled status node follows screen reader focus and offers no '
      'other action',
      (WidgetTester tester) async {
        await _pumpWithHeldResult(tester);

        final SemanticsData data = requireStatusNode(tester).getSemanticsData();
        expect(
            data.hasAction(SemanticsAction.didGainAccessibilityFocus), isTrue);
        expect(
            data.hasAction(SemanticsAction.didLoseAccessibilityFocus), isTrue);
        expect(data.hasAction(SemanticsAction.tap), isFalse);
        expect(data.hasAction(SemanticsAction.longPress), isFalse);
        expect(data.customSemanticsActionIds ?? const <int>[], isEmpty);
        await _settle(tester);
        await tester.pump(kStatusResultHold);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'an empty status node offers no focus report',
      (WidgetTester tester) async {
        await pumpRefresher(tester);

        _expectEmptyAndInert(tester);
        expect(nodesWithFocusActions(tester), isEmpty);
      },
      variant: bothPlatforms,
    );
  });

  group('Status node result under screen reader focus', () {
    testWidgets(
      'stays past 2000 ms while focused and is cleared in the frame after '
      'the focus leaves',
      (WidgetTester tester) async {
        await _pumpWithHeldResult(tester);
        final StatusLabelJournal journal = StatusLabelJournal.attach(tester);

        performAccessibilityFocus(tester, requireStatusNode(tester));
        await tester.pump(kStatusResultHold);
        expect(statusLabel(tester), _refreshCompleted);
        await tester.pump(kStatusFocusedHoldCap -
            kStatusResultHold -
            const Duration(milliseconds: 1));
        final SemanticsNode status = requireStatusNode(tester);
        expect(status.label, _refreshCompleted,
            reason: 'a focused result stays until 10 000 ms after it was set');
        expect(isFocusStop(tester, status), isTrue);

        performAccessibilityBlur(tester, status);
        await tester.pump();

        _expectEmptyAndInert(tester);
        expect(journal.labels, <String?>[_refreshCompleted, '']);
        expect(announcements(tester), isEmpty);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'is cleared 10 000 ms after it was set when the focus never reports '
      'leaving',
      (WidgetTester tester) async {
        await _pumpWithHeldResult(tester);

        performAccessibilityFocus(tester, requireStatusNode(tester));
        await tester
            .pump(kStatusFocusedHoldCap - const Duration(milliseconds: 1));
        expect(statusLabel(tester), _refreshCompleted);
        await tester.pump(const Duration(milliseconds: 1));

        _expectEmptyAndInert(tester);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'removing the refresher while a focused result is held throws nothing '
      'and leaves no timer',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _pumpWithHeldResult(tester);
        performAccessibilityFocus(tester, requireStatusNode(tester));
        await tester
            .pump(kStatusResultHold + const Duration(milliseconds: 500));
        expect(statusLabel(tester), _refreshCompleted);

        await harness.unmount();

        expect(tester.takeException(), isNull);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'focus that leaves before 2000 ms does not shorten the hold',
      (WidgetTester tester) async {
        await _pumpWithHeldResult(tester);
        final SemanticsNode status = requireStatusNode(tester);

        performAccessibilityFocus(tester, status);
        await tester.pump(const Duration(milliseconds: 1000));
        performAccessibilityBlur(tester, requireStatusNode(tester));
        await tester.pump();
        expect(statusLabel(tester), _refreshCompleted,
            reason: 'losing focus must not clear a result before its hold');
        await tester.pump(const Duration(milliseconds: 999));
        expect(statusLabel(tester), _refreshCompleted);
        await tester.pump(const Duration(milliseconds: 1));

        _expectEmptyAndInert(tester);
        await _settle(tester);
      },
      variant: bothPlatforms,
    );
  });

  group('Status node progress under screen reader focus', () {
    testWidgets(
      'Loading… is cleared in the same frame as without focus when the load '
      'completes',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, enablePullUp: true);
        harness.controller.requestLoading(needMove: false);
        await tester.pump(_afterMicrotasks);
        expect(statusLabel(tester), _loading);
        performAccessibilityFocus(tester, requireStatusNode(tester));

        harness.controller.loadComplete();
        await tester.pump();
        await tester.pump();

        expect(harness.footerStatus, LoadStatus.idle);
        _expectEmptyAndInert(tester);
        await _settle(tester);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'Refreshing… is cleared in the next frame when refreshToIdle ends the '
      'refresh',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(tester);
        harness.controller.requestRefresh(needMove: false);
        await tester.pump(_afterMicrotasks);
        expect(statusLabel(tester), _refreshing);
        performAccessibilityFocus(tester, requireStatusNode(tester));

        harness.controller.refreshToIdle();
        await tester.pump();

        _expectEmptyAndInert(tester);
        await _settle(tester);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'Loading… is cleared in the next frame when pull-up is turned off',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, enablePullUp: true);
        harness.controller.requestLoading(needMove: false);
        await tester.pump(_afterMicrotasks);
        expect(statusLabel(tester), _loading);
        performAccessibilityFocus(tester, requireStatusNode(tester));

        await harness.rebuild(enablePullUp: false);
        await tester.pump();

        _expectEmptyAndInert(tester);
      },
      variant: bothPlatforms,
    );
  });

  group('Status node after a held focused result', () {
    for (final bool endsByBlur in <bool>[true, false]) {
      testWidgets(
        'a new refresh that settles later keeps the focus, so its result is '
        'held until '
        '${endsByBlur ? 'the focus leaves' : '10 000 ms after it was set'}',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, header: const BaseHeader());
          await _focusResultPastItsHold(tester, harness.controller);

          performCustomAction(tester, refreshActionNode(tester), _refresh);
          await tester.pump(_afterMicrotasks);
          expect(statusLabel(tester), _refreshing);
          harness.controller.refreshCompleted();
          await tester.pump();
          expect(statusLabel(tester), _refreshCompleted);
          await tester.pump(kStatusResultHold);
          expect(statusLabel(tester), _refreshCompleted,
              reason: 'the focus never left, so the new result is held too');
          await tester.pump(kStatusFocusedHoldCap -
              kStatusResultHold -
              const Duration(milliseconds: 1));
          expect(statusLabel(tester), _refreshCompleted);
          if (endsByBlur) {
            performAccessibilityBlur(tester, requireStatusNode(tester));
            await tester.pump();
          } else {
            await tester.pump(const Duration(milliseconds: 1));
          }

          _expectEmptyAndInert(tester);
          expect(harness.refreshCalls, 2);
          await _settle(tester);
        },
        variant: bothPlatforms,
      );
    }

    testWidgets(
      'a new refresh that settles at once goes through an empty frame, which '
      'ends the focus, so its result is cleared 2000 ms after it was set',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        addTearDown(controller.dispose);
        bool settlesAtOnce = false;
        final RefreshHarness harness = await pumpRefresher(
          tester,
          controller: controller,
          header: const BaseHeader(),
          onRefresh: () {
            if (settlesAtOnce) {
              controller.refreshCompleted();
            }
          },
        );
        await _focusResultPastItsHold(tester, controller);

        settlesAtOnce = true;
        performCustomAction(tester, refreshActionNode(tester), _refresh);
        await tester.pump(_afterMicrotasks);
        _expectEmptyAndInert(tester);
        await tester.pump();

        expect(statusLabel(tester), _refreshCompleted);
        await tester.pump(const Duration(milliseconds: 1999));
        expect(statusLabel(tester), _refreshCompleted);
        await tester.pump(const Duration(milliseconds: 1));
        _expectEmptyAndInert(tester);
        expect(harness.refreshCalls, 2);
        await _settle(tester);
      },
      variant: bothPlatforms,
    );
  });

  group('Status node result that replaces a focused progress label', () {
    testWidgets(
      'Refresh completed after the focus came on Refreshing… is held past '
      '2000 ms and cleared in the frame after the focus leaves',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());
        harness.controller.requestRefresh(needMove: false);
        await tester.pump(_afterMicrotasks);
        expect(statusLabel(tester), _refreshing);
        performAccessibilityFocus(tester, requireStatusNode(tester));

        harness.controller.refreshCompleted();
        await tester.pump();
        expect(statusLabel(tester), _refreshCompleted);
        await tester.pump(kStatusResultHold);
        expect(statusLabel(tester), _refreshCompleted,
            reason: 'the focus came before the result, so it is held');
        await tester.pump(kStatusFocusedHoldCap -
            kStatusResultHold -
            const Duration(milliseconds: 1));
        expect(statusLabel(tester), _refreshCompleted);
        performAccessibilityBlur(tester, requireStatusNode(tester));
        await tester.pump();

        _expectEmptyAndInert(tester);
        expect(announcements(tester), isEmpty);
        await _settle(tester);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'Refresh completed after the focus came on Refreshing… is cleared '
      '10 000 ms after it was set when the focus never reports leaving',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());
        harness.controller.requestRefresh(needMove: false);
        await tester.pump(_afterMicrotasks);
        performAccessibilityFocus(tester, requireStatusNode(tester));
        harness.controller.refreshCompleted();
        await tester.pump();

        await tester
            .pump(kStatusFocusedHoldCap - const Duration(milliseconds: 1));
        expect(statusLabel(tester), _refreshCompleted);
        await tester.pump(const Duration(milliseconds: 1));

        _expectEmptyAndInert(tester);
        await _settle(tester);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'Refresh completed after the focus left Refreshing… is cleared 2000 ms '
      'after it was set',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());
        harness.controller.requestRefresh(needMove: false);
        await tester.pump(_afterMicrotasks);
        performAccessibilityFocus(tester, requireStatusNode(tester));
        await tester.pump(const Duration(milliseconds: 500));
        performAccessibilityBlur(tester, requireStatusNode(tester));
        await tester.pump();
        expect(statusLabel(tester), _refreshing,
            reason: 'losing focus must not clear a progress label');

        harness.controller.refreshCompleted();
        await tester.pump();
        expect(statusLabel(tester), _refreshCompleted);
        await tester.pump(const Duration(milliseconds: 1999));
        expect(statusLabel(tester), _refreshCompleted);
        await tester.pump(const Duration(milliseconds: 1));

        _expectEmptyAndInert(tester);
        await _settle(tester);
      },
      variant: bothPlatforms,
    );

    for (final (String name, String result) in <(String, String)>[
      ('loadFailed', _loadFailed),
      ('loadNoData', _noMoreData),
    ]) {
      testWidgets(
        '$result from $name after the focus came on Loading… is held past '
        '2000 ms and cleared in the frame after the focus leaves',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, enablePullUp: true);
          harness.controller.requestLoading(needMove: false);
          await tester.pump(_afterMicrotasks);
          expect(statusLabel(tester), _loading);
          performAccessibilityFocus(tester, requireStatusNode(tester));

          if (name == 'loadFailed') {
            harness.controller.loadFailed();
          } else {
            harness.controller.loadNoData();
          }
          await tester.pump();
          await tester.pump();
          expect(statusLabel(tester), result);
          await tester.pump(kStatusResultHold);
          expect(statusLabel(tester), result,
              reason: 'the focus came before the result, so it is held');
          await tester.pump(kStatusFocusedHoldCap -
              kStatusResultHold -
              const Duration(milliseconds: 1));
          expect(statusLabel(tester), result);
          performAccessibilityBlur(tester, requireStatusNode(tester));
          await tester.pump();

          _expectEmptyAndInert(tester);
          expect(
            harness.footerStatus,
            name == 'loadFailed' ? LoadStatus.failed : LoadStatus.noMore,
          );
          await _settle(tester);
        },
        variant: bothPlatforms,
      );
    }
  });

  group('Status node focus reports where announcements are off', () {
    testWidgets(
      'no node follows screen reader focus on desktop, also after a refresh',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(tester);
        harness.controller.requestRefresh(needMove: false);
        await tester.pump(_afterMicrotasks);
        harness.controller.refreshCompleted();
        await tester.pump();

        expect(nodesWithFocusActions(tester), isEmpty);
        await completeRefresh(harness);
      },
      variant: desktopPlatforms,
    );
  });
}
