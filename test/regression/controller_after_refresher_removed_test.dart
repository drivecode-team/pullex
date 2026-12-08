import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// Once its PullexRefresh is removed, nothing can scroll a controller's header
// back, so twoLevelComplete must leave the status alone instead of reporting a
// closing second floor that never finishes closing.

void main() {
  group('twoLevelComplete after the PullexRefresh is removed', () {
    testWidgets(
      'keeps the header status and notifies no listener',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          enableTwoLevel: true,
        );
        await harness.unmount();
        final List<RefreshStatus> before =
            List<RefreshStatus>.of(harness.headerLog);

        Future<void>? result;
        expect(
          () => result = harness.controller.twoLevelComplete(),
          returnsNormally,
        );
        await pumpFor(tester, const Duration(milliseconds: 700));

        expect(result, isNull);
        expect(tester.takeException(), isNull);
        expect(harness.headerStatus, RefreshStatus.idle);
        harness.expectHeaderLog(before);
        expect(harness.twoLevelCalls, isEmpty);
      },
      variant: bothPlatforms,
    );
  });
}
