import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/helpers.dart';

// A run stays with its PullexRefresh when the controller is swapped. A swap to
// a controller that is already disposed leaves nothing to apply the result
// to, so the run closes, and the previous controller keeps its status.

void main() {
  testWidgets(
    'a swap to a controller that is already disposed closes the run without '
    'an exception',
    (WidgetTester tester) async {
      final RefreshController first = RefreshController();
      addTearDown(first.dispose);
      final RefreshController disposed = RefreshController()..dispose();
      final ControlledCallback refresh = ControlledCallback();
      final RefreshHarness harness = await pumpRefresher(
        tester,
        controller: first,
        onRefreshAsync: refresh.call,
      );
      await startRefresh(tester, first);
      expect(harness.refreshAsyncCalls, 1, reason: harness.describe());

      await harness.rebuild(controller: disposed);
      await tester.pump();
      expect(tester.takeException(), isNull);

      refresh.single.complete();
      await pumpFor(tester, const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
      expect(first.headerStatus, RefreshStatus.refreshing);
    },
  );
}
