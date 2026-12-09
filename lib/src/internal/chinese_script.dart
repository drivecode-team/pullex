/*
    Based on original work by Jpeng (peng8350@gmail.com)
    Original repository: https://github.com/xxzj990-game/flutter_pulltorefresh

    Modified and maintained by Drivecode Team
    Modifications include bug fixes, refactoring, enhancements
    This file is part of the pullex package.
 */

import 'package:flutter/widgets.dart';

/// Whether [locale] reads Traditional Chinese.
///
/// Follows Flutter's Material localizations: the Hant script, and Hong Kong
/// and Taiwan unless the script is Hans.
bool isTraditionalChinese(Locale locale) {
  return locale.languageCode == 'zh' &&
      (locale.scriptCode == 'Hant' ||
          (locale.scriptCode != 'Hans' &&
              (locale.countryCode == 'HK' || locale.countryCode == 'TW')));
}
