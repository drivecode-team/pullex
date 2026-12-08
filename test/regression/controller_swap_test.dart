import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// Replacing the controller of a mounted PullexRefresh must hand the refresher
// over to the new controller: requests, statuses and the old controller's
// freedom to bind elsewhere.

RefreshController _ownedController() {
  final RefreshController controller = RefreshController();
  addTearDown(controller.dispose);
  return controller;
}

Widget _footerShowingStatus() {
  return CustomFooter(
    builder: (BuildContext context, LoadStatus? mode) =>
        SizedBox(height: 60, child: Center(child: Text('footer $mode'))),
  );
}

Future<void> _pullToRefreshing(RefreshHarness harness) async {
  final TestGesture gesture = await slowPull(harness.tester, kPullToRefresh);
  expect(harness.headerStatus, RefreshStatus.canRefresh,
      reason: harness.describe());
  await release(harness.tester, gesture);
  await pumpUntil(
    harness.tester,
    () => harness.headerStatus == RefreshStatus.refreshing,
    harness: harness,
  );
}

void main() {
  group('swapping the controller of a mounted PullexRefresh', () {
    final Map<String, Widget? Function()> headers =
        <String, Widget? Function()>{
      'the default header': () => null,
      'a fresh header instance': () => BaseHeader(
            completeDuration: kBaseHeaderCompleteDuration,
            refreshingText: 'Refreshing…',
          ),
    };

    headers.forEach((String name, Widget? Function() buildHeader) {
      testWidgets(
        'after a controller swap requestRefresh on the new controller '
        'refreshes ($name)',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, header: buildHeader());
          final RefreshController swapped = _ownedController();

          await harness.rebuild(controller: swapped, header: buildHeader());
          swapped.requestRefresh();
          await pumpUntil(
            tester,
            () => swapped.headerStatus == RefreshStatus.refreshing,
            harness: harness,
          );

          expect(harness.refreshCalls, 1);
          expect(visibleHeaderExtent(tester), greaterThan(0));

          swapped.refreshCompleted();
          await pumpUntil(
            tester,
            () => swapped.headerStatus == RefreshStatus.idle,
            reason: 'the header did not follow the new controller back to '
                'idle',
            harness: harness,
          );
          expect(tester.takeException(), isNull);
        },
        variant: bothPlatforms,
      );
    });

    testWidgets(
      'after a swap a pull refreshes through the new controller',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());
        final RefreshController original = harness.controller;
        final RefreshController swapped = _ownedController();

        await harness.rebuild(controller: swapped);
        await _pullToRefreshing(harness);

        expect(original.headerStatus, RefreshStatus.idle);
        expect(harness.refreshCalls, 1);
        await completeRefresh(harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'after a swap the old controller can bind to another PullexRefresh',
      (WidgetTester tester) async {
        final RefreshController first = _ownedController();
        final RefreshController second = _ownedController();
        int secondRefreshes = 0;
        Widget refresher(RefreshController controller,
            {VoidCallback? onRefresh}) {
          return PullexRefresh(
            controller: controller,
            header: const BaseHeader(),
            onRefresh: onRefresh,
            child: ListView.builder(
              itemCount: 30,
              itemExtent: 50,
              itemBuilder: (BuildContext context, int index) =>
                  Text('item $index'),
            ),
          );
        }

        Widget app(List<Widget> refreshers) {
          return MaterialApp(
            localizationsDelegates: const <LocalizationsDelegate<Object>>[
              PullexLocalizations.delegate,
              DefaultMaterialLocalizations.delegate,
            ],
            home: Scaffold(
              body: Column(
                children: <Widget>[
                  for (final Widget child in refreshers) Expanded(child: child),
                ],
              ),
            ),
          );
        }

        await tester.pumpWidget(app(<Widget>[refresher(first)]));
        await tester.pumpWidget(app(<Widget>[refresher(second)]));
        await tester.pumpWidget(app(<Widget>[
          refresher(second),
          refresher(first, onRefresh: () => secondRefreshes++),
        ]));
        expect(tester.takeException(), isNull);

        first.requestRefresh();
        await pumpUntil(
          tester,
          () => first.headerStatus == RefreshStatus.refreshing,
        );
        expect(secondRefreshes, 1);
        expect(second.headerStatus, RefreshStatus.idle);
        first.refreshCompleted();
        await pumpUntil(
          tester,
          () => first.headerStatus == RefreshStatus.idle,
        );
      },
    );

    testWidgets(
      'after a swap the footer follows the new controller',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          footer: _footerShowingStatus(),
          enablePullUp: true,
        );
        await flingToEnd(tester);
        expect(harness.footerStatus, LoadStatus.loading,
            reason: harness.describe());
        final RefreshController swapped = _ownedController();

        await harness.rebuild(controller: swapped);
        expect(swapped.footerStatus, LoadStatus.loading);
        swapped.loadComplete();
        await tester.pump();
        await tester.pump();
        await pumpFor(tester, const Duration(milliseconds: 500));

        expect(swapped.footerStatus, LoadStatus.idle);
        expect(footerText(tester), 'footer ${LoadStatus.idle}');
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'swapping away from an already disposed controller does not throw',
      (WidgetTester tester) async {
        final RefreshController original = RefreshController();
        final RefreshHarness harness = await pumpRefresher(
          tester,
          controller: original,
          header: const BaseHeader(),
        );
        final RefreshController swapped = _ownedController();

        original.dispose();
        await harness.rebuild(controller: swapped);
        final Object? error = tester.takeException();
        if (error != null) {
          // An exception thrown while updating the refresher leaves a broken
          // element tree; replace it so the failure stays in this test.
          await tester.pumpWidget(const SizedBox());
          tester.takeException();
        }
        expect(error, isNull);

        swapped.requestRefresh();
        await pumpUntil(
          tester,
          () => swapped.headerStatus == RefreshStatus.refreshing,
          harness: harness,
        );
        expect(harness.refreshCalls, 1);
        await completeRefresh(harness);
      },
    );

    testWidgets(
      'a swap keeps the current statuses',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());
        await _pullToRefreshing(harness);
        final RefreshController swapped = _ownedController();

        await harness.rebuild(controller: swapped);

        expect(swapped.headerStatus, RefreshStatus.refreshing);
        expect(swapped.footerStatus, LoadStatus.idle);
        harness.controller.refreshCompleted();
        await pumpFor(tester, const Duration(seconds: 2));
      },
    );
  });

  group('swapping the controller while a request is scrolling', () {
    // Drags the list by [offset], reports whether the drag moved it and lets
    // the scroll settle.
    Future<bool> dragMovesList(RefreshHarness harness, Offset offset) async {
      final double before = harness.position.pixels;
      await harness.tester.drag(harness.scrollable, offset);
      await harness.tester.pump();
      final bool moved = harness.position.pixels != before;
      await pumpFor(harness.tester, const Duration(seconds: 1));
      return moved;
    }

    testWidgets(
      'after a swap during requestRefresh the list scrolls and a pull '
      'refreshes through the new controller',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());
        final RefreshController original = harness.controller;
        final RefreshController swapped = _ownedController();

        original.requestRefresh();
        await tester.pump(const Duration(milliseconds: 100));
        await harness.rebuild(controller: swapped);
        await pumpFor(tester, const Duration(seconds: 1));

        expect(swapped.headerStatus, RefreshStatus.idle);
        await pumpUntil(
          tester,
          () => visibleHeaderExtent(tester) == 0,
          reason: 'the header kept floating after the swap',
          harness: harness,
        );

        await _pullToRefreshing(harness);
        expect(harness.refreshCalls, 1);
        await completeRefresh(harness);
        expect(await dragMovesList(harness, towardsFooter(200)), isTrue);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'after a swap during requestLoading the list scrolls and a fling '
      'loads through the new controller',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          enablePullUp: true,
        );
        final RefreshController original = harness.controller;
        final RefreshController swapped = _ownedController();

        original.requestLoading();
        await tester.pump(const Duration(milliseconds: 100));
        await harness.rebuild(controller: swapped);
        await pumpFor(tester, const Duration(seconds: 1));

        expect(swapped.footerStatus, LoadStatus.idle);
        expect(await dragMovesList(harness, towardsHeader(200)), isTrue);

        await flingToEnd(tester);
        expect(swapped.footerStatus, LoadStatus.loading,
            reason: harness.describe());
        expect(harness.loadCalls, 1);
        await completeLoad(harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a request on the new controller right after the swap still refreshes',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());
        final RefreshController original = harness.controller;
        final RefreshController swapped = _ownedController();

        original.requestRefresh();
        await tester.pump(const Duration(milliseconds: 100));
        await harness.rebuild(controller: swapped);
        swapped.requestRefresh();
        await pumpUntil(
          tester,
          () => swapped.headerStatus == RefreshStatus.refreshing,
          harness: harness,
        );
        await pumpFor(tester, const Duration(milliseconds: 500));

        expect(harness.refreshCalls, 1);
        expect(visibleHeaderExtent(tester), moreOrLessEquals(60, epsilon: 1),
            reason: harness.describe());
        await completeRefresh(harness);
        expect(await dragMovesList(harness, towardsFooter(200)), isTrue);
      },
      variant: bothPlatforms,
    );
  });
}
