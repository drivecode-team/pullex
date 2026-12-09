import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// A PullexRefresh replaced by a new key keeps the same controller: the new
// state binds before the replaced one is disposed, and disposing the replaced
// state must not unbind the controller from the new one.

Future<Object?> _takeExceptionAndRecover(WidgetTester tester) async {
  final Object? error = tester.takeException();
  if (error != null) {
    // A failed mount leaves a broken element tree; replace it so the failure
    // stays in this test.
    await tester.pumpWidget(const SizedBox());
    tester.takeException();
  }
  return error;
}

Future<void> _expectRequestRefreshWorks(
  WidgetTester tester,
  RefreshController controller,
  int Function() refreshCalls,
) async {
  final Future<void>? result = controller.requestRefresh();
  expect(result, isNotNull);
  await pumpUntil(
    tester,
    () => controller.headerStatus == RefreshStatus.refreshing,
    reason: 'requestRefresh did not reach refreshing after the re-key',
  );
  expect(refreshCalls(), 1);
  expect(tester.takeException(), isNull);
  controller.refreshCompleted();
  await pumpUntil(
    tester,
    () => controller.headerStatus == RefreshStatus.idle,
  );
}

void main() {
  group('re-keying PullexRefresh with the same controller', () {
    testWidgets(
      'replacing PullexRefresh by a new key with the same controller keeps '
      'the controller usable',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          refresherKey: const ValueKey<int>(1),
        );

        await harness.rebuild(refresherKey: const ValueKey<int>(2));
        expect(await _takeExceptionAndRecover(tester), isNull);

        await _expectRequestRefreshWorks(
          tester,
          harness.controller,
          () => harness.refreshCalls,
        );
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'replacing a keyed PullexRefresh among siblings keeps the controller '
      'usable',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        addTearDown(controller.dispose);
        int refreshCalls = 0;
        Widget app(Key key) {
          return MaterialApp(
            localizationsDelegates: const <LocalizationsDelegate<Object>>[
              PullexLocalizations.delegate,
              DefaultMaterialLocalizations.delegate,
            ],
            home: Scaffold(
              body: Column(
                children: <Widget>[
                  const SizedBox(height: 10),
                  Expanded(
                    key: key,
                    child: PullexRefresh(
                      controller: controller,
                      header: const BaseHeader(),
                      onRefresh: () => refreshCalls++,
                      child: ListView.builder(
                        itemCount: 30,
                        itemExtent: 50,
                        itemBuilder: (BuildContext context, int index) =>
                            Text('item $index'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        await tester.pumpWidget(app(const ValueKey<int>(1)));
        await tester.pumpWidget(app(const ValueKey<int>(2)));
        expect(await _takeExceptionAndRecover(tester), isNull);

        await _expectRequestRefreshWorks(
          tester,
          controller,
          () => refreshCalls,
        );
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'after re-keying requestLoading on the same controller loads',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          footer: const BaseFooter(),
          enablePullUp: true,
          refresherKey: const ValueKey<int>(1),
        );

        await harness.rebuild(refresherKey: const ValueKey<int>(2));
        expect(await _takeExceptionAndRecover(tester), isNull);

        harness.controller.requestLoading();
        await pumpUntil(
          tester,
          () => harness.footerStatus == LoadStatus.loading,
          harness: harness,
        );
        expect(harness.loadCalls, 1);
        expect(tester.takeException(), isNull);
        await completeLoad(harness);
      },
    );
  });
}
