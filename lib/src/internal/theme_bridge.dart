/*
    Based on original work by Jpeng (peng8350@gmail.com)
    Original repository: https://github.com/xxzj990-game/flutter_pulltorefresh

    Modified and maintained by Drivecode Team
    Modifications include bug fixes, refactoring, enhancements
    This file is part of the pullex package.
 */

// The built-in indicators keep their Material and Cupertino defaults in 1.x
// for visual compatibility, so this file is the only one in lib/ that imports
// these libraries. 2.0 replaces it with a widgets-only theme.
// ignore: deprecated_member_use
import 'package:flutter/cupertino.dart'
    show CupertinoActivityIndicator, CupertinoTheme;
import 'package:flutter/foundation.dart';
// Same reason as the cupertino import above.
// ignore: deprecated_member_use
import 'package:flutter/material.dart'
    show
        CircularProgressIndicator,
        Colors,
        DefaultMaterialLocalizations,
        Icons,
        MaterialLocalizations,
        RefreshProgressIndicator,
        Theme;
import 'package:flutter/widgets.dart';

/// Colors used as defaults by the built-in indicators.
///
/// The Material values are the identical Material constants, so defaults stay
/// `==` to what 1.0 shipped.
class PullexColors {
  PullexColors._();

  /// `Colors.grey`, the 1.0 default of the status text and icons.
  static const Color grey = Colors.grey;

  /// `Colors.redAccent`.
  static const Color redAccent = Colors.redAccent;

  /// `Colors.transparent`.
  static const Color transparent = Colors.transparent;

  /// `Colors.white`.
  static const Color white = Colors.white;

  /// The default color of the status text and icons of the built-in
  /// indicators: a grey that follows the ambient brightness.
  ///
  /// [resolveIndicatorColor] paints it as `Color(0xFF616161)` on light themes
  /// and `Color(0xFF9E9E9E)` on dark ones. Only this constant is replaced; any
  /// other color, even one with the same value, is painted as it is.
  static const Color indicatorForeground = _IndicatorForeground();
}

// Users cannot create this type, so a color of this type is always the
// built-in default and never a color the user chose.
class _IndicatorForeground extends Color {
  const _IndicatorForeground() : super(_lightIndicatorForeground);
}

// Colors.grey.shade700: 5.4:1 or more on every light Material and Cupertino
// background, where Colors.grey reaches only 2.6:1.
const int _lightIndicatorForeground = 0xFF616161;

// Colors.grey, the 1.0 default, which already reaches 4.9:1 or more on dark
// backgrounds.
const int _darkIndicatorForeground = 0xFF9E9E9E;

/// The color to paint for [color]: the grey for the ambient brightness if
/// [color] is [PullexColors.indicatorForeground], otherwise [color] itself.
///
/// The brightness comes from the ambient `CupertinoTheme`, which a Material
/// `Theme` also provides, and falls back to the platform brightness, so it
/// is right in Material, Cupertino and plain widgets apps. Registers a
/// dependency on both, so callers rebuild when the brightness changes.
Color? resolveIndicatorColor(BuildContext context, Color? color) {
  if (color is! _IndicatorForeground) {
    return color;
  }
  final Brightness brightness =
      CupertinoTheme.maybeBrightnessOf(context) ?? Brightness.light;
  return Color(
    brightness == Brightness.dark
        ? _darkIndicatorForeground
        : _lightIndicatorForeground,
  );
}

/// Material icons used as defaults by the built-in indicators.
class PullexIcons {
  PullexIcons._();

  /// `Icons.arrow_downward`.
  static const IconData arrowDownward = Icons.arrow_downward;

  /// `Icons.arrow_upward`.
  static const IconData arrowUpward = Icons.arrow_upward;

  /// `Icons.autorenew`.
  static const IconData autorenew = Icons.autorenew;

  /// `Icons.close`.
  static const IconData close = Icons.close;

  /// `Icons.done`.
  static const IconData done = Icons.done;

  /// `Icons.error`.
  static const IconData error = Icons.error;

  /// `Icons.refresh`.
  static const IconData refresh = Icons.refresh;
}

/// The ambient `ThemeData.primaryColor`, the default accent of
/// `MaterialHeader` and `StretchHeader`.
///
/// Registers a dependency on the ambient theme, so callers rebuild when it
/// changes.
Color themePrimaryColor(BuildContext context) => Theme.of(context).primaryColor;

/// The default refreshing spinner: Cupertino on iOS, Material elsewhere.
Widget platformSpinner() => defaultTargetPlatform == TargetPlatform.iOS
    ? const CupertinoActivityIndicator()
    : const CircularProgressIndicator(strokeWidth: 2.0);

/// A Material circular spinner painted with [valueColor].
Widget circularSpinner({
  required Animation<Color?> valueColor,
  required double strokeWidth,
}) {
  return CircularProgressIndicator(
    valueColor: valueColor,
    strokeWidth: strokeWidth,
  );
}

/// A Material refresh spinner on a raised disc, as drawn by `MaterialHeader`.
///
/// A null [value] spins indefinitely.
Widget refreshProgressIndicator({
  double? value,
  Animation<Color?>? valueColor,
  Color? backgroundColor,
  String? semanticsLabel,
  String? semanticsValue,
}) {
  return RefreshProgressIndicator(
    semanticsLabel: semanticsLabel,
    semanticsValue: semanticsValue,
    value: value,
    valueColor: valueColor,
    backgroundColor: backgroundColor,
  );
}

/// The localized "Refresh" label of the Material refresh indicator.
///
/// Falls back to English, because `CupertinoApp` and `WidgetsApp` provide no
/// `MaterialLocalizations`.
String refreshIndicatorSemanticLabel(BuildContext context) {
  return (Localizations.of<MaterialLocalizations>(
            context,
            MaterialLocalizations,
          ) ??
          const DefaultMaterialLocalizations())
      .refreshIndicatorSemanticLabel;
}
