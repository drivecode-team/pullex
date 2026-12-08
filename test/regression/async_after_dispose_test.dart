import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// requestRefresh, requestLoading and requestTwoLevel wait 50 ms before they
// scroll. When the PullexRefresh is unmounted (and the controller disposed)
// inside that window, or before the call, nothing may throw.

Future<RefreshHarness> _pump(
  WidgetTester tester,
  RefreshController controller, {
  bool enablePullUp = false,
  bool enableTwoLevel = false,
}) {
  return pumpRefresher(
    tester,
    controller: controller,
    header: const BaseHeader(),
    footer: const BaseFooter(),
    enablePullUp: enablePullUp,
    enableTwoLevel: enableTwoLevel,
  );
}

Future<void> _unmountAndDispose(
  RefreshHarness harness,
  RefreshController controller,
) async {
  await harness.unmount();
  controller.dispose();
  await pumpFor(harness.tester, const Duration(milliseconds: 700));
}

void main() {
  group('unmounting while a request is pending', () {
    testWidgets(
      'unmounting within 50 ms of requestRefresh does not throw',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        final RefreshHarness harness = await _pump(tester, controller);

        controller.requestRefresh();
        await tester.pump(const Duration(milliseconds: 10));
        await _unmountAndDispose(harness, controller);

        expect(tester.takeException(), isNull);
        expect(harness.refreshCalls, 0);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'unmounting within 50 ms of requestLoading does not throw',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        final RefreshHarness harness =
            await _pump(tester, controller, enablePullUp: true);

        controller.requestLoading();
        await tester.pump(const Duration(milliseconds: 10));
        await _unmountAndDispose(harness, controller);

        expect(tester.takeException(), isNull);
        expect(harness.loadCalls, 0);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'unmounting within 50 ms of requestTwoLevel does not throw',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        final RefreshHarness harness =
            await _pump(tester, controller, enableTwoLevel: true);

        controller.requestTwoLevel();
        await tester.pump(const Duration(milliseconds: 10));
        await _unmountAndDispose(harness, controller);

        expect(tester.takeException(), isNull);
      },
      variant: bothPlatforms,
    );
  });

  group('requests after the PullexRefresh is unmounted', () {
    testWidgets(
      'requestRefresh after the PullexRefresh is unmounted does not throw',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());
        await harness.unmount();

        Future<void>? result;
        expect(() => result = harness.controller.requestRefresh(),
            returnsNormally);
        await pumpFor(tester, const Duration(milliseconds: 700));

        expect(result, isNull);
        expect(tester.takeException(), isNull);
        expect(harness.headerStatus, RefreshStatus.idle);
        expect(harness.refreshCalls, 0);
      },
    );

    testWidgets(
      'requestLoading after the PullexRefresh is unmounted does not throw',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          enablePullUp: true,
        );
        await harness.unmount();

        Future<void>? result;
        expect(() => result = harness.controller.requestLoading(),
            returnsNormally);
        await pumpFor(tester, const Duration(milliseconds: 700));

        expect(result, isNull);
        expect(tester.takeException(), isNull);
        expect(harness.footerStatus, LoadStatus.idle);
        expect(harness.loadCalls, 0);
      },
    );

    testWidgets(
      'requestTwoLevel after the PullexRefresh is unmounted does not throw '
      'and leaves the header idle',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          enableTwoLevel: true,
        );
        await harness.unmount();

        expect(() => harness.controller.requestTwoLevel(), returnsNormally);
        await pumpFor(tester, const Duration(milliseconds: 700));

        expect(tester.takeException(), isNull);
        expect(harness.headerStatus, RefreshStatus.idle);
        expect(harness.twoLevelCalls, isEmpty);
      },
    );
  });

  group('disposal during completion', () {
    testWidgets(
      'twoLevelComplete followed by unmount and dispose in the same frame '
      'does not throw',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        final RefreshHarness harness =
            await _pump(tester, controller, enableTwoLevel: true);

        controller.twoLevelComplete();
        await _unmountAndDispose(harness, controller);

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'disposing the controller during the completed spring-back does not '
      'throw',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        final RefreshHarness harness = await _pump(tester, controller);
        final TestGesture gesture = await slowPull(tester, kPullToRefresh);
        await release(tester, gesture);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.refreshing,
          harness: harness,
        );
        controller.refreshCompleted();
        await pumpFor(
          tester,
          kBaseHeaderCompleteDuration + const Duration(milliseconds: 100),
        );

        await _unmountAndDispose(harness, controller);

        expect(tester.takeException(), isNull);
      },
      variant: bothPlatforms,
    );
  });
}
