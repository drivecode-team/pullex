import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// A load result reported right after requestLoading(needMove: false) cancels
// the request, which then collapses the idle footer after the frame. When the
// footer, or the whole refresher, is removed in that frame, the collapse must
// find nothing to do instead of reading the state of an unmounted footer.

void main() {
  group(
      'a cancelled requestLoading(needMove: false) whose footer is removed '
      'before the frame ends', () {
    final Map<String, Future<void> Function(RefreshHarness)> removals =
        <String, Future<void> Function(RefreshHarness)>{
      'the footer': (RefreshHarness harness) =>
          harness.rebuild(enablePullUp: false),
      'the whole PullexRefresh': (RefreshHarness harness) => harness.unmount(),
    };
    removals.forEach(
        (String removed, Future<void> Function(RefreshHarness) remove) {
      testWidgets(
        'removing $removed throws nothing and completes the request',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(),
            footer: const BaseFooter(),
            enablePullUp: true,
          );

          bool requestCompleted = false;
          harness.controller
              .requestLoading(needMove: false)!
              .then((_) => requestCompleted = true);
          harness.controller.loadComplete();
          // Lets the request see the result and schedule its collapse for the
          // frame that removes the footer.
          await Future<void>.microtask(() {});

          await remove(harness);
          await pumpFor(tester, const Duration(seconds: 1));

          expect(tester.takeException(), isNull);
          expect(requestCompleted, isTrue,
              reason: 'the requestLoading future never completed');
          expect(harness.loadCalls, 0, reason: harness.describe());
        },
        variant: bothPlatforms,
      );
    });
  });
}
