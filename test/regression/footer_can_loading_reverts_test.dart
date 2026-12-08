import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// canLoading is a transient status: dragging away from the end before the
// release must return the footer to the status it had before.

ScrollPosition _freshPosition(WidgetTester tester) =>
    tester.state<ScrollableState>(refresherScrollable()).position;

// Drags into canLoading at the end of the list, then drags 300 pixels back
// and returns the gesture still pressed.
Future<TestGesture> _armAndDragBack(RefreshHarness harness) async {
  final WidgetTester tester = harness.tester;
  final ScrollPosition start = _freshPosition(tester);
  start.jumpTo(start.maxScrollExtent - 100);
  await tester.pump();
  final TestGesture gesture =
      await tester.startGesture(tester.getCenter(refresherScrollable()));
  addTearDown(gesture.removePointer);
  for (int i = 0; i < 10; i++) {
    await gesture.moveBy(const Offset(0, -20));
    await tester.pump();
  }
  expect(harness.footerStatus, LoadStatus.canLoading,
      reason: harness.describe());
  for (int i = 0; i < 15; i++) {
    await gesture.moveBy(const Offset(0, 20));
    await tester.pump();
  }
  final ScrollPosition position = _freshPosition(tester);
  expect(position.maxScrollExtent - position.pixels, greaterThan(200));
  return gesture;
}

void main() {
  group('dragging away from the end after canLoading', () {
    testWidgets(
      'dragging away from the end before release returns canLoading to the '
      'previous status',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          footer: const BaseFooter(),
          enablePullUp: true,
        );

        final TestGesture gesture = await _armAndDragBack(harness);

        expect(harness.footerStatus, LoadStatus.idle,
            reason: harness.describe());
        await release(tester, gesture);
        await pumpFor(tester, const Duration(seconds: 1));
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'releasing far from the end does not leave the footer showing Release '
      'to load more',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          footer: const BaseFooter(),
          enablePullUp: true,
        );

        final TestGesture gesture = await _armAndDragBack(harness);
        await release(tester, gesture);
        await pumpFor(tester, const Duration(seconds: 1));

        expect(harness.footerStatus, LoadStatus.idle,
            reason: harness.describe());
        expect(harness.loadCalls, 0);
        expect(footerText(tester), 'Pull up to load more');
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'dragging back from canLoading restores noMore when loading with no '
      'data is enabled',
      (WidgetTester tester) async {
        final RefreshController controller =
            RefreshController(initialLoadStatus: LoadStatus.noMore);
        addTearDown(controller.dispose);
        final RefreshHarness harness = await pumpRefresher(
          tester,
          controller: controller,
          header: const BaseHeader(),
          footer: const BaseFooter(),
          enablePullUp: true,
          configuration: (Widget child) => RefreshConfiguration(
            enableLoadingWhenNoData: true,
            child: child,
          ),
        );

        final TestGesture gesture = await _armAndDragBack(harness);

        expect(harness.footerStatus, LoadStatus.noMore,
            reason: harness.describe());
        await release(tester, gesture);
        await pumpFor(tester, const Duration(seconds: 1));
        expect(harness.footerStatus, LoadStatus.noMore);
        expect(harness.loadCalls, 0);
      },
      variant: bothPlatforms,
    );
  });
}
