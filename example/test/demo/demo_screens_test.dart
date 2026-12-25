import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import 'helpers.dart';

void main() {
  group('a mouse drag', () {
    for (final platform in const ['ios', 'android']) {
      for (final slug in demos.keys) {
        testWidgets('refreshes $slug with the $platform scroll feel', (
          tester,
        ) async {
          await pumpDemo(tester, '/$slug?platform=$platform', size: wideWindow);

          final distance = await mousePullUntil(
            tester,
            RefreshStatus.canRefresh,
          );

          // Measured in the full-height frame: 174 to 175 px on iOS and 171
          // to 172 px on Android.
          expect(distance, closeTo(173, 5));
          await expectRefreshCompletes(tester);
        });
      }

      testWidgets('opens the second level with the $platform scroll feel', (
        tester,
      ) async {
        await pumpDemo(
          tester,
          '/two-level?platform=$platform',
          size: wideWindow,
        );

        final distance = await mousePullUntil(
          tester,
          RefreshStatus.canTwoLevel,
        );

        // Measured in the full-height frame: 359 px on iOS, 356 on Android.
        expect(distance, closeTo(358, 5));
        await _expectSecondLevelOpensAndCloses(tester);
      });
    }
  });

  group('the Refresh button', () {
    for (final slug in demos.keys) {
      testWidgets('refreshes $slug for 1.5 seconds', (tester) async {
        await pumpDemo(tester, '/$slug');
        final controller = controllerOf(tester);

        await tester.tap(find.byTooltip('Refresh'));
        await pumpUntil(
          tester,
          () => controller.headerStatus == RefreshStatus.refreshing,
          reason: 'the button starts the refresh',
        );
        final latency = await pumpUntil(
          tester,
          () => controller.headerStatus != RefreshStatus.refreshing,
          reason: 'the demo completes the refresh',
        );
        expect(latency.inMilliseconds, inInclusiveRange(1400, 1600));

        await pumpUntil(
          tester,
          () => controller.headerStatus == RefreshStatus.idle,
          reason: 'the header resets',
        );
        await settle(tester);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('pressed again while refreshing changes nothing', (
      tester,
    ) async {
      await pumpDemo(tester, '/load-more');
      final controller = controllerOf(tester);
      await tester.tap(find.byTooltip('Refresh'));
      await pumpUntil(
        tester,
        () => controller.headerStatus == RefreshStatus.refreshing,
        reason: 'the button starts the refresh',
      );

      await tester.tap(find.byTooltip('Refresh'));
      await expectRefreshCompletes(tester);
      await settle(tester);
      expect(controller.headerStatus, RefreshStatus.idle);
    });

    testWidgets('is reached with Tab and pressed with Enter', (tester) async {
      await pumpDemo(tester, '/base-header', size: wideWindow);
      final icon = find.descendant(
        of: find.byTooltip('Refresh'),
        matching: find.byType(Icon),
      );
      bool isFocused() => Focus.of(tester.element(icon)).hasPrimaryFocus;

      for (var presses = 0; presses < 40 && !isFocused(); presses++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(isFocused(), isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await expectRefreshCompletes(tester);
    });
  });

  testWidgets('"Open second level" opens it without a drag', (tester) async {
    await pumpDemo(tester, '/two-level');

    await tester.tap(find.byTooltip('Open second level'));

    await _expectSecondLevelOpensAndCloses(tester);
  });

  testWidgets('leaving a demo during a refresh is safe', (tester) async {
    await pumpDemo(tester, '/water-drop', size: wideWindow);
    final controller = controllerOf(tester);
    await tester.tap(find.byTooltip('Refresh'));
    await pumpUntil(
      tester,
      () => controller.headerStatus == RefreshStatus.refreshing,
      reason: 'the button starts the refresh',
    );

    await tapAndSettle(tester, demoRow('Custom'));
    await settle(tester);
    await settle(tester);

    expect(screenOf('custom-header'), findsOneWidget);
    expect(controllerOf(tester).headerStatus, RefreshStatus.idle);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _expectSecondLevelOpensAndCloses(WidgetTester tester) async {
  final controller = controllerOf(tester);
  await pumpUntil(
    tester,
    () => controller.headerStatus == RefreshStatus.twoLeveling,
    reason: 'the second level opens',
  );
  await settle(tester);

  await tester.tap(find.text('Back to list'));
  await pumpUntil(
    tester,
    () => controller.headerStatus == RefreshStatus.idle,
    reason: 'the second level closes',
  );
  await settle(tester);
  expect(tester.takeException(), isNull);
}
