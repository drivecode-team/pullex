import 'package:flutter/foundation.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import 'helpers.dart';

const _desktops = TargetPlatformVariant({
  TargetPlatform.macOS,
  TargetPlatform.windows,
  TargetPlatform.linux,
});

void main() {
  group('without a scroll feel in the address', () {
    for (final slug in demos.keys) {
      testWidgets('keys scroll $slug on a desktop', (tester) async {
        await pumpDemo(tester, '/$slug', size: wideWindow);
        await tabUntil(tester, () => hasFocus(tester, iconOf('Refresh')));
        final position = controllerOf(tester).position!;
        expect(position.pixels, 0);

        await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
        await settle(tester);
        final afterPage = position.pixels;
        expect(afterPage, greaterThan(100));

        // What the arrow keys do in a browser. Elsewhere they move the focus.
        Actions.invoke(
          primaryFocus!.context!,
          const ScrollIntent(direction: AxisDirection.up),
        );
        await settle(tester);
        expect(position.pixels, lessThan(afterPage));
        expect(tester.takeException(), isNull);
      }, variant: _desktops);
    }

    testWidgets('keys load more on a desktop', (tester) async {
      await pumpDemo(tester, '/load-more', size: wideWindow);
      await tabUntil(tester, () => hasFocus(tester, iconOf('Refresh')));
      final controller = controllerOf(tester);

      for (var presses = 0;
          presses < 10 && controller.footerStatus != LoadStatus.loading;
          presses++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
      }

      expect(controller.footerStatus, LoadStatus.loading);
      await pumpUntil(
        tester,
        () => controller.footerStatus == LoadStatus.idle,
        reason: 'the demo completes the load',
      );
      await settle(tester);
    }, variant: _desktops);

    for (final (device, feel, name) in const [
      (TargetPlatform.macOS, TargetPlatform.iOS, 'ios'),
      (TargetPlatform.iOS, TargetPlatform.iOS, 'ios'),
      (TargetPlatform.windows, TargetPlatform.android, 'android'),
      (TargetPlatform.linux, TargetPlatform.android, 'android'),
      (TargetPlatform.android, TargetPlatform.android, 'android'),
    ]) {
      testWidgets('the screen has the feel that the controls show', (
        tester,
      ) async {
        await pumpDemo(tester, '/water-drop', size: wideWindow);

        final screen = find.byType(PullexRefresh);
        expect(Theme.of(tester.element(screen)).platform, feel);
        expect(
          tester.widget<ChoiceChip>(option('platform=$name')).selected,
          isTrue,
        );
      }, variant: TargetPlatformVariant.only(device));
    }
  });

  for (final query in const ['', '?platform=ios', '?platform=android']) {
    for (final (layout, window) in const [
      ('compact', compactWindow),
      ('wide', wideWindow),
    ]) {
      testWidgets(
          'only a desktop has a scrollbar at "/water-drop$query" in the '
          '$layout layout', (tester) async {
        await pumpDemo(tester, '/water-drop$query', size: window);

        expect(
          find.descendant(
            of: find.byType(PullexRefresh),
            matching: find.byType(Scrollbar),
          ),
          _desktops.values.contains(debugDefaultTargetPlatformOverride)
              ? findsOneWidget
              : findsNothing,
        );
      }, variant: TargetPlatformVariant.all());
    }
  }

  testWidgets('keys scroll the list from an option inside it', (tester) async {
    await pumpDemo(tester, '/stretch-header', size: wideWindow);
    await tabUntil(tester, () => hasFocus(tester, find.text('none')));

    Actions.invoke(
      primaryFocus!.context!,
      const ScrollIntent(direction: AxisDirection.down),
    );
    await settle(tester);

    expect(controllerOf(tester).position!.pixels, 50);
  });
}
