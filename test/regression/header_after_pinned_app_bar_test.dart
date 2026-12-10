import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';
// PullexRefresh.builder hands the physics over as a RefreshPhysics, a type the
// barrel does not export.
import 'package:pullex/src/internal/refresh_physics.dart';

import '../helpers/helpers.dart';

// A pinned SliverAppBar stays at the top of the viewport during an
// overscroll, so a header placed right after it can show below the app bar.
// Clamping physics (Android, Windows, Linux) only overscroll when RefreshPhysics finds the
// header, so such a header must be found behind leading pinned headers too.
// A header after a sliver that is not pinned stays unsupported: that sliver
// moves down with the content, so the header would leave an empty gap.

const double _kAppBarHeight = 200;

const double _kTwoLevelHeaderHeight = 100;

const double _kPullToTwoLevel = 400;

const double _kBaseHeaderHeight = 60;

// A trigger distance no test pull reaches, so the overscroll is measured
// without arming a refresh.
const double _kUnreachableTrigger = 10000;

final Map<String, Widget Function()> _headers = <String, Widget Function()>{
  'BaseHeader': () => const BaseHeader(),
  'MaterialHeader': () => const MaterialHeader(),
};

Widget _pinnedAppBar() {
  return const SliverAppBar(
    pinned: true,
    expandedHeight: _kAppBarHeight,
    title: Text('Inbox'),
  );
}

Widget _items({int count = 40}) {
  return SliverFixedExtentList(
    itemExtent: 50,
    delegate: SliverChildBuilderDelegate(
      (BuildContext context, int index) => Text('item $index'),
      childCount: count,
    ),
  );
}

Future<RefreshHarness> _pumpSlivers(
  WidgetTester tester,
  List<Widget> slivers, {
  bool enablePullDown = true,
  bool enablePullUp = false,
  bool enableTwoLevel = false,
  ConfigurationWrapper? configuration,
}) {
  return pumpRefresher(
    tester,
    configuration: configuration,
    enablePullDown: enablePullDown,
    enablePullUp: enablePullUp,
    enableTwoLevel: enableTwoLevel,
    builder: (BuildContext context, RefreshPhysics physics) {
      return CustomScrollView(physics: physics, slivers: slivers);
    },
  );
}

double _itemTop(WidgetTester tester, int index) =>
    tester.getTopLeft(find.text('item $index')).dy;

// How far a held pull of [distance] moves the list past its top in a new
// refresher with [slivers]. Unmounts the refresher after the measurement.
Future<double> _overscrollAfterPull(
  WidgetTester tester,
  List<Widget> slivers, {
  double distance = kPullToRefresh,
  ConfigurationWrapper? configuration,
}) async {
  final RefreshHarness harness = await _pumpSlivers(
    tester,
    slivers,
    configuration: configuration,
  );
  final TestGesture gesture = await slowPull(tester, distance);
  final double overscroll = -harness.position.pixels;
  await harness.unmount();
  await gesture.up();
  return overscroll;
}

Future<void> _pullAndExpectRefresh(
  WidgetTester tester,
  RefreshHarness harness,
) async {
  final TestGesture gesture = await slowPull(tester, kPullToRefresh);
  expect(harness.headerStatus, RefreshStatus.canRefresh,
      reason: harness.describe());
  expect(visibleHeaderExtent(tester), greaterThan(0));
  await release(tester, gesture);
  await pumpUntil(
    tester,
    () => harness.headerStatus == RefreshStatus.refreshing,
    harness: harness,
  );
  expect(harness.refreshCalls, 1, reason: harness.describe());
  await pumpFor(tester, const Duration(milliseconds: 600));
}

Future<void> _pullAndExpectNothing(
  WidgetTester tester,
  RefreshHarness harness,
) async {
  final TestGesture gesture = await slowPull(tester, kPullToRefresh);
  expect(harness.headerStatus, RefreshStatus.idle, reason: harness.describe());
  expect(visibleHeaderExtent(tester), 0);
  await release(tester, gesture);
  await pumpFor(tester, const Duration(seconds: 1));
  expect(harness.headerLog, isEmpty);
  expect(harness.refreshCalls, 0);
}

Future<void> _scrollDown(WidgetTester tester, RefreshHarness harness) async {
  await tester.drag(harness.scrollable, const Offset(0, -600));
  await pumpFor(tester, const Duration(seconds: 1));
  expect(harness.position.pixels, greaterThan(_kAppBarHeight));
}

Widget _nestedScrollView({
  ScrollPhysics? physics,
  Widget? header,
  Widget? body,
}) {
  return NestedScrollView(
    physics: physics,
    headerSliverBuilder: (BuildContext context, bool innerBoxIsScrolled) =>
        <Widget>[_pinnedAppBar(), if (header != null) header],
    body: body ??
        ListView.builder(
          itemExtent: 50,
          itemCount: 60,
          itemBuilder: (BuildContext context, int index) => Text('item $index'),
        ),
  );
}

// The offsets of the outer (dx) and inner (dy) scroll views after a fling
// down the list, a short fling back and a fast fling to the top.
Future<List<Offset>> _nestedOffsetsAfterFlings(WidgetTester tester) async {
  final NestedScrollViewState state =
      tester.state<NestedScrollViewState>(find.byType(NestedScrollView));
  final List<Offset> offsets = <Offset>[];
  for (final (double distance, double velocity) in <(double, double)>[
    (-300, 4000),
    (300, 2000),
    (300, 8000),
  ]) {
    await tester.fling(
      find.byType(NestedScrollView),
      Offset(0, distance),
      velocity,
    );
    await pumpFor(tester, const Duration(seconds: 4));
    offsets.add(
      Offset(state.outerController.offset, state.innerController.offset),
    );
  }
  return offsets;
}

// Collects the errors reported while [body] runs instead of failing the test,
// so a test can assert a known framework assertion.
Future<List<FlutterErrorDetails>> _collectErrors(
  Future<void> Function() body,
) async {
  final List<FlutterErrorDetails> errors = <FlutterErrorDetails>[];
  final FlutterExceptionHandler? previous = FlutterError.onError;
  FlutterError.onError = errors.add;
  try {
    await body();
  } finally {
    FlutterError.onError = previous;
  }
  return errors;
}

void main() {
  group('a header right after a pinned SliverAppBar', () {
    _headers.forEach((String name, Widget Function() header) {
      group(name, () {
        testWidgets(
          'pulling past the trigger and releasing calls onRefresh once',
          (WidgetTester tester) async {
            final RefreshHarness harness = await _pumpSlivers(
              tester,
              <Widget>[_pinnedAppBar(), header(), _items()],
            );
            final double restingTop = _itemTop(tester, 0);
            expect(restingTop, _kAppBarHeight);

            await _pullAndExpectRefresh(tester, harness);
            expect(
              headerRect(tester).top,
              moreOrLessEquals(
                tester.getBottomLeft(find.byType(AppBar)).dy,
                epsilon: 1,
              ),
              reason: 'the header shows right below the app bar',
            );

            await completeRefresh(harness);
            await pumpFor(tester, const Duration(seconds: 1));
            expect(_itemTop(tester, 0), restingTop);
            expect(tester.takeException(), isNull);
          },
          variant: bothPlatforms,
        );

        testWidgets(
          'requestRefresh from the top shows the header and calls onRefresh '
          'once',
          (WidgetTester tester) async {
            final RefreshHarness harness = await _pumpSlivers(
              tester,
              <Widget>[_pinnedAppBar(), header(), _items()],
            );

            harness.controller.requestRefresh();
            await pumpUntil(
              tester,
              () => harness.headerStatus == RefreshStatus.refreshing,
              harness: harness,
            );

            expect(harness.refreshCalls, 1);
            expect(visibleHeaderExtent(tester), greaterThan(0));
            await completeRefresh(harness);
          },
          variant: bothPlatforms,
        );

        testWidgets(
          'requestRefresh while the list is scrolled down scrolls back, shows '
          'the header and calls onRefresh once',
          (WidgetTester tester) async {
            final RefreshHarness harness = await _pumpSlivers(
              tester,
              <Widget>[_pinnedAppBar(), header(), _items()],
            );
            await _scrollDown(tester, harness);

            harness.controller.requestRefresh();
            await pumpUntil(
              tester,
              () => harness.headerStatus == RefreshStatus.refreshing,
              harness: harness,
            );

            expect(harness.refreshCalls, 1);
            expect(visibleHeaderExtent(tester), greaterThan(0));
            await completeRefresh(harness);
            expect(tester.takeException(), isNull);
          },
          variant: bothPlatforms,
        );
      });
    });

    testWidgets(
      'a pull moves the list as far as with the header first and refreshes '
      'once',
      (WidgetTester tester) async {
        final double headerFirst = await _overscrollAfterPull(
          tester,
          <Widget>[const BaseHeader(), _pinnedAppBar(), _items()],
        );
        final double afterAppBar = await _overscrollAfterPull(
          tester,
          <Widget>[_pinnedAppBar(), const BaseHeader(), _items()],
        );
        expect(headerFirst, greaterThan(0));
        expect(afterAppBar, moreOrLessEquals(headerFirst, epsilon: 0.01));

        final RefreshHarness harness = await _pumpSlivers(
          tester,
          <Widget>[_pinnedAppBar(), const BaseHeader(), _items()],
        );
        await _pullAndExpectRefresh(tester, harness);
        await completeRefresh(harness);
      },
      variant: mobileAndDesktopPlatforms,
    );

    testWidgets(
      'with a short list, pulling past the trigger calls onRefresh once',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _pumpSlivers(
          tester,
          <Widget>[_pinnedAppBar(), const BaseHeader(), _items(count: 3)],
        );

        await _pullAndExpectRefresh(tester, harness);
        await completeRefresh(harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'flinging back to the top from a scrolled list does not refresh',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _pumpSlivers(
          tester,
          <Widget>[_pinnedAppBar(), const BaseHeader(), _items()],
        );
        await _scrollDown(tester, harness);

        await tester.fling(harness.scrollable, const Offset(0, 600), 3000);
        await pumpFor(tester, const Duration(seconds: 2));

        expect(harness.position.pixels, 0);
        expect(harness.headerLog, isEmpty);
        expect(harness.refreshCalls, 0);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'with enablePullDown false, a pull opens the header without refreshing '
      'and the list returns to rest',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _pumpSlivers(
          tester,
          <Widget>[_pinnedAppBar(), const BaseHeader(), _items()],
          enablePullDown: false,
        );

        final TestGesture gesture = await slowPull(tester, kPullToRefresh);
        expect(harness.headerStatus, RefreshStatus.idle);
        expect(visibleHeaderExtent(tester), greaterThan(0));
        await release(tester, gesture);
        await pumpFor(tester, const Duration(seconds: 1));

        expect(harness.headerLog, isEmpty);
        expect(harness.refreshCalls, 0);
        expect(harness.position.pixels, 0);
        expect(visibleHeaderExtent(tester), 0);
        expect(_itemTop(tester, 0), _kAppBarHeight);
        expect(tester.takeException(), isNull);
      },
      variant: mobileAndDesktopPlatforms,
    );

    testWidgets(
      'the footer at the end still loads, and the header still refreshes '
      'after loading',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _pumpSlivers(
          tester,
          <Widget>[
            _pinnedAppBar(),
            const BaseHeader(),
            _items(),
            const BaseFooter(),
          ],
          enablePullUp: true,
        );

        await flingToEnd(tester);
        expect(harness.footerStatus, LoadStatus.loading);
        expect(harness.loadCalls, 1);
        await completeLoad(harness);

        harness.position.jumpTo(0);
        await tester.pump();
        harness.clearLogs();

        await _pullAndExpectRefresh(tester, harness);
        await completeRefresh(harness);
      },
      variant: bothPlatforms,
    );
  });

  // Bouncing physics overscroll without a header too, but these settings
  // apply only when RefreshPhysics finds one.
  group(
      'RefreshConfiguration with a header right after a pinned SliverAppBar '
      'and bouncing physics', () {
    testWidgets(
      'maxOverScrollExtent limits a pull past the header',
      (WidgetTester tester) async {
        final double overscroll = await _overscrollAfterPull(
          tester,
          <Widget>[_pinnedAppBar(), const BaseHeader(), _items()],
          distance: 400,
          configuration: (Widget child) => RefreshConfiguration(
            maxOverScrollExtent: 20,
            headerTriggerDistance: _kUnreachableTrigger,
            child: child,
          ),
        );

        expect(
          overscroll,
          moreOrLessEquals(_kBaseHeaderHeight + 20, epsilon: 0.01),
        );
      },
      variant: applePlatforms,
    );

    testWidgets(
      'topHitBoundary stops a fling past the top',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _pumpSlivers(
          tester,
          <Widget>[_pinnedAppBar(), const BaseHeader(), _items()],
          configuration: (Widget child) =>
              RefreshConfiguration(topHitBoundary: 20, child: child),
        );
        harness.position.jumpTo(300);
        await tester.pump();
        double lowest = harness.position.pixels;
        harness.position.addListener(() {
          lowest = math.min(lowest, harness.position.pixels);
        });

        await tester.fling(harness.scrollable, const Offset(0, 100), 5000);
        await pumpFor(tester, const Duration(seconds: 2));

        expect(lowest, moreOrLessEquals(-20, epsilon: 0.01));
        expect(harness.position.pixels, 0);
      },
      variant: applePlatforms,
    );

    testWidgets(
      'dragSpeedRatio scales the pull',
      (WidgetTester tester) async {
        Future<double> overscrollWith(double ratio) {
          return _overscrollAfterPull(
            tester,
            <Widget>[_pinnedAppBar(), const BaseHeader(), _items()],
            configuration: (Widget child) => RefreshConfiguration(
              dragSpeedRatio: ratio,
              headerTriggerDistance: _kUnreachableTrigger,
              child: child,
            ),
          );
        }

        final double full = await overscrollWith(1);
        final double half = await overscrollWith(0.5);

        expect(half, greaterThan(0));
        expect(half, lessThan(full * 0.75));
      },
      variant: applePlatforms,
    );
  });

  group('a header right after a pinned SliverAppBar, beyond the pull', () {
    testWidgets(
      'with enableBallisticRefresh, a fling back to the top refreshes once',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          configuration: (Widget child) => RefreshConfiguration(
            enableBallisticRefresh: true,
            // Clamping physics stop a fling at the top edge by default.
            topHitBoundary: double.infinity,
            child: child,
          ),
          builder: (BuildContext context, RefreshPhysics physics) {
            return CustomScrollView(
              physics: physics,
              slivers: <Widget>[
                _pinnedAppBar(),
                const BaseHeader(),
                _items(),
              ],
            );
          },
        );
        // From 600 px down the same fling ends short of the trigger on iOS,
        // with or without the app bar.
        await tester.drag(harness.scrollable, const Offset(0, -400));
        await pumpFor(tester, const Duration(seconds: 1));
        expect(harness.position.pixels, greaterThan(_kAppBarHeight));

        await tester.fling(harness.scrollable, const Offset(0, 200), 4000);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.refreshing,
          harness: harness,
        );

        harness.expectHeaderLog(<RefreshStatus>[
          RefreshStatus.canRefresh,
          RefreshStatus.refreshing,
        ]);
        expect(harness.refreshCalls, 1);
        await completeRefresh(harness);
        await pumpFor(tester, const Duration(seconds: 1));
        expect(_itemTop(tester, 0), _kAppBarHeight);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'scrolling away and pulling past the top again while refreshing does '
      'not call onRefresh again',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _pumpSlivers(
          tester,
          <Widget>[_pinnedAppBar(), const BaseHeader(), _items()],
        );
        await _pullAndExpectRefresh(tester, harness);
        harness.clearLogs();

        await tester.drag(harness.scrollable, const Offset(0, -300));
        await pumpFor(tester, const Duration(milliseconds: 500));
        final TestGesture gesture = await slowPull(tester, 500);
        expect(harness.headerStatus, RefreshStatus.refreshing);
        await release(tester, gesture);
        await pumpFor(tester, const Duration(seconds: 1));

        expect(harness.headerLog, isEmpty);
        expect(harness.refreshCalls, 1);
        expect(visibleHeaderExtent(tester), greaterThan(0));
        expect(tester.takeException(), isNull);

        await completeRefresh(harness);
        await pumpFor(tester, const Duration(seconds: 1));
        expect(_itemTop(tester, 0), _kAppBarHeight);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a pinned SliverAppBar added in front of the header at runtime still '
      'lets a pull refresh',
      (WidgetTester tester) async {
        final ValueNotifier<bool> showAppBar = ValueNotifier<bool>(false);
        addTearDown(showAppBar.dispose);
        final RefreshHarness harness = await pumpRefresher(
          tester,
          builder: (BuildContext context, RefreshPhysics physics) {
            return ValueListenableBuilder<bool>(
              valueListenable: showAppBar,
              builder: (BuildContext context, bool withAppBar, Widget? _) {
                return CustomScrollView(
                  physics: physics,
                  slivers: <Widget>[
                    if (withAppBar) _pinnedAppBar(),
                    const BaseHeader(),
                    _items(),
                  ],
                );
              },
            );
          },
        );
        await _pullAndExpectRefresh(tester, harness);
        await completeRefresh(harness);
        await pumpFor(tester, const Duration(seconds: 1));

        showAppBar.value = true;
        await tester.pump();
        expect(_itemTop(tester, 0), _kAppBarHeight);
        harness.clearLogs();

        final TestGesture gesture = await slowPull(tester, kPullToRefresh);
        expect(harness.headerStatus, RefreshStatus.canRefresh,
            reason: harness.describe());
        await release(tester, gesture);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.refreshing,
          harness: harness,
        );
        expect(harness.refreshCalls, 2);
        await completeRefresh(harness);
        expect(tester.takeException(), isNull);
      },
      variant: bothPlatforms,
    );
  });

  group('a header right after other pinned headers', () {
    testWidgets(
      'after a pinned and floating SliverAppBar, pulling past the trigger '
      'calls onRefresh once',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _pumpSlivers(
          tester,
          <Widget>[
            const SliverAppBar(
              pinned: true,
              floating: true,
              title: Text('Inbox'),
            ),
            const BaseHeader(),
            _items(),
          ],
        );

        await _pullAndExpectRefresh(tester, harness);
        await completeRefresh(harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'after a pinned SliverAppBar and a pinned SliverPersistentHeader, '
      'pulling past the trigger calls onRefresh once',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _pumpSlivers(
          tester,
          <Widget>[
            const SliverAppBar(pinned: true, title: Text('Inbox')),
            SliverPersistentHeader(
              pinned: true,
              delegate: _TabStripDelegate(),
            ),
            const BaseHeader(),
            _items(),
          ],
        );

        await _pullAndExpectRefresh(tester, harness);
        expect(
          headerRect(tester).top,
          moreOrLessEquals(
            tester.getBottomLeft(find.text('tabs')).dy,
            epsilon: 1,
          ),
          reason: 'the header shows right below the last pinned header',
        );
        await completeRefresh(harness);
      },
      variant: bothPlatforms,
    );
  });

  group('layouts the header-after-pinned-app-bar support leaves unchanged', () {
    _headers.forEach((String name, Widget Function() header) {
      testWidgets(
        '$name first, before a pinned SliverAppBar, refreshes on a pull at '
        'the top of the viewport',
        (WidgetTester tester) async {
          final RefreshHarness harness = await _pumpSlivers(
            tester,
            <Widget>[header(), _pinnedAppBar(), _items()],
          );

          await _pullAndExpectRefresh(tester, harness);
          expect(headerRect(tester).top, 0);
          await completeRefresh(harness);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        '$name after a floating, not pinned, SliverAppBar pulls on iOS only',
        (WidgetTester tester) async {
          final RefreshHarness harness = await _pumpSlivers(
            tester,
            <Widget>[
              const SliverAppBar(floating: true, title: Text('Inbox')),
              header(),
              _items(),
            ],
          );

          if (defaultTargetPlatform == TargetPlatform.iOS) {
            await _pullAndExpectRefresh(tester, harness);
            await completeRefresh(harness);
          } else {
            await _pullAndExpectNothing(tester, harness);
          }
        },
        variant: bothPlatforms,
      );

      testWidgets(
        '$name after a SliverToBoxAdapter pulls on iOS only',
        (WidgetTester tester) async {
          final RefreshHarness harness = await _pumpSlivers(
            tester,
            <Widget>[
              const SliverToBoxAdapter(child: SizedBox(height: 100)),
              header(),
              _items(),
            ],
          );

          if (defaultTargetPlatform == TargetPlatform.iOS) {
            final TestGesture gesture = await slowPull(tester, kPullToRefresh);
            expect(harness.headerStatus, RefreshStatus.canRefresh,
                reason: harness.describe());
            await release(tester, gesture);
            await pumpUntil(
              tester,
              () => harness.headerStatus == RefreshStatus.refreshing,
              harness: harness,
            );
            expect(harness.refreshCalls, 1);
            await completeRefresh(harness);
          } else {
            await _pullAndExpectNothing(tester, harness);
          }
        },
        variant: bothPlatforms,
      );
    });
  });

  group('a header after a pinned SliverAppBar in a NestedScrollView', () {
    testWidgets(
      'with a body that has no scroll view, pulling past the trigger calls '
      'onRefresh once',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          builder: (BuildContext context, RefreshPhysics physics) =>
              _nestedScrollView(
            physics: physics,
            header: const BaseHeader(),
            body: const Text('empty'),
          ),
        );

        await _pullAndExpectRefresh(tester, harness);
        await completeRefresh(harness);
        expect(tester.takeException(), isNull);
      },
      variant: mobileAndDesktopPlatforms,
    );

    testWidgets(
      'with a scrolling body, flings collapse the app bar, scroll the body '
      'and return to the top as without a refresher',
      (WidgetTester tester) async {
        tester.view.physicalSize = kDefaultSurfaceSize;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(home: Scaffold(body: _nestedScrollView())),
        );
        final List<Offset> expected = await _nestedOffsetsAfterFlings(tester);
        expect(expected.first.dx, greaterThan(0));
        expect(expected.first.dy, greaterThan(0));
        expect(expected.last, offsetMoreOrLessEquals(Offset.zero));

        final RefreshHarness harness = await pumpRefresher(
          tester,
          builder: (BuildContext context, RefreshPhysics physics) =>
              _nestedScrollView(physics: physics, header: const BaseHeader()),
        );
        final List<Offset> actual = await _nestedOffsetsAfterFlings(tester);

        for (int i = 0; i < expected.length; i++) {
          expect(
            actual[i],
            offsetMoreOrLessEquals(expected[i], epsilon: 0.01),
            reason: 'after fling ${i + 1}',
          );
        }
        expect(harness.headerLog, isEmpty);
        expect(harness.refreshCalls, 0);
        expect(tester.takeException(), isNull);
      },
      variant: bothPlatforms,
    );
  });

  group('a TwoLevelHeader right after a pinned SliverAppBar', () {
    testWidgets(
      'with the default fromBottom alignment, pulling past '
      'twiceTriggerDistance opens the second floor and twoLevelComplete '
      'closes it',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _pumpSlivers(
          tester,
          <Widget>[
            _pinnedAppBar(),
            const TwoLevelHeader(
              height: _kTwoLevelHeaderHeight,
              twoLevelWidget: Text('second floor'),
            ),
            _items(),
          ],
          enableTwoLevel: true,
        );

        final TestGesture gesture =
            await slowPull(tester, _kPullToTwoLevel, steps: 20);
        expect(harness.headerStatus, RefreshStatus.canTwoLevel,
            reason: harness.describe());
        await release(tester, gesture);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.twoLeveling,
          harness: harness,
        );
        expect(harness.twoLevelCalls, <bool>[true]);
        expect(harness.refreshCalls, 0);
        expect(find.text('second floor'), findsOneWidget);
        expect(tester.takeException(), isNull);

        harness.controller.twoLevelComplete();
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.idle,
          harness: harness,
        );
        await pumpFor(tester, const Duration(seconds: 1));
        expect(harness.twoLevelCalls, <bool>[true, false]);
        expect(_itemTop(tester, 0), _kAppBarHeight);
        expect(tester.takeException(), isNull);
      },
      variant: bothPlatforms,
    );

    // Not supported: the second floor takes the full viewport as its layout
    // extent, but the pinned app bar leaves less room to paint, which trips
    // the SliverGeometry assertion in debug builds. requestTwoLevel opens the
    // second floor on both platforms, so these tests pin the current
    // behaviour.
    for (final TwoLevelDisplayAlignment alignment in <TwoLevelDisplayAlignment>[
      TwoLevelDisplayAlignment.fromTop,
      TwoLevelDisplayAlignment.fromCenter,
    ]) {
      testWidgets(
        'with the ${alignment.name} alignment, opening the second floor trips '
        'the sliver geometry assertion (not supported)',
        (WidgetTester tester) async {
          final RefreshHarness harness = await _pumpSlivers(
            tester,
            <Widget>[
              _pinnedAppBar(),
              TwoLevelHeader(
                height: _kTwoLevelHeaderHeight,
                displayAlignment: alignment,
                twoLevelWidget: const Text('second floor'),
              ),
              _items(),
            ],
            enableTwoLevel: true,
          );

          final List<FlutterErrorDetails> errors =
              await _collectErrors(() async {
            harness.controller.requestTwoLevel();
            await pumpUntil(
              tester,
              () => harness.headerStatus == RefreshStatus.twoLeveling,
              harness: harness,
            );
            harness.controller.twoLevelComplete();
            await pumpUntil(
              tester,
              () => harness.headerStatus == RefreshStatus.idle,
              harness: harness,
            );
          });

          expect(errors, isNotEmpty);
          for (final FlutterErrorDetails error in errors) {
            expect(
              error.exceptionAsString(),
              contains('The "layoutExtent" exceeds the "paintExtent".'),
            );
          }
          expect(harness.twoLevelCalls, <bool>[true, false]);
        },
        variant: bothPlatforms,
      );
    }
  });
}

class _TabStripDelegate extends SliverPersistentHeaderDelegate {
  @override
  double get minExtent => 48;

  @override
  double get maxExtent => 48;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return const SizedBox.expand(child: Text('tabs'));
  }

  @override
  bool shouldRebuild(_TabStripDelegate oldDelegate) => false;
}
