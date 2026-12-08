/*
    Based on original work by Jpeng (peng8350@gmail.com)
    Original repository: https://github.com/xxzj990-game/flutter_pulltorefresh

    Modified and maintained by Drivecode Team
    Modifications include bug fixes, refactoring, enhancements
    This file is part of the pullex package.
 */

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:pullex/pullex.dart';

/// Label of the screen reader "Refresh" action in the 12 languages pullex
/// ships, keyed by language code, with `zh_Hant` for Traditional Chinese.
///
/// The words come from `refreshIndicatorSemanticLabel` in Flutter's
/// `material_*.arb` files. `RefreshString` is implemented by apps, so a new
/// member there would break them; the label lives in this map instead.
const Map<String, String> refreshActionLabels = <String, String>{
  'en': 'Refresh',
  'uk': 'Оновити',
  'zh': '刷新',
  'zh_Hant': '重新整理',
  'fr': 'Actualiser',
  'ja': '更新',
  'es': 'Actualizar',
  'it': 'Aggiorna',
  'de': 'Aktualisieren',
  'ko': '새로고침',
  'pt': 'Atualizar',
  'sv': 'Uppdatera',
  'nl': 'Vernieuwen',
};

/// Language of the strings used when the app's language has none.
const String fallbackLanguageCode = 'en';

// Exact types rather than `is` checks: an app's subclass of one of them may
// translate the strings, so only the classes pullex ships are known to be
// left-to-right.
const Set<Type> _builtInStrings = <Type>{
  EnRefreshString,
  ChRefreshString,
  FrRefreshString,
  UkRefreshString,
  ItRefreshString,
  JpRefreshString,
  DeRefreshString,
  EsRefreshString,
  NlRefreshString,
  SvRefreshString,
  PtRefreshString,
  KrRefreshString,
};

/// A semantics label together with the language and direction a screen
/// reader should read it in.
@immutable
class SemanticsText {
  /// Creates a label read in [direction], in English when [isFallback].
  const SemanticsText(
    this.text, {
    required this.direction,
    this.isFallback = false,
  });

  /// The empty label, which a screen reader does not read.
  static const SemanticsText empty =
      SemanticsText('', direction: TextDirection.ltr);

  /// The words a screen reader reads.
  final String text;

  /// The direction of [text].
  final TextDirection direction;

  /// Whether [text] is the English fallback inside an app in another
  /// language, so text-to-speech must switch to an English voice.
  final bool isFallback;

  /// The [text] tagged with the English locale when it is a fallback.
  ///
  /// TalkBack reads untagged text in the app's language voice, which turns
  /// "Refresh" into Arabic-sounding gibberish in an Arabic app.
  AttributedString get attributed => AttributedString(
        text,
        attributes: <StringAttribute>[
          if (isFallback && text.isNotEmpty)
            LocaleStringAttribute(
              range: TextRange(start: 0, end: text.length),
              locale: const Locale(fallbackLanguageCode),
            ),
        ],
      );

  @override
  bool operator ==(Object other) =>
      other is SemanticsText &&
      other.text == text &&
      other.direction == direction &&
      other.isFallback == isFallback;

  @override
  int get hashCode => Object.hash(text, direction, isFallback);
}

/// Where [PullexRefresh] semantics read their texts from: the app's language,
/// its [RefreshString] and the ambient direction.
@immutable
class RefreshSemanticsTexts {
  /// Resolves the texts for [context].
  factory RefreshSemanticsTexts.of(BuildContext context) {
    return RefreshSemanticsTexts._(
      locale: Localizations.maybeLocaleOf(context),
      strings: PullexLocalizations.of(context)?.currentLocalization ??
          EnRefreshString(),
      appDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
  }

  const RefreshSemanticsTexts._({
    required this.locale,
    required this.strings,
    required this.appDirection,
  });

  /// The locale of the app, or null without a [Localizations] ancestor.
  final Locale? locale;

  /// The strings of the app's language, English when it has none.
  final RefreshString strings;

  /// The ambient direction, left-to-right without a [Directionality]
  /// ancestor.
  final TextDirection appDirection;

  bool get _isForeignApp {
    final String? languageCode = locale?.languageCode;
    return languageCode != null && languageCode != fallbackLanguageCode;
  }

  // Chooses Traditional Chinese the way Flutter's Material localizations do:
  // for the Hant script, and for Hong Kong and Taiwan unless the script is
  // Hans.
  String? get _actionLabelKey {
    final Locale? locale = this.locale;
    if (locale == null) {
      return null;
    }
    final bool isTraditionalChinese = locale.languageCode == 'zh' &&
        (locale.scriptCode == 'Hant' ||
            (locale.scriptCode != 'Hans' &&
                (locale.countryCode == 'HK' || locale.countryCode == 'TW')));
    return isTraditionalChinese ? 'zh_Hant' : locale.languageCode;
  }

  /// The label of the "Refresh" action and of the list node carrying it.
  ///
  /// A non-empty [customLabel] wins and is read in the app's direction.
  SemanticsText actionLabel(String? customLabel) {
    if (customLabel != null && customLabel.isNotEmpty) {
      return SemanticsText(customLabel, direction: appDirection);
    }
    final String? translated = refreshActionLabels[_actionLabelKey];
    return SemanticsText(
      translated ?? refreshActionLabels[fallbackLanguageCode]!,
      direction: TextDirection.ltr,
      isFallback: translated == null && _isForeignApp,
    );
  }

  /// The string [text] picks from [strings] as a status announcement; null or
  /// empty gives [SemanticsText.empty].
  SemanticsText status(String? Function(RefreshString strings) text) {
    final String? value = text(strings);
    if (value == null || value.isEmpty) {
      return SemanticsText.empty;
    }
    final bool isBuiltIn = _builtInStrings.contains(strings.runtimeType);
    return SemanticsText(
      value,
      direction: isBuiltIn ? TextDirection.ltr : appDirection,
      isFallback: strings is EnRefreshString && _isForeignApp,
    );
  }
}
