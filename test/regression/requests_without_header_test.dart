import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// A footer binds the scroll position to the controller just like a header,
// so on a refresher without a header the position is live. requestTwoLevel
// and requestRefresh must still see that no header exists: nothing would ever
// move the status on from twoLevelOpening or call onRefresh for refreshing.

const double _twoLevelHeaderHeight = 100;

// Longer than the 50 ms request delay plus the 300 ms requestTwoLevel and the
// 500 ms requestRefresh animations.
const Duration _requestSettle = Duration(seconds: 1);

Future<RefreshHarness> _pumpFooterOnly(WidgetTester tester) {
  return pumpRefresher(
    tester,
    footer: const BaseFooter(),
    enablePullDown: false,
    enablePullUp: true,
  );
}

Widget _sliverList() {
  return SliverList.builder(
    itemCount: 30,
    itemBuilder: (_, int index) => SizedBox(
      height: 50,
      child: Text('item $index'),
    ),
  );
}

// PullexRefresh.builder leaves the slivers to the app, so enableTwoLevel can
// be on while the scroll view has no header at all.
Future<RefreshHarness> _pumpBuilderFooterOnly(WidgetTester tester) {
  return pumpRefresher(
    tester,
    enableTwoLevel: true,
    enablePullUp: true,
    builder: (BuildContext context, ScrollPhysics physics) => CustomScrollView(
      physics: physics,
      slivers: <Widget>[_sliverList(), const BaseFooter()],
    ),
  );
}

Future<RefreshHarness> _pumpTwoLevel(WidgetTester tester) {
  return pumpRefresher(
    tester,
    header: const TwoLevelHeader(
      height: _twoLevelHeaderHeight,
      twoLevelWidget: Text('second floor'),
    ),
    footer: const BaseFooter(),
    enableTwoLevel: true,
    enablePullUp: true,
  );
}

// The Scrollable stays, so the position bound by the header stays live after
// the header is gone.
Future<void> _dropHeader(RefreshHarness harness) {
  return harness.rebuild(enablePullDown: false, enableTwoLevel: false);
}

void _expectHeaderUntouched(RefreshHarness harness) {
  expect(harness.tester.takeException(), isNull);
  expect(harness.headerStatus, RefreshStatus.idle, reason: harness.describe());
  expect(harness.controller.isTwoLevel, isFalse);
  expect(harness.controller.isRefresh, isFalse);
  expect(harness.twoLevelCalls, isEmpty);
  expect(harness.refreshCalls, 0);
}

// Calls requestTwoLevel, checks that its future completes and that the header
// status never changed.
Future<void> _requestTwoLevelChangesNothing(RefreshHarness harness) async {
  bool completed = false;
  unawaited(harness.controller.requestTwoLevel().then((_) => completed = true));

  await pumpFor(harness.tester, _requestSettle);

  _expectHeaderUntouched(harness);
  harness.expectHeaderLog(<RefreshStatus>[]);
  expect(completed, isTrue, reason: 'the returned future did not complete');
}

Future<void> _requestRefreshChangesNothing(
  RefreshHarness harness, {
  required bool needMove,
}) async {
  expect(harness.controller.requestRefresh(needMove: needMove), isNull);

  await pumpFor(harness.tester, _requestSettle);

  _expectHeaderUntouched(harness);
  harness.expectHeaderLog(<RefreshStatus>[]);
}

void main() {
  group('requestTwoLevel on a refresher without a header', () {
    testWidgets(
      'on a refresher with only a footer leaves the header idle and '
      'completes its future',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _pumpFooterOnly(tester);
        expect(harness.controller.position, isNotNull,
            reason: 'the footer must bind a live position, otherwise this '
                'test checks nothing');

        await _requestTwoLevelChangesNothing(harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'on PullexRefresh.builder with enableTwoLevel and only a footer sliver '
      'leaves the header idle and completes its future',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _pumpBuilderFooterOnly(tester);
        expect(harness.controller.position, isNotNull,
            reason: 'the footer must bind a live position, otherwise this '
                'test checks nothing');

        await _requestTwoLevelChangesNothing(harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'dropping the header during the request delay ends idle',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _pumpTwoLevel(tester);

        unawaited(harness.controller.requestTwoLevel());
        await tester.pump(const Duration(milliseconds: 20));
        await _dropHeader(harness);
        await pumpFor(tester, _requestSettle);

        // The header reported twoLevelOpening before it was dropped, so
        // onTwoLevel(true) has already run; only the end state is checked.
        expect(tester.takeException(), isNull);
        expect(harness.headerStatus, RefreshStatus.idle,
            reason: harness.describe());
        expect(harness.controller.isTwoLevel, isFalse);
        expect(harness.refreshCalls, 0);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'dropping the header while the request animates ends idle',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _pumpTwoLevel(tester);

        unawaited(harness.controller.requestTwoLevel());
        await pumpFor(tester, const Duration(milliseconds: 100));
        expect(harness.headerStatus, RefreshStatus.twoLevelOpening,
            reason: harness.describe());
        expect(harness.controller.position?.isScrollingNotifier.value, isTrue,
            reason: 'the header must be dropped mid-animation, otherwise '
                'this test checks nothing');

        await _dropHeader(harness);
        await pumpFor(tester, _requestSettle);

        expect(tester.takeException(), isNull);
        expect(harness.headerStatus, RefreshStatus.idle,
            reason: harness.describe());
        expect(harness.controller.isTwoLevel, isFalse);
        expect(harness.refreshCalls, 0);
      },
      variant: bothPlatforms,
    );
  });

  group('requestRefresh on a refresher without a header', () {
    for (final bool needMove in <bool>[true, false]) {
      testWidgets(
        'with needMove: $needMove on a refresher with only a footer returns '
        'null and leaves the header idle',
        (WidgetTester tester) async {
          final RefreshHarness harness = await _pumpFooterOnly(tester);

          await _requestRefreshChangesNothing(harness, needMove: needMove);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'with needMove: $needMove on PullexRefresh.builder with only a footer '
        'sliver returns null and leaves the header idle',
        (WidgetTester tester) async {
          final RefreshHarness harness = await _pumpBuilderFooterOnly(tester);

          await _requestRefreshChangesNothing(harness, needMove: needMove);
        },
        variant: bothPlatforms,
      );
    }

    testWidgets(
      'dropping the header while the request animates ends idle without '
      'calling onRefresh',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          footer: const BaseFooter(),
          enablePullUp: true,
        );

        expect(harness.controller.requestRefresh(), isNotNull);
        await pumpFor(tester, const Duration(milliseconds: 100));
        expect(harness.controller.position?.isScrollingNotifier.value, isTrue,
            reason: 'the header must be dropped mid-animation, otherwise '
                'this test checks nothing');

        await _dropHeader(harness);
        await pumpFor(tester, _requestSettle);

        _expectHeaderUntouched(harness);
      },
      variant: bothPlatforms,
    );
  });

  group('requests on a refresher with a header', () {
    testWidgets(
      'requestTwoLevel opens the second floor and calls onTwoLevel(true)',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _pumpTwoLevel(tester);

        unawaited(harness.controller.requestTwoLevel());
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.twoLeveling,
          harness: harness,
        );

        expect(harness.controller.isTwoLevel, isTrue);
        expect(harness.twoLevelCalls, <bool>[true]);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'requestRefresh reaches refreshing and calls onRefresh once',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          footer: const BaseFooter(),
          enablePullUp: true,
        );

        expect(harness.controller.requestRefresh(), isNotNull);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.refreshing,
          harness: harness,
        );
        await tester.pump();

        expect(harness.controller.isRefresh, isTrue);
        expect(harness.refreshCalls, 1);
        await completeRefresh(harness);
      },
      variant: bothPlatforms,
    );
  });
}
