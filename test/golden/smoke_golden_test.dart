@Tags(<String>['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

void main() {
  goldenGroup('golden helpers', () {
    testWidgets(
      'a held pull renders the BaseHeader canRefresh row with real fonts',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpForGolden(tester, lightLtr, header: const BaseHeader());

        final TestGesture gesture =
            await pullAndHold(tester, kGoldenPullToRefresh);
        expect(harness.headerStatus, RefreshStatus.canRefresh);

        await expectGolden(
          tester,
          goldenPath('smoke', 'canRefresh', lightLtr),
        );
        await release(tester, gesture);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.refreshing,
          harness: harness,
        );
        await completeRefresh(harness);
      },
    );
  });
}
