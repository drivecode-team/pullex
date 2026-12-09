import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// requestLoading(needMove: false) switches to loading in a microtask. A result
// reported before that microtask runs (data served from a cache in the same
// call stack) must win: the footer ends in that result and onLoading is not
// called for a load that already finished.

void main() {
  group('a load result right after requestLoading(needMove: false)', () {
    final Map<String, LoadStatus> results = <String, LoadStatus>{
      'loadComplete': LoadStatus.idle,
      'loadFailed': LoadStatus.failed,
      'loadNoData': LoadStatus.noMore,
    };
    results.forEach((String method, LoadStatus status) {
      testWidgets(
        '$method in the same call stack ends '
        '${status.toString().split('.').last} without calling onLoading',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(),
            footer: const BaseFooter(),
            enablePullUp: true,
          );

          harness.controller.requestLoading(needMove: false);
          switch (status) {
            case LoadStatus.idle:
              harness.controller.loadComplete();
            case LoadStatus.failed:
              harness.controller.loadFailed();
            case LoadStatus.noMore:
              harness.controller.loadNoData();
            case LoadStatus.canLoading:
            case LoadStatus.loading:
              throw ArgumentError.value(status, 'status');
          }
          await pumpFor(tester, const Duration(seconds: 2));

          expect(harness.footerStatus, status, reason: harness.describe());
          expect(harness.footerLog, isNot(contains(LoadStatus.loading)),
              reason: harness.describe());
          expect(harness.loadCalls, 0, reason: harness.describe());
        },
        variant: bothPlatforms,
      );
    });

    testWidgets(
      'loadComplete in the same call stack lets a later drag to the end arm '
      'loading',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          footer: const BaseFooter(),
          enablePullUp: true,
        );

        harness.controller.requestLoading(needMove: false);
        harness.controller.loadComplete();
        await pumpFor(tester, const Duration(seconds: 1));
        final TestGesture gesture = await slowPullUp(tester, 1000, steps: 40);

        expect(harness.footerStatus, LoadStatus.canLoading,
            reason: harness.describe());

        await release(tester, gesture);
        await pumpFor(tester, const Duration(seconds: 1));
        expect(harness.loadCalls, 1, reason: harness.describe());

        harness.controller.loadComplete();
        await pumpFor(tester, const Duration(seconds: 1));
      },
      variant: bothPlatforms,
    );
  });
}
