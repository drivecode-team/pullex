import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// Indicators bind their scroll position to the controller and nothing unbinds
// it. When the controller moves to a refresher whose indicators are gone, the
// position it still holds belongs to an unmounted Scrollable, and neither the
// physics nor the controller requests may read through it.

typedef _Request = Future<void>? Function(RefreshController controller);

const ValueKey<int> _firstKey = ValueKey<int>(1);
const ValueKey<int> _secondKey = ValueKey<int>(2);

Future<RefreshHarness> _pumpWithIndicators(
  WidgetTester tester, {
  required bool withFooter,
}) {
  return pumpRefresher(
    tester,
    header: const BaseHeader(),
    footer: withFooter ? const BaseFooter() : null,
    enablePullUp: withFooter,
    refresherKey: _firstKey,
  );
}

Future<void> _rekeyWithoutIndicators(RefreshHarness harness) {
  return harness.rebuild(
    refresherKey: _secondKey,
    enablePullDown: false,
    enablePullUp: false,
  );
}

Future<RefreshHarness> _pumpTwoLevel(WidgetTester tester) {
  return pumpRefresher(
    tester,
    header: const TwoLevelHeader(
      height: 100,
      twoLevelWidget: Text('second floor'),
    ),
    enableTwoLevel: true,
    refresherKey: _firstKey,
  );
}

// The harness keeps the previous value of a flag passed as null, so the
// second floor is switched off explicitly.
Future<void> _rekeyWithoutTwoLevel(RefreshHarness harness) {
  return harness.rebuild(
    refresherKey: _secondKey,
    enablePullDown: false,
    enablePullUp: false,
    enableTwoLevel: false,
  );
}

// Without a header and a footer the builder returns a different scroll view,
// so dropping the indicators also replaces the Scrollable.
Widget _builderApp(
  RefreshController controller, {
  required bool enablePullUp,
  VoidCallback? onLoading,
  Widget? header,
  Widget? footer,
}) {
  final Widget list = SliverList.builder(
    itemCount: 30,
    itemBuilder: (_, int index) => SizedBox(
      height: 50,
      child: Text('item $index'),
    ),
  );
  return MaterialApp(
    home: Scaffold(
      body: PullexRefresh.builder(
        controller: controller,
        enablePullUp: enablePullUp,
        onLoading: onLoading,
        builder: (BuildContext context, ScrollPhysics physics) =>
            header == null && footer == null
                ? ListView.builder(
                    key: const ValueKey<String>('without indicators'),
                    physics: physics,
                    itemCount: 30,
                    itemExtent: 50,
                    itemBuilder: (_, int index) => Text('item $index'),
                  )
                : CustomScrollView(
                    key: const ValueKey<String>('with indicators'),
                    physics: physics,
                    slivers: <Widget>[
                      if (header != null) header,
                      list,
                      if (footer != null) footer,
                    ],
                  ),
      ),
    ),
  );
}

Future<void>? _requestRefresh(RefreshController controller) =>
    controller.requestRefresh();

Future<void>? _requestLoading(RefreshController controller) =>
    controller.requestLoading();

void main() {
  group('a controller re-keyed onto a refresher without indicators', () {
    testWidgets(
      'losing the header throws nothing in the rebuild frame or on a pull',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await _pumpWithIndicators(tester, withFooter: false);

        await _rekeyWithoutIndicators(harness);
        expect(tester.takeException(), isNull);

        await pull(tester, kPullToRefresh);
        await pumpFor(tester, const Duration(seconds: 1));

        expect(tester.takeException(), isNull);
        expect(harness.refreshCalls, 0);
        expect(harness.headerStatus, RefreshStatus.idle);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'losing the header and the footer throws nothing in the rebuild frame '
      'or on a pull up',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await _pumpWithIndicators(tester, withFooter: true);

        await _rekeyWithoutIndicators(harness);
        expect(
          tester.takeException(),
          isNull,
          reason: 'laying out the new scroll view starts a ballistic '
              'simulation, which must not read the old position',
        );

        await pullUp(tester, 1500, steps: 30);
        await pumpFor(tester, const Duration(seconds: 1));

        expect(tester.takeException(), isNull);
        expect(harness.loadCalls, 0);
        expect(harness.footerStatus, LoadStatus.idle);
      },
      variant: bothPlatforms,
    );

    const Map<String, _Request> requests = <String, _Request>{
      'requestRefresh': _requestRefresh,
      'requestLoading': _requestLoading,
    };
    for (final MapEntry<String, _Request> request in requests.entries) {
      testWidgets(
        '${request.key} returns null and throws nothing, right away and a '
        'second later',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await _pumpWithIndicators(tester, withFooter: false);
          final RefreshController controller = harness.controller;

          await _rekeyWithoutIndicators(harness);
          // The rebuild frame is covered by the tests above; discarding its
          // error lets this test fail on the request alone.
          tester.takeException();

          expect(request.value(controller), isNull);
          await pumpFor(tester, const Duration(seconds: 1));
          expect(tester.takeException(), isNull);

          expect(request.value(controller), isNull);
          await pumpFor(tester, const Duration(seconds: 1));
          expect(tester.takeException(), isNull);

          expect(harness.refreshCalls, 0);
          expect(harness.loadCalls, 0);
          expect(harness.headerStatus, RefreshStatus.idle);
          expect(harness.footerStatus, LoadStatus.idle);
        },
        variant: bothPlatforms,
      );
    }
  });

  group('a controller re-keyed onto a refresher with only a footer', () {
    testWidgets(
      'a pull up and requestLoading without a move still load',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await _pumpWithIndicators(tester, withFooter: true);

        await harness.rebuild(
          refresherKey: _secondKey,
          enablePullDown: false,
          enablePullUp: true,
        );
        expect(tester.takeException(), isNull);

        await pullUp(tester, 1500, steps: 30);
        await pumpUntil(
          tester,
          () => harness.footerStatus == LoadStatus.loading,
          reason: 'a pull up on the footer-only refresher did not load',
          harness: harness,
        );
        expect(harness.loadCalls, 1);
        await completeLoad(harness);

        expect(harness.controller.requestLoading(needMove: false), isNotNull);
        await pumpUntil(
          tester,
          () => harness.footerStatus == LoadStatus.loading,
          reason: 'requestLoading(needMove: false) treated the live footer '
              'position as absent',
          harness: harness,
        );
        expect(harness.loadCalls, 2);
        await completeLoad(harness);

        expect(tester.takeException(), isNull);
      },
      variant: bothPlatforms,
    );
  });

  group('PullexRefresh.builder', () {
    testWidgets(
      'dropping the scroll view with the header while requestRefresh '
      'animates ends idle and throws nothing then or on a later pull',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(_builderApp(
          controller,
          enablePullUp: false,
          header: const BaseHeader(),
        ));

        expect(controller.requestRefresh(), isNotNull);
        await pumpFor(tester, const Duration(milliseconds: 100));
        expect(controller.position?.isScrollingNotifier.value, isTrue,
            reason: 'the scroll view must be dropped mid-animation, '
                'otherwise this test checks nothing');

        await tester.pumpWidget(_builderApp(controller, enablePullUp: false));
        await pumpFor(tester, const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
        expect(controller.headerStatus, RefreshStatus.idle);
        expect(controller.isRefresh, isFalse);

        await pull(tester, kPullToRefresh);
        await pumpFor(tester, const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
        expect(controller.headerStatus, RefreshStatus.idle);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'dropping the scroll view with the footer while requestLoading '
      'animates ends idle without calling onLoading',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        addTearDown(controller.dispose);
        int loadCalls = 0;
        void onLoading() => loadCalls++;
        await tester.pumpWidget(_builderApp(
          controller,
          enablePullUp: true,
          onLoading: onLoading,
          footer: const BaseFooter(),
        ));

        expect(controller.requestLoading(), isNotNull);
        await pumpFor(tester, const Duration(milliseconds: 100));
        expect(controller.position?.isScrollingNotifier.value, isTrue,
            reason: 'the scroll view must be dropped mid-animation, '
                'otherwise this test checks nothing');

        await tester.pumpWidget(_builderApp(
          controller,
          enablePullUp: true,
          onLoading: onLoading,
        ));
        await pumpFor(tester, const Duration(seconds: 1));

        expect(tester.takeException(), isNull);
        expect(controller.footerStatus, LoadStatus.idle);
        expect(controller.isLoading, isFalse);
        expect(loadCalls, 0);
      },
      variant: bothPlatforms,
    );
  });

  group('the second floor after a re-key onto a refresher without indicators',
      () {
    testWidgets(
      'requestTwoLevel leaves the header idle',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _pumpTwoLevel(tester);

        await _rekeyWithoutTwoLevel(harness);
        unawaited(harness.controller.requestTwoLevel());
        await pumpFor(tester, const Duration(seconds: 1));

        expect(tester.takeException(), isNull);
        expect(harness.headerStatus, RefreshStatus.idle,
            reason: harness.describe());
        expect(harness.controller.isTwoLevel, isFalse);
        expect(harness.twoLevelCalls, isEmpty);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a re-key during the delay of requestTwoLevel ends idle',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _pumpTwoLevel(tester);

        unawaited(harness.controller.requestTwoLevel());
        await tester.pump(const Duration(milliseconds: 20));
        await _rekeyWithoutTwoLevel(harness);
        await pumpFor(tester, const Duration(seconds: 1));

        expect(tester.takeException(), isNull);
        expect(harness.headerStatus, RefreshStatus.idle,
            reason: harness.describe());
        expect(harness.controller.isTwoLevel, isFalse);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'twoLevelComplete on an open second floor ends idle',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _pumpTwoLevel(tester);
        unawaited(harness.controller.requestTwoLevel());
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.twoLeveling,
          harness: harness,
        );

        await _rekeyWithoutTwoLevel(harness);
        await pumpFor(tester, const Duration(milliseconds: 100));
        expect(harness.headerStatus, RefreshStatus.twoLeveling,
            reason: 'the second floor must still be open after the re-key, '
                'otherwise this test checks nothing');

        harness.controller.twoLevelComplete();
        await pumpFor(tester, const Duration(seconds: 1));

        expect(tester.takeException(), isNull);
        expect(harness.headerStatus, RefreshStatus.idle,
            reason: harness.describe());
        expect(harness.controller.isTwoLevel, isFalse);
      },
      variant: bothPlatforms,
    );
  });
}
