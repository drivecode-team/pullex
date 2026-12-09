import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/helpers.dart';
import '../../helpers/indicator_visuals.dart' show kStatusFadeSettle;
import '../../helpers/status_node.dart';

// Traditional Chinese texts of the built-in indicators and the status
// announcements. They follow Taiwan conventions and the word of the refresh
// action label, 重新整理.
const Map<String, String> _traditional = <String, String>{
  'idleRefreshText': '下拉重新整理',
  'canRefreshText': '放開以重新整理',
  'refreshingText': '重新整理中…',
  'refreshCompleteText': '重新整理完成',
  'refreshFailedText': '重新整理失敗',
  'canTwoLevelText': '放開手勢，進入二樓',
  'idleLoadingText': '上拉載入更多',
  'canLoadingText': '放開以載入更多',
  'loadingText': '載入中…',
  'loadFailedText': '載入失敗',
  'noMoreText': '沒有更多資料了',
};

// The key of the Traditional table in PullexLocalizations.values.
const String _traditionalKey = 'zh_Hant';

// Locales that read Traditional Chinese, as Flutter's Material localizations
// resolve them: the Hant script, and Taiwan and Hong Kong unless the script
// is Hans.
const List<Locale> _traditionalLocales = <Locale>[
  Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
  Locale('zh', 'TW'),
  Locale('zh', 'HK'),
  Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant', countryCode: 'CN'),
  Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant', countryCode: 'TW'),
  Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant', countryCode: 'HK'),
];

// Locales that keep Simplified Chinese. Macau and Singapore have no rule of
// their own, as in Flutter's Material localizations and the action label.
const List<Locale> _simplifiedLocales = <Locale>[
  Locale('zh'),
  Locale('zh', 'CN'),
  Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
  Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans', countryCode: 'TW'),
  Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans', countryCode: 'HK'),
  Locale('zh', 'SG'),
  Locale('zh', 'MO'),
];

const Duration _afterMicrotasks = Duration.zero;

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

Map<String, String?> _simplified() => _strings(ChRefreshString());

Map<String, String?> _resolved(Locale locale) =>
    _strings(PullexLocalizations(locale).currentLocalization!);

// An app's own Chinese translation, written from scratch.
class _AppChineseStrings with RefreshString {
  _AppChineseStrings(String prefix) {
    idleRefreshText = '$prefix idle refresh';
    canRefreshText = '$prefix can refresh';
    refreshingText = '$prefix refreshing';
    refreshCompleteText = '$prefix refresh complete';
    refreshFailedText = '$prefix refresh failed';
    canTwoLevelText = '$prefix can two level';
    idleLoadingText = '$prefix idle loading';
    canLoadingText = '$prefix can loading';
    loadingText = '$prefix loading';
    loadFailedText = '$prefix load failed';
    noMoreText = '$prefix no more';
  }
}

// An app's own Chinese translation built on the shipped Simplified one.
class _AppTweakedSimplified with ChRefreshString {
  _AppTweakedSimplified() {
    noMoreText = '到底了';
  }
}

Future<void> _settleFade(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(kStatusFadeSettle);
}

void main() {
  group('PullexLocalizations', () {
    group('currentLocalization', () {
      for (final Locale locale in _traditionalLocales) {
        test('$locale gets the Traditional Chinese strings', () {
          expect(_resolved(locale), _traditional);
        });
      }

      for (final Locale locale in _simplifiedLocales) {
        test('$locale keeps the Simplified Chinese strings', () {
          final RefreshString? strings =
              PullexLocalizations(locale).currentLocalization;

          expect(strings, isA<ChRefreshString>());
          expect(_strings(strings!), _simplified());
        });
      }

      test('the Traditional table provides all 11 strings, none empty', () {
        final RefreshString? strings =
            PullexLocalizations(const Locale('en')).values[_traditionalKey];

        expect(strings, isNotNull,
            reason: 'values must have a $_traditionalKey entry');
        final Map<String, String?> texts = _strings(strings!);
        expect(texts, _traditional);
        for (final String key in texts.keys) {
          expect(texts[key]!.trim(), isNotEmpty, reason: key);
        }
      });

      test('every Traditional string differs from its Simplified one', () {
        final Map<String, String?> traditional =
            _resolved(const Locale('zh', 'TW'));
        final Map<String, String?> simplified = _simplified();

        for (final String key in simplified.keys) {
          expect(traditional[key], isNot(simplified[key]), reason: key);
        }
      });

      test(
          'each locale gets a table of its own, so one app cannot change '
          "another's strings", () {
        final PullexLocalizations first =
            PullexLocalizations(const Locale('zh', 'TW'));
        final PullexLocalizations second =
            PullexLocalizations(const Locale('zh', 'TW'));

        first.currentLocalization!.noMoreText = 'changed';

        expect(
            second.currentLocalization!.noMoreText, _traditional['noMoreText']);
      });
    });

    group('values replaced by the app', () {
      test(
          "an app's own values['zh'] still wins in Traditional locales, as "
          'before Traditional Chinese shipped', () {
        for (final Locale locale in _traditionalLocales) {
          final PullexLocalizations localizations = PullexLocalizations(locale);
          final RefreshString appStrings = _AppChineseStrings('app');
          localizations.values['zh'] = appStrings;

          expect(localizations.currentLocalization, same(appStrings),
              reason: '$locale');
        }
      });

      test(
          "an app's values['zh'] built on ChRefreshString still wins in "
          'zh_TW', () {
        final PullexLocalizations localizations =
            PullexLocalizations(const Locale('zh', 'TW'));
        final RefreshString appStrings = _AppTweakedSimplified();
        localizations.values['zh'] = appStrings;

        expect(localizations.currentLocalization, same(appStrings));
        expect(localizations.currentLocalization!.noMoreText, '到底了');
      });

      test(
          "an app's values['zh'] still wins in zh_TW when the other tables "
          'are copied from another PullexLocalizations', () {
        final RefreshString appStrings = _AppChineseStrings('app');
        final PullexLocalizations localizations =
            PullexLocalizations(const Locale('zh', 'TW'))
              ..values = <String, RefreshString>{
                ...PullexLocalizations(const Locale('en')).values,
                'zh': appStrings,
              };

        expect(localizations.currentLocalization, same(appStrings));
      });

      for (final String? noMoreText in const <String?>['到底了', null]) {
        test(
            "the shipped values['zh'] edited in place to noMoreText "
            '$noMoreText still wins in zh_TW, as before Traditional Chinese '
            'shipped', () {
          final PullexLocalizations localizations =
              PullexLocalizations(const Locale('zh', 'TW'));
          localizations.values['zh']!.noMoreText = noMoreText;

          expect(localizations.currentLocalization,
              same(localizations.values['zh']));
          expect(localizations.currentLocalization!.noMoreText, noMoreText);
        });
      }

      test("an app's own values['zh_Hant'] is used in zh_TW and not in zh_CN",
          () {
        final RefreshString appTraditional = _AppChineseStrings('hant');
        final PullexLocalizations taiwan =
            PullexLocalizations(const Locale('zh', 'TW'));
        final PullexLocalizations mainland =
            PullexLocalizations(const Locale('zh', 'CN'));
        taiwan.values[_traditionalKey] = appTraditional;
        mainland.values[_traditionalKey] = appTraditional;

        expect(taiwan.currentLocalization, same(appTraditional));
        expect(_strings(mainland.currentLocalization!), _simplified());
      });

      test(
          "with both values['zh'] and values['zh_Hant'] replaced, each locale "
          'gets its own script', () {
        final RefreshString appSimplified = _AppChineseStrings('hans');
        final RefreshString appTraditional = _AppChineseStrings('hant');
        PullexLocalizations withAppTables(Locale locale) {
          return PullexLocalizations(locale)
            ..values['zh'] = appSimplified
            ..values[_traditionalKey] = appTraditional;
        }

        expect(withAppTables(const Locale('zh', 'TW')).currentLocalization,
            same(appTraditional));
        expect(withAppTables(const Locale('zh', 'HK')).currentLocalization,
            same(appTraditional));
        expect(
          withAppTables(
            const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
          ).currentLocalization,
          same(appTraditional),
        );
        expect(withAppTables(const Locale('zh', 'CN')).currentLocalization,
            same(appSimplified));
        expect(
          withAppTables(const Locale.fromSubtags(
            languageCode: 'zh',
            scriptCode: 'Hans',
            countryCode: 'TW',
          )).currentLocalization,
          same(appSimplified),
        );
      });

      test(
          'without a Traditional entry zh_TW falls back to Chinese, not '
          'English', () {
        final PullexLocalizations localizations =
            PullexLocalizations(const Locale('zh', 'TW'));
        localizations.values.remove(_traditionalKey);

        expect(_strings(localizations.currentLocalization!), _simplified());
      });
    });
  });

  group('RefreshLocalizationsDelegate', () {
    const RefreshLocalizationsDelegate delegate = PullexLocalizations.delegate;

    test('isSupported accepts every Chinese locale through its language code',
        () {
      for (final Locale locale in <Locale>[
        ..._traditionalLocales,
        ..._simplifiedLocales,
      ]) {
        expect(delegate.isSupported(locale), isTrue, reason: '$locale');
      }
    });

    test('isSupported does not take the Traditional table key for a language',
        () {
      expect(delegate.isSupported(const Locale(_traditionalKey)), isFalse);
    });

    test('load in zh_TW gives the Traditional strings at once', () {
      PullexLocalizations? loaded;
      delegate
          .load(const Locale('zh', 'TW'))
          .then((PullexLocalizations value) => loaded = value);

      expect(loaded, isNotNull);
      expect(_strings(loaded!.currentLocalization!), _traditional);
    });
  });

  group('Traditional Chinese indicators', () {
    testWidgets(
      'BaseHeader reads the Traditional texts while idle, refreshing, '
      'completed and failed in a zh_TW app',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          locale: const Locale('zh', 'TW'),
        );
        expect(headerText(tester), _traditional['idleRefreshText']);

        harness.controller.requestRefresh(needMove: false);
        await tester.pump(_afterMicrotasks);
        await _settleFade(tester);
        expect(harness.headerStatus, RefreshStatus.refreshing);
        expect(headerText(tester), _traditional['refreshingText']);

        harness.controller.refreshCompleted();
        await _settleFade(tester);
        expect(headerText(tester), _traditional['refreshCompleteText']);
        await pumpUntil(
            tester, () => harness.headerStatus == RefreshStatus.idle,
            harness: harness);

        harness.controller.requestRefresh(needMove: false);
        await tester.pump(_afterMicrotasks);
        harness.controller.refreshFailed();
        await _settleFade(tester);
        expect(headerText(tester), _traditional['refreshFailedText']);
        await pumpUntil(
            tester, () => harness.headerStatus == RefreshStatus.idle,
            harness: harness);
        await pumpFor(tester, kStatusResultHold);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'BaseHeader reads the Traditional release texts in a zh_TW app',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          locale: const Locale('zh', 'TW'),
        );

        harness.controller.headerMode!.value = RefreshStatus.canRefresh;
        await _settleFade(tester);
        expect(headerText(tester), _traditional['canRefreshText']);

        harness.controller.headerMode!.value = RefreshStatus.canTwoLevel;
        await _settleFade(tester);
        expect(headerText(tester), _traditional['canTwoLevelText']);

        harness.controller.headerMode!.value = RefreshStatus.idle;
        await _settleFade(tester);
      },
    );

    testWidgets(
      'BaseFooter reads the Traditional texts while idle, loading, failed and '
      'out of data in a zh_TW app',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          footer: const BaseFooter(),
          enablePullUp: true,
          locale: const Locale('zh', 'TW'),
        );
        expect(footerText(tester), _traditional['idleLoadingText']);

        harness.controller.footerMode!.value = LoadStatus.canLoading;
        await _settleFade(tester);
        expect(footerText(tester), _traditional['canLoadingText']);

        harness.controller.footerMode!.value = LoadStatus.idle;
        await _settleFade(tester);
        harness.controller.requestLoading(needMove: false);
        await tester.pump(_afterMicrotasks);
        await _settleFade(tester);
        expect(harness.footerStatus, LoadStatus.loading);
        expect(footerText(tester), _traditional['loadingText']);

        harness.controller.loadFailed();
        await tester.pump();
        await _settleFade(tester);
        expect(harness.footerStatus, LoadStatus.failed);
        expect(footerText(tester), _traditional['loadFailedText']);

        harness.controller.footerMode!.value = LoadStatus.idle;
        await _settleFade(tester);
        harness.controller.requestLoading(needMove: false);
        await tester.pump(_afterMicrotasks);
        harness.controller.loadNoData();
        await tester.pump();
        await _settleFade(tester);
        expect(harness.footerStatus, LoadStatus.noMore);
        expect(footerText(tester), _traditional['noMoreText']);
        await pumpFor(tester, kStatusResultHold);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'WaterDropHeader reads the Traditional result texts in a zh_HK app',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const WaterDropHeader(),
          locale: const Locale('zh', 'HK'),
        );

        harness.controller.requestRefresh(needMove: false);
        await tester.pump(_afterMicrotasks);
        harness.controller.refreshCompleted();
        await tester.pump();
        expect(headerText(tester), _traditional['refreshCompleteText']);
        await pumpUntil(
            tester, () => harness.headerStatus == RefreshStatus.idle,
            harness: harness);

        harness.controller.requestRefresh(needMove: false);
        await tester.pump(_afterMicrotasks);
        harness.controller.refreshFailed();
        await tester.pump();
        expect(headerText(tester), _traditional['refreshFailedText']);
        await pumpUntil(
            tester, () => harness.headerStatus == RefreshStatus.idle,
            harness: harness);
        await pumpFor(tester, kStatusResultHold);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'BaseHeader keeps the Simplified texts in a zh_Hans_TW app',
      (WidgetTester tester) async {
        await pumpRefresher(
          tester,
          header: const BaseHeader(),
          footer: const BaseFooter(),
          enablePullUp: true,
          locale: const Locale.fromSubtags(
            languageCode: 'zh',
            scriptCode: 'Hans',
            countryCode: 'TW',
          ),
        );

        expect(headerText(tester), ChRefreshString().idleRefreshText);
        expect(footerText(tester), ChRefreshString().idleLoadingText);
      },
    );

    testWidgets(
      "an app's own values['zh'] still shows in the header and the status of "
      'a zh_TW app',
      (WidgetTester tester) async {
        final RefreshController controller = RefreshController();
        addTearDown(controller.dispose);
        // FixedStringsDelegate stores the strings under the language code,
        // which is values['zh'] in a zh_TW app.
        await pumpLocalizedApp(
          tester,
          PullexRefresh(
            controller: controller,
            header: const BaseHeader(),
            child: ListView.builder(
              itemCount: 30,
              itemExtent: 50,
              itemBuilder: (BuildContext context, int index) =>
                  Text('item $index'),
            ),
          ),
          locale: const Locale('zh', 'TW'),
          delegates: <LocalizationsDelegate<Object?>>[
            FixedStringsDelegate(_AppChineseStrings('app')),
          ],
        );
        expect(headerText(tester), 'app idle refresh');

        controller.requestRefresh(needMove: false);
        await tester.pump(_afterMicrotasks);
        expect(statusLabel(tester), 'app refreshing');

        controller.refreshCompleted();
        await tester.pump();
        expect(statusLabel(tester), 'app refresh complete');
        await pumpFor(tester, kStatusResultHold, step: kSlowFrame);
      },
      variant: bothPlatforms,
    );
  });

  group('Traditional Chinese status announcements', () {
    for (final Locale locale in const <Locale>[
      Locale('zh', 'TW'),
      Locale('zh', 'HK'),
      Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
    ]) {
      testWidgets(
        'a refresh in a $locale app announces 重新整理中… and then 重新整理完成',
        (WidgetTester tester) async {
          final RefreshHarness harness = await pumpRefresher(
            tester,
            header: const BaseHeader(),
            locale: locale,
          );
          final StatusLabelJournal journal = StatusLabelJournal.attach(tester);

          harness.controller.requestRefresh(needMove: false);
          await tester.pump(_afterMicrotasks);
          expect(requireStatusNode(tester),
              semanticsWith(isLiveRegion: true, label: '重新整理中…'));

          harness.controller.refreshCompleted();
          await tester.pump();
          expect(requireStatusNode(tester),
              semanticsWith(isLiveRegion: true, label: '重新整理完成'));

          await pumpFor(tester, kStatusResultHold, step: kSlowFrame);
          expect(journal.labels, <String?>['', '重新整理中…', '重新整理完成', '']);
        },
        variant: bothPlatforms,
      );
    }

    testWidgets(
      'a failed refresh in a zh_TW app announces 重新整理失敗',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: const BaseHeader(),
          locale: const Locale('zh', 'TW'),
        );

        harness.controller.requestRefresh(needMove: false);
        await tester.pump(_afterMicrotasks);
        harness.controller.refreshFailed();
        await tester.pump();

        expect(statusLabel(tester), _traditional['refreshFailedText']);
        await pumpFor(tester, kStatusResultHold, step: kSlowFrame);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'loads in a zh_TW app announce 載入中…, 載入失敗 and 沒有更多資料了',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          footer: const BaseFooter(),
          enablePullUp: true,
          locale: const Locale('zh', 'TW'),
        );

        harness.controller.requestLoading(needMove: false);
        await tester.pump(_afterMicrotasks);
        expect(statusLabel(tester), _traditional['loadingText']);

        harness.controller.loadFailed();
        await tester.pump();
        await tester.pump();
        expect(statusLabel(tester), _traditional['loadFailedText']);
        await pumpFor(tester, kStatusResultHold, step: kSlowFrame);

        harness.controller.footerMode!.value = LoadStatus.idle;
        await tester.pump();
        harness.controller.requestLoading(needMove: false);
        await tester.pump(_afterMicrotasks);
        harness.controller.loadNoData();
        await tester.pump();
        await tester.pump();
        expect(statusLabel(tester), _traditional['noMoreText']);
        await pumpFor(tester, kStatusResultHold, step: kSlowFrame);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'a Traditional status is read left to right with no language attribute, '
      'even under a right-to-left ambient direction',
      (WidgetTester tester) async {
        final RefreshHarness harness = await pumpRefresher(
          tester,
          locale: const Locale('zh', 'TW'),
          textDirection: TextDirection.rtl,
        );

        harness.controller.requestRefresh(needMove: false);
        await tester.pump(_afterMicrotasks);

        final SemanticsData data = requireStatusNode(tester).getSemanticsData();
        expect(data.label, _traditional['refreshingText']);
        expect(data.textDirection, TextDirection.ltr,
            reason: 'pullex ships the Traditional strings, so it knows they '
                'are left to right');
        expect(data.attributedLabel.attributes, isEmpty);
      },
      variant: bothPlatforms,
    );

    // The texts and the action label resolve the script by one rule, so a
    // screen reader never hears Simplified texts next to a Traditional
    // action, or the reverse.
    for (final Locale locale in <Locale>[
      ..._traditionalLocales,
      ..._simplifiedLocales,
      const Locale.fromSubtags(
        languageCode: 'zh',
        scriptCode: 'Latn',
        countryCode: 'TW',
      ),
    ]) {
      testWidgets(
        'in a $locale app the status uses the same script as the action label',
        (WidgetTester tester) async {
          final RefreshHarness harness =
              await pumpRefresher(tester, locale: locale);
          final bool actionIsTraditional =
              refreshActionNode(tester).label == '重新整理';

          harness.controller.requestRefresh(needMove: false);
          await tester.pump(_afterMicrotasks);

          expect(
            statusLabel(tester),
            actionIsTraditional
                ? _traditional['refreshingText']
                : ChRefreshString().refreshingText,
            reason: 'the action label reads '
                '${refreshActionNode(tester).label}',
          );
        },
      );
    }
  });
}
