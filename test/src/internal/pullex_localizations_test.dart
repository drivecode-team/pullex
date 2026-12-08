import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/helpers.dart';
import '../../helpers/indicator_visuals.dart' show kStatusFadeSettle;

const List<String> _documentedCodes = <String>[
  'en',
  'zh',
  'fr',
  'uk',
  'it',
  'ja',
  'de',
  'es',
  'nl',
  'sv',
  'pt',
  'ko',
];

// The idle refresh text per language, to tell the tables apart.
const Map<String, String> _idleRefreshTexts = <String, String>{
  'en': 'Pull down to refresh',
  'zh': '下拉刷新',
  'fr': 'Tirez pour rafraîchir',
  'uk': 'Потягніть вниз, щоб оновити',
  'it': 'Tira giù per aggiornare',
  'ja': '下方スワイプでデータを更新',
  'de': 'Ziehen für Aktualisierung',
  'es': 'Tire hacia abajo para refrescar',
  'nl': 'Trek omlaag om te vernieuwen',
  'sv': 'Dra ner för att uppdatera',
  'pt': 'Puxe para baixo para atualizar',
  'ko': '아래로 당겨서 새로 고침',
};

// Strings corrected after review against the English meanings, per language
// and key. Each one was a mistranslation, so they are pinned individually.
const Map<String, Map<String, String>> _correctedTexts =
    <String, Map<String, String>>{
  'ko': <String, String>{
    'canRefreshText': '놓아서 새로 고침',
    'canLoadingText': '놓아서 불러오기',
    'canTwoLevelText': '놓아서 두 번째 레벨로 이동',
  },
  'fr': <String, String>{
    'canTwoLevelText': 'Relâchez pour accéder au second niveau',
  },
  'it': <String, String>{
    'canTwoLevelText': 'Rilascia per accedere al secondo livello',
  },
  'ja': <String, String>{
    'noMoreText': 'これ以上データはありません',
  },
  'de': <String, String>{
    'idleLoadingText': 'Hochziehen, um mehr zu laden',
    'noMoreText': 'Keine weiteren Daten',
  },
  'nl': <String, String>{
    'canTwoLevelText': 'Laat los om naar de tweede verdieping te gaan',
  },
};

Map<String, String?> _strings(RefreshString s) => <String, String?>{
      'idleRefreshText': s.idleRefreshText,
      'canRefreshText': s.canRefreshText,
      'refreshingText': s.refreshingText,
      'refreshCompleteText': s.refreshCompleteText,
      'refreshFailedText': s.refreshFailedText,
      'canTwoLevelText': s.canTwoLevelText,
      'idleLoadingText': s.idleLoadingText,
      'canLoadingText': s.canLoadingText,
      'loadingText': s.loadingText,
      'loadFailedText': s.loadFailedText,
      'noMoreText': s.noMoreText,
    };

// Switches the refresher's subtree to Arabic, which pullex does not support.
// The app locale stays English, because an unsupported app locale makes
// WidgetsApp report a missing-delegate warning in debug builds.
Widget _arabicSubtree(Widget child) {
  return Builder(
    builder: (BuildContext context) => Localizations.override(
      context: context,
      locale: const Locale('ar'),
      child: child,
    ),
  );
}

void main() {
  group('RefreshLocalizationsDelegate', () {
    const RefreshLocalizationsDelegate delegate = PullexLocalizations.delegate;

    group('isSupported', () {
      test('the delegate supports exactly the 12 documented language codes',
          () {
        for (final String code in _documentedCodes) {
          expect(delegate.isSupported(Locale(code)), isTrue, reason: code);
        }
        for (final String code in <String>[
          'ar',
          'he',
          'pl',
          'ru',
          'tr',
          'hi',
          'EN',
        ]) {
          expect(delegate.isSupported(Locale(code)), isFalse, reason: code);
        }
        expect(
          PullexLocalizations(const Locale('en')).values.keys,
          unorderedEquals(_documentedCodes),
          reason: 'the string tables cover the same languages',
        );
      });

      test('region variants such as zh_TW and pt_BR use their language strings',
          () {
        for (final Locale locale in const <Locale>[
          Locale('zh', 'TW'),
          Locale('zh', 'CN'),
          Locale('pt', 'BR'),
          Locale('pt', 'PT'),
          Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
        ]) {
          expect(delegate.isSupported(locale), isTrue, reason: '$locale');
          expect(
            PullexLocalizations(locale).currentLocalization!.idleRefreshText,
            _idleRefreshTexts[locale.languageCode],
            reason: '$locale',
          );
        }
      });
    });

    group('load', () {
      test('the delegate loads synchronously and never reloads', () {
        final Future<PullexLocalizations> future =
            delegate.load(const Locale('uk'));

        expect(future, isA<SynchronousFuture<PullexLocalizations>>());
        PullexLocalizations? loaded;
        future.then((PullexLocalizations value) => loaded = value);
        expect(loaded, isNotNull, reason: 'the value is available at once');
        expect(loaded!.locale, const Locale('uk'));
        expect(loaded!.currentLocalization, isA<UkRefreshString>());

        expect(delegate.shouldReload(delegate), isFalse);
        expect(
          delegate.shouldReload(const RefreshLocalizationsDelegate()),
          isFalse,
        );
      });
    });
  });

  group('PullexLocalizations', () {
    group('currentLocalization', () {
      test('each supported language provides all 11 strings, none empty', () {
        final Map<String, String?> english = _strings(
            PullexLocalizations(const Locale('en')).currentLocalization!);
        for (final String code in _documentedCodes) {
          final RefreshString? localization =
              PullexLocalizations(Locale(code)).currentLocalization;
          expect(localization, isNotNull, reason: code);
          final Map<String, String?> strings = _strings(localization!);
          expect(strings, hasLength(11), reason: code);
          for (final String key in strings.keys) {
            final String? value = strings[key];
            expect(value, isNotNull, reason: '$code.$key');
            expect(value!.trim(), isNotEmpty, reason: '$code.$key');
          }
          expect(strings['idleRefreshText'], _idleRefreshTexts[code],
              reason: '$code uses its own table');
          if (code != 'en') {
            expect(
                strings['idleRefreshText'], isNot(english['idleRefreshText']),
                reason: '$code is translated');
          }
        }
      });

      test('corrected strings carry the meaning of their English key', () {
        for (final String code in _correctedTexts.keys) {
          final Map<String, String?> strings =
              _strings(PullexLocalizations(Locale(code)).currentLocalization!);
          final Map<String, String> expected = _correctedTexts[code]!;
          for (final String key in expected.keys) {
            expect(strings[key], expected[key], reason: '$code.$key');
          }
        }
      });

      test('Korean release texts say release, not pull', () {
        final Map<String, String?> korean = _strings(
            PullexLocalizations(const Locale('ko')).currentLocalization!);
        for (final String key in <String>[
          'canRefreshText',
          'canLoadingText',
          'canTwoLevelText',
        ]) {
          expect(korean[key], startsWith('놓아서'), reason: key);
          expect(korean[key], isNot(contains('당겨서')), reason: key);
        }
      });

      test('no language leaves the second floor untranslated', () {
        for (final String code
            in _documentedCodes.where((String c) => c != 'en')) {
          final String? text = PullexLocalizations(Locale(code))
              .currentLocalization!
              .canTwoLevelText;
          expect(text!.toLowerCase(), isNot(contains('floor')), reason: code);
        }
      });

      test('an unsupported language code returns the English strings', () {
        final RefreshString? localization =
            PullexLocalizations(const Locale('ar')).currentLocalization;

        expect(localization, isA<EnRefreshString>());
      });
    });

    group('of', () {
      testWidgets('returns null without the delegate',
          (WidgetTester tester) async {
        PullexLocalizations? found;
        await tester.pumpWidget(Localizations(
          locale: const Locale('en'),
          delegates: const <LocalizationsDelegate<Object?>>[
            DefaultWidgetsLocalizations.delegate,
          ],
          child: Builder(builder: (BuildContext context) {
            found = PullexLocalizations.of(context);
            return const SizedBox.shrink();
          }),
        ));

        expect(found, isNull);
      });

      testWidgets('returns the loaded localizations for the ambient locale',
          (WidgetTester tester) async {
        PullexLocalizations? found;
        await tester.pumpWidget(Localizations(
          locale: const Locale('de'),
          delegates: const <LocalizationsDelegate<Object?>>[
            DefaultWidgetsLocalizations.delegate,
            PullexLocalizations.delegate,
          ],
          child: Builder(builder: (BuildContext context) {
            found = PullexLocalizations.of(context);
            return const SizedBox.shrink();
          }),
        ));

        expect(found, isNotNull);
        expect(found!.locale, const Locale('de'));
        expect(found!.currentLocalization, isA<DeRefreshString>());
      });
    });
  });

  group('localized indicators', () {
    testWidgets(
      'an unsupported locale falls back to English in BaseHeader, BaseFooter '
      'and WaterDropHeader',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          footer: const BaseFooter(),
          enablePullUp: true,
          configuration: _arabicSubtree,
        );
        expect(
          PullexLocalizations.of(tester.element(findHeader().first)),
          isNull,
          reason: 'the delegate must not load for an unsupported locale',
        );
        expect(headerText(tester), 'Pull down to refresh');
        expect(footerText(tester), 'Pull up to load more');
        await harness.unmount();

        final RefreshHarness waterDrop = await pumpRefresher(
          tester,
          header: const WaterDropHeader(),
          configuration: _arabicSubtree,
        );
        waterDrop.controller.requestRefresh(needMove: false);
        await tester.pump();
        expect(waterDrop.headerStatus, RefreshStatus.refreshing);
        waterDrop.controller.refreshCompleted();
        await tester.pump();
        expect(headerText(tester), 'Refresh completed');
        await completeRefresh(waterDrop);

        waterDrop.controller.requestRefresh(needMove: false);
        await tester.pump();
        waterDrop.controller.refreshFailed();
        await tester.pump();
        expect(headerText(tester), 'Refresh failed');
        await completeRefresh(waterDrop, failed: true);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'without the pullex delegate BaseHeader and BaseFooter fall back to '
      'English',
      (WidgetTester tester) async {
        await pumpRefresher(
          tester,
          header: const BaseHeader(),
          footer: const BaseFooter(),
          enablePullUp: true,
          locale: const Locale('uk'),
          pullexLocalizations: false,
        );

        expect(headerText(tester), 'Pull down to refresh');
        expect(footerText(tester), 'Pull up to load more');
      },
    );

    testWidgets(
      'region variants such as zh_TW and pt_BR show their language strings '
      'in BaseHeader',
      (WidgetTester tester) async {
        for (final Locale locale in const <Locale>[
          Locale('zh', 'TW'),
          Locale('pt', 'BR'),
        ]) {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(),
            locale: locale,
          );
          expect(headerText(tester), _idleRefreshTexts[locale.languageCode],
              reason: '$locale');
          await harness.unmount();
        }
      },
    );

    testWidgets(
      'explicit text parameters override localized strings',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(
            idleText: 'header idle',
            releaseText: 'header release',
            refreshingText: 'header refreshing',
            completeText: 'header complete',
            failedText: 'header failed',
            canTwoLevelText: 'header two level',
          ),
          footer: const BaseFooter(
            idleText: 'footer idle',
            canLoadingText: 'footer release',
            loadingText: 'footer loading',
            noDataText: 'footer no data',
            failedText: 'footer failed',
          ),
          enablePullUp: true,
          locale: const Locale('uk'),
        );
        final RefreshController controller = harness.controller;

        final Map<RefreshStatus, String> headerTexts = <RefreshStatus, String>{
          RefreshStatus.idle: 'header idle',
          RefreshStatus.canRefresh: 'header release',
          RefreshStatus.canTwoLevel: 'header two level',
          RefreshStatus.refreshing: 'header refreshing',
          RefreshStatus.failed: 'header failed',
        };
        for (final RefreshStatus status in headerTexts.keys) {
          controller.headerMode!.value = status;
          await tester.pump();
          await tester.pump(kStatusFadeSettle);
          expect(headerText(tester), headerTexts[status], reason: '$status');
        }
        await pumpUntil(
            tester, () => controller.headerStatus == RefreshStatus.idle);
        controller.headerMode!.value = RefreshStatus.refreshing;
        await tester.pump();
        controller.refreshCompleted();
        await tester.pump();
        await tester.pump(kStatusFadeSettle);
        expect(headerText(tester), 'header complete');
        await pumpUntil(
            tester, () => controller.headerStatus == RefreshStatus.idle);

        final Map<LoadStatus, String> footerTexts = <LoadStatus, String>{
          LoadStatus.idle: 'footer idle',
          LoadStatus.canLoading: 'footer release',
          LoadStatus.loading: 'footer loading',
          LoadStatus.noMore: 'footer no data',
          LoadStatus.failed: 'footer failed',
        };
        for (final LoadStatus status in footerTexts.keys) {
          controller.footerMode!.value = status;
          await tester.pump();
          await tester.pump(kStatusFadeSettle);
          expect(footerText(tester), footerTexts[status], reason: '$status');
        }
        await pumpFor(tester, const Duration(seconds: 1));
      },
    );

    testWidgets(
      'without explicit texts BaseHeader and BaseFooter show the strings of '
      'the ambient locale',
      (WidgetTester tester) async {
        await pumpRefresher(
          tester,
          header: const BaseHeader(),
          footer: const BaseFooter(),
          enablePullUp: true,
          locale: const Locale('uk'),
        );

        expect(headerText(tester), 'Потягніть вниз, щоб оновити');
        expect(footerText(tester), 'Потягніть вгору, щоб завантажити більше');
      },
    );
  });
}
