import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// A refresh or load started from the controller must run the indicator's
// ready step (readyToRefresh / readyToLoad) exactly like one started by a
// gesture, so headers with a ready animation look the same either way.

class _ReadyCounter {
  int calls = 0;

  Future<void> call() {
    calls++;
    return Future<void>.value();
  }
}

Widget _header(_ReadyCounter ready) {
  return CustomHeader(
    readyToRefresh: ready.call,
    builder: (BuildContext context, RefreshStatus? mode) =>
        SizedBox(height: 60, child: Text('header $mode')),
  );
}

Widget _footer(_ReadyCounter ready) {
  return CustomFooter(
    readyLoading: ready.call,
    builder: (BuildContext context, LoadStatus? mode) =>
        SizedBox(height: 60, child: Text('footer $mode')),
  );
}

Future<void> _finishLoad(RefreshHarness harness) async {
  harness.controller.loadComplete();
  await pumpFor(harness.tester, const Duration(seconds: 1));
}

Future<RefreshHarness> _pumpWithFooter(
  WidgetTester tester,
  _ReadyCounter ready,
) {
  return pumpRefresher(
    tester,
    header: const BaseHeader(),
    footer: _footer(ready),
    enablePullUp: true,
  );
}

Future<void> _requestLoadingAndWait(
  RefreshHarness harness, {
  bool needMove = true,
}) async {
  harness.controller.requestLoading(needMove: needMove);
  await pumpUntil(
    harness.tester,
    () => harness.footerStatus == LoadStatus.loading,
    harness: harness,
  );
  await harness.tester.pump();
}

void main() {
  group('the ready step of a refresh started from the controller', () {
    testWidgets(
      'requestRefresh runs the header readyToRefresh once',
      (WidgetTester tester) async {
        final _ReadyCounter ready = _ReadyCounter();
        final RefreshHarness harness =
            await pumpRefresher(tester, header: _header(ready));

        harness.controller.requestRefresh();
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.refreshing,
          harness: harness,
        );
        await tester.pump();

        expect(ready.calls, 1);
        expect(harness.refreshCalls, 1);
        await completeRefresh(harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'requestRefresh with needMove false runs the header readyToRefresh once',
      (WidgetTester tester) async {
        final _ReadyCounter ready = _ReadyCounter();
        final RefreshHarness harness =
            await pumpRefresher(tester, header: _header(ready));

        harness.controller.requestRefresh(needMove: false);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.refreshing,
          harness: harness,
        );
        await tester.pump();

        expect(ready.calls, 1);
        await completeRefresh(harness);
      },
    );

    testWidgets(
      'a pull runs the header readyToRefresh once',
      (WidgetTester tester) async {
        final _ReadyCounter ready = _ReadyCounter();
        final RefreshHarness harness =
            await pumpRefresher(tester, header: _header(ready));

        final TestGesture gesture = await slowPull(tester, kPullToRefresh);
        await release(tester, gesture);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.refreshing,
          harness: harness,
        );
        await tester.pump();

        expect(ready.calls, 1);
        await completeRefresh(harness);
      },
      variant: bothPlatforms,
    );
  });

  group('the ready step of a load started from the controller', () {
    testWidgets(
      'requestLoading runs the footer readyToLoad once',
      (WidgetTester tester) async {
        final _ReadyCounter ready = _ReadyCounter();
        final RefreshHarness harness = await _pumpWithFooter(tester, ready);

        await _requestLoadingAndWait(harness);

        expect(ready.calls, 1);
        expect(harness.loadCalls, 1);
        await _finishLoad(harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'requestLoading at the end of the list runs the footer readyToLoad once',
      (WidgetTester tester) async {
        final _ReadyCounter ready = _ReadyCounter();
        final RefreshHarness harness = await _pumpWithFooter(tester, ready);
        final ScrollPosition position =
            tester.state<ScrollableState>(refresherScrollable()).position;
        position.jumpTo(position.maxScrollExtent);
        await tester.pump();

        await _requestLoadingAndWait(harness);

        expect(ready.calls, 1);
        expect(harness.loadCalls, 1);
        await _finishLoad(harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'requestLoading with needMove false runs the footer readyToLoad once',
      (WidgetTester tester) async {
        final _ReadyCounter ready = _ReadyCounter();
        final RefreshHarness harness = await _pumpWithFooter(tester, ready);

        await _requestLoadingAndWait(harness, needMove: false);

        expect(ready.calls, 1);
        expect(harness.loadCalls, 1);
        await _finishLoad(harness);
      },
    );

    testWidgets(
      'flinging to the end runs the footer readyToLoad once',
      (WidgetTester tester) async {
        final _ReadyCounter ready = _ReadyCounter();
        final RefreshHarness harness = await _pumpWithFooter(tester, ready);

        await flingToEnd(tester);
        expect(harness.footerStatus, LoadStatus.loading,
            reason: harness.describe());

        expect(ready.calls, 1);
        await _finishLoad(harness);
      },
      variant: bothPlatforms,
    );
  });
}
