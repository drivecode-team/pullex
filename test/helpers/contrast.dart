import 'dart:math' as math;

import 'package:flutter/painting.dart';

/// The WCAG 2.x relative luminance of [color], ignoring its alpha.
double relativeLuminance(Color color) {
  double linear(double channel) => channel <= 0.04045
      ? channel / 12.92
      : math.pow((channel + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * linear(color.r) +
      0.7152 * linear(color.g) +
      0.0722 * linear(color.b);
}

/// The WCAG 2.x contrast ratio of [foreground] painted over the opaque
/// [background], from 1 to 21.
///
/// A translucent [foreground] is blended over [background] first, as the
/// screen shows it.
double contrastRatio(Color foreground, Color background) {
  final double foregroundLuminance =
      relativeLuminance(Color.alphaBlend(foreground, background));
  final double backgroundLuminance = relativeLuminance(background);
  final double lighter = math.max(foregroundLuminance, backgroundLuminance);
  final double darker = math.min(foregroundLuminance, backgroundLuminance);
  return (lighter + 0.05) / (darker + 0.05);
}

/// The minimum contrast of body text, WCAG 1.4.3 (AA).
const double kMinTextContrast = 4.5;

/// The minimum contrast of icons and other graphical objects, WCAG 1.4.11.
const double kMinIconContrast = 3.0;

/// `color` as `#RRGGBB` for failure messages.
String hexColor(Color color) {
  final int rgb = argb(color) & 0xFFFFFF;
  return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}'
      '${color.a < 1 ? ' at alpha ${color.a.toStringAsFixed(2)}' : ''}';
}

/// `color` as a 32-bit ARGB value, built from its components so it works on
/// every supported Flutter version.
int argb(Color color) {
  int channel(double value) => (value * 255).round() & 0xFF;
  return channel(color.a) << 24 |
      channel(color.r) << 16 |
      channel(color.g) << 8 |
      channel(color.b);
}
