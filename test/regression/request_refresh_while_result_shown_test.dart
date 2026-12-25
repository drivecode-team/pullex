import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';
// Headers with their own animations extend these; the barrel does not export
// them.
import 'package:pullex/src/internal/indicator_wrap.dart' as indicators;

import '../helpers/helpers.dart';

// A completed or failed header waits for completeDuration and then collapses.
// A refresh requested during that wait is a new one: the end of the old result
// must neither set it to idle nor collapse its header while onRefresh runs.

// A header written like the dartdoc example of RefreshIndicatorState: it fades
// in when it gets ready and is cleared when it is reset.
class _FadeHeader extends indicators.RefreshIndicator {
  const _FadeHeader({this.events, this.alwaysFloating = false})
      : super(height: 60);

  final List<String>? events;
  final bool alwaysFloating;

  @override
  State<_FadeHeader> createState() => _FadeHeaderState();
}

class _FadeHeaderState extends indicators.RefreshIndicatorState<_FadeHeader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );

  @override
  bool get floating => widget.alwaysFloating || super.floating;

  @override
  Future<void> readyToRefresh() {
    widget.events?.add('readyToRefresh');
    return _fade.animateTo(1);
  }

  @override
  void resetValue() {
    widget.events?.add('resetValue');
    _fade.value = 0;
  }

  @override
  void onModeChange(RefreshStatus? mode) {
    widget.events?.add(mode!.name);
    super.onModeChange(mode);
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget buildContent(BuildContext context, RefreshStatus? mode) =>
      FadeTransition(opacity: _fade, child: const SizedBox(height: 60));
}

double _fadeHeaderOpacity(WidgetTester tester) => tester
    .widget<FadeTransition>(find.descendant(
      of: findHeader(),
      matching: find.byType(FadeTransition),
    ))
    .opacity
    .value;

ScrollPosition _freshPosition(WidgetTester tester) =>
    tester.state<ScrollableState>(refresherScrollable()).position;

Future<RefreshHarness> _refreshingAtRest(
  WidgetTester tester, {
  Widget header = const BaseHeader(),
  bool enableTwoLevel = false,
}) async {
  final RefreshHarness harness = await pumpRefresher(
    tester,
    header: header,
    enableTwoLevel: enableTwoLevel,
  );
  final TestGesture pull = await slowPull(tester, kPullToRefresh);
  await release(tester, pull);
  await pumpUntil(
    tester,
    () => harness.headerStatus == RefreshStatus.refreshing,
    harness: harness,
  );
  await pumpFor(tester, const Duration(milliseconds: 800));
  expect(_freshPosition(tester).pixels, 0);
  harness.clearLogs();
  return harness;
}

// Pumps for longer than the old result and its spring-back can last, and
// expects the second refresh to start and then to stay on screen.
//
// After a pull, set [released]: the spring-back of the pull itself may carry
// the header a few pixels past its rest on iOS (seen from Flutter 3.50 on), so
// it has to come to rest first, soon and without the refresh ending.
Future<void> _expectSecondRefreshKeepsRunning(
  RefreshHarness harness, {
  bool checkExtent = true,
  bool released = false,
  int calls = 2,
}) async {
  final WidgetTester tester = harness.tester;
  await pumpUntil(
    tester,
    () => harness.refreshCalls == calls,
    reason: 'the requested refresh did not start',
    harness: harness,
  );
  if (released) {
    await pumpUntil(
      tester,
      () {
        final ScrollPosition position = _freshPosition(tester);
        return position.pixels == 0 && !position.isScrollingNotifier.value;
      },
      timeout: const Duration(milliseconds: 700),
      reason: 'the released pull did not come to rest',
      harness: harness,
    );
    expect(harness.headerStatus, RefreshStatus.refreshing,
        reason: harness.describe());
  }
  double leastVisible = double.infinity;
  for (int i = 0; i < 100; i++) {
    await tester.pump(kFrame);
    final double visible = visibleHeaderExtent(tester);
    if (visible < leastVisible) leastVisible = visible;
  }
  expect(harness.refreshCalls, calls, reason: harness.describe());
  expect(
    harness.headerStatus,
    RefreshStatus.refreshing,
    reason: 'onRefresh is still running.\n${harness.describe()}',
  );
  expect(harness.headerLog.last, RefreshStatus.refreshing,
      reason: harness.describe());
  if (checkExtent) {
    expect(
      leastVisible,
      greaterThan(59),
      reason: 'the header must stay in view while onRefresh runs, '
          'pixels ${_freshPosition(tester).pixels}',
    );
  }
}

// Ends the second refresh and expects its own result, then the header hidden.
Future<void> _expectOwnResult(RefreshHarness harness) async {
  final WidgetTester tester = harness.tester;
  harness.clearLogs();
  await completeRefresh(harness);
  await pumpFor(tester, const Duration(seconds: 1));
  harness.expectHeaderLog(<RefreshStatus>[
    RefreshStatus.completed,
    RefreshStatus.idle,
  ]);
  expect(_freshPosition(tester).pixels, moreOrLessEquals(0, epsilon: 0.01));
  expect(harness.refreshCalls, 2);
}

// A list scrolled into the content while it refreshes, so a requested refresh
// scrolls for its whole duration. The result is reported and, 200 ms later,
// the refresh is requested; the scroll outlasts completeDuration.
Future<RefreshHarness> _requestFromScrolledList(
  WidgetTester tester, {
  RefreshStatus result = RefreshStatus.completed,
  bool needCallback = true,
}) async {
  final RefreshHarness harness = await _refreshingAtRest(tester);
  _freshPosition(tester).jumpTo(400);
  _report(harness, result);
  await pumpFor(tester, const Duration(milliseconds: 200));
  expect(harness.headerStatus, result);
  unawaited(harness.controller.requestRefresh(needCallback: needCallback));
  return harness;
}

// Expects a hidden, idle header that the next pull refreshes as usual.
Future<void> _expectNextPullRefreshes(RefreshHarness harness) async {
  final WidgetTester tester = harness.tester;
  expect(harness.headerStatus, RefreshStatus.idle, reason: harness.describe());
  expect(visibleHeaderExtent(tester), lessThan(1));
  final int calls = harness.refreshCalls;
  _freshPosition(tester).jumpTo(0);
  await tester.pump();
  final TestGesture pull = await slowPull(tester, kPullToRefresh);
  expect(harness.headerStatus, RefreshStatus.canRefresh,
      reason: harness.describe());
  await release(tester, pull);
  await _expectSecondRefreshKeepsRunning(harness,
      released: true, calls: calls + 1);
}

void _report(RefreshHarness harness, RefreshStatus result) {
  if (result == RefreshStatus.failed) {
    harness.controller.refreshFailed();
  } else {
    harness.controller.refreshCompleted();
  }
}

void main() {
  group('requestRefresh() while the header shows a result', () {
    for (final RefreshStatus result in <RefreshStatus>[
      RefreshStatus.completed,
      RefreshStatus.failed,
    ]) {
      for (final bool needMove in <bool>[true, false]) {
        testWidgets(
          'needMove: $needMove, 200 ms after ${result.name}, keeps refreshing '
          'until its own result',
          (WidgetTester tester) async {
            final RefreshHarness harness = await _refreshingAtRest(tester);
            _report(harness, result);
            await pumpFor(tester, const Duration(milliseconds: 200));
            expect(harness.headerStatus, result);

            unawaited(harness.controller.requestRefresh(needMove: needMove));

            await _expectSecondRefreshKeepsRunning(harness);
            await _expectOwnResult(harness);
          },
          variant: bothPlatforms,
        );
      }
    }

    for (final bool needMove in <bool>[true, false]) {
      testWidgets(
        'needMove: $needMove, in the last frame of completeDuration, keeps '
        'the refreshing header in view',
        (WidgetTester tester) async {
          final RefreshHarness harness = await _refreshingAtRest(tester);
          harness.controller.refreshCompleted();
          await pumpFor(tester, const Duration(milliseconds: 590));
          expect(harness.headerStatus, RefreshStatus.completed);

          unawaited(harness.controller.requestRefresh(needMove: needMove));

          await _expectSecondRefreshKeepsRunning(harness);
          await _expectOwnResult(harness);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'needMove: $needMove, between the end of completeDuration and the '
        'next layout, keeps the refreshing header in view',
        (WidgetTester tester) async {
          final RefreshHarness harness = await _refreshingAtRest(tester);
          harness.controller.refreshCompleted();
          // Runs right after the timer of completeDuration, which was started
          // first, and before the frame that lays out the collapsed header.
          Timer(kBaseHeaderCompleteDuration, () {
            unawaited(harness.controller.requestRefresh(needMove: needMove));
          });
          await pumpFor(tester, kBaseHeaderCompleteDuration);

          await _expectSecondRefreshKeepsRunning(harness);
          await _expectOwnResult(harness);
        },
        variant: bothPlatforms,
      );
    }

    final Map<String, Widget> headers = <String, Widget>{
      'WaterDropHeader': const WaterDropHeader(),
      'CustomHeader': CustomHeader(
        builder: (BuildContext context, RefreshStatus? mode) =>
            SizedBox(height: 60, child: Text('custom $mode')),
      ),
      'TwoLevelHeader': const TwoLevelHeader(),
      'MaterialHeader': const MaterialHeader(),
    };
    headers.forEach((String name, Widget header) {
      testWidgets(
        'keeps refreshing until its own result ($name)',
        (WidgetTester tester) async {
          final RefreshHarness harness = await _refreshingAtRest(
            tester,
            header: header,
            enableTwoLevel: header is TwoLevelHeader,
          );
          harness.controller.refreshCompleted();
          await pumpFor(tester, const Duration(milliseconds: 100));
          expect(harness.headerStatus, RefreshStatus.completed);

          unawaited(harness.controller.requestRefresh(needMove: false));

          // MaterialHeader is drawn over the list and takes no extent.
          await _expectSecondRefreshKeepsRunning(
            harness,
            checkExtent: header is! MaterialHeader,
          );
          await _expectOwnResult(harness);
        },
        variant: bothPlatforms,
      );
    });

    testWidgets(
      'shows the circle and shape of StretchCircleHeader again, which its '
      'result has started to dismiss',
      (WidgetTester tester) async {
        const Color circle = Color(0xFF00FF01);
        const Color shape = Color(0xFFFF00FE);
        final RefreshHarness harness = await _refreshingAtRest(
          tester,
          header: StretchCircleHeader(circleColor: circle, stretchColor: shape),
        );
        final Rect? circleRect = await paintedRectOfColor(tester, circle);
        final Rect? shapeRect = await paintedRectOfColor(tester, shape);
        expect(circleRect, isNotNull);
        expect(shapeRect, isNotNull);
        harness.controller.refreshCompleted();
        await pumpFor(tester, const Duration(milliseconds: 100));

        unawaited(harness.controller.requestRefresh(needMove: false));

        await _expectSecondRefreshKeepsRunning(harness);
        // The ring around the circle rotates, so its painted edge moves.
        expect(await paintedRectOfColor(tester, circle),
            rectMoreOrLessEquals(circleRect!, epsilon: 4));
        expect(await paintedRectOfColor(tester, shape),
            rectMoreOrLessEquals(shapeRect!, epsilon: 1));
        await _expectOwnResult(harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a second result is shown for its whole completeDuration',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _refreshingAtRest(tester);
        harness.controller.refreshCompleted();
        await pumpFor(tester, const Duration(milliseconds: 100));
        unawaited(harness.controller.requestRefresh(needMove: false));
        await pumpFor(tester, const Duration(milliseconds: 200));
        expect(harness.headerStatus, RefreshStatus.refreshing);

        harness.controller.refreshFailed();
        await pumpFor(tester, const Duration(milliseconds: 550));

        expect(harness.headerStatus, RefreshStatus.failed);
        expect(
          visibleHeaderExtent(tester),
          greaterThan(59),
          reason: 'the first result ended 250 ms ago, the second one is shown '
              'for another 50 ms',
        );
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.idle,
          harness: harness,
        );
        harness.expectHeaderLog(<RefreshStatus>[
          RefreshStatus.completed,
          RefreshStatus.refreshing,
          RefreshStatus.failed,
          RefreshStatus.idle,
        ]);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a refresh requested after refreshToIdle() cut the result short keeps '
      'refreshing',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _refreshingAtRest(tester);
        harness.controller.refreshCompleted();
        await pumpFor(tester, const Duration(milliseconds: 100));
        harness.controller.refreshToIdle();
        unawaited(harness.controller.requestRefresh(needMove: false));

        await _expectSecondRefreshKeepsRunning(harness);
        await _expectOwnResult(harness);
      },
      variant: bothPlatforms,
    );
  });

  group('requestRefresh() still scrolling when completeDuration ends', () {
    testWidgets(
      'brings the refreshing header into view',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _requestFromScrolledList(tester);

        await _expectSecondRefreshKeepsRunning(harness);
        await _expectOwnResult(harness);
      },
      variant: bothPlatforms,
    );

    // The request gives up when a result arrives before it refreshes. An equal
    // result does not change the status, so nothing but the end of the first
    // one can hide the header.
    for (final RefreshStatus result in <RefreshStatus>[
      RefreshStatus.completed,
      RefreshStatus.failed,
    ]) {
      for (final RefreshStatus second in <RefreshStatus>[
        RefreshStatus.completed,
        RefreshStatus.failed,
      ]) {
        testWidgets(
          'gives up on a second result, and the header still ends idle '
          '(${result.name}, then ${second.name})',
          (WidgetTester tester) async {
            final RefreshHarness harness =
                await _requestFromScrolledList(tester, result: result);
            await pumpFor(tester, const Duration(milliseconds: 100));
            _report(harness, second);
            await pumpFor(tester, const Duration(seconds: 3));

            expect(harness.refreshCalls, 1);
            harness.expectHeaderLog(<RefreshStatus>[
              result,
              if (second != result) second,
              RefreshStatus.idle,
            ]);
            await _expectNextPullRefreshes(harness);
          },
          variant: bothPlatforms,
        );
      }
    }

    testWidgets(
      'gives up on refreshToIdle(), and the next pull refreshes',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _requestFromScrolledList(tester);
        await pumpFor(tester, const Duration(milliseconds: 100));
        harness.controller.refreshToIdle();
        await pumpFor(tester, const Duration(seconds: 3));

        expect(harness.refreshCalls, 1);
        await _expectNextPullRefreshes(harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'needCallback: false keeps refreshing without calling onRefresh',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await _requestFromScrolledList(tester, needCallback: false);
        await pumpFor(tester, const Duration(seconds: 2));

        expect(harness.headerStatus, RefreshStatus.refreshing,
            reason: harness.describe());
        expect(harness.refreshCalls, 1);
        expect(visibleHeaderExtent(tester), greaterThan(59));

        harness.clearLogs();
        await completeRefresh(harness);
        await pumpFor(tester, const Duration(seconds: 1));
        expect(visibleHeaderExtent(tester), lessThan(1));
        harness.expectHeaderLog(<RefreshStatus>[
          RefreshStatus.completed,
          RefreshStatus.idle,
        ]);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'does not keep the header on this or a later result when it throws',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _refreshingAtRest(tester);
        _freshPosition(tester).jumpTo(400);
        harness.controller.refreshCompleted();
        await pumpFor(tester, const Duration(milliseconds: 100));

        // Flutter asserts that an animated scroll takes some time.
        Object? error;
        unawaited(harness.controller
            .requestRefresh(duration: Duration.zero)!
            .catchError((Object e) {
          error = e;
        }));
        await pumpFor(tester, const Duration(seconds: 3));
        expect(error, isAssertionError);
        expect(harness.refreshCalls, 1);
        expect(harness.headerStatus, RefreshStatus.idle,
            reason: harness.describe());

        _freshPosition(tester).jumpTo(0);
        await tester.pump();
        harness.clearLogs();
        harness.controller.refreshFailed();
        await pumpFor(tester, const Duration(seconds: 3));
        harness.expectHeaderLog(<RefreshStatus>[
          RefreshStatus.failed,
          RefreshStatus.idle,
        ]);
        await _expectNextPullRefreshes(harness);
      },
      variant: bothPlatforms,
    );

    // The test binding also fails a test that leaves a timer running.
    testWidgets(
      'ends quietly when the refresher is removed',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _requestFromScrolledList(tester);
        await pumpFor(tester, const Duration(milliseconds: 200));

        await harness.unmount();
        await tester.pump(kFrame);

        expect(tester.takeException(), isNull);
        expect(harness.refreshCalls, 1);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'leaves an idle header when the refresher switches controllers',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _requestFromScrolledList(tester);
        await pumpFor(tester, const Duration(milliseconds: 200));

        final RefreshController next = RefreshController();
        addTearDown(next.dispose);
        await harness.rebuild(controller: next);
        await pumpFor(tester, const Duration(seconds: 3));

        expect(tester.takeException(), isNull);
        expect(harness.refreshCalls, 1);
        await _expectNextPullRefreshes(harness);
        await completeRefresh(harness);
      },
      variant: bothPlatforms,
    );
  });

  group('the end of an old result', () {
    testWidgets(
      'does not cancel a pull that follows refreshCompleted() on an idle '
      'header',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());
        harness.controller.refreshCompleted();
        await pumpFor(tester, const Duration(milliseconds: 100));

        final TestGesture pull = await slowPull(tester, kPullToRefresh);
        expect(harness.headerStatus, RefreshStatus.canRefresh,
            reason: harness.describe());
        await release(tester, pull);

        await _expectSecondRefreshKeepsRunning(harness,
            released: true, calls: 1);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'does not close a second floor opened after refreshToIdle() cut the '
      'result short',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _refreshingAtRest(
          tester,
          header: const TwoLevelHeader(),
          enableTwoLevel: true,
        );
        harness.controller.refreshCompleted();
        await pumpFor(tester, const Duration(milliseconds: 100));
        harness.controller.refreshToIdle();
        harness.clearLogs();
        unawaited(harness.controller.requestTwoLevel());
        await pumpFor(tester, const Duration(seconds: 3));

        expect(harness.headerStatus, RefreshStatus.twoLeveling,
            reason: harness.describe());
        expect(harness.twoLevelCalls, <bool>[true]);

        harness.controller.twoLevelComplete();
        await pumpFor(tester, const Duration(seconds: 1));
        expect(harness.headerStatus, RefreshStatus.idle);
        expect(harness.twoLevelCalls, <bool>[true, false]);
      },
      variant: bothPlatforms,
    );
  });

  group('a header with its own animation, pulled during its spring-back', () {
    // Pulls until skipCanRefresh starts the second refresh while the first
    // result is still shown.
    Future<RefreshHarness> pullDuringSpringBack(
      WidgetTester tester,
      List<String> events,
    ) async {
      final RefreshHarness harness = await pumpRefresher(
        tester,
        header: _FadeHeader(events: events),
        configuration: (Widget child) => RefreshConfiguration(
          skipCanRefresh: true,
          enableScrollWhenRefreshCompleted: true,
          child: child,
        ),
      );
      await release(tester, await slowPull(tester, kPullToRefresh));
      await pumpFor(tester, const Duration(seconds: 1));
      expect(harness.headerStatus, RefreshStatus.refreshing);
      expect(_fadeHeaderOpacity(tester), 1);

      harness.controller.refreshCompleted();
      await pumpUntil(
        tester,
        () => _freshPosition(tester).pixels < 0,
        reason: 'the header did not start to spring back',
        harness: harness,
      );
      expect(harness.headerStatus, RefreshStatus.completed);
      events.clear();
      await release(tester, await slowPull(tester, 250));
      return harness;
    }

    testWidgets(
      'is visible while it refreshes again',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pullDuringSpringBack(tester, <String>[]);

        await _expectSecondRefreshKeepsRunning(harness);
        expect(_fadeHeaderOpacity(tester), 1);
        await _expectOwnResult(harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'is reset once, before readyToRefresh',
      (WidgetTester tester) async {
        final List<String> events = <String>[];
        final RefreshHarness harness =
            await pullDuringSpringBack(tester, events);

        await _expectSecondRefreshKeepsRunning(harness);
        expect(events, <String>['resetValue', 'readyToRefresh', 'refreshing']);
      },
      variant: bothPlatforms,
    );
  });

  testWidgets(
    'a header whose floating getter is always true ends its result and then '
    'schedules no more frames',
    (WidgetTester tester) async {
      final RefreshHarness harness = await pumpRefresher(
        tester,
        header: const _FadeHeader(alwaysFloating: true),
      );
      unawaited(harness.controller.requestRefresh());
      await pumpFor(tester, const Duration(seconds: 1));
      expect(harness.headerStatus, RefreshStatus.refreshing);

      harness.controller.refreshCompleted();
      await pumpFor(tester, const Duration(seconds: 3));

      expect(harness.headerStatus, RefreshStatus.idle,
          reason: harness.describe());
      expect(tester.binding.hasScheduledFrame, isFalse);
    },
    variant: bothPlatforms,
  );

  group('a CustomHeader whose endRefresh completes at once', () {
    for (final bool needMove in <bool>[true, false]) {
      testWidgets(
        'is reset once, before readyToRefresh, when a refresh is requested '
        'together with the result (needMove: $needMove)',
        (WidgetTester tester) async {
          final List<String> events = <String>[];
          final RefreshHarness harness = await _refreshingAtRest(
            tester,
            header: CustomHeader(
              builder: (BuildContext context, RefreshStatus? mode) =>
                  SizedBox(height: 60, child: Text('custom $mode')),
              endRefresh: () => Future<void>.value(),
              readyToRefresh: () {
                events.add('readyToRefresh');
                return Future<void>.value();
              },
              onResetValue: () => events.add('resetValue'),
              onModeChange: (RefreshStatus? mode) => events.add(mode!.name),
            ),
          );
          events.clear();

          harness.controller.refreshCompleted();
          unawaited(harness.controller.requestRefresh(needMove: needMove));
          await _expectSecondRefreshKeepsRunning(harness);
          expect(events, <String>[
            'completed',
            'resetValue',
            'readyToRefresh',
            'refreshing',
          ]);

          await _expectOwnResult(harness);
          events.clear();
          unawaited(harness.controller.requestRefresh());
          await _expectSecondRefreshKeepsRunning(harness, calls: 3);
          expect(events, <String>['readyToRefresh', 'refreshing'],
              reason: 'an idle header has already been reset');
        },
        variant: bothPlatforms,
      );
    }
  });

  group('a refresh result with no new request', () {
    for (final RefreshStatus result in <RefreshStatus>[
      RefreshStatus.completed,
      RefreshStatus.failed,
    ]) {
      testWidgets(
        '${result.name} stays for completeDuration and then hides the header',
        (WidgetTester tester) async {
          final RefreshHarness harness = await _refreshingAtRest(tester);
          _report(harness, result);
          await pumpFor(tester, const Duration(milliseconds: 590));
          expect(harness.headerStatus, result);
          expect(visibleHeaderExtent(tester), greaterThan(59));

          await pumpFor(tester, const Duration(seconds: 1));

          harness.expectHeaderLog(<RefreshStatus>[result, RefreshStatus.idle]);
          expect(visibleHeaderExtent(tester), lessThan(1));
          expect(_freshPosition(tester).pixels,
              moreOrLessEquals(0, epsilon: 0.01));
        },
        variant: bothPlatforms,
      );
    }

    testWidgets(
      'a refresh requested once the header is idle keeps refreshing',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _refreshingAtRest(tester);
        await completeRefresh(harness);

        unawaited(harness.controller.requestRefresh());

        await _expectSecondRefreshKeepsRunning(harness);
        await _expectOwnResult(harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'requestTwoLevel() is ignored while the result shows, and the second '
      'floor opens and stays open once the header is idle',
      (WidgetTester tester) async {
        final RefreshHarness harness = await _refreshingAtRest(
          tester,
          header: const TwoLevelHeader(),
          enableTwoLevel: true,
        );
        harness.controller.refreshCompleted();
        await pumpFor(tester, const Duration(milliseconds: 200));
        unawaited(harness.controller.requestTwoLevel());
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.idle,
          harness: harness,
        );
        harness.expectHeaderLog(<RefreshStatus>[
          RefreshStatus.completed,
          RefreshStatus.idle,
        ]);
        expect(harness.twoLevelCalls, isEmpty);

        unawaited(harness.controller.requestTwoLevel());
        await pumpFor(tester, const Duration(seconds: 2));
        expect(harness.headerStatus, RefreshStatus.twoLeveling);

        harness.controller.twoLevelComplete();
        await pumpFor(tester, const Duration(seconds: 1));
        expect(harness.headerStatus, RefreshStatus.idle);
        expect(harness.twoLevelCalls, <bool>[true, false]);
      },
      variant: bothPlatforms,
    );
  });
}
