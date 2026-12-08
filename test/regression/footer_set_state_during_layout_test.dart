import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// A list exactly as tall as the viewport (40 rows of 20 px in 400x800) has no
// scroll range until the header floats: requestRefresh gives the header its
// 60 px layout extent, so maxScrollExtent becomes 60 and the layout corrects
// pixels by +60. When the previous refresh is still springing back, that
// layout lands the running ballistic scroll within footerTriggerDistance of
// the end, and the scroll position goes idle from inside performLayout. The
// footer must not react to that by rebuilding during layout, nor start a load
// the user never scrolled to.

const int _rows = 40;
const double _rowExtent = 20;

Future<RefreshHarness> _pumpViewportHighList(WidgetTester tester) {
  return pumpRefresher(
    tester,
    header: const BaseHeader(),
    footer: const BaseFooter(),
    enablePullUp: true,
    itemCount: _rows,
    itemExtent: _rowExtent,
  );
}

Future<void> _refreshAgainDuringSpringBack(
  RefreshHarness harness, {
  required void Function() endRefresh,
  required Duration delay,
}) async {
  final WidgetTester tester = harness.tester;
  expect(harness.position.viewportDimension, _rows * _rowExtent,
      reason: 'the list must be exactly as tall as the viewport');

  harness.controller.requestRefresh();
  await pumpFor(tester, const Duration(seconds: 1));
  expect(harness.headerStatus, RefreshStatus.refreshing,
      reason: harness.describe());

  endRefresh();
  await pumpFor(tester, delay);
  harness.controller.requestRefresh();
  await pumpFor(tester, const Duration(seconds: 1));
}

void _expectNoLayoutRebuildAndNoLoad(
  WidgetTester tester,
  RefreshHarness harness,
) {
  expect(tester.takeException(), isNull, reason: harness.describe());
  expect(harness.headerStatus, RefreshStatus.refreshing,
      reason: harness.describe());
  expect(harness.refreshCalls, 2, reason: harness.describe());
  expect(harness.loadCalls, 0, reason: harness.describe());
  harness.expectFooterLog(<LoadStatus>[]);
}

void main() {
  group('A second requestRefresh while the header springs back', () {
    for (final int delayMs in <int>[250, 300, 350, 400, 450, 500]) {
      testWidgets(
        'on a list as tall as the viewport, ${delayMs}ms after refreshToIdle, '
        'neither rebuilds the footer during layout nor starts a load',
        (WidgetTester tester) async {
          final RefreshHarness harness = await _pumpViewportHighList(tester);

          await _refreshAgainDuringSpringBack(
            harness,
            endRefresh: harness.controller.refreshToIdle,
            delay: Duration(milliseconds: delayMs),
          );

          _expectNoLayoutRebuildAndNoLoad(tester, harness);
        },
        variant: bothPlatforms,
      );
    }

    for (final int delayMs in <int>[800, 850, 900, 950, 1000, 1050]) {
      testWidgets(
        'on a list as tall as the viewport, ${delayMs}ms after '
        'refreshCompleted, neither rebuilds the footer during layout nor '
        'starts a load',
        (WidgetTester tester) async {
          final RefreshHarness harness = await _pumpViewportHighList(tester);

          await _refreshAgainDuringSpringBack(
            harness,
            endRefresh: harness.controller.refreshCompleted,
            delay: Duration(milliseconds: delayMs),
          );

          _expectNoLayoutRebuildAndNoLoad(tester, harness);
        },
        variant: bothPlatforms,
      );
    }
  });

  // A user pull arms loading for its own scroll. When the result arrives
  // before refreshing, that pull's spring-back is still running when the
  // second request's layout corrects it to near the end and ends it.
  group('A requestRefresh that ends the spring-back of a user pull', () {
    for (final int delayMs in <int>[450, 475, 500, 525, 550]) {
      testWidgets(
        'on a list as tall as the viewport, ${delayMs}ms after '
        'refreshCompleted, neither rebuilds the footer during layout nor '
        'starts a load',
        (WidgetTester tester) async {
          final RefreshHarness harness = await _pumpViewportHighList(tester);

          await pull(tester, kPullToRefresh);
          harness.controller.refreshCompleted();
          await pumpFor(tester, Duration(milliseconds: delayMs));
          harness.controller.requestRefresh();
          await pumpFor(tester, const Duration(seconds: 1));

          expect(tester.takeException(), isNull, reason: harness.describe());
          expect(harness.headerStatus, RefreshStatus.refreshing,
              reason: harness.describe());
          expect(harness.loadCalls, 0, reason: harness.describe());
          harness.expectFooterLog(<LoadStatus>[]);
        },
        variant: bothPlatforms,
      );
    }
  });
}
