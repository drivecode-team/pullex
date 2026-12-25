import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';
import 'package:pullex_example/demo/demo_catalog.dart';

import 'helpers.dart';

const _missingDemo = "That demo doesn't exist.";

void main() {
  group('deep link', () {
    for (final (layout, window) in const [
      ('compact', compactWindow),
      ('wide', wideWindow),
    ]) {
      for (final slug in demos.keys) {
        testWidgets('/$slug opens its screen in the $layout layout', (
          tester,
        ) async {
          await pumpDemo(tester, '/$slug', size: window);

          expect(screenOf(slug), findsOneWidget);
          expect(
            find.widgetWithText(AppBar, demos[slug]!.$1),
            findsOneWidget,
          );
          expect(find.byType(PullexRefresh), findsOneWidget);
          expect(find.text(_missingDemo), findsNothing);
          expect(tester.takeException(), isNull);
        });
      }

      testWidgets('an unknown slug says so in the $layout layout', (
        tester,
      ) async {
        await pumpDemo(tester, '/no-such-demo', size: window);

        expect(find.text(_missingDemo), findsOneWidget);
        expect(demoRow('Base Header'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    // `Uri.parse` throws for these.
    for (final location in const ['//[x', ':two-level']) {
      testWidgets('$location, which is no address, opens the gallery',
          (tester) async {
        await pumpDemo(tester, location);

        expect(tester.takeException(), isNull);
        expect(demoRow('Base Header'), findsOneWidget);
        expect(find.byType(PullexRefresh), findsNothing);

        await tapAndSettle(tester, demoRow('Water Drop'));
        expect(screenOf('water-drop'), findsOneWidget);
      });
    }

    testWidgets('applies its settings to the screen', (tester) async {
      await pumpDemo(
        tester,
        '/water-drop?theme=dark&dir=rtl&platform=ios&textScale=2',
      );

      final context = tester.element(screenOf('water-drop'));
      expect(Theme.of(context).brightness, Brightness.dark);
      expect(Directionality.of(context), TextDirection.rtl);
      expect(Theme.of(context).platform, TargetPlatform.iOS);
      expect(MediaQuery.textScalerOf(context).scale(10), 20);
    });

    testWidgets('without settings follows the device', (tester) async {
      tester.platformDispatcher
        ..platformBrightnessTestValue = Brightness.dark
        ..textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await pumpDemo(tester, '/water-drop');

      final context = tester.element(screenOf('water-drop'));
      expect(Theme.of(context).brightness, Brightness.dark);
      expect(MediaQuery.textScalerOf(context).scale(10), closeTo(13, 0.01));
      expect(Directionality.of(context), TextDirection.ltr);
    });

    testWidgets('with a text size between the options shows the controls', (
      tester,
    ) async {
      await pumpDemo(tester, '/water-drop?textScale=1.3', size: wideWindow);

      expect(option('textScale=1.5'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('reaches an app that is already open', (tester) async {
      await pumpDemo(tester, '/water-drop?theme=dark');

      await browseTo(tester, '/stretch-header?dir=rtl');
      expect(screenOf('water-drop'), findsNothing);
      final context = tester.element(screenOf('stretch-header'));
      expect(Directionality.of(context), TextDirection.rtl);
      expect(Theme.of(context).brightness, Brightness.light);

      await browseTo(tester, '/');
      expect(find.byType(PullexRefresh), findsNothing);
      expect(demoRow('Base Header'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('is not undone by a controls sheet that is still open',
        (tester) async {
      await pumpDemo(tester, '/water-drop');
      await openControls(tester);
      final history = recordHistory(tester);

      await browseTo(tester, '/custom-header?theme=dark');
      // The sheet may close or go on with the new demo.
      if (option('dir=rtl').evaluate().isNotEmpty) {
        await tapAndSettle(tester, option('dir=rtl'));
        expect(
            history.last.uri.queryParameters, {'theme': 'dark', 'dir': 'rtl'});
      }

      expect(history.map((report) => report.uri.path),
          isNot(contains('/water-drop')));
      expect(screenOf('water-drop'), findsNothing);
      final context = tester.element(screenOf('custom-header'));
      expect(Theme.of(context).brightness, Brightness.dark);
    });
  });

  group('browser history', () {
    for (final (layout, window, start) in const [
      ('compact', compactWindow, '/'),
      ('wide', wideWindow, '/base-header'),
    ]) {
      testWidgets('gains an entry when a demo opens in the $layout layout', (
        tester,
      ) async {
        await pumpDemo(tester, start, size: window);
        final history = recordHistory(tester);

        await tapAndSettle(tester, demoRow('Water Drop'));

        expect(screenOf('water-drop'), findsOneWidget);
        expect(
          history.where((report) => !report.replace).map((r) => r.uri.path),
          ['/water-drop'],
        );
      });
    }

    for (final (name, goBack)
        in <(String, Future<void> Function(WidgetTester))>[
      ('the app bar', (tester) => tester.pageBack()),
      ('the system', (tester) => tester.binding.handlePopRoute()),
    ]) {
      testWidgets('returns to the gallery with Back of $name', (tester) async {
        await pumpDemo(tester, '/');
        final history = recordHistory(tester);
        await tapAndSettle(tester, demoRow('Water Drop'));

        await goBack(tester);
        await settle(tester);

        expect(find.byType(PullexRefresh), findsNothing);
        expect(demoRow('Water Drop'), findsOneWidget);
        expect(history.last.uri.toString(), '/');

        await tapAndSettle(tester, demoRow('Water Drop'));

        expect(screenOf('water-drop'), findsOneWidget);
        expect(history.last.uri.toString(), '/water-drop');
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('keeps the demo tapped while Back is still moving',
        (tester) async {
      await pumpDemo(tester, '/water-drop');
      final history = recordHistory(tester);

      await tester.pageBack();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(demoRow('Stretch'));
      await settle(tester);

      expect(screenOf('stretch-header'), findsOneWidget);
      expect(history.last.uri.toString(), '/stretch-header');
      expect(tester.takeException(), isNull);
    });

    testWidgets('gains no entry when the app drops an unknown key',
        (tester) async {
      final history = recordHistory(tester);
      await pumpDemo(tester, '/water-drop?lang=uk');
      await browseTo(tester, '/custom-header?lang=uk');

      expect(screenOf('custom-header'), findsOneWidget);
      expect(history.last.uri.toString(), '/custom-header');
      expect(history.every((report) => report.replace), isTrue);
    });

    testWidgets('gains no entry when a control changes', (tester) async {
      await pumpDemo(tester, '/water-drop', size: wideWindow);
      final history = recordHistory(tester);

      final expected = <String, String>{};
      for (final parameter in const [
        'theme=dark',
        'dir=rtl',
        'platform=ios',
        'textScale=2',
      ]) {
        final [key, value] = parameter.split('=');
        expected[key] = value;
        await tapAndSettle(tester, option(parameter));
        expect(history, isNotEmpty, reason: '$parameter updates the URL');
        expect(history.last.uri.path, '/water-drop');
        expect(history.last.uri.queryParameters, expected);
      }

      await tapAndSettle(tester, option('reset'));
      expect(history.last.uri.toString(), '/water-drop');
      expect(history.every((report) => report.replace), isTrue);
    });
  });

  group('"Copy link"', () {
    for (final (location, link) in const [
      ('/water-drop?theme=dark', '#/water-drop?theme=dark'),
      // The start page names its demo, because a phone opens `#/` in the
      // gallery.
      ('/', '#/base-header'),
    ]) {
      testWidgets('on $location copies $link', (tester) async {
        final copied = recordClipboard(tester);
        await pumpDemo(tester, location, size: wideWindow);

        await tapAndSettle(tester, option('copy-link'));

        expect(copied, ['https://drivecode-team.github.io/pullex/$link']);
      });
    }
  });

  group('"View source"', () {
    // Tests run the build that cannot open links and offers them to copy.
    Future<void> expectOffersSource(WidgetTester tester, String slug) async {
      final copied = recordClipboard(tester);
      final path = findDemo(slug)!.sourcePath;
      final url = 'https://github.com/drivecode-team/pullex/blob/main/$path';

      await tapAndSettle(tester, option('view-source'));
      expect(find.text(url), findsOneWidget);

      await tapAndSettle(tester, find.text('Copy'));
      expect(copied, [url]);
    }

    for (final slug in demos.keys) {
      testWidgets('offers the file of $slug', (tester) async {
        await pumpDemo(tester, '/$slug');
        await expectOffersSource(tester, slug);
      });
    }

    testWidgets('offers the file of the demo in the wide layout',
        (tester) async {
      await pumpDemo(tester, '/water-drop', size: wideWindow);
      await expectOffersSource(tester, 'water-drop');
    });
  });
}
