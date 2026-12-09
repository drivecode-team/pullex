import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/helpers.dart';
import '../header_cases.dart';

RefreshProgressIndicator progressIndicator(WidgetTester tester) {
  return tester.widget<RefreshProgressIndicator>(
    find.byType(RefreshProgressIndicator, skipOffstage: false),
  );
}

void main() {
  group('MaterialHeader', () {
    group('progress', () {
      testWidgets(
        'MaterialHeader progress follows the pull fraction and is '
        'indeterminate while refreshing',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, header: const MaterialHeader());
          expect(progressIndicator(tester).value, 0);

          final TestGesture gesture = await slowPull(tester, 40, steps: 4);
          final List<double> values = <double>[];
          for (int i = 0; i < 12; i++) {
            final double overscroll = -harness.position.pixels;
            final double? value = progressIndicator(tester).value;
            expect(value, isNotNull);
            expect(
              value,
              moreOrLessEquals((overscroll / 80).clamp(0.0, 1.0),
                  epsilon: 0.01),
              reason: 'overscroll $overscroll',
            );
            values.add(value!);
            await gesture.moveBy(const Offset(0, 15));
            await tester.pump();
          }
          expect(values.first, greaterThan(0));
          expect(values.first, lessThan(1));
          expect(values.last, 1);
          expect(harness.headerStatus, RefreshStatus.canRefresh);

          await release(tester, gesture);
          await pumpUntil(
            tester,
            () => harness.headerStatus == RefreshStatus.refreshing,
            harness: harness,
          );
          await tester.pump();
          expect(progressIndicator(tester).value, isNull);
          await pumpFor(tester, const Duration(seconds: 1));
          expect(progressIndicator(tester).value, isNull);

          await completeRefresh(harness);
          await tester.pump();
          expect(progressIndicator(tester).value, 0);
        },
        variant: bothPlatforms,
      );
    });

    group('semantics label', () {
      testWidgets(
        'MaterialHeader uses the MaterialLocalizations refresh label unless '
        'semanticsLabel is given',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, header: const MaterialHeader());
          expect(
            progressIndicator(tester).semanticsLabel,
            const DefaultMaterialLocalizations().refreshIndicatorSemanticLabel,
          );

          await harness.rebuild(
            header: const MaterialHeader(
              semanticsLabel: 'Reload feed',
              semanticsValue: 'half',
            ),
          );

          expect(progressIndicator(tester).semanticsLabel, 'Reload feed');
          expect(progressIndicator(tester).semanticsValue, 'half');
        },
      );

      testWidgets(
        'WaterDropMaterialHeader uses the same label rules',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const WaterDropMaterialHeader(),
          );
          expect(
            progressIndicator(tester).semanticsLabel,
            const DefaultMaterialLocalizations().refreshIndicatorSemanticLabel,
          );

          await harness.rebuild(
            header: const WaterDropMaterialHeader(semanticsLabel: 'Reload'),
          );

          expect(progressIndicator(tester).semanticsLabel, 'Reload');
        },
      );
    });

    group('text scale', () {
      for (final HeaderCase headerCase in headerCases.where((HeaderCase c) =>
          c.name == 'MaterialHeader' || c.name == 'WaterDropMaterialHeader')) {
        testWidgets(
          'every header and footer renders without overflow at text scale '
          '2.0 ($headerCase)',
          (WidgetTester tester) async {
            final RefreshHarness harness =
                (await headerCase.pump(tester, textScale: 2.0)).harness;

            expect(await refreshCycleErrors(tester, harness), isEmpty);
          },
        );
      }
    });
  });
}
