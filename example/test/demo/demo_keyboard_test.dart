import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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

  for (final theme in const ['light', 'dark']) {
    group('keyboard focus in the $theme theme', () {
      testWidgets('is easy to see on every control of a page', (tester) async {
        for (final slug in const ['base-header', 'stretch-header']) {
          await pumpDemo(tester, '/$slug?theme=$theme', size: wideWindow);
          await _expectVisibleFocus(tester,
              count: slug == 'base-header' ? 24 : 28);
          await tester.pumpWidget(const SizedBox());
        }
      });

      testWidgets('is easy to see in the gallery', (tester) async {
        await pumpDemo(tester, '/?theme=$theme');
        await _expectVisibleFocus(tester, count: 10);
      });

      testWidgets('is easy to see in the controls sheet', (tester) async {
        await pumpDemo(
          tester,
          '/base-header?theme=$theme',
          size: const Size(700, 1400),
        );
        await openControls(tester);
        await _expectVisibleFocus(tester, count: 13);
      });

      testWidgets('is easy to see on the second level', (tester) async {
        await pumpDemo(tester, '/two-level?theme=$theme');
        await tester.tap(find.byTooltip('Open second level'));
        await settle(tester);
        final before = await _capture(tester);
        final label = find.text('Back to list');

        await tabUntil(tester, () => hasFocus(tester, label));
        await settle(tester);

        expect(
          _edgeContrast(tester, before, await _capture(tester)),
          greaterThanOrEqualTo(3),
        );
      });
    });
  }

  for (final kind in const [PointerDeviceKind.mouse, PointerDeviceKind.touch]) {
    testWidgets('keyboard focus is not outlined for a ${kind.name} user', (
      tester,
    ) async {
      await pumpDemo(tester, '/base-header', size: wideWindow);
      final before = await _capture(tester);
      await tabUntil(tester, () => hasFocus(tester, iconOf('Refresh')));
      await settle(tester);
      expect(
        _edgeContrast(tester, before, await _capture(tester)),
        greaterThanOrEqualTo(3),
      );

      await tester.tapAt(const Offset(320, 850), kind: kind);
      await settle(tester);

      expect(hasFocus(tester, iconOf('Refresh')), isTrue);
      expect(
        _edgeContrast(tester, before, await _capture(tester)),
        lessThan(2),
      );
    });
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

  testWidgets('keyboard focus stays inside the list that scrolls it away', (
    tester,
  ) async {
    await pumpDemo(tester, '/stretch-header', size: wideWindow);
    await tabUntil(tester, () => hasFocus(tester, find.text('none')));
    await settle(tester);
    final list = tester.getRect(find.byType(PullexRefresh));
    final appBar =
        Rect.fromLTRB(list.left, list.top - 40, list.right - 60, list.top);
    final before = await _capture(tester);

    final position = controllerOf(tester).position!;
    position.jumpTo(tester.getRect(find.text('none')).center.dy - list.top);
    await settle(tester);

    // The app bar itself changes its color when the list is under it.
    final after = await _capture(tester);
    for (var x = appBar.left + 2; x < appBar.right; x += 1) {
      final point = Offset(x, appBar.bottom - 2);
      expect(
          _contrast(before.colorAt(point), after.colorAt(point)), lessThan(2));
    }
  });
}

/// Moves the focus through [count] controls and expects each of them to change
/// clearly at its edge.
Future<void> _expectVisibleFocus(
  WidgetTester tester, {
  required int count,
}) async {
  final before = await _capture(tester);
  final reached = <FocusNode>{};
  while (reached.length <= 60) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await settle(tester);
    if (!reached.add(primaryFocus!)) break;
    expect(
      _edgeContrast(tester, before, await _capture(tester)),
      greaterThanOrEqualTo(3),
      reason: 'control ${reached.length}: ${primaryFocus!.context!.widget}, '
          '${primaryFocus!.rect}',
    );
  }
  expect(reached, hasLength(count));
}

/// The strongest contrast between the two images within the first pixels
/// below the top edge of the focused control.
double _edgeContrast(WidgetTester tester, _Capture before, _Capture after) {
  final rect = primaryFocus!.rect;
  return [
    for (var y = 0; y < 4; y++)
      _contrast(
        before.colorAt(rect.topCenter + Offset(0, y + 0.5)),
        after.colorAt(rect.topCenter + Offset(0, y + 0.5)),
      ),
  ].reduce(math.max);
}

double _contrast(Color a, Color b) {
  final (first, second) = (a.computeLuminance(), b.computeLuminance());
  return (math.max(first, second) + 0.05) / (math.min(first, second) + 0.05);
}

class _Capture {
  _Capture(this.pixels, this.width);

  final ByteData pixels;
  final int width;

  Color colorAt(Offset position) {
    final offset = (position.dy.floor() * width + position.dx.floor()) * 4;
    return Color.fromARGB(
      255,
      pixels.getUint8(offset),
      pixels.getUint8(offset + 1),
      pixels.getUint8(offset + 2),
    );
  }
}

Future<_Capture> _capture(WidgetTester tester) async {
  final view = tester.binding.renderViews.single;
  final layer = view.debugLayer! as OffsetLayer;
  final capture = await tester.runAsync(() async {
    final image = await layer.toImage(view.paintBounds);
    final pixels = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final width = image.width;
    image.dispose();
    return _Capture(pixels!, width);
  });
  return capture!;
}
