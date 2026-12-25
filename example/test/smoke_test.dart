import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';
import 'package:pullex_example/main.dart';

const _demoTitles = <String>[
  'Base Header',
  'Load More',
  'Two Level',
  'Stretch',
  'Water Drop',
  'Material',
  'Custom',
];

const _platforms = TargetPlatformVariant(
  <TargetPlatform>{TargetPlatform.iOS, TargetPlatform.android},
);

const _frame = Duration(milliseconds: 50);

RefreshController _controllerOf(WidgetTester tester) =>
    tester.widget<PullexRefresh>(find.byType(PullexRefresh)).controller;

Future<void> _pumpFor(WidgetTester tester, Duration total) async {
  for (var elapsed = Duration.zero; elapsed < total; elapsed += _frame) {
    await tester.pump(_frame);
  }
}

Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  required Duration timeout,
  required String reason,
}) async {
  for (var elapsed = Duration.zero; elapsed < timeout; elapsed += _frame) {
    if (condition()) {
      return;
    }
    await tester.pump(_frame);
  }
  expect(condition(), isTrue, reason: reason);
}

// Rows below the fold of the gallery may not be built yet.
Future<void> _scrollTo(WidgetTester tester, String title) async {
  await tester.scrollUntilVisible(
    find.text(title),
    100,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pump();
}

Future<void> _openDemo(WidgetTester tester, String title) async {
  await tester.pumpWidget(const MyApp());
  await _scrollTo(tester, title);
  await tester.tap(find.text(title));
  await tester.pump();
  await _pumpFor(tester, const Duration(seconds: 1));
  expect(find.byType(PullexRefresh), findsOneWidget);
}

// Pulls in small steps and stops as soon as the header arms, so demos with a
// second level (twiceTriggerDistance) are not pulled into it.
Future<void> _pullUntilArmed(WidgetTester tester) async {
  final controller = _controllerOf(tester);
  final scrollable = find
      .descendant(
        of: find.byType(PullexRefresh),
        matching: find.byType(Scrollable),
      )
      .first;
  var timeStamp = Duration.zero;
  final gesture = await tester.startGesture(tester.getCenter(scrollable));
  addTearDown(gesture.removePointer);
  for (var step = 0;
      step < 40 && controller.headerStatus != RefreshStatus.canRefresh;
      step++) {
    timeStamp += _frame;
    await gesture.moveBy(const Offset(0, 10), timeStamp: timeStamp);
    await tester.pump(_frame);
  }
  expect(controller.headerStatus, RefreshStatus.canRefresh);
  await gesture.up(timeStamp: timeStamp + _frame);
  await tester.pump();
}

void main() {
  testWidgets('home page lists every demo', (tester) async {
    await tester.pumpWidget(const MyApp());

    for (final title in _demoTitles) {
      await _scrollTo(tester, title);
      expect(find.text(title), findsOneWidget);
    }
  });

  testWidgets('haptics switches reach the demo screens', (tester) async {
    await _openDemo(tester, 'Load More');
    await tester.tap(find.byKey(const ValueKey<String>('controls')));
    await _pumpFor(tester, const Duration(seconds: 1));
    for (final title in const ['Refresh haptics', 'Load-more haptics']) {
      await tester.ensureVisible(find.text(title));
      await tester.pump();
      await tester.tap(find.text(title));
      await tester.pump();
    }

    final configuration =
        RefreshConfiguration.of(tester.element(find.byType(PullexRefresh)));
    expect(configuration?.enableRefreshVibrate, isTrue);
    expect(configuration?.enableLoadMoreVibrate, isTrue);
  });

  testWidgets('load-more footer loads when tapped', (tester) async {
    await _openDemo(tester, 'Load More');
    final controller = _controllerOf(tester);
    // A drag that reaches the end would start a load without the tap.
    controller.position!.jumpTo(controller.position!.maxScrollExtent);
    await _pumpFor(tester, const Duration(seconds: 1));
    expect(controller.footerStatus, LoadStatus.idle);

    await tester.tap(find.text('Tap to load more'));
    await _pumpUntil(
      tester,
      () => controller.footerStatus == LoadStatus.loading,
      timeout: const Duration(seconds: 2),
      reason: 'a tap on the footer starts a load',
    );
    await _pumpUntil(
      tester,
      () => controller.footerStatus == LoadStatus.idle,
      timeout: const Duration(seconds: 4),
      reason: 'the demo completes the load',
    );
    expect(find.text('Item 20'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a failed async refresh shows the failure', (tester) async {
    await _openDemo(tester, 'Base Header');
    final controller = _controllerOf(tester);
    await tester.tap(find.text('Fail the next refresh'));
    await tester.pump();

    await _pullUntilArmed(tester);
    await _pumpUntil(
      tester,
      () => controller.headerStatus == RefreshStatus.failed,
      timeout: const Duration(seconds: 5),
      reason: 'a refresh callback that throws fails the refresh',
    );
    expect(find.text('Refresh failed'), findsOneWidget);
    await _pumpUntil(
      tester,
      () => controller.headerStatus == RefreshStatus.idle,
      timeout: const Duration(seconds: 4),
      reason: 'the header resets after the failure',
    );
    final toggle = tester.widget<SwitchListTile>(find.byType(SwitchListTile));
    expect(toggle.value, isFalse);
    expect(tester.takeException(), isNull);
  });

  group('demo screen', () {
    for (final title in _demoTitles) {
      testWidgets(
        '$title opens and completes one pull-to-refresh',
        (tester) async {
          await _openDemo(tester, title);
          final controller = _controllerOf(tester);
          expect(controller.headerStatus, RefreshStatus.idle);

          await _pullUntilArmed(tester);
          await _pumpUntil(
            tester,
            () => controller.headerStatus == RefreshStatus.refreshing,
            timeout: const Duration(seconds: 2),
            reason: 'releasing an armed header starts the refresh',
          );
          await _pumpUntil(
            tester,
            () => controller.headerStatus == RefreshStatus.idle,
            timeout: const Duration(seconds: 8),
            reason: 'the demo completes the refresh and the header resets',
          );
          await _pumpFor(tester, const Duration(seconds: 1));

          expect(controller.headerStatus, RefreshStatus.idle);
          expect(tester.takeException(), isNull);
        },
        variant: _platforms,
      );
    }
  });

  testWidgets(
    'load-more footer leaves "No more data" after a pull-to-refresh',
    (tester) async {
      await _openDemo(tester, 'Load More');
      final controller = _controllerOf(tester);

      for (var load = 1;
          load <= 10 && controller.footerStatus != LoadStatus.noMore;
          load++) {
        controller.requestLoading();
        await _pumpUntil(
          tester,
          () => controller.footerStatus == LoadStatus.loading,
          timeout: const Duration(seconds: 2),
          reason: 'requestLoading starts load $load',
        );
        await _pumpUntil(
          tester,
          () => controller.footerStatus != LoadStatus.loading,
          timeout: const Duration(seconds: 4),
          reason: 'the demo ends load $load',
        );
        await _pumpFor(tester, const Duration(seconds: 1));
      }
      expect(controller.footerStatus, LoadStatus.noMore);
      expect(find.text('No more data'), findsOneWidget);

      controller.position!.jumpTo(0);
      await tester.pump();
      await _pullUntilArmed(tester);
      await _pumpUntil(
        tester,
        () => controller.headerStatus == RefreshStatus.refreshing,
        timeout: const Duration(seconds: 2),
        reason: 'releasing an armed header starts the refresh',
      );
      await _pumpUntil(
        tester,
        () => controller.headerStatus == RefreshStatus.idle,
        timeout: const Duration(seconds: 8),
        reason: 'the demo completes the refresh and the header resets',
      );
      await _pumpFor(tester, const Duration(seconds: 1));

      expect(
        controller.footerStatus,
        LoadStatus.idle,
        reason: 'the refresh reloads the first page, so more data can load',
      );

      controller.requestLoading();
      await _pumpUntil(
        tester,
        () => controller.footerStatus == LoadStatus.loading,
        timeout: const Duration(seconds: 2),
        reason: 'requestLoading starts a load after the refresh',
      );
      await _pumpUntil(
        tester,
        () => controller.footerStatus == LoadStatus.idle,
        timeout: const Duration(seconds: 4),
        reason: 'the demo completes the load after the refresh',
      );
      await _pumpFor(tester, const Duration(seconds: 1));
      expect(find.text('Item 20', skipOffstage: false), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    variant: _platforms,
  );

  testWidgets('home page uses a dark theme when the device is dark',
      (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(const MyApp());

    final context = tester.element(find.text('Base Header'));
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Base Header Example refreshes right-to-left in English under Arabic',
    (tester) async {
      tester.platformDispatcher.localesTestValue = const [Locale('ar')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      await _openDemo(tester, 'Base Header');
      final controller = _controllerOf(tester);
      expect(
        Directionality.of(tester.element(find.byType(PullexRefresh))),
        TextDirection.rtl,
      );

      await _pullUntilArmed(tester);
      await _pumpUntil(
        tester,
        () => controller.headerStatus == RefreshStatus.refreshing,
        timeout: const Duration(seconds: 2),
        reason: 'releasing an armed header starts the refresh',
      );
      expect(find.text('Refreshing…'), findsOneWidget);
      await _pumpUntil(
        tester,
        () => controller.headerStatus == RefreshStatus.completed,
        timeout: const Duration(seconds: 5),
        reason: 'the demo completes the refresh',
      );
      expect(find.text('Refresh completed'), findsOneWidget);
      await _pumpUntil(
        tester,
        () => controller.headerStatus == RefreshStatus.idle,
        timeout: const Duration(seconds: 4),
        reason: 'the header resets after the refresh',
      );
      expect(tester.takeException(), isNull);
    },
    variant: _platforms,
  );

  for (final (device, idleText) in const <(Locale, String)>[
    (Locale('zh', 'TW'), '下拉重新整理'),
    (
      Locale.fromSubtags(
        languageCode: 'zh',
        scriptCode: 'Hans',
        countryCode: 'CN',
      ),
      '下拉刷新',
    ),
    (Locale('zh', 'CN'), '下拉刷新'),
  ]) {
    testWidgets('a $device device shows $idleText', (tester) async {
      tester.platformDispatcher.localesTestValue = [device];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      await _openDemo(tester, 'Base Header');

      final strings =
          PullexLocalizations.of(tester.element(find.byType(PullexRefresh)))
              ?.currentLocalization;
      expect(strings?.idleRefreshText, idleText);
    });
  }

  testWidgets('Custom Header Example shows the idle status on the first pull',
      (tester) async {
    await _openDemo(tester, 'Custom');
    final scrollable = find
        .descendant(
          of: find.byType(PullexRefresh),
          matching: find.byType(Scrollable),
        )
        .first;
    final gesture = await tester.startGesture(tester.getCenter(scrollable));
    addTearDown(gesture.removePointer);
    for (var step = 0; step < 3; step++) {
      await gesture.moveBy(const Offset(0, 10));
      await tester.pump(_frame);
    }

    expect(_controllerOf(tester).headerStatus, RefreshStatus.idle);
    expect(find.text('Status: idle'), findsOneWidget);
    await gesture.up();
    await _pumpFor(tester, const Duration(seconds: 1));
  });

  testWidgets(
    'Stretch Header Example keeps option labels on one line at text scale 2.0',
    (tester) async {
      tester.view.physicalSize = const Size(1236, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(const MyApp());
      await _scrollTo(tester, 'Stretch');
      await tester.tap(find.text('Stretch'));
      await tester.pump();
      await _pumpFor(tester, const Duration(seconds: 1));

      final labels = find.descendant(
        of: find.descendant(
          of: find.byType(ChoiceChip),
          matching: find.byType(Text),
        ),
        matching: find.byType(RichText),
      );
      expect(labels, findsNWidgets(5));
      for (final label in tester.widgetList<RichText>(labels)) {
        final singleLine = TextPainter(
          text: label.text,
          textScaler: label.textScaler,
          textDirection: TextDirection.ltr,
        )..layout();
        addTearDown(singleLine.dispose);
        expect(
          tester.getSize(find.byWidget(label)).width,
          greaterThanOrEqualTo(singleLine.width - 0.01),
          reason: '"${label.text.toPlainText()}" wraps',
        );
      }
      expect(tester.takeException(), isNull);
    },
  );
}
