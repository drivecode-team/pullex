import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import 'helpers.dart';

void main() {
  group('layout', () {
    testWidgets('at 959 px starts with the gallery', (tester) async {
      await pumpDemo(tester, '/', size: const Size(959, 900));

      for (final (title, _) in demos.values) {
        expect(demoRow(title), findsOneWidget);
      }
      expect(find.byType(PullexRefresh), findsNothing);
      expect(option('theme=dark'), findsNothing);
    });

    testWidgets('at 960 px starts with Base Header beside the controls', (
      tester,
    ) async {
      await pumpDemo(tester, '/', size: const Size(960, 900));

      for (final (title, _) in demos.values) {
        expect(demoRow(title), findsOneWidget);
      }
      expect(screenOf('base-header'), findsOneWidget);
      expect(option('theme=dark'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('at 959 px a demo is as wide as the window', (tester) async {
      await pumpDemo(tester, '/base-header', size: const Size(959, 900));

      expect(tester.getSize(screenOf('base-header')).width, 959);
      expect(option('controls'), findsOneWidget);
      expect(option('theme=dark'), findsNothing);
    });

    for (final (window, screen) in const [
      (Size(960, 1000), Size(390, 844)),
      (Size(1280, 892), Size(390, 844)),
      (Size(1280, 700), Size(390, 652)),
      (Size(1280, 560), Size(390, 512)),
      (Size(1280, 559), Size(390, 559)),
    ]) {
      testWidgets('a window of $window frames a screen of $screen', (
        tester,
      ) async {
        await pumpDemo(tester, '/base-header', size: window);

        expect(tester.getSize(screenOf('base-header')), screen);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('the framed screen sees the frame, not the window', (
      tester,
    ) async {
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
      await pumpDemo(tester, '/base-header', size: wideWindow);

      final media = MediaQuery.of(tester.element(screenOf('base-header')));
      expect(media.size, const Size(390, 844));
      expect(media.padding, EdgeInsets.zero);
    });

    // The tap target guideline skips targets that touch the window edge.
    testWidgets('the bar under a demo has 48 px buttons', (tester) async {
      await pumpDemo(tester, '/two-level', size: const Size(320, 568));

      for (final button in ['controls', 'view-source']) {
        final size = tester.getSize(option(button));
        expect(size.shortestSide, greaterThanOrEqualTo(48), reason: button);
      }
    });

    testWidgets('gallery rows are at least 56 px high', (tester) async {
      await pumpDemo(tester, '/');

      final tops = [
        for (final (title, _) in demos.values)
          tester.getTopLeft(demoRow(title)).dy,
      ];
      for (var row = 1; row < tops.length; row++) {
        expect(tops[row] - tops[row - 1], greaterThanOrEqualTo(56));
      }
    });
  });

  for (final (layout, window) in const [
    ('compact', compactWindow),
    ('wide', wideWindow),
  ]) {
    group('controls in the $layout layout', () {
      // Starts from the opposite of every option, so each tap changes it.
      Future<BuildContext> tapOption(
        WidgetTester tester,
        String parameter, {
        required String from,
      }) async {
        await pumpDemo(tester, '/base-header?$from', size: window);
        if (window == compactWindow) await openControls(tester);
        await tapAndSettle(tester, option(parameter));
        expect(tester.takeException(), isNull);
        return tester.element(screenOf('base-header'));
      }

      for (final (value, opposite) in const [
        (Brightness.dark, 'light'),
        (Brightness.light, 'dark'),
      ]) {
        testWidgets('theme=${value.name} reaches the screen', (tester) async {
          final context = await tapOption(
            tester,
            'theme=${value.name}',
            from: 'theme=$opposite',
          );
          expect(Theme.of(context).brightness, value);
        });
      }

      for (final (value, opposite) in const [
        (TextDirection.rtl, 'ltr'),
        (TextDirection.ltr, 'rtl'),
      ]) {
        testWidgets('dir=${value.name} reaches the screen', (tester) async {
          final context = await tapOption(
            tester,
            'dir=${value.name}',
            from: 'dir=$opposite',
          );
          expect(Directionality.of(context), value);
        });
      }

      for (final (value, opposite) in const [
        ('1', '2'),
        ('1.5', '1'),
        ('2', '1'),
      ]) {
        testWidgets('textScale=$value reaches the screen', (tester) async {
          final context = await tapOption(
            tester,
            'textScale=$value',
            from: 'textScale=$opposite',
          );
          expect(
            MediaQuery.textScalerOf(context).scale(10),
            double.parse(value) * 10,
          );
        });
      }

      for (final (value, platform, opposite) in const [
        ('ios', TargetPlatform.iOS, 'android'),
        ('android', TargetPlatform.android, 'ios'),
      ]) {
        testWidgets('platform=$value reaches the screen', (tester) async {
          final context = await tapOption(
            tester,
            'platform=$value',
            from: 'platform=$opposite',
          );
          expect(Theme.of(context).platform, platform);
        });
      }

      testWidgets('Reset returns the screen to the device settings', (
        tester,
      ) async {
        final context = await tapOption(
          tester,
          'reset',
          from: 'theme=dark&dir=rtl&platform=ios&textScale=2',
        );
        expect(Theme.of(context).brightness, Brightness.light);
        expect(Directionality.of(context), TextDirection.ltr);
        expect(Theme.of(context).platform, TargetPlatform.android);
        expect(MediaQuery.textScalerOf(context).scale(10), 10);
      });
    });
  }

  group('controls', () {
    testWidgets('restart the screen only when the scroll feel changes', (
      tester,
    ) async {
      await pumpDemo(tester, '/base-header?platform=android', size: wideWindow);
      final state = tester.state(screenOf('base-header'));

      for (final parameter in ['theme=dark', 'dir=rtl', 'textScale=2']) {
        await tapAndSettle(tester, option(parameter));
        expect(
          tester.state(screenOf('base-header')),
          same(state),
          reason: '$parameter keeps the screen',
        );
      }

      await tapAndSettle(tester, option('platform=ios'));
      expect(tester.state(screenOf('base-header')), isNot(same(state)));
    });

    testWidgets('change the framed screen, not the page around it', (
      tester,
    ) async {
      await pumpDemo(
        tester,
        '/base-header?dir=rtl&textScale=2',
        size: wideWindow,
      );

      for (final finder in [option('dir=rtl'), demoRow('Water Drop')]) {
        final context = tester.element(finder);
        expect(Directionality.of(context), TextDirection.ltr);
        expect(MediaQuery.textScalerOf(context).scale(10), 10);
      }
    });

    testWidgets('keep the page left-to-right on an Arabic device', (
      tester,
    ) async {
      tester.platformDispatcher.localesTestValue = const [Locale('ar')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      await pumpDemo(tester, '/base-header', size: wideWindow);

      for (final finder in [option('dir=rtl'), demoRow('Water Drop')]) {
        expect(Directionality.of(tester.element(finder)), TextDirection.ltr);
      }
    });

    testWidgets('show the direction and the language of the device', (
      tester,
    ) async {
      await pumpDemo(tester, '/base-header', size: wideWindow);
      tester.platformDispatcher.localesTestValue = const [Locale('ar')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      await settle(tester);

      final context = tester.element(screenOf('base-header'));
      expect(Directionality.of(context), TextDirection.rtl);
      expect(PullexLocalizations.of(context)?.locale, const Locale('ar'));
      expect(tester.widget<ChoiceChip>(option('dir=rtl')).selected, isTrue);
    });

    for (final (layout, window) in const [
      ('compact', compactWindow),
      ('wide', wideWindow),
    ]) {
      testWidgets('stay in an English page in the $layout layout', (
        tester,
      ) async {
        tester.platformDispatcher.localesTestValue = const [Locale('uk')];
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);
        await pumpDemo(tester, '/base-header?dir=rtl', size: window);

        // Each of them, nested ones too, sets the language of the page in the
        // browser.
        final localizations =
            tester.widgetList<Localizations>(find.byType(Localizations));
        expect(
          localizations.map((widget) => widget.locale.languageCode).toSet(),
          {'en'},
        );
        final screen = tester.element(screenOf('base-header'));
        expect(
          PullexLocalizations.of(screen)?.locale,
          const Locale('uk'),
        );
        expect(Directionality.of(screen), TextDirection.rtl);
      });
    }

    testWidgets('announce that the link is copied', (tester) async {
      final semantics = tester.ensureSemantics();
      recordClipboard(tester);
      await pumpDemo(tester, '/base-header', size: wideWindow);

      await tapAndSettle(tester, option('copy-link'));

      expect(
        tester.getSemantics(find.text('Link copied')),
        // `isSemantics`, its replacement, needs a newer Flutter than 3.27.
        // ignore: deprecated_member_use
        containsSemantics(
          label: 'Link copied',
          isButton: true,
          isLiveRegion: true,
        ),
      );
      semantics.dispose();
    });

    for (final (layout, window) in const [
      ('compact', compactWindow),
      ('wide', wideWindow),
    ]) {
      testWidgets('keep Reset beside another button in the $layout layout', (
        tester,
      ) async {
        // The test font is twice as wide as Roboto.
        tester.platformDispatcher.textScaleFactorTestValue = 0.5;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpDemo(tester, '/base-header', size: window);
        if (window == compactWindow) await openControls(tester);

        final neighbor =
            option(window == compactWindow ? 'copy-link' : 'view-source');
        expect(
          tester.getCenter(option('reset')).dy,
          tester.getCenter(neighbor).dy,
        );
      });
    }

    testWidgets('are a choice of one', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpDemo(tester, '/base-header?theme=dark', size: wideWindow);

      for (final (label, isSelected) in const [
        ('Light', false),
        ('Dark', true),
        ('100%', true),
        ('200%', false),
      ]) {
        expect(
          tester.getSemantics(find.text(label)),
          // `isSemantics`, its replacement, needs a newer Flutter than 3.27.
          // ignore: deprecated_member_use
          containsSemantics(
            label: label,
            isInMutuallyExclusiveGroup: true,
            isSelected: isSelected,
            hasTapAction: true,
          ),
        );
      }
      semantics.dispose();
    });

    testWidgets('leave the top of the screen visible above their sheet', (
      tester,
    ) async {
      await pumpDemo(tester, '/base-header', size: const Size(320, 568));
      await openControls(tester);

      expect(
        tester.getSize(find.byType(BottomSheet)).height,
        lessThanOrEqualTo(568 * 0.6),
      );
      await tapAndSettle(tester, option('reset'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('keep both of two changes made in one sheet', (tester) async {
      await pumpDemo(tester, '/base-header?theme=light&dir=ltr');
      await openControls(tester);

      await tapAndSettle(tester, option('theme=dark'));
      await tapAndSettle(tester, option('dir=rtl'));

      final context = tester.element(screenOf('base-header'));
      expect(Theme.of(context).brightness, Brightness.dark);
      expect(Directionality.of(context), TextDirection.rtl);
      expect(
        {
          for (final name in [
            'theme=light',
            'theme=dark',
            'dir=ltr',
            'dir=rtl'
          ])
            name: tester.widget<ChoiceChip>(option(name)).selected,
        },
        {
          'theme=light': false,
          'theme=dark': true,
          'dir=ltr': false,
          'dir=rtl': true,
        },
      );
    });

    testWidgets('close with Escape', (tester) async {
      await pumpDemo(tester, '/base-header');
      await openControls(tester);
      expect(option('theme=dark'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);

      expect(option('theme=dark'), findsNothing);
      expect(screenOf('base-header'), findsOneWidget);
    });

    testWidgets('have no haptics switches in the wide layout', (tester) async {
      await pumpDemo(tester, '/base-header', size: wideWindow);

      expect(option('theme=dark'), findsOneWidget);
      expect(find.text('Refresh haptics'), findsNothing);
      expect(find.text('Load-more haptics'), findsNothing);
    });
  });

  group('haptics', () {
    testWidgets('labels are clear of the outline of the focus', (tester) async {
      await pumpDemo(tester, '/load-more');
      await openControls(tester);

      for (final title in const ['Refresh haptics', 'Load-more haptics']) {
        final row = find.widgetWithText(SwitchListTile, title);
        // The outline takes the first 4 pixels.
        expect(
          tester.getRect(find.text(title)).left - tester.getRect(row).left,
          greaterThanOrEqualTo(8),
        );
      }
    });

    (bool?, bool?) hapticsOf(WidgetTester tester) {
      final configuration =
          RefreshConfiguration.of(tester.element(find.byType(PullexRefresh)));
      return (
        configuration?.enableRefreshVibrate,
        configuration?.enableLoadMoreVibrate,
      );
    }

    for (final (title, expected) in const [
      ('Refresh haptics', (true, false)),
      ('Load-more haptics', (false, true)),
    ]) {
      testWidgets('"$title" switches only its own', (tester) async {
        await pumpDemo(tester, '/load-more');
        expect(hapticsOf(tester), (false, false));

        await openControls(tester);
        await tapAndSettle(tester, find.text(title));

        expect(hapticsOf(tester), expected);
      });
    }

    testWidgets('go back to their defaults with Reset', (tester) async {
      await pumpDemo(tester, '/load-more?theme=dark');
      await openControls(tester);
      await tapAndSettle(tester, find.text('Refresh haptics'));
      await tapAndSettle(tester, find.text('Load-more haptics'));
      expect(hapticsOf(tester), (true, true));

      await tapAndSettle(tester, option('reset'));

      expect(hapticsOf(tester), (false, false));
      final switches =
          tester.widgetList<SwitchListTile>(find.byType(SwitchListTile));
      expect(switches.map((widget) => widget.value), [false, false]);
    });
  });

  group('mouse cursor', () {
    testWidgets('is a hand over the list, which closes while pressed',
        (tester) async {
      await pumpDemo(tester, '/base-header', size: wideWindow);
      final mouse =
          await tester.createGesture(kind: PointerDeviceKind.mouse, pointer: 1);
      addTearDown(mouse.removePointer);
      MouseCursor? cursor() =>
          RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1);

      await mouse.addPointer(
          location: tester.getCenter(find.byType(PullexRefresh)));
      await tester.pump();
      expect(cursor(), SystemMouseCursors.grab);

      await mouse.down(tester.getCenter(find.byType(PullexRefresh)));
      await tester.pump();
      expect(cursor(), SystemMouseCursors.grabbing);

      await mouse.up();
      await tester.pump();
      expect(cursor(), SystemMouseCursors.grab);

      for (final outside in [find.byTooltip('Refresh'), demoRow('Custom')]) {
        await mouse.moveTo(tester.getCenter(outside));
        await tester.pump();
        expect(cursor(), isNot(SystemMouseCursors.grab), reason: '$outside');
      }
    });

    for (final (name, drag) in const [('press', 0.0), ('pull', 100.0)]) {
      testWidgets('survives a $name that ends after the demo changed',
          (tester) async {
        await pumpDemo(tester, '/water-drop', size: wideWindow);
        final mouse = await tester.startGesture(
          tester.getCenter(find.byType(PullexRefresh)),
          kind: PointerDeviceKind.mouse,
        );
        addTearDown(mouse.removePointer);
        await mouse.moveBy(Offset(0, drag));
        await tester.pump();

        await browseTo(tester, '/custom-header');
        await mouse.up();
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(screenOf('custom-header'), findsOneWidget);
      });
    }
  });
}
