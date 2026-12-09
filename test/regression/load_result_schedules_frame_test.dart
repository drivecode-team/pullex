import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// loadComplete, loadFailed and loadNoData apply the status after a frame. They
// must request that frame themselves: a footer without a running animation
// otherwise stays loading until something unrelated redraws the app.

Widget _staticFooter() {
  return CustomFooter(
    builder: (BuildContext context, LoadStatus? mode) =>
        const SizedBox(height: 60, child: Center(child: Text('footer'))),
  );
}

Future<RefreshHarness> _loadingWithStaticFooter(WidgetTester tester) async {
  final RefreshHarness harness = await pumpRefresher(
    tester,
    header: const BaseHeader(),
    footer: _staticFooter(),
    enablePullUp: true,
  );
  await flingToEnd(tester);
  expect(harness.footerStatus, LoadStatus.loading, reason: harness.describe());
  expect(tester.binding.hasScheduledFrame, isFalse,
      reason: 'the scenario needs an app with nothing left to draw');
  return harness;
}

void main() {
  group('ending a load with a footer that does not animate', () {
    final Map<String, LoadStatus> results = <String, LoadStatus>{
      'loadComplete': LoadStatus.idle,
      'loadFailed': LoadStatus.failed,
      'loadNoData': LoadStatus.noMore,
    };

    results.forEach((String method, LoadStatus expected) {
      testWidgets(
        '$method schedules the frame that applies the new status',
        (WidgetTester tester) async {
          final RefreshHarness harness = await _loadingWithStaticFooter(tester);

          switch (expected) {
            case LoadStatus.idle:
              harness.controller.loadComplete();
              break;
            case LoadStatus.failed:
              harness.controller.loadFailed();
              break;
            case LoadStatus.noMore:
              harness.controller.loadNoData();
              break;
            case LoadStatus.canLoading:
            case LoadStatus.loading:
              throw StateError('not a load result: $expected');
          }

          expect(tester.binding.hasScheduledFrame, isTrue);
          await tester.pump();
          await tester.pump();
          expect(harness.footerStatus, expected, reason: harness.describe());
          await pumpFor(tester, const Duration(seconds: 1));
        },
        variant: bothPlatforms,
      );
    });
  });
}
