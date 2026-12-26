import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:pullex/pullex.dart';

// The languages that have indicator texts, and Arabic, which shows the English
// texts from right to left.
const List<Locale> _languages = [
  Locale('en'),
  Locale('uk'),
  Locale('fr'),
  Locale('de'),
  Locale('es'),
  Locale('it'),
  Locale('zh'),
  // Traditional Chinese devices report a script (zh_Hant_TW) or only a region
  // (zh_TW, zh_HK). Listed after `zh`, so other Chinese locales still resolve
  // to Simplified.
  Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
  Locale('zh', 'TW'),
  Locale('zh', 'HK'),
  Locale('ja'),
  Locale('ko'),
  Locale('pt'),
  Locale('sv'),
  Locale('nl'),
  Locale('ar'),
];

/// The language of [_languages] that suits the device best.
Locale get deviceLocale => basicLocaleListResolution(
      WidgetsBinding.instance.platformDispatcher.locales,
      _languages,
    );

/// The text direction of [deviceLocale].
TextDirection get deviceTextDirection =>
    deviceLocale.languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr;

/// Loads the texts of the indicators in one language, whatever the language of
/// the app is.
///
/// Your app does not need this. Add [PullexLocalizations.delegate] to its
/// `localizationsDelegates`, and the indicators follow the language of the app.
///
/// This demo is different: the app is in English, but the indicators show the
/// language of the device. A second [Localizations] around the demo screen
/// would change the language of the whole web page, because Flutter reports
/// each of them to the browser.
class IndicatorLocalizationsDelegate
    extends LocalizationsDelegate<PullexLocalizations> {
  /// Creates a delegate that loads the texts in the language of [locale].
  const IndicatorLocalizationsDelegate(this.locale);

  /// The locale to load, which replaces the one of the app.
  final Locale locale;

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<PullexLocalizations> load(Locale locale) =>
      SynchronousFuture(PullexLocalizations(this.locale));

  @override
  bool shouldReload(IndicatorLocalizationsDelegate old) => old.locale != locale;
}
