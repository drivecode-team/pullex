import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/helpers.dart';

// The screen reader "Refresh" action keeps the reading position: it requests
// the refresh without scrolling, so the visible rows stay where they are.

const String _refresh = 'Refresh';

/// Counts the scroll starts that reach the app, so a scroll animation the
/// action might start is caught whatever drives it.
class _ScrollStarts {
  int count = 0;

  Widget wrap(Widget child) {
    return NotificationListener<ScrollStartNotification>(
      onNotification: (ScrollStartNotification notification) {
        count++;
        return false;
      },
      child: child,
    );
  }
}

Offset _topLeft(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text));

void _expectSameOffset(Offset actual, Offset expected, {String? reason}) {
  expect(actual.dx, moreOrLessEquals(expected.dx, epsilon: 0.5),
      reason: reason);
  expect(actual.dy, moreOrLessEquals(expected.dy, epsilon: 0.5),
      reason: reason);
}

/// Scrolls [harness] to [pixels], runs the action on node A and checks that
/// the refresh started without moving `item 15` or starting a scroll.
Future<void> _expectActionKeepsPosition(
  WidgetTester tester,
  RefreshHarness harness,
  _ScrollStarts starts, {
  double pixels = 600,
}) async {
  harness.position.jumpTo(pixels);
  await tester.pump();
  starts.count = 0;
  final Offset before = _topLeft(tester, 'item 15');

  performCustomAction(tester, refreshActionNode(tester), _refresh);
  await tester.pump();

  expect(harness.headerStatus, RefreshStatus.refreshing,
      reason: harness.describe());
  expect(harness.refreshCalls, 1);
  _expectSameOffset(_topLeft(tester, 'item 15'), before,
      reason: 'right after the action');
  await pumpFor(tester, const Duration(milliseconds: 600));
  _expectSameOffset(_topLeft(tester, 'item 15'), before,
      reason: 'while refreshing');
  expect(starts.count, 0, reason: 'the action started a scroll');
}

void main() {
  group('Refresh action reading position', () {
    for (final RefreshStyle style in RefreshStyle.values) {
      testWidgets(
        'scrolled into the list, the action refreshes without moving the rows '
        '(${style.name})',
        (WidgetTester tester) async {
          final _ScrollStarts starts = _ScrollStarts();
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: BaseHeader(refreshStyle: style),
            configuration: starts.wrap,
          );

          await _expectActionKeepsPosition(tester, harness, starts);
        },
        variant: bothPlatforms,
      );
    }

    testWidgets(
      'a reversed list keeps its rows in place',
      (WidgetTester tester) async {
        final _ScrollStarts starts = _ScrollStarts();
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          reverse: true,
          configuration: starts.wrap,
        );

        await _expectActionKeepsPosition(tester, harness, starts);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a horizontal list keeps its columns in place',
      (WidgetTester tester) async {
        final _ScrollStarts starts = _ScrollStarts();
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          scrollDirection: Axis.horizontal,
          configuration: starts.wrap,
        );

        await _expectActionKeepsPosition(tester, harness, starts);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'with reduce motion the action refreshes without moving the rows',
      (WidgetTester tester) async {
        final _ScrollStarts starts = _ScrollStarts();
        final RefreshHarness harness = await pumpRefresher(
          tester,
          disableAnimations: true,
          configuration: starts.wrap,
        );

        await _expectActionKeepsPosition(tester, harness, starts);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'at the top the header refreshes above the viewport: the rows stay, '
      'the offset grows by the header height and the node keeps focus',
      (WidgetTester tester) async {
        final _ScrollStarts starts = _ScrollStarts();
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          configuration: starts.wrap,
        );
        expect(harness.position.pixels, 0);
        final Offset before = _topLeft(tester, 'item 0');
        final SemanticsNode node = refreshActionNode(tester);

        performCustomAction(tester, node, _refresh);
        await tester.pump();

        expect(harness.headerStatus, RefreshStatus.refreshing,
            reason: harness.describe());
        expect(harness.refreshCalls, 1);
        _expectSameOffset(_topLeft(tester, 'item 0'), before);
        expect(harness.position.pixels, moreOrLessEquals(60, epsilon: 0.5));
        expect(visibleHeaderExtent(tester), 0);
        expect(starts.count, 0);
        final SemanticsNode after = refreshActionNode(tester);
        expect(after.id, node.id, reason: 'node A was replaced');
        expect(after, semanticsWith(label: _refresh, hasTapAction: true));
      },
      variant: bothPlatforms,
    );
  });
}
