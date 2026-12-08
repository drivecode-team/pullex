import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// requestLoading scrolls to the footer first and only then reports loading.
// A load result that arrives during that scroll wins: the footer must end in
// that status without calling onLoading.

Future<void> _endLoadDuringRequest(
  WidgetTester tester,
  LoadStatus to,
) async {
  final RefreshHarness harness = await pumpRefresher(
    tester,
    header: const BaseHeader(),
    footer: const BaseFooter(),
    enablePullUp: true,
  );

  harness.controller.requestLoading();
  await pumpFor(tester, const Duration(milliseconds: 100));
  switch (to) {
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
      throw ArgumentError.value(to, 'to');
  }
  await pumpFor(tester, const Duration(seconds: 2));

  expect(harness.footerStatus, to, reason: harness.describe());
  expect(harness.loadCalls, 0, reason: harness.describe());
}

void main() {
  group('a load result during the requestLoading scroll', () {
    testWidgets(
      'loadNoData during the requestLoading scroll leaves the footer in noMore '
      'without calling onLoading',
      (WidgetTester tester) async {
        await _endLoadDuringRequest(tester, LoadStatus.noMore);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'loadFailed during the requestLoading scroll leaves the footer in '
      'failed without calling onLoading',
      (WidgetTester tester) async {
        await _endLoadDuringRequest(tester, LoadStatus.failed);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'loadComplete during the requestLoading scroll leaves the footer idle '
      'without calling onLoading',
      (WidgetTester tester) async {
        await _endLoadDuringRequest(tester, LoadStatus.idle);
      },
      variant: bothPlatforms,
    );
  });
}
