import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import 'helpers.dart';

void main() {
  group('200% text', () {
    for (final window in const [Size(320, 568), Size(390, 844)]) {
      final width = window.width.toInt();

      for (final slug in demos.keys) {
        for (final direction in const ['ltr', 'rtl']) {
          testWidgets('$slug fits $width px in $direction', (tester) async {
            await pumpDemo(
              tester,
              '/$slug?dir=$direction&textScale=2',
              size: window,
            );
            expect(screenOf(slug), findsOneWidget);
            expect(tester.takeException(), isNull);

            await mousePullUntil(tester, RefreshStatus.canRefresh);
            await expectRefreshCompletes(tester);
          });
        }
      }

      testWidgets('on the device fits the gallery and the sheet at $width px', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpDemo(tester, '/', size: window);

        final lastRow = demoRow('Custom');
        await tester.scrollUntilVisible(
          lastRow,
          100,
          scrollable: find.byType(Scrollable).first,
        );
        await tapAndSettle(tester, lastRow);
        expect(screenOf('custom-header'), findsOneWidget);

        await openControls(tester);
        await tapAndSettle(tester, option('reset'));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('on the device fits the narrowest wide layout', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpDemo(tester, '/two-level', size: const Size(960, 600));

      expect(screenOf('two-level'), findsOneWidget);
      expect(option('theme=dark'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  for (final brightness in Brightness.values) {
    group('contrast and tap targets in the ${brightness.name} theme', () {
      Future<void> pumpPage(
        WidgetTester tester,
        String location, {
        Size size = compactWindow,
      }) async {
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        await pumpDemo(tester, location, size: size);
      }

      testWidgets('hold in the gallery', (tester) async {
        final semantics = tester.ensureSemantics();
        await pumpPage(tester, '/');
        expect(demoRow('Base Header'), findsOneWidget);
        await _expectGuidelines(tester);
        semantics.dispose();
      });

      for (final slug in demos.keys) {
        testWidgets('hold in $slug', (tester) async {
          final semantics = tester.ensureSemantics();
          await pumpPage(tester, '/$slug');
          expect(option('controls'), findsOneWidget);
          await _expectGuidelines(tester);
          semantics.dispose();
        });
      }

      testWidgets('hold in the controls sheet', (tester) async {
        final semantics = tester.ensureSemantics();
        await pumpPage(tester, '/base-header');
        await openControls(tester);
        await _expectGuidelines(tester);
        semantics.dispose();
      });

      testWidgets('hold in the wide layout', (tester) async {
        final semantics = tester.ensureSemantics();
        await pumpPage(tester, '/base-header', size: wideWindow);
        expect(option('theme=dark'), findsOneWidget);
        await _expectGuidelines(tester);
        semantics.dispose();
      });
    });
  }
}

Future<void> _expectGuidelines(WidgetTester tester) async {
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  // textContrastGuideline finds texts by their semantics label, so it skips
  // the title and the hint of a row, which share one label.
  await expectLater(
    tester,
    meetsGuideline(CustomMinimumContrastGuideline(
      finder: find.byType(Text).hitTestable(),
    )),
  );
}
