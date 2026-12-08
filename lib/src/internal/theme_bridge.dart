/*
    Based on original work by Jpeng (peng8350@gmail.com)
    Original repository: https://github.com/xxzj990-game/flutter_pulltorefresh

    Modified and maintained by Drivecode Team
    Modifications include bug fixes, refactoring, enhancements
    This file is part of the pullex package.
 */

import 'dart:math' as math;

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
        ColorScheme,
        Colors,
        DefaultMaterialLocalizations,
        Icons,
        MaterialLocalizations,
        RefreshProgressIndicator,
        Theme,
        ThemeData;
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

/// The ambient `ThemeData.primaryColor`, the default spinner color of
/// `MaterialHeader`.
///
/// Registers a dependency on the ambient theme, so callers rebuild when it
/// changes.
Color themePrimaryColor(BuildContext context) => Theme.of(context).primaryColor;

/// The default color of the filled shapes of `WaterDropMaterialHeader`,
/// `StretchHeader` and `StretchCircleHeader`.
///
/// This is the ambient `ThemeData.primaryColor`, except where it equals
/// `ColorScheme.surface` in a Material 3 theme (Flutter's default for dark
/// Material 3 themes) or is `Colors.grey[900]` in a Material 2 dark theme
/// (Flutter's default there). In those themes `ColorScheme.primary` is
/// blended over the background (`ColorScheme.surface` in Material 3,
/// `ThemeData.canvasColor` in Material 2) at the highest opacity, in 5% steps
/// down from 60% in Material 3 and from 100% in Material 2, that gives the
/// shape 3:1 against the background and keeps white at 3:1 on the shape. If
/// no step does, `ThemeData.primaryColor` stays.
///
/// Registers a dependency on the ambient theme, so callers rebuild when it
/// changes.
Color themeShapeColor(BuildContext context) {
  final ThemeData theme = Theme.of(context);
  final ColorScheme colorScheme = theme.colorScheme;
  final Color? shape;
  if (theme.useMaterial3) {
    // 60% balances the baseline and default seeded dark schemes at about
    // 4.6:1 for the shape and 4.0:1 for white; more opaque blends favor the
    // shape over the indicator on top of it.
    shape = theme.primaryColor == colorScheme.surface
        ? _visibleBlend(colorScheme.primary, colorScheme.surface, fromStep: 12)
        : null;
  } else {
    // The Material 2 dark theme paints Colors.grey[900] on Colors.grey[850]
    // (1.2:1); its unblended ColorScheme.primary reaches 4.2:1 there.
    shape = theme.brightness == Brightness.dark &&
            theme.primaryColor == Colors.grey[900]
        ? _visibleBlend(colorScheme.primary, theme.canvasColor, fromStep: 20)
        : null;
  }
  return shape ?? theme.primaryColor;
}

const int _blendSteps = 20;

// The most opaque blend of [color] over [background], from
// `fromStep / _blendSteps` down, that keeps 3:1 against [background] and
// keeps white at 3:1 on it, or null when none does.
Color? _visibleBlend(
  Color color,
  Color background, {
  required int fromStep,
}) {
  final double backgroundLuminance = background.computeLuminance();
  for (int step = fromStep; step > 0; step--) {
    final Color blend = _opaque8Bit(
      Color.alphaBlend(
        color.withValues(alpha: step / _blendSteps),
        background,
      ),
    );
    final double luminance = blend.computeLuminance();
    final double lighter = math.max(luminance, backgroundLuminance);
    final double darker = math.min(luminance, backgroundLuminance);
    // White reaches 3:1 only on colors with a relative luminance of 0.3 or
    // less: (1 + 0.05) / (0.3 + 0.05) = 3.
    if (luminance <= 0.3 && (lighter + 0.05) / (darker + 0.05) >= 3) {
      return blend;
    }
  }
  return null;
}

// The screen shows 8 bits per channel, and rounding to them can move a blend
// at the limit below 3:1, so blends are checked and painted as rounded.
Color _opaque8Bit(Color color) {
  return Color.fromARGB(
    0xFF,
    (color.r * 255).round(),
    (color.g * 255).round(),
    (color.b * 255).round(),
  );
}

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
