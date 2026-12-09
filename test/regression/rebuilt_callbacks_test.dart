import 'package:flutter/material.dart' show MaterialApp, Scaffold;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// A PullexRefresh rebuilt with new onRefresh / onLoading closures must call
// the closures of the latest build. The indicators read the callback from the
// refresher widget they saw last, which is refreshed only when the indicator
// itself is updated; the default indicator and a const one are the same
// instance in every build, so a pull called the closure of an earlier build.

enum _Indicator {
  defaultIndicator('the default'),
  constIndicator('a const'),
  freshIndicator('a new non-const');

  const _Indicator(this.label);

  final String label;
}

Widget? _header(_Indicator indicator) {
  switch (indicator) {
    case _Indicator.defaultIndicator:
      return null;
    case _Indicator.constIndicator:
      return const BaseHeader();
    case _Indicator.freshIndicator:
      return BaseHeader();
  }
}

Widget? _footer(_Indicator indicator) {
  switch (indicator) {
    case _Indicator.defaultIndicator:
      return null;
    case _Indicator.constIndicator:
      return const BaseFooter();
    case _Indicator.freshIndicator:
      return BaseFooter();
  }
}

class _Rebuilt {
  _Rebuilt(this.tester, this.controller);

  final WidgetTester tester;
  final RefreshController controller;
  final List<String> refreshCalls = <String>[];
  final List<String> loadCalls = <String>[];

  String describe() => 'header: ${controller.headerStatus}, '
      'footer: ${controller.footerStatus}, '
      'onRefresh calls $refreshCalls, onLoading calls $loadCalls';

  Future<void> pumpBuild(
    String build, {
    Widget? header,
    Widget? footer,
    bool enablePullUp = false,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const <LocalizationsDelegate<Object?>>[
          PullexLocalizations.delegate,
        ],
        home: Scaffold(
          body: PullexRefresh(
            controller: controller,
            header: header,
            footer: footer,
            enablePullUp: enablePullUp,
            onRefresh: () => refreshCalls.add(build),
            onLoading: () => loadCalls.add(build),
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

  Future<void> waitForFooter(LoadStatus status) {
    return pumpUntil(
      tester,
      () => controller.footerStatus == status,
      reason: 'the footer did not reach $status. ${describe()}',
    );
  }

  Future<void> finishRefresh() async {
    controller.refreshCompleted();
    await waitForHeader(RefreshStatus.idle);
    await pumpFor(tester, const Duration(seconds: 1));
  }

  Future<void> finishLoad() async {
    controller.loadComplete();
    await tester.pump();
    await tester.pump();
    await pumpFor(tester, const Duration(seconds: 1));
  }
}

Future<_Rebuilt> _pumpTwice(
  WidgetTester tester, {
  Widget? Function()? header,
  Widget? Function()? footer,
  bool enablePullUp = false,
}) async {
  tester.view.physicalSize = kDefaultSurfaceSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final RefreshController controller = RefreshController();
  addTearDown(controller.dispose);
  final _Rebuilt rebuilt = _Rebuilt(tester, controller);
  for (final String build in <String>['first', 'second']) {
    await rebuilt.pumpBuild(
      build,
      header: header?.call(),
      footer: footer?.call(),
      enablePullUp: enablePullUp,
    );
  }
  return rebuilt;
}

void main() {
  group('onRefresh passed in a rebuild', () {
    for (final _Indicator indicator in _Indicator.values) {
      group('with ${indicator.label} header', () {
        testWidgets(
          'is the one a pull calls',
          (WidgetTester tester) async {
            final _Rebuilt rebuilt =
                await _pumpTwice(tester, header: () => _header(indicator));

            final TestGesture gesture = await slowPull(tester, kPullToRefresh);
            expect(rebuilt.controller.headerStatus, RefreshStatus.canRefresh,
                reason: rebuilt.describe());
            await release(tester, gesture);
            await rebuilt.waitForHeader(RefreshStatus.refreshing);

            expect(
              rebuilt.refreshCalls,
              <String>['second'],
              reason: 'onRefresh of the latest build must be called once and '
                  'the one of the earlier build never',
            );
            await rebuilt.finishRefresh();
          },
          variant: bothPlatforms,
        );

        testWidgets(
          'is the one requestRefresh calls',
          (WidgetTester tester) async {
            final _Rebuilt rebuilt =
                await _pumpTwice(tester, header: () => _header(indicator));

            rebuilt.controller.requestRefresh();
            await rebuilt.waitForHeader(RefreshStatus.refreshing);

            expect(
              rebuilt.refreshCalls,
              <String>['second'],
              reason: 'onRefresh of the latest build must be called once and '
                  'the one of the earlier build never',
            );
            await rebuilt.finishRefresh();
          },
          variant: bothPlatforms,
        );
      });
    }
  });

  group('onLoading passed in a rebuild', () {
    for (final _Indicator indicator in _Indicator.values) {
      group('with ${indicator.label} footer', () {
        testWidgets(
          'is the one a drag to the end calls',
          (WidgetTester tester) async {
            final _Rebuilt rebuilt = await _pumpTwice(
              tester,
              footer: () => _footer(indicator),
              enablePullUp: true,
            );

            await pullUp(tester, 1500, steps: 30);
            await rebuilt.waitForFooter(LoadStatus.loading);

            expect(
              rebuilt.loadCalls,
              <String>['second'],
              reason: 'onLoading of the latest build must be called once and '
                  'the one of the earlier build never',
            );
            await rebuilt.finishLoad();
          },
          variant: bothPlatforms,
        );

        testWidgets(
          'is the one requestLoading calls',
          (WidgetTester tester) async {
            final _Rebuilt rebuilt = await _pumpTwice(
              tester,
              footer: () => _footer(indicator),
              enablePullUp: true,
            );

            rebuilt.controller.requestLoading();
            await rebuilt.waitForFooter(LoadStatus.loading);

            expect(
              rebuilt.loadCalls,
              <String>['second'],
              reason: 'onLoading of the latest build must be called once and '
                  'the one of the earlier build never',
            );
            await rebuilt.finishLoad();
          },
          variant: bothPlatforms,
        );
      });
    }
  });
}
