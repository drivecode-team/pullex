import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:pullex/pullex.dart';

/// Loads [PullexLocalizations] for Arabic, which pullex does not translate.
///
/// Listed before [PullexLocalizations.delegate] so that debug builds do not
/// report that no delegate supports the `ar` locale.
class ArabicPullexLocalizationsDelegate
    extends LocalizationsDelegate<PullexLocalizations> {
  /// Creates the Arabic delegate.
  const ArabicPullexLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'ar';

  // Uses the English strings; add an 'ar' entry to `values` to translate.
  @override
  Future<PullexLocalizations> load(Locale locale) =>
      SynchronousFuture<PullexLocalizations>(PullexLocalizations(locale));

  @override
  bool shouldReload(ArabicPullexLocalizationsDelegate old) => false;
}
