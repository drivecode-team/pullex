import 'package:flutter/material.dart' show MaterialApp, Scaffold;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// A PullexRefresh rebuilt with a new onTwoLevel closure or new
// enableTwoLevel / enablePullDown values must use the values of the latest
// build. The header reads them from the refresher widget it saw last, which
// is refreshed only when the header itself is updated; a const header is the
// same instance in every build, so the header followed an earlier build.

// The default TwoLevelHeader is 80 pixels tall, which caps a clamping pull at
// 140 pixels, short of the default twiceTriggerDistance.
const double _headerHeight = 100;

const double _twiceTriggerDistance = 150;

const double _pullToTwoLevel = 400;

const TwoLevelHeader _constHeader = TwoLevelHeader(
  height: _headerHeight,
  twoLevelWidget: Text('second floor'),
);

TwoLevelHeader _freshHeader() => TwoLevelHeader(
      height: _headerHeight,
      twoLevelWidget: const Text('second floor'),
    );

final Map<String, Widget Function()> _headers = <String, Widget Function()>{
  'a const': () => _constHeader,
  'a new non-const': _freshHeader,
};

class _Rebuilt {
  _Rebuilt(this.tester, this.controller);

  final WidgetTester tester;
  final RefreshController controller;
  final List<String> twoLevelCalls = <String>[];

  String describe() =>
      'header: ${controller.headerStatus}, onTwoLevel calls $twoLevelCalls';

  Future<void> pumpBuild(String build, {required Widget header}) {
    return tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const <LocalizationsDelegate<Object?>>[
          PullexLocalizations.delegate,
        ],
        home: Scaffold(
          body: PullexRefresh(
            controller: controller,
            header: header,
            enableTwoLevel: true,
            onTwoLevel: (bool isOpen) => twoLevelCalls.add('$build:$isOpen'),
            child: ListView.builder(
              itemCount: 30,
              itemExtent: 50,
              itemBuilder: (BuildContext context, int index) =>
                  Text('item $index'),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> waitForHeader(RefreshStatus status) {
    return pumpUntil(
      tester,
      () => controller.headerStatus == status,
      reason: 'the header did not reach $status. ${describe()}',
    );
  }

  Future<void> openByPull() async {
    final TestGesture gesture =
        await slowPull(tester, _pullToTwoLevel, steps: 20);
    expect(controller.headerStatus, RefreshStatus.canTwoLevel,
        reason: describe());
    await release(tester, gesture);
    await waitForHeader(RefreshStatus.twoLeveling);
  }

  Future<void> close() async {
    controller.twoLevelComplete();
    await waitForHeader(RefreshStatus.idle);
    await pumpFor(tester, const Duration(milliseconds: 500));
  }
}

Future<_Rebuilt> _pump(WidgetTester tester) async {
  tester.view.physicalSize = kDefaultSurfaceSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final RefreshController controller = RefreshController();
  addTearDown(controller.dispose);
  return _Rebuilt(tester, controller);
}

Future<RefreshHarness> _pumpToggle(
  WidgetTester tester, {
  required Widget header,
  required bool enableTwoLevel,
  bool enablePullDown = true,
}) {
  return pumpRefresher(
    tester,
    header: header,
    enableTwoLevel: enableTwoLevel,
    enablePullDown: enablePullDown,
  );
}

Future<void> _finishRefresh(RefreshHarness harness) async {
  await completeRefresh(harness);
  await pumpFor(harness.tester, const Duration(milliseconds: 500));
}

Future<void> _closeSecondFloor(RefreshHarness harness) async {
  harness.controller.twoLevelComplete();
  await pumpUntil(
    harness.tester,
    () => harness.headerStatus == RefreshStatus.idle,
    reason: 'the second floor did not close',
    harness: harness,
  );
  await pumpFor(harness.tester, const Duration(milliseconds: 500));
}

void main() {
  group('onTwoLevel passed in a rebuild', () {
    for (final MapEntry<String, Widget Function()> header in _headers.entries) {
      group('with ${header.key} TwoLevelHeader', () {
        testWidgets(
          'is the one a pull past twiceTriggerDistance calls on opening',
          (WidgetTester tester) async {
            final _Rebuilt rebuilt = await _pump(tester);
            await rebuilt.pumpBuild('first', header: header.value());
            await rebuilt.pumpBuild('second', header: header.value());

            await rebuilt.openByPull();

            expect(
              rebuilt.twoLevelCalls,
              <String>['second:true'],
              reason: 'onTwoLevel of the latest build must be called once and '
                  'the one of the earlier build never',
            );
            await rebuilt.close();
          },
          variant: bothPlatforms,
        );

        testWidgets(
          'is the one requestTwoLevel calls on opening',
          (WidgetTester tester) async {
            final _Rebuilt rebuilt = await _pump(tester);
            await rebuilt.pumpBuild('first', header: header.value());
            await rebuilt.pumpBuild('second', header: header.value());

            rebuilt.controller.requestTwoLevel();
            await rebuilt.waitForHeader(RefreshStatus.twoLeveling);

            expect(
              rebuilt.twoLevelCalls,
              <String>['second:true'],
              reason: 'onTwoLevel of the latest build must be called once and '
                  'the one of the earlier build never',
            );
            await rebuilt.close();
          },
          variant: bothPlatforms,
        );

        testWidgets(
          'is the one twoLevelComplete calls on closing when the rebuild '
          'happened while the second floor was open',
          (WidgetTester tester) async {
            final _Rebuilt rebuilt = await _pump(tester);
            await rebuilt.pumpBuild('first', header: header.value());
            await rebuilt.openByPull();
            await pumpFor(tester, const Duration(milliseconds: 500));
            await rebuilt.pumpBuild('second', header: header.value());

            rebuilt.controller.twoLevelComplete();
            await tester.pump();

            expect(
              rebuilt.twoLevelCalls,
              <String>['first:true', 'second:false'],
              reason: 'closing must call onTwoLevel of the latest build',
            );
            await rebuilt.waitForHeader(RefreshStatus.idle);
            await pumpFor(tester, const Duration(milliseconds: 500));
          },
          variant: bothPlatforms,
        );
      });
    }
  });

  group('enableTwoLevel changed in a rebuild', () {
    for (final MapEntry<String, Widget Function()> header in _headers.entries) {
      group('with ${header.key} TwoLevelHeader', () {
        testWidgets(
          'from true to false: a long pull refreshes and does not open the '
          'second floor',
          (WidgetTester tester) async {
            final RefreshHarness harness = await _pumpToggle(
              tester,
              header: header.value(),
              enableTwoLevel: true,
            );
            await harness.rebuild(
              header: header.value(),
              enableTwoLevel: false,
            );

            final TestGesture gesture =
                await slowPull(tester, _pullToTwoLevel, steps: 20);
            expect(harness.headerStatus, RefreshStatus.canRefresh,
                reason: harness.describe());
            await release(tester, gesture);
            await pumpFor(tester, const Duration(milliseconds: 800));

            expect(harness.twoLevelCalls, isEmpty, reason: harness.describe());
            expect(harness.headerStatus, RefreshStatus.refreshing,
                reason: harness.describe());
            expect(harness.refreshCalls, 1, reason: harness.describe());
            await _finishRefresh(harness);
          },
          variant: bothPlatforms,
        );

        testWidgets(
          'from false to true: a long pull opens the second floor',
          (WidgetTester tester) async {
            final RefreshHarness harness = await _pumpToggle(
              tester,
              header: header.value(),
              enableTwoLevel: false,
            );
            await harness.rebuild(
              header: header.value(),
              enableTwoLevel: true,
            );

            final TestGesture gesture =
                await slowPull(tester, _pullToTwoLevel, steps: 20);
            expect(harness.headerStatus, RefreshStatus.canTwoLevel,
                reason: harness.describe());
            await release(tester, gesture);
            await pumpUntil(
              tester,
              () => harness.headerStatus == RefreshStatus.twoLeveling,
              harness: harness,
            );

            expect(harness.twoLevelCalls, <bool>[true]);
            expect(harness.refreshCalls, 0);
            await _closeSecondFloor(harness);
          },
          variant: bothPlatforms,
        );
      });
    }
  });

  group('enablePullDown changed in a rebuild with enableTwoLevel set', () {
    for (final MapEntry<String, Widget Function()> header in _headers.entries) {
      group('with ${header.key} TwoLevelHeader', () {
        testWidgets(
          'from true to false: a pull past the trigger does not refresh',
          (WidgetTester tester) async {
            final RefreshHarness harness = await _pumpToggle(
              tester,
              header: header.value(),
              enableTwoLevel: true,
            );
            await harness.rebuild(
              header: header.value(),
              enablePullDown: false,
            );

            final TestGesture gesture = await slowPull(tester, kPullToRefresh);
            expect(-harness.position.pixels, lessThan(_twiceTriggerDistance));
            expect(harness.headerStatus, RefreshStatus.idle,
                reason: harness.describe());
            await release(tester, gesture);
            await pumpFor(tester, const Duration(seconds: 1));

            expect(harness.refreshCalls, 0, reason: harness.describe());
            expect(harness.headerStatus, RefreshStatus.idle,
                reason: harness.describe());
          },
          variant: bothPlatforms,
        );

        testWidgets(
          'from false to true: a pull past the trigger refreshes',
          (WidgetTester tester) async {
            final RefreshHarness harness = await _pumpToggle(
              tester,
              header: header.value(),
              enableTwoLevel: true,
              enablePullDown: false,
            );
            await harness.rebuild(
              header: header.value(),
              enablePullDown: true,
            );

            final TestGesture gesture = await slowPull(tester, kPullToRefresh);
            expect(harness.headerStatus, RefreshStatus.canRefresh,
                reason: harness.describe());
            await release(tester, gesture);
            await pumpUntil(
              tester,
              () => harness.headerStatus == RefreshStatus.refreshing,
              harness: harness,
            );

            expect(harness.refreshCalls, 1, reason: harness.describe());
            await _finishRefresh(harness);
          },
          variant: bothPlatforms,
        );
      });
    }
  });
}
