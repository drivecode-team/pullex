import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// requestRefresh marks the header floating and scrolls to it 50 ms later. The
// header gets its layout extent only in the next frame, so when that frame
// comes after the 50 ms delay (a slow device, a heavy first frame) the scroll
// must still end with the header on screen.

ScrollPosition _freshPosition(WidgetTester tester) =>
    tester.state<ScrollableState>(refresherScrollable()).position;

// Pumps frames of [frame] until refreshing, then a few more frames, and
// returns where the header ended up.
Future<String> _refreshWithFrames(
  RefreshHarness harness,
  Duration frame,
) async {
  final WidgetTester tester = harness.tester;
  harness.controller.requestRefresh();
  await pumpUntil(
    tester,
    () => harness.headerStatus == RefreshStatus.refreshing,
    step: frame,
    harness: harness,
  );
  await pumpFor(tester, const Duration(milliseconds: 600), step: frame);
  expect(harness.headerStatus, RefreshStatus.refreshing);
  return 'pixels ${_freshPosition(tester).pixels.toStringAsFixed(1)}, '
      'visible header ${visibleHeaderExtent(tester).toStringAsFixed(1)} px';
}

void _expectHeaderShown(WidgetTester tester, String where) {
  expect(_freshPosition(tester).pixels, lessThanOrEqualTo(0.5), reason: where);
  expect(visibleHeaderExtent(tester), moreOrLessEquals(60, epsilon: 1),
      reason: where);
}

void main() {
  group('requestRefresh at the top of the list with late frames', () {
    testWidgets(
      'requestRefresh at offset 0 shows a follow header when the frame after '
      'the call is late',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());
        await tester.pump();

        final String where = await _refreshWithFrames(
          harness,
          const Duration(milliseconds: 50),
        );

        _expectHeaderShown(tester, where);
        expect(harness.refreshCalls, 1);
        await completeRefresh(harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'requestRefresh right after the first frame shows a follow header with '
      '100 ms frames',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());

        final String where = await _refreshWithFrames(
          harness,
          const Duration(milliseconds: 100),
        );

        _expectHeaderShown(tester, where);
        expect(harness.refreshCalls, 1);
        await completeRefresh(harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'requestRefresh at offset 0 shows a follow header with 16 ms frames',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const BaseHeader());
        await tester.pump();

        final String where = await _refreshWithFrames(harness, kFrame);

        _expectHeaderShown(tester, where);
        await completeRefresh(harness);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'requestRefresh at offset 0 shows MaterialHeader with late frames',
      (WidgetTester tester) async {
        final RefreshHarness harness =
            await pumpRefresher(tester, header: const MaterialHeader());
        await tester.pump();

        await _refreshWithFrames(harness, const Duration(milliseconds: 50));

        expect(_freshPosition(tester).pixels, 0);
        expect(find.byType(RefreshProgressIndicator), findsOneWidget);
        await completeRefresh(harness);
      },
      variant: bothPlatforms,
    );
  });

  group('requestLoading at the end of the list with late frames', () {
    testWidgets(
      'requestLoading shows the footer when the frame after the call is late',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          footer: const BaseFooter(loadStyle: LoadStyle.showWhenLoading),
          enablePullUp: true,
        );
        await tester.pump();

        harness.controller.requestLoading();
        await pumpUntil(
          tester,
          () => harness.footerStatus == LoadStatus.loading,
          step: const Duration(milliseconds: 50),
          harness: harness,
        );
        await pumpFor(
          tester,
          const Duration(milliseconds: 600),
          step: const Duration(milliseconds: 50),
        );

        final ScrollPosition position = _freshPosition(tester);
        expect(visibleFooterExtent(tester), moreOrLessEquals(60, epsilon: 1),
            reason: 'pixels ${position.pixels}, max '
                '${position.maxScrollExtent}');
        expect(harness.loadCalls, 1);
        await completeLoad(harness);
      },
      variant: bothPlatforms,
    );
  });
}
