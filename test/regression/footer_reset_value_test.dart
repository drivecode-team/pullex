import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// A footer resets its animation values on the same statuses a header does:
// when it arms (canLoading) and when it is back to idle.

void main() {
  group('CustomFooter.onResetValue', () {
    testWidgets(
      'runs when the footer arms and again when the load completes',
      (WidgetTester tester) async {
        final List<LoadStatus?> statusesAtReset = <LoadStatus?>[];
        late final RefreshHarness harness;
        harness = await pumpRefresher(
          tester,
          enablePullUp: true,
          footer: CustomFooter(
            onResetValue: () => statusesAtReset.add(harness.footerStatus),
            builder: (BuildContext context, LoadStatus? mode) =>
                SizedBox(height: 60, child: Text('footer $mode')),
          ),
        );

        await flingToEnd(tester);
        expect(harness.footerStatus, LoadStatus.loading,
            reason: harness.describe());
        expect(statusesAtReset, <LoadStatus>[LoadStatus.canLoading]);

        await completeLoad(harness);

        expect(statusesAtReset, <LoadStatus>[
          LoadStatus.canLoading,
          LoadStatus.idle,
        ]);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'does not run when a load fails or finds no more data',
      (WidgetTester tester) async {
        final List<LoadStatus?> statusesAtReset = <LoadStatus?>[];
        late final RefreshHarness harness;
        harness = await pumpRefresher(
          tester,
          enablePullUp: true,
          footer: CustomFooter(
            onResetValue: () => statusesAtReset.add(harness.footerStatus),
            builder: (BuildContext context, LoadStatus? mode) =>
                SizedBox(height: 60, child: Text('footer $mode')),
          ),
        );

        await flingToEnd(tester);
        await completeLoad(harness, to: LoadStatus.failed);
        await flingToEnd(tester);
        await completeLoad(harness, to: LoadStatus.noMore);

        expect(
            harness.footerLog,
            containsAllInOrder(<LoadStatus>[
              LoadStatus.failed,
              LoadStatus.noMore,
            ]));
        expect(statusesAtReset, isNot(contains(LoadStatus.failed)));
        expect(statusesAtReset, isNot(contains(LoadStatus.noMore)));
      },
      variant: bothPlatforms,
    );
  });
}
