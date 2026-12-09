import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/helpers.dart';

// An indicator with a GlobalKey keeps its state when its PullexRefresh is
// replaced, so only the disposal of the old refresher can end the open run
// and return the side to idle.

void main() {
  group('An open run whose indicator moves to a new PullexRefresh by GlobalKey',
      () {
    testWidgets(
      'mid-refresh returns the header to idle once and ignores the value',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        addTearDown(controller.dispose);
        final OutsideListener outside = listenOutside(controller);
        final ControlledCallback refresh = ControlledCallback();
        final RefreshHarness harness = await pumpRefresher(
          tester,
          controller: controller,
          configuration: outside.wrap,
          header: BaseHeader(key: GlobalKey()),
          onRefreshAsync: refresh.call,
          refresherKey: const ValueKey<int>(1),
        );
        await startRefresh(tester, controller);
        expect(harness.refreshAsyncCalls, 1, reason: harness.describe());
        final int heardBefore = outside.headerLog.length;

        await harness.rebuild(refresherKey: const ValueKey<int>(2));

        expect(tester.takeException(), isNull);
        expect(controller.headerStatus, RefreshStatus.idle);
        expect(outside.headerLog.skip(heardBefore), <RefreshStatus>[
          RefreshStatus.idle,
        ]);

        refresh.single.complete();
        await pumpFor(tester, const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
        expect(controller.headerStatus, RefreshStatus.idle);
        expect(outside.headerLog.skip(heardBefore), <RefreshStatus>[
          RefreshStatus.idle,
        ]);
        expect(harness.refreshAsyncCalls, 1);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'mid-load returns the footer to idle once and ignores the value',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        addTearDown(controller.dispose);
        final OutsideListener outside = listenOutside(controller);
        final ControlledCallback load = ControlledCallback();
        final RefreshHarness harness = await pumpRefresher(
          tester,
          controller: controller,
          configuration: outside.wrap,
          enablePullUp: true,
          footer: BaseFooter(key: GlobalKey()),
          onLoadingAsync: load.call,
          refresherKey: const ValueKey<int>(1),
        );
        await startLoad(tester, controller);
        expect(harness.loadAsyncCalls, 1, reason: harness.describe());
        final int heardBefore = outside.footerLog.length;

        await harness.rebuild(refresherKey: const ValueKey<int>(2));

        expect(tester.takeException(), isNull);
        expect(controller.footerStatus, LoadStatus.idle);
        expect(outside.footerLog.skip(heardBefore), <LoadStatus>[
          LoadStatus.idle,
        ]);

        load.single.complete();
        await pumpFor(tester, const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
        expect(controller.footerStatus, LoadStatus.idle);
        expect(outside.footerLog.skip(heardBefore), <LoadStatus>[
          LoadStatus.idle,
        ]);
        expect(harness.loadAsyncCalls, 1);
      },
      variant: bothPlatforms,
    );
  });
}
