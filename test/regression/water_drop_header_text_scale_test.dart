import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// WaterDropHeader lays out its completed and failed rows as an icon, a gap
// and a single-line text. At text scale 2.0 on a 360 px wide phone the text
// alone is wider than the screen in the test font, so the text is scaled
// down to fit. It must stay readable to screen readers and must never end up
// smaller than it is at text scale 1.0.

const Size narrowPhone = Size(360, 800);

const double largeTextScale = 2;

Future<void> pullAndEnd(
  WidgetTester tester,
  RefreshHarness harness, {
  required bool failed,
}) async {
  await pull(tester, kPullToRefresh);
  await pumpUntil(
    tester,
    () => harness.headerStatus == RefreshStatus.refreshing,
    reason: 'the pull did not start a refresh',
    harness: harness,
  );
  if (failed) {
    harness.controller.refreshFailed();
  } else {
    harness.controller.refreshCompleted();
  }
  await tester.pump();
  await tester.pump(kFrame);
}

// The painted height of the status text, including the scale-down applied to
// fit the row.
Future<double> statusTextHeight(
  WidgetTester tester, {
  required String text,
  required bool failed,
  required double textScale,
}) async {
  final RefreshHarness harness = await pumpRefresher(
    tester,
    header: const WaterDropHeader(),
    locale: const Locale('en'),
    textScale: textScale,
    surfaceSize: narrowPhone,
  );
  await pullAndEnd(tester, harness, failed: failed);
  final double height =
      tester.getRect(find.text(text, skipOffstage: false)).height;
  await pumpUntil(
    tester,
    () => harness.headerStatus == RefreshStatus.idle,
    reason: 'the header did not return to idle',
    harness: harness,
  );
  // The next measurement must mount a new PullexRefresh.
  await tester.pumpWidget(const SizedBox());
  return height;
}

void main() {
  group('WaterDropHeader at text scale 2.0 on a 360 px wide surface', () {
    final Map<Locale, List<String>> textsByLocale = <Locale, List<String>>{
      const Locale('en'): <String>['Refresh completed', 'Refresh failed'],
      const Locale('de'): <String>[
        'Aktualisierung fertig',
        'Aktualisierung fehlgeschlagen',
      ],
    };
    for (final Locale locale in textsByLocale.keys) {
      for (final bool failed in <bool>[false, true]) {
        final String rowName = failed ? 'failed' : 'completed';
        final String expectedText = textsByLocale[locale]![failed ? 1 : 0];
        testWidgets(
          'the $rowName row does not overflow in locale '
          '${locale.languageCode}',
          (WidgetTester tester) async {
            final SemanticsHandle semantics = tester.ensureSemantics();
            try {
              final RefreshHarness harness = await pumpRefresher(
                tester,
                header: const WaterDropHeader(),
                locale: locale,
                textScale: largeTextScale,
                surfaceSize: narrowPhone,
              );

              await pullAndEnd(tester, harness, failed: failed);

              expect(
                harness.headerStatus,
                failed ? RefreshStatus.failed : RefreshStatus.completed,
                reason: harness.describe(),
              );
              expect(
                  find.text(expectedText, skipOffstage: false), findsOneWidget);
              expect(tester.takeException(), isNull);
              expect(
                find.descendant(
                  of: findHeader(),
                  matching: find.bySemanticsLabel(expectedText),
                ),
                findsOneWidget,
              );

              await pumpUntil(
                tester,
                () => harness.headerStatus == RefreshStatus.idle,
                reason: 'the header did not return to idle',
                harness: harness,
              );
            } finally {
              semantics.dispose();
            }
          },
          variant: bothPlatforms,
        );
      }
    }

    final Map<bool, String> englishTexts = <bool, String>{
      false: 'Refresh completed',
      true: 'Refresh failed',
    };
    englishTexts.forEach((bool failed, String text) {
      final String rowName = failed ? 'failed' : 'completed';
      testWidgets(
        'the $rowName row text in locale en is at least as tall as at text '
        'scale 1.0',
        (WidgetTester tester) async {
          final double regular = await statusTextHeight(
            tester,
            text: text,
            failed: failed,
            textScale: 1,
          );
          final double large = await statusTextHeight(
            tester,
            text: text,
            failed: failed,
            textScale: largeTextScale,
          );

          expect(large, greaterThanOrEqualTo(regular),
              reason: 'the text is $large px tall at text scale '
                  '$largeTextScale and $regular px at 1.0');
        },
        variant: bothPlatforms,
      );
    });
  });
}
