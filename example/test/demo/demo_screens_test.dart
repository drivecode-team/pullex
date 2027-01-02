import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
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
      await tabUntil(tester, () => hasFocus(tester, iconOf('Refresh')));

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await expectRefreshCompletes(tester);
    });
  });

  testWidgets('"Open second level" opens it without a drag', (tester) async {
    await pumpDemo(tester, '/two-level');

    await tester.tap(find.byTooltip('Open second level'));

    await _expectSecondLevelOpensAndCloses(tester);
  });

  for (final direction in const ['ltr', 'rtl']) {
    testWidgets('the second level centers a title of two lines in $direction', (
      tester,
    ) async {
      await pumpDemo(
        tester,
        '/two-level?dir=$direction&textScale=2',
        size: const Size(320, 568),
      );
      await tester.tap(find.byTooltip('Open second level'));
      await settle(tester);

      final paragraph = tester.renderObject<RenderParagraph>(
        find.textContaining('Second Level View'),
      );
      final lines = paragraph
          .getBoxesForSelection(
            const TextSelection(baseOffset: 0, extentOffset: 'Second'.length),
          )
          .map((box) => box.toRect());
      final title = tester.getRect(find.textContaining('Second Level View'));
      expect(title.left, greaterThanOrEqualTo(16));
      expect(title.right, lessThanOrEqualTo(320 - 16));
      expect(paragraph.textAlign, TextAlign.center);
      expect(lines.first.left, greaterThan(0));

      await tester.tap(find.text('Back to list'));
      await settle(tester);
    });
  }

  group('Material', () {
    for (final type in const ['classic', 'waterDrop']) {
      testWidgets('keeps the selector clear of the $type spinner', (
        tester,
      ) async {
        await pumpDemo(tester, '/material-header');
        await tapAndSettle(tester, find.text(type));

        await tester.tap(find.byTooltip('Refresh'));
        await pumpUntil(
          tester,
          () => controllerOf(tester).headerStatus == RefreshStatus.refreshing,
          reason: 'the button starts the refresh',
        );

        final selector = tester.getRect(find.text(type));
        final list = tester.getRect(find.byType(PullexRefresh));
        expect(selector.bottom, lessThanOrEqualTo(list.top));
        await expectRefreshCompletes(tester);
      });
    }
  });

  group('Stretch', () {
    for (final (width, textScale) in const [(320.0, '1'), (390.0, '2')]) {
      testWidgets('shows every option at $width px and text scale $textScale', (
        tester,
      ) async {
        await pumpDemo(
          tester,
          '/stretch-header?textScale=$textScale',
          size: Size(width, 844),
        );

        for (final name in const [
          'none',
          'rectSpread',
          'scaleToCenter',
          'radial',
          'progress',
        ]) {
          final label = tester.getRect(find.text(name));
          expect(label.left, greaterThanOrEqualTo(8), reason: name);
          expect(label.right, lessThanOrEqualTo(width - 8), reason: name);
        }
      });
    }

    testWidgets('keeps a gap between the lines of options at 200% text', (
      tester,
    ) async {
      await pumpDemo(
        tester,
        '/stretch-header?textScale=2',
        size: const Size(320, 844),
      );

      Rect chip(String name) =>
          tester.getRect(find.widgetWithText(ChoiceChip, name));
      expect(
        chip('scaleToCenter').top - chip('rectSpread').bottom,
        greaterThanOrEqualTo(4),
      );
    });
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
