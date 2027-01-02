import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';
import 'package:pullex_example/demo/focus_ring.dart';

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

  group('a quick click, which the web engine sends without a pointer event,',
      () {
    testWidgets('leaves no outline on a new page', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpDemo(tester, '/base-header?dir=ltr', size: wideWindow);
      final before = await _capture(tester);

      await _quickClick(tester, find.text('Left to right'));

      expect(hasFocus(tester, find.text('Left to right')), isTrue);
      expect(
        _edgeContrast(tester, before, await _capture(tester)),
        lessThan(2),
      );
      semantics.dispose();
    });

    for (final (target, label) in const [
      ('the focused control', 'Left to right'),
      ('another control', '100%'),
    ]) {
      testWidgets('on $target takes the outline away', (tester) async {
        final semantics = tester.ensureSemantics();
        await pumpDemo(
          tester,
          '/base-header?dir=ltr&textScale=1',
          size: wideWindow,
        );
        final before = await _capture(tester);
        await tabUntil(
          tester,
          () => hasFocus(tester, find.text('Left to right')),
        );
        await settle(tester);
        expect(
          _edgeContrast(tester, before, await _capture(tester)),
          greaterThanOrEqualTo(3),
        );

        await _quickClick(tester, find.text(label));

        expect(hasFocus(tester, find.text(label)), isTrue);
        expect(
          _edgeContrast(tester, before, await _capture(tester)),
          lessThan(2),
        );
        semantics.dispose();
      });
    }

    testWidgets('is followed by an outline only for keys that use the focus', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpDemo(tester, '/base-header?dir=ltr', size: wideWindow);
      final before = await _capture(tester);
      await _quickClick(tester, find.text('Left to right'));

      Future<double> contrastAfter(List<LogicalKeyboardKey> keys) async {
        for (final key in keys) {
          await tester.sendKeyDownEvent(key);
        }
        for (final key in keys.reversed) {
          await tester.sendKeyUpEvent(key);
        }
        await settle(tester);
        return _edgeContrast(tester, before, await _capture(tester));
      }

      for (final keys in const [
        [LogicalKeyboardKey.shiftLeft],
        [LogicalKeyboardKey.metaLeft],
        [LogicalKeyboardKey.metaLeft, LogicalKeyboardKey.keyC],
        [LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.keyC],
        [LogicalKeyboardKey.altLeft, LogicalKeyboardKey.arrowLeft],
        [LogicalKeyboardKey.keyA],
      ]) {
        expect(await contrastAfter(keys), lessThan(2), reason: '$keys');
      }
      expect(
        await contrastAfter(
          const [LogicalKeyboardKey.shiftLeft, LogicalKeyboardKey.tab],
        ),
        greaterThanOrEqualTo(3),
      );
      semantics.dispose();
    });
  });

  testWidgets('a quick click after a key does not flash the outline', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpDemo(tester, '/base-header?dir=ltr', size: wideWindow);
    final before = await _capture(tester);
    await tabUntil(tester, () => hasFocus(tester, iconOf('Refresh')));

    // The press moves the focus, and the tap follows with the release.
    _sendAction(tester, SemanticsAction.focus, find.text('Left to right'));
    for (var frame = 0; frame < 5; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(hasFocus(tester, find.text('Left to right')), isTrue);
      expect(
        _edgeContrast(tester, before, await _capture(tester)),
        lessThan(2),
      );
    }
    await settle(tester);
    semantics.dispose();
  });

  testWidgets(
      'keyboard focus is still outlined after a visit to another window',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpDemo(tester, '/base-header?dir=ltr', size: wideWindow);
    final before = await _capture(tester);
    await tabUntil(tester, () => hasFocus(tester, find.text('Left to right')));
    await settle(tester);

    // What the web engine sends when the window loses and gets the focus.
    FocusManager.instance.rootScope.requestScopeFocus();
    await settle(tester);
    _sendAction(tester, SemanticsAction.focus, find.text('Left to right'));
    await settle(tester);

    expect(hasFocus(tester, find.text('Left to right')), isTrue);
    expect(
      _edgeContrast(tester, before, await _capture(tester)),
      greaterThanOrEqualTo(3),
    );
    semantics.dispose();
  });

  group('a focused control that is scrolled far away', () {
    testWidgets('has no outline and causes no frames', (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => FocusRing(child: child!),
          home: Scaffold(
            body: ListView.builder(
              controller: controller,
              itemExtent: 56,
              itemCount: 100,
              itemBuilder: (context, index) => index == 0
                  ? TextButton(onPressed: () {}, child: const Text('Button'))
                  : Text('Item $index'),
            ),
          ),
        ),
      );
      final button = find.text('Button', skipOffstage: false);
      await tabUntil(tester, () => hasFocus(tester, button));
      await tester.pumpAndSettle();

      controller.jumpTo(3000);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(hasFocus(tester, button), isTrue);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('does not break the Stretch demo', (tester) async {
      await pumpDemo(tester, '/stretch-header', size: wideWindow);
      final before = await _capture(tester);
      await tabUntil(tester, () => hasFocus(tester, find.text('none')));

      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await settle(tester);
      expect(tester.takeException(), isNull);

      controllerOf(tester).position!.jumpTo(0);
      await settle(tester);
      expect(
        _edgeContrast(tester, before, await _capture(tester)),
        greaterThanOrEqualTo(3),
      );
    });
  });

  testWidgets('keyboard focus is outlined again after Escape closes the sheet',
      (tester) async {
    await pumpDemo(tester, '/base-header');
    final before = await _capture(tester);
    await tabUntil(tester, () => hasFocus(tester, iconOf('Controls')));

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester);
    expect(option('theme=dark'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);

    expect(hasFocus(tester, iconOf('Controls')), isTrue);
    expect(
      _edgeContrast(tester, before, await _capture(tester)),
      greaterThanOrEqualTo(3),
    );
  });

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

/// Clicks as Chrome does with semantics on: the web engine holds back a press
/// that is shorter than 200 ms and sends these two actions instead.
Future<void> _quickClick(WidgetTester tester, Finder finder) async {
  for (final type in const [SemanticsAction.focus, SemanticsAction.tap]) {
    _sendAction(tester, type, finder);
    await tester.pump(const Duration(milliseconds: 100));
  }
  await settle(tester);
}

/// Sends an action from the platform, as the web engine does.
void _sendAction(WidgetTester tester, SemanticsAction type, Finder finder) =>
    tester.platformDispatcher.onSemanticsActionEvent!(
      SemanticsActionEvent(
        type: type,
        viewId: tester.view.viewId,
        nodeId: tester.getSemantics(finder).id,
      ),
    );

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
