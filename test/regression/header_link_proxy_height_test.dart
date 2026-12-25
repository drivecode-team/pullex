import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';
import '../src/header_cases.dart' show LinkedHeader, LinkedHeaderState;

// A HeaderLinkProxy with a height keeps that much space above the list while
// it refreshes. It has to do so with its default refreshStyle, null, too:
// "RenderViewport exceeded its maximum number of layout cycles" was thrown as
// soon as the proxy took its height, and a null check error when it had its
// height from the first layout on.

const double _proxyHeight = 60;

class _ProxyCase {
  const _ProxyCase(this.name,
      {this.style, this.axis = Axis.vertical, this.reverse = false});

  final String name;
  final RefreshStyle? style;
  final Axis axis;
  final bool reverse;
}

const List<_ProxyCase> _cases = <_ProxyCase>[
  _ProxyCase('default refreshStyle'),
  _ProxyCase('default refreshStyle, reversed', reverse: true),
  _ProxyCase('default refreshStyle, horizontal', axis: Axis.horizontal),
  _ProxyCase('RefreshStyle.follow', style: RefreshStyle.follow),
  _ProxyCase('RefreshStyle.follow, reversed',
      style: RefreshStyle.follow, reverse: true),
  _ProxyCase('RefreshStyle.follow, horizontal',
      style: RefreshStyle.follow, axis: Axis.horizontal),
];

Future<RefreshHarness> _pumpProxy(
  WidgetTester tester,
  _ProxyCase proxyCase, {
  double height = _proxyHeight,
  RefreshController? controller,
}) {
  final GlobalKey<LinkedHeaderState> linkKey = GlobalKey<LinkedHeaderState>();
  return pumpRefresher(
    tester,
    controller: controller,
    header: HeaderLinkProxy(
      linkKey: linkKey,
      height: height,
      refreshStyle: proxyCase.style,
    ),
    scrollDirection: proxyCase.axis,
    reverse: proxyCase.reverse,
    configuration: (Widget child) => Column(
      children: <Widget>[
        LinkedHeader(key: linkKey),
        Expanded(child: child),
      ],
    ),
  );
}

ScrollPosition _freshPosition(WidgetTester tester) =>
    tester.state<ScrollableState>(refresherScrollable()).position;

// Pumps frame by frame until [condition] holds and fails on the first
// exception, so the message names the error and not a later symptom.
Future<void> _pumpCleanlyUntil(
  RefreshHarness harness,
  bool Function() condition,
) async {
  final WidgetTester tester = harness.tester;
  expect(tester.takeException(), isNull, reason: harness.describe());
  await pumpUntil(
    tester,
    () {
      expect(tester.takeException(), isNull, reason: harness.describe());
      return condition();
    },
    harness: harness,
  );
}

Future<void> _pumpCleanlyFor(RefreshHarness harness, Duration total) async {
  Duration elapsed = Duration.zero;
  while (elapsed < total) {
    await harness.tester.pump(kFrame);
    elapsed += kFrame;
    expect(harness.tester.takeException(), isNull, reason: harness.describe());
  }
}

// How far the first item is from the leading edge of the viewport.
double _spaceAboveList(WidgetTester tester) {
  final Rect viewport = tester.getRect(refresherScrollable());
  final Rect item = tester.getRect(
    find
        .ancestor(
          of: find.text('item 0', skipOffstage: false),
          matching: find.byType(RepaintBoundary, skipOffstage: false),
        )
        .first,
  );
  switch (scrollAxisDirection(tester)) {
    case AxisDirection.down:
      return item.top - viewport.top;
    case AxisDirection.up:
      return viewport.bottom - item.bottom;
    case AxisDirection.right:
      return item.left - viewport.left;
    case AxisDirection.left:
      return viewport.right - item.right;
  }
}

Future<void> _expectRefreshingAtRest(RefreshHarness harness) async {
  await _pumpCleanlyUntil(
    harness,
    () => harness.headerStatus == RefreshStatus.refreshing,
  );
  await _pumpCleanlyFor(harness, const Duration(seconds: 1));
  expect(harness.headerStatus, RefreshStatus.refreshing);
  expect(_freshPosition(harness.tester).pixels,
      moreOrLessEquals(0, epsilon: 0.01));
  expect(_spaceAboveList(harness.tester),
      moreOrLessEquals(_proxyHeight, epsilon: 0.01));
}

Future<void> _expectBackAtRest(RefreshHarness harness) async {
  await _pumpCleanlyUntil(
    harness,
    () => harness.headerStatus == RefreshStatus.idle,
  );
  await _pumpCleanlyFor(harness, const Duration(seconds: 1));
  expect(harness.headerStatus, RefreshStatus.idle);
  expect(_freshPosition(harness.tester).pixels,
      moreOrLessEquals(0, epsilon: 0.01));
  expect(_spaceAboveList(harness.tester), moreOrLessEquals(0, epsilon: 0.01));
}

void main() {
  group('HeaderLinkProxy with a height', () {
    for (final _ProxyCase proxyCase in _cases) {
      testWidgets(
        'keeps its height above the list while refreshing and gives it back '
        'after completed and failed (${proxyCase.name})',
        (WidgetTester tester) async {
          final RefreshHarness harness = await _pumpProxy(tester, proxyCase);
          expect(_spaceAboveList(tester), 0);

          for (final bool failed in <bool>[false, true]) {
            harness.clearLogs();
            final int calls = harness.refreshCalls;
            final TestGesture pull = await slowPull(tester, kPullToRefresh);
            expect(harness.headerStatus, RefreshStatus.canRefresh,
                reason: harness.describe());
            await release(tester, pull);
            await _expectRefreshingAtRest(harness);
            expect(harness.refreshCalls, calls + 1);

            if (failed) {
              harness.controller.refreshFailed();
            } else {
              harness.controller.refreshCompleted();
            }
            await _expectBackAtRest(harness);
            harness.expectHeaderLog(<RefreshStatus>[
              RefreshStatus.canRefresh,
              RefreshStatus.refreshing,
              if (failed) RefreshStatus.failed else RefreshStatus.completed,
              RefreshStatus.idle,
            ]);
          }
          expect(harness.refreshCalls, 2);
        },
        variant: bothPlatforms,
      );
    }

    for (final _ProxyCase proxyCase in _cases
        .where((_ProxyCase c) => c.axis == Axis.vertical && !c.reverse)) {
      testWidgets(
        'refreshes on requestRefresh() (${proxyCase.name})',
        (WidgetTester tester) async {
          final RefreshHarness harness = await _pumpProxy(tester, proxyCase);

          unawaited(harness.controller.requestRefresh());
          await _expectRefreshingAtRest(harness);
          expect(harness.refreshCalls, 1);

          harness.controller.refreshCompleted();
          await _expectBackAtRest(harness);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        'shows its height from the first frame with initialRefreshStatus '
        'refreshing (${proxyCase.name})',
        (WidgetTester tester) async {
          final RefreshController controller =
              RefreshController(initialRefreshStatus: RefreshStatus.refreshing);
          addTearDown(controller.dispose);
          final RefreshHarness harness =
              await _pumpProxy(tester, proxyCase, controller: controller);
          await _expectRefreshingAtRest(harness);

          controller.refreshCompleted();
          await _expectBackAtRest(harness);
        },
        variant: bothPlatforms,
      );
    }
  });

  testWidgets(
    'HeaderLinkProxy without a height leaves the list at the edge while '
    'refreshing',
    (WidgetTester tester) async {
      final RefreshHarness harness =
          await _pumpProxy(tester, _cases.first, height: 0);

      unawaited(harness.controller.requestRefresh());
      await _pumpCleanlyUntil(
        harness,
        () => harness.headerStatus == RefreshStatus.refreshing,
      );
      await _pumpCleanlyFor(harness, const Duration(seconds: 1));
      expect(_spaceAboveList(tester), moreOrLessEquals(0, epsilon: 0.01));
      expect(harness.refreshCalls, 1);

      harness.controller.refreshCompleted();
      await _expectBackAtRest(harness);
    },
    variant: bothPlatforms,
  );
}
