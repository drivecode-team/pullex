import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// A disposed RefreshController drops its status notifiers, but the refresher
// that still holds it keeps scrolling and laying out. Every frame after the
// dispose must then run without the statuses instead of throwing.

void main() {
  group('a RefreshController disposed while its PullexRefresh is mounted', () {
    testWidgets(
      'lets a requestRefresh scroll finish without an exception',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        addTearDown(controller.dispose);
        final RefreshHarness harness =
            await pumpRefresher(tester, controller: controller);

        controller.requestRefresh();
        await tester.pump(const Duration(milliseconds: 200));
        // Clamping physics stop the scroll at the edge early, so the refresh
        // may already have started on Android.
        final int refreshCalls = harness.refreshCalls;
        controller.dispose();
        await pumpFor(tester, const Duration(seconds: 1));

        expect(tester.takeException(), isNull);
        expect(harness.refreshCalls, refreshCalls, reason: harness.describe());
        expect(harness.loadCalls, 0, reason: harness.describe());
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'ignores a later pull and fling without an exception',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        addTearDown(controller.dispose);
        final RefreshHarness harness = await pumpRefresher(
          tester,
          controller: controller,
          enablePullUp: true,
        );

        controller.dispose();
        await tester.pump();
        await pull(tester, 200);
        await pumpFor(tester, const Duration(seconds: 1));
        await flingToEnd(tester);

        expect(tester.takeException(), isNull);
        expect(harness.refreshCalls, 0, reason: harness.describe());
        expect(harness.loadCalls, 0, reason: harness.describe());
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'keeps a running load on screen and lets the user scroll back',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        addTearDown(controller.dispose);
        final RefreshHarness harness = await pumpRefresher(
          tester,
          controller: controller,
          enablePullUp: true,
        );
        await flingToEnd(tester);
        expect(controller.footerStatus, LoadStatus.loading);
        expect(harness.loadCalls, 1);

        controller.dispose();
        await pumpFor(tester, const Duration(milliseconds: 500));
        await tester.drag(refresherScrollable(), const Offset(0, 300));
        await pumpFor(tester, const Duration(seconds: 1));

        expect(tester.takeException(), isNull);
        expect(harness.loadCalls, 1, reason: harness.describe());
        expect(harness.refreshCalls, 0, reason: harness.describe());
      },
      variant: bothPlatforms,
    );
  });

  group('swapping a mounted PullexRefresh to a disposed controller', () {
    testWidgets(
      'during a refresh leaves the previous controller refreshing and '
      'throws nothing',
      (WidgetTester tester) async {
        final RefreshController first = RefreshController();
        addTearDown(first.dispose);
        final RefreshController disposed = RefreshController()..dispose();
        final RefreshHarness harness =
            await pumpRefresher(tester, controller: first);
        await pull(tester, 200);
        await pumpUntil(
          tester,
          () => first.headerStatus == RefreshStatus.refreshing,
          harness: harness,
        );
        expect(harness.refreshCalls, 1);

        await harness.rebuild(controller: disposed);
        await tester.pump();
        expect(tester.takeException(), isNull);

        await pumpFor(tester, const Duration(milliseconds: 200));
        await pull(tester, 200);
        await pumpFor(tester, const Duration(seconds: 1));

        expect(tester.takeException(), isNull);
        expect(harness.refreshCalls, 1, reason: harness.describe());
        expect(first.headerStatus, RefreshStatus.refreshing);
      },
      variant: bothPlatforms,
    );
  });
}
