import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// RefreshConfiguration.enableScrollWhenRefreshCompleted locks scrolling only
// from the end of RefreshIndicatorState.endRefresh until the header is idle.
// While the completed or failed status is shown during completeDuration the
// list scrolls whatever the flag says, as it did in 1.0.

void main() {
  group('RefreshConfiguration.enableScrollWhenRefreshCompleted', () {
    for (final bool enabled in <bool>[false, true]) {
      testWidgets(
        'set to $enabled, a drag while completed is shown scrolls the list',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(),
            configuration: (Widget child) => RefreshConfiguration(
              enableScrollWhenRefreshCompleted: enabled,
              child: child,
            ),
          );
          final TestGesture pull = await slowPull(tester, kPullToRefresh);
          await release(tester, pull);
          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.refreshing,
            harness: harness,
          );
          await pumpFor(tester, const Duration(milliseconds: 500));

          harness.controller.refreshCompleted();
          await tester.pump();
          await tester.pump(kFrame);
          expect(harness.headerStatus, RefreshStatus.completed);
          final double before = harness.position.pixels;

          await tester.drag(harness.scrollable, const Offset(0, -200));
          await tester.pump(kFrame);

          expect(harness.headerStatus, RefreshStatus.completed,
              reason: 'the drag must happen within completeDuration');
          expect(harness.position.pixels, greaterThan(before + 100));
          await pumpFor(tester, const Duration(seconds: 2));
        },
        variant: bothPlatforms,
      );
    }
  });
}
