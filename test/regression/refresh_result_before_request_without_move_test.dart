import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// requestRefresh(needMove: false) switches to refreshing in a microtask. A
// result reported before that microtask runs (data served from a cache in the
// same call stack) must win: the header shows the result and onRefresh is not
// called for a refresh that already finished.

void main() {
  group('a refresh result right after requestRefresh(needMove: false)', () {
    final Map<String, RefreshStatus> results = <String, RefreshStatus>{
      'refreshCompleted': RefreshStatus.completed,
      'refreshFailed': RefreshStatus.failed,
    };
    results.forEach((String method, RefreshStatus status) {
      testWidgets(
        '$method in the same call stack goes to ${status.toString().split('.').last} and idle '
        'without calling onRefresh',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, header: const BaseHeader());

          harness.controller.requestRefresh(needMove: false);
          if (status == RefreshStatus.completed) {
            harness.controller.refreshCompleted();
          } else {
            harness.controller.refreshFailed();
          }
          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.idle,
            harness: harness,
          );

          harness.expectHeaderLog(<RefreshStatus>[status, RefreshStatus.idle]);
          expect(harness.refreshCalls, 0);
        },
        variant: bothPlatforms,
      );
    });
  });
}
