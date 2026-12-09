/*
    Based on original work by Jpeng (peng8350@gmail.com)
    Original repository: https://github.com/xxzj990-game/flutter_pulltorefresh

    Modified and maintained by Drivecode Team
    Modifications include bug fixes, refactoring, enhancements
    This file is part of the pullex package.
 */

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:pullex/src/internal/chinese_script.dart';

/// Localized strings for the built-in indicators: [BaseHeader], [BaseFooter],
/// [WaterDropHeader] and [TwoLevelHeader].
///
/// Supported languages (12): English, Chinese (Simplified and Traditional),
/// French, Ukrainian, Italian, Japanese, German, Spanish, Dutch, Swedish,
/// Portuguese and Korean.
///
/// Traditional Chinese is used for the Hant script, and for Hong Kong and
/// Taiwan unless the script is Hans, as in Flutter's Material localizations.
///
/// ## Sample code
///
/// To include the localizations provided by this class in a `MaterialApp`,
/// add [PullexLocalizations.delegate] to `MaterialApp.localizationsDelegates`,
/// and specify the locales your app supports with `MaterialApp.supportedLocales`:
///
/// ```dart
/// MaterialApp(
///   localizationsDelegates: const [
///     PullexLocalizations.delegate,
///     GlobalMaterialLocalizations.delegate,
///     GlobalWidgetsLocalizations.delegate,
///   ],
///   supportedLocales: const [
///     Locale('en'), // English
///     Locale('uk'), // Ukrainian
///     // ...
///   ],
/// );
/// ```
///
/// `GlobalMaterialLocalizations` and `GlobalWidgetsLocalizations` come from the
/// `flutter_localizations` package.
///
/// If the language you need is missing, please open a PR.
///
/// **Steps:**
/// 1. Create a class `XxRefreshString` that implements [RefreshString], and translate the strings.
/// 2. Add it to `values`, keyed by the language code:
///
/// ```dart
/// final Map<String, RefreshString> values = {
///   'en': EnRefreshString(),
///   // ...the other supported languages
///   'xx': XxRefreshString(), // 'xx' is your language code
/// };
/// ```
///
/// 3. Add the language code to `RefreshLocalizationsDelegate.isSupported`:
///
/// ```dart
/// @override
/// bool isSupported(Locale locale) {
///   return [
///     'en',
///     // ...the other supported languages
///     'xx',
///   ].contains(locale.languageCode);
/// }
/// ```
///
/// ## Locales without a translation
///
/// [delegate] supports only the languages listed in `values`. In any other
/// locale it is not loaded, [PullexLocalizations.of] returns `null` and the
/// built-in headers and footers show the English strings.
///
/// In debug builds Flutter also reports a warning that no
/// `PullexLocalizations` delegate supports the app locale; in widget tests
/// that warning fails the test. To silence it, add your own delegate for the
/// language and list it before [delegate]:
///
/// ```dart
/// class ArabicPullexLocalizationsDelegate
///     extends LocalizationsDelegate<PullexLocalizations> {
///   const ArabicPullexLocalizationsDelegate();
///
///   @override
///   bool isSupported(Locale locale) => locale.languageCode == 'ar';
///
///   // Uses the English strings; add an 'ar' entry to `values` to translate.
///   @override
///   Future<PullexLocalizations> load(Locale locale) =>
///       SynchronousFuture<PullexLocalizations>(PullexLocalizations(locale));
///
///   @override
///   bool shouldReload(ArabicPullexLocalizationsDelegate old) => false;
/// }
///
/// MaterialApp(
///   localizationsDelegates: const [
///     ArabicPullexLocalizationsDelegate(),
///     PullexLocalizations.delegate,
///   ],
/// );
/// ```
class PullexLocalizations {
  /// The locale whose strings this object provides.
  final Locale locale;

  /// Creates the strings for [locale].
  PullexLocalizations(this.locale);

  // Marks the Traditional tables pullex creates, so a shipped table copied
  // into another instance's values is still known not to be the app's own.
  static final Expando<bool> _shippedTraditionalChinese =
      Expando<bool>('shippedTraditionalChinese');

  /// The translations, keyed by language code, and `'zh_Hant'` for
  /// Traditional Chinese.
  Map<String, RefreshString> values = {
    'en': EnRefreshString(),
    'zh': ChRefreshString(),
    'zh_Hant': _newShippedTraditionalChinese(),
    'fr': FrRefreshString(),
    'uk': UkRefreshString(),
    'it': ItRefreshString(),
    'ja': JpRefreshString(),
    'de': DeRefreshString(),
    'es': EsRefreshString(),
    'nl': NlRefreshString(),
    'sv': SvRefreshString(),
    'pt': PtRefreshString(),
    'ko': KrRefreshString(),
  };

  /// The strings for the language of [locale], or English when that language
  /// has no translation.
  ///
  /// A Traditional Chinese [locale] gets `values['zh_Hant']`. An app that
  /// customized `values['zh']` but left the shipped `values['zh_Hant']` in
  /// place keeps getting `values['zh']`, as before Traditional Chinese
  /// shipped; such an app opts in with
  /// `values['zh_Hant'] = ZhHantRefreshString()`.
  RefreshString? get currentLocalization {
    if (isTraditionalChinese(locale)) {
      final RefreshString? traditional = values['zh_Hant'];
      final RefreshString? chinese = values['zh'];
      if (traditional != null &&
          (_shippedTraditionalChinese[traditional] != true ||
              (chinese != null && _hasSimplifiedChineseTexts(chinese)))) {
        return traditional;
      }
    }
    if (values.containsKey(locale.languageCode)) {
      return values[locale.languageCode];
    }
    return values["en"];
  }

  /// The delegate that loads [PullexLocalizations] for the supported
  /// languages.
  static const RefreshLocalizationsDelegate delegate =
      RefreshLocalizationsDelegate();

  /// The [PullexLocalizations] of the closest [Localizations] above
  /// [context], or null when none of its delegates loaded them.
  static PullexLocalizations? of(BuildContext context) {
    return Localizations.of(context, PullexLocalizations);
  }

  static RefreshString _newShippedTraditionalChinese() {
    final RefreshString strings = ZhHantRefreshString();
    _shippedTraditionalChinese[strings] = true;
    return strings;
  }

  // Compares the texts rather than the type: an app may edit the shipped
  // object in place or mix ChRefreshString into its own class.
  static bool _hasSimplifiedChineseTexts(RefreshString strings) {
    final ChRefreshString shipped = ChRefreshString();
    return strings.idleRefreshText == shipped.idleRefreshText &&
        strings.canRefreshText == shipped.canRefreshText &&
        strings.refreshingText == shipped.refreshingText &&
        strings.refreshCompleteText == shipped.refreshCompleteText &&
        strings.refreshFailedText == shipped.refreshFailedText &&
        strings.canTwoLevelText == shipped.canTwoLevelText &&
        strings.idleLoadingText == shipped.idleLoadingText &&
        strings.canLoadingText == shipped.canLoadingText &&
        strings.loadingText == shipped.loadingText &&
        strings.loadFailedText == shipped.loadFailedText &&
        strings.noMoreText == shipped.noMoreText;
  }
}

/// The [LocalizationsDelegate] for [PullexLocalizations].
///
/// Use the [PullexLocalizations.delegate] constant.
class RefreshLocalizationsDelegate
    extends LocalizationsDelegate<PullexLocalizations> {
  /// Creates the delegate.
  const RefreshLocalizationsDelegate();

  /// Whether pullex has a translation for the language of [locale].
  ///
  /// Other locales fall back to English in the built-in indicators; see
  /// [PullexLocalizations] for the debug warning they cause and how to
  /// silence it.
  @override
  bool isSupported(Locale locale) {
    return [
      'en',
      'zh',
      'fr',
      'uk',
      'ja',
      'it',
      'de',
      'ko',
      'pt',
      'sv',
      'nl',
      'es'
    ].contains(locale.languageCode);
  }

  @override
  Future<PullexLocalizations> load(Locale locale) {
    return SynchronousFuture<PullexLocalizations>(PullexLocalizations(locale));
  }

  @override
  bool shouldReload(LocalizationsDelegate<PullexLocalizations> old) {
    return false;
  }
}

/// The texts of the built-in headers and footers in one language.
///
/// Each translation implements it; [PullexLocalizations] describes how to
/// add one.
abstract mixin class RefreshString {
  /// The header text at rest and while pulling short of the trigger
  /// ([RefreshStatus.idle]).
  String? idleRefreshText;

  /// The header text while releasing would start a refresh
  /// ([RefreshStatus.canRefresh]).
  String? canRefreshText;

  /// The header text while refreshing ([RefreshStatus.refreshing]).
  String? refreshingText;

  /// The header text after a successful refresh ([RefreshStatus.completed]).
  String? refreshCompleteText;

  /// The header text after a failed refresh ([RefreshStatus.failed]).
  String? refreshFailedText;

  /// The header text while releasing would open the second floor
  /// ([RefreshStatus.canTwoLevel]).
  String? canTwoLevelText;

  /// The footer text at rest ([LoadStatus.idle]).
  String? idleLoadingText;

  /// The footer text while releasing would start a load
  /// ([LoadStatus.canLoading]).
  String? canLoadingText;

  /// The footer text while loading ([LoadStatus.loading]).
  String? loadingText;

  /// The footer text after a failed load ([LoadStatus.failed]).
  String? loadFailedText;

  /// The footer text when there is no more data ([LoadStatus.noMore]).
  String? noMoreText;
}

/// Simplified Chinese.
mixin class ChRefreshString implements RefreshString {
  @override
  String? canLoadingText = "松手开始加载数据";

  @override
  String? canRefreshText = "松开开始刷新数据";

  @override
  String? canTwoLevelText = "释放手势,进入二楼";

  @override
  String? idleLoadingText = "上拉加载";

  @override
  String? idleRefreshText = "下拉刷新";

  @override
  String? loadFailedText = "加载失败";

  @override
  String? loadingText = "加载中…";

  @override
  String? noMoreText = "没有更多数据了";

  @override
  String? refreshCompleteText = "刷新成功";

  @override
  String? refreshFailedText = "刷新失败";

  @override
  String? refreshingText = "刷新中…";
}

/// Traditional Chinese, used for the Hant script and for Taiwan and Hong Kong.
mixin class ZhHantRefreshString implements RefreshString {
  @override
  String? canLoadingText = "放開以載入更多";

  @override
  String? canRefreshText = "放開以重新整理";

  @override
  String? canTwoLevelText = "放開手勢，進入二樓";

  @override
  String? idleLoadingText = "上拉載入更多";

  @override
  String? idleRefreshText = "下拉重新整理";

  @override
  String? loadFailedText = "載入失敗";

  @override
  String? loadingText = "載入中…";

  @override
  String? noMoreText = "沒有更多資料了";

  @override
  String? refreshCompleteText = "重新整理完成";

  @override
  String? refreshFailedText = "重新整理失敗";

  @override
  String? refreshingText = "重新整理中…";
}

/// English
mixin class EnRefreshString implements RefreshString {
  @override
  String? canLoadingText = "Release to load more";

  @override
  String? canRefreshText = "Release to refresh";

  @override
  String? canTwoLevelText = "Release to enter second floor";

  @override
  String? idleLoadingText = "Pull up to load more";

  @override
  String? idleRefreshText = "Pull down to refresh";

  @override
  String? loadFailedText = "Load failed";

  @override
  String? loadingText = "Loading…";

  @override
  String? noMoreText = "No more data";

  @override
  String? refreshCompleteText = "Refresh completed";

  @override
  String? refreshFailedText = "Refresh failed";

  @override
  String? refreshingText = "Refreshing…";
}

/// French
mixin class FrRefreshString implements RefreshString {
  @override
  String? canLoadingText = "Relâchez pour charger davantage";

  @override
  String? canRefreshText = "Relâchez pour rafraîchir";

  @override
  String? canTwoLevelText = "Relâchez pour accéder au second niveau";

  @override
  String? idleLoadingText = "Tirez pour charger davantage";

  @override
  String? idleRefreshText = "Tirez pour rafraîchir";

  @override
  String? loadFailedText = "Chargement échoué";

  @override
  String? loadingText = "Chargement…";

  @override
  String? noMoreText = "Aucune autre donnée";

  @override
  String? refreshCompleteText = "Rafraîchissement terminé";

  @override
  String? refreshFailedText = "Rafraîchissement échoué";

  @override
  String? refreshingText = "Rafraîchissement…";
}

/// Ukrainian
mixin class UkRefreshString implements RefreshString {
  @override
  String? canLoadingText = "Відпустіть, щоб завантажити більше";

  @override
  String? canRefreshText = "Відпустіть, щоб оновити";

  @override
  String? canTwoLevelText = "Відпустіть, щоб перейти на другий рівень";

  @override
  String? idleLoadingText = "Потягніть вгору, щоб завантажити більше";

  @override
  String? idleRefreshText = "Потягніть вниз, щоб оновити";

  @override
  String? loadFailedText = "Помилка завантаження";

  @override
  String? loadingText = "Завантажується…";

  @override
  String? noMoreText = "Більше даних немає";

  @override
  String? refreshCompleteText = "Оновлення завершено";

  @override
  String? refreshFailedText = "Не вдалося оновити";

  @override
  String? refreshingText = "Оновлюється…";
}

/// Italian
mixin class ItRefreshString implements RefreshString {
  @override
  String? canLoadingText = "Rilascia per caricare altro";

  @override
  String? canRefreshText = "Rilascia per aggiornare";

  @override
  String? canTwoLevelText = "Rilascia per accedere al secondo livello";

  @override
  String? idleLoadingText = "Tira per caricare altro";

  @override
  String? idleRefreshText = "Tira giù per aggiornare";

  @override
  String? loadFailedText = "Caricamento fallito";

  @override
  String? loadingText = "Caricamento…";

  @override
  String? noMoreText = "Nessun altro elemento";

  @override
  String? refreshCompleteText = "Aggiornamento completato";

  @override
  String? refreshFailedText = "Aggiornamento fallito";

  @override
  String? refreshingText = "Aggiornamento…";
}

/// Japanese
mixin class JpRefreshString implements RefreshString {
  @override
  String? canLoadingText = "指を離して更に読み込む";

  @override
  String? canRefreshText = "指を離して更新";

  @override
  String? canTwoLevelText = "指を離して2段目を表示";

  @override
  String? idleLoadingText = "上方スワイプで更に読み込む";

  @override
  String? idleRefreshText = "下方スワイプでデータを更新";

  @override
  String? loadFailedText = "読み込みが失敗しました";

  @override
  String? loadingText = "読み込み中…";

  @override
  String? noMoreText = "これ以上データはありません";

  @override
  String? refreshCompleteText = "更新完了";

  @override
  String? refreshFailedText = "更新が失敗しました";

  @override
  String? refreshingText = "更新中…";
}

/// German
mixin class DeRefreshString implements RefreshString {
  @override
  String? canLoadingText = "Loslassen, um mehr zu laden";

  @override
  String? canRefreshText = "Zum Aktualisieren loslassen";

  @override
  String? canTwoLevelText = "Lassen Sie los, um den zweiten Stock zu betreten";

  @override
  String? idleLoadingText = "Hochziehen, um mehr zu laden";

  @override
  String? idleRefreshText = "Ziehen für Aktualisierung";

  @override
  String? loadFailedText = "Laden ist fehlgeschlagen";

  @override
  String? loadingText = "Lade…";

  @override
  String? noMoreText = "Keine weiteren Daten";

  @override
  String? refreshCompleteText = "Aktualisierung fertig";

  @override
  String? refreshFailedText = "Aktualisierung fehlgeschlagen";

  @override
  String? refreshingText = "Aktualisiere…";
}

/// Spanish
mixin class EsRefreshString implements RefreshString {
  @override
  String? canLoadingText = "Suelte para cargar más";

  @override
  String? canRefreshText = "Suelte para actualizar";

  @override
  String? canTwoLevelText = "Suelte para entrar al segundo nivel";

  @override
  String? idleLoadingText = "Tire hacia arriba para cargar más";

  @override
  String? idleRefreshText = "Tire hacia abajo para refrescar";

  @override
  String? loadFailedText = "Error de carga";

  @override
  String? loadingText = "Cargando…";

  @override
  String? noMoreText = "No hay más datos disponibles";

  @override
  String? refreshCompleteText = "Actualización completada";

  @override
  String? refreshFailedText = "Error al actualizar";

  @override
  String? refreshingText = "Actualizando…";
}

/// Dutch
mixin class NlRefreshString implements RefreshString {
  @override
  String? canLoadingText = "Laat los om meer te laden";

  @override
  String? canRefreshText = "Laat los om te vernieuwen";

  @override
  String? canTwoLevelText = "Laat los om naar de tweede verdieping te gaan";

  @override
  String? idleLoadingText = "Trek omhoog om meer te laden";

  @override
  String? idleRefreshText = "Trek omlaag om te vernieuwen";

  @override
  String? loadFailedText = "Laden mislukt";

  @override
  String? loadingText = "Laden…";

  @override
  String? noMoreText = "Geen data meer";

  @override
  String? refreshCompleteText = "Vernieuwen voltooid";

  @override
  String? refreshFailedText = "Vernieuwen mislukt";

  @override
  String? refreshingText = "Vernieuwen…";
}

/// Swedish
mixin class SvRefreshString implements RefreshString {
  @override
  String? canLoadingText = "Släpp för att ladda mer";

  @override
  String? canRefreshText = "Släpp för att uppdatera";

  @override
  String? canTwoLevelText = "Släpp för att gå till andra våningen";

  @override
  String? idleLoadingText = "Dra upp för att ladda mer";

  @override
  String? idleRefreshText = "Dra ner för att uppdatera";

  @override
  String? loadFailedText = "Hämtningen misslyckades";

  @override
  String? loadingText = "Laddar…";

  @override
  String? noMoreText = "Ingen mer data";

  @override
  String? refreshCompleteText = "Uppdaterad";

  @override
  String? refreshFailedText = "Kunde inte uppdatera";

  @override
  String? refreshingText = "Uppdaterar…";
}

/// Brazilian Portuguese
mixin class PtRefreshString implements RefreshString {
  @override
  String? canLoadingText = "Solte para carregar mais";

  @override
  String? canRefreshText = "Solte para atualizar";

  @override
  String? canTwoLevelText = "Solte para entrar no segundo andar";

  @override
  String? idleLoadingText = "Puxe para cima para carregar mais";

  @override
  String? idleRefreshText = "Puxe para baixo para atualizar";

  @override
  String? loadFailedText = "Falha ao carregar";

  @override
  String? loadingText = "Carregando…";

  @override
  String? noMoreText = "Não há mais dados";

  @override
  String? refreshCompleteText = "Atualização completada";

  @override
  String? refreshFailedText = "Falha ao atualizar";

  @override
  String? refreshingText = "Atualizando…";
}

/// Korean
mixin class KrRefreshString implements RefreshString {
  @override
  String? canLoadingText = "놓아서 불러오기";

  @override
  String? canRefreshText = "놓아서 새로 고침";

  @override
  String? canTwoLevelText = "놓아서 두 번째 레벨로 이동";

  @override
  String? idleLoadingText = "위로 당겨서 불러오기";

  @override
  String? idleRefreshText = "아래로 당겨서 새로 고침";

  @override
  String? loadFailedText = "로딩에 실패했습니다.";

  @override
  String? loadingText = "로딩 중…";

  @override
  String? noMoreText = "데이터가 더 이상 없습니다.";

  @override
  String? refreshCompleteText = "새로 고침 완료";

  @override
  String? refreshFailedText = "새로 고침에 실패했습니다.";

  @override
  String? refreshingText = "새로 고침 중…";
}
