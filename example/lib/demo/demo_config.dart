import 'dart:ui';

import 'package:flutter/foundation.dart';

/// What the demo app shows: a demo and the settings its screen runs with.
///
/// Every address of the app is one config, `/<slug>?<settings>`. A setting
/// that is null follows the device and stays out of the address.
@immutable
class DemoConfig {
  /// Creates a config.
  const DemoConfig({
    this.slug,
    this.theme,
    this.direction,
    this.platform,
    this.textScale,
  });

  /// Reads the config from [uri] and ignores what it cannot understand.
  factory DemoConfig.fromUri(Uri uri) {
    final parameters = _queryParameters(uri);
    return DemoConfig(
      slug: _parseSlug(uri),
      theme: Brightness.values.asNameMap()[parameters['theme']],
      direction: TextDirection.values.asNameMap()[parameters['dir']],
      platform: switch (parameters['platform']) {
        'ios' => TargetPlatform.iOS,
        'android' => TargetPlatform.android,
        _ => null,
      },
      textScale: _parseTextScale(parameters['textScale']),
    );
  }

  static final RegExp _outerSlashes = RegExp(r'^/+|/+$');

  /// The name of the demo in the address, or null for the start page.
  ///
  /// Not every slug belongs to a demo: a mistyped address keeps its slug, so
  /// that the app can say the demo doesn't exist.
  final String? slug;

  /// The brightness of the app.
  final Brightness? theme;

  /// The text direction of the demo screen.
  final TextDirection? direction;

  /// The platform whose scrolling the demo screen imitates, iOS or Android.
  final TargetPlatform? platform;

  /// The text scale of the demo screen, from 1 to 2.
  final double? textScale;

  /// The [platform], or without one the phone that scrolls like the device.
  TargetPlatform get scrollPlatform =>
      platform ??
      switch (defaultTargetPlatform) {
        TargetPlatform.iOS || TargetPlatform.macOS => TargetPlatform.iOS,
        _ => TargetPlatform.android,
      };

  /// Returns a config for another demo, or the start page, that keeps the
  /// settings.
  DemoConfig withSlug(String? slug) => DemoConfig(
        slug: slug,
        theme: theme,
        direction: direction,
        platform: platform,
        textScale: textScale,
      );

  /// Returns a config with the given settings replaced.
  ///
  /// To follow the device again, create a [DemoConfig] with only the [slug].
  DemoConfig copyWith({
    Brightness? theme,
    TextDirection? direction,
    TargetPlatform? platform,
    double? textScale,
  }) =>
      DemoConfig(
        slug: slug,
        theme: theme ?? this.theme,
        direction: direction ?? this.direction,
        platform: platform ?? this.platform,
        textScale: textScale ?? this.textScale,
      );

  /// Returns the address of this config, which [DemoConfig.fromUri] reads.
  Uri toUri() {
    final parameters = {
      if (theme case final theme?) 'theme': theme.name,
      if (direction case final direction?) 'dir': direction.name,
      if (platform case final platform?)
        'platform': platform.name.toLowerCase(),
      if (textScale case final textScale?)
        'textScale': _formatTextScale(textScale),
    };
    return Uri(
      path: '/${slug ?? ''}',
      // An empty map would leave a trailing question mark.
      queryParameters: parameters.isEmpty ? null : parameters,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DemoConfig &&
      other.slug == slug &&
      other.theme == theme &&
      other.direction == direction &&
      other.platform == platform &&
      other.textScale == textScale;

  @override
  int get hashCode => Object.hash(slug, theme, direction, platform, textScale);

  @override
  String toString() => 'DemoConfig(${toUri()})';

  static String? _parseSlug(Uri uri) {
    final slug = uri.path.replaceAll(_outerSlashes, '');
    try {
      // The web engine decodes every address the app reports to the browser,
      // and `%FF` is not valid UTF-8.
      Uri.decodeComponent(slug);
    } on FormatException {
      return null;
    }
    return slug.isEmpty ? null : slug;
  }

  static Map<String, String> _queryParameters(Uri uri) {
    try {
      return uri.queryParameters;
    } on FormatException {
      // The address can be typed by hand, and a query such as `%FF` is not
      // valid UTF-8.
      return const {};
    }
  }

  static double? _parseTextScale(String? value) {
    final textScale = double.tryParse(value ?? '');
    if (textScale == null || textScale.isNaN) return null;
    return textScale.clamp(1, 2).toDouble();
  }

  // Doubles print as `2` on the web and as `2.0` elsewhere.
  static String _formatTextScale(double textScale) =>
      textScale % 1 == 0 ? '${textScale.toInt()}' : '$textScale';
}
