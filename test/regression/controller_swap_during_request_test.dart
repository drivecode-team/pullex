import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// A request from the previous controller is dropped when the refresher gets a
// new controller before the request finishes. The dropped request must still
// give the list back to the user: requests lock dragging while they scroll
// and make the indicator float.

RefreshController _ownedController() {
  final RefreshController controller = RefreshController();
  addTearDown(controller.dispose);
  return controller;
}

ScrollPosition _freshPosition(WidgetTester tester) =>
    tester.state<ScrollableState>(refresherScrollable()).position;

// Drags the list by [delta] and returns how far it moved while the finger
// was down.
Future<double> _dragDistance(WidgetTester tester, Offset delta) async {
  final double before = _freshPosition(tester).pixels;
  final TestGesture gesture =
      await tester.startGesture(tester.getCenter(refresherScrollable()));
  for (int i = 0; i < 5; i++) {
    await gesture.moveBy(delta / 5);
    await tester.pump();
  }
  final double moved = (_freshPosition(tester).pixels - before).abs();
  await gesture.up();
  await pumpFor(tester, const Duration(seconds: 1));
  return moved;
}

void main() {
  group('swapping the controller while a request scrolls', () {
    for (final Duration swapAfter in const <Duration>[
      Duration(milliseconds: 20),
      Duration(milliseconds: 150),
    ]) {
      testWidgets(
        'a swap ${swapAfter.inMilliseconds} ms after requestRefresh leaves '
        'the list draggable and the header hidden',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, header: const BaseHeader());
          await tester.drag(refresherScrollable(), const Offset(0, -300));
          await pumpFor(tester, const Duration(seconds: 1));
          harness.controller.requestRefresh();
          await pumpFor(tester, swapAfter);

          await harness.rebuild(controller: _ownedController());
          await pumpFor(tester, const Duration(seconds: 2));

          expect(tester.takeException(), isNull);
          expect(harness.headerStatus, RefreshStatus.idle);
          expect(visibleHeaderExtent(tester), 0,
              reason: 'the header kept floating while idle');
          expect(
            await _dragDistance(tester, const Offset(0, -200)),
            greaterThan(1),
            reason: 'the list did not follow the finger',
          );
        },
        variant: bothPlatforms,
      );
    }

    testWidgets(
      'a swap during the requestLoading scroll leaves the list draggable and '
      'the footer collapsed',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          footer: const BaseFooter(),
          enablePullUp: true,
        );
        harness.controller.requestLoading();
        await pumpFor(tester, const Duration(milliseconds: 150));

        await harness.rebuild(controller: _ownedController());
        await pumpFor(tester, const Duration(seconds: 2));

        expect(tester.takeException(), isNull);
        expect(harness.footerStatus, LoadStatus.idle);
        expect(
          await _dragDistance(tester, const Offset(0, 200)),
          greaterThan(1),
          reason: 'the list did not follow the finger',
        );
        expect(_freshPosition(tester).pixels,
            lessThanOrEqualTo(_freshPosition(tester).maxScrollExtent),
            reason: 'the footer kept floating while idle');
      },
      variant: bothPlatforms,
    );
  });
}
