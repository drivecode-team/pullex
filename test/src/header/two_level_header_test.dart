import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/helpers.dart';
import '../../helpers/indicator_visuals.dart' show kStatusFadeSettle;
import '../header_cases.dart';

void main() {
  group('TwoLevelHeader', () {
    group('content', () {
      testWidgets(
        'TwoLevelHeader passes its texts to the BaseHeader it builds',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const TwoLevelHeader(
              idleText: 'idle',
              releaseText: 'release',
              refreshingText: 'refreshing',
              completeText: 'done',
              canTwoLevelText: 'second floor ahead',
            ),
            enableTwoLevel: true,
          );
          expect(findHeader(), findsOneWidget);
          expect(headerText(tester), 'idle');

          final TestGesture gesture = await slowPull(tester, kPullToRefresh);
          await tester.pump(kStatusFadeSettle);
          expect(headerText(tester), 'release');
          await release(tester, gesture);
          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.refreshing,
            harness: harness,
          );
          await tester.pump(kStatusFadeSettle);
          expect(headerText(tester), 'refreshing');
          harness.controller.refreshCompleted();
          await tester.pump();
          await tester.pump(kStatusFadeSettle);
          expect(headerText(tester), 'done');
          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.idle,
            harness: harness,
          );
          await tester.pump();

          final TestGesture deepPull = await slowPull(tester, 400, steps: 20);
          expect(harness.headerStatus, RefreshStatus.canTwoLevel);
          await tester.pump(kStatusFadeSettle);
          expect(headerText(tester), 'second floor ahead');
          await release(tester, deepPull);
          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.twoLeveling,
            harness: harness,
          );
          harness.controller.twoLevelComplete();
          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.idle,
            harness: harness,
          );
        },
        variant:
            const TargetPlatformVariant(<TargetPlatform>{TargetPlatform.iOS}),
      );
    });

    group('text scale', () {
      testWidgets(
        'every header and footer renders without overflow at text scale 2.0 '
        '(TwoLevelHeader)',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const TwoLevelHeader(),
            textScale: 2.0,
          );

          expect(await refreshCycleErrors(tester, harness), isEmpty);
        },
      );
    });
  });
}
