import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

void main() {
  group('refresh and load-more races', () {
    testWidgets(
      'refresh during load-more and load-more during refresh keep '
      'independent statuses and both callbacks fire once',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          footer: const BaseFooter(),
          enablePullUp: true,
        );

        await flingToEnd(tester);
        expect(harness.footerStatus, LoadStatus.loading);
        // From the end, a long drag scrolls back to the top and overscrolls.
        final TestGesture pullFromEnd = await slowPull(
          tester,
          harness.position.pixels + kPullToRefresh,
          steps: 30,
        );
        expect(harness.headerStatus, RefreshStatus.canRefresh);
        await release(tester, pullFromEnd);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.refreshing,
          harness: harness,
        );

        expect(harness.footerStatus, LoadStatus.loading);
        expect(harness.refreshCalls, 1);
        expect(harness.loadCalls, 1);
        await completeRefresh(harness);
        expect(harness.footerStatus, LoadStatus.loading);
        await completeLoad(harness);
        expect(harness.headerStatus, RefreshStatus.idle);
        expect(harness.refreshCalls, 1);
        expect(harness.loadCalls, 1);

        harness.position.jumpTo(0);
        await tester.pump();
        final TestGesture pull = await slowPull(tester, kPullToRefresh);
        await release(tester, pull);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.refreshing,
          harness: harness,
        );
        await flingToEnd(tester);

        expect(harness.headerStatus, RefreshStatus.refreshing);
        expect(harness.footerStatus, LoadStatus.loading);
        expect(harness.refreshCalls, 2);
        expect(harness.loadCalls, 2);
        await completeLoad(harness);
        expect(harness.headerStatus, RefreshStatus.refreshing);
        await completeRefresh(harness);
        expect(harness.footerStatus, LoadStatus.idle);
        expect(harness.refreshCalls, 2);
        expect(harness.loadCalls, 2);
      },
      variant: bothPlatforms,
    );
  });
}
