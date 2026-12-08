import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import 'pump_refresher.dart';

/// The golden surface in logical pixels: a strip around the indicator.
const Size kGoldenSurfaceSize = Size(400, 200);

/// A pull distance that arms refresh on the [kGoldenSurfaceSize] surface on
/// both platforms (about 96 pixels of overscroll).
///
/// Bouncing friction grows with the overscroll relative to the viewport, so
/// the short golden surface needs a longer pull than `kPullToRefresh`.
const double kGoldenPullToRefresh = 300;

/// One cell of the golden matrix: a theme brightness and a text direction.
@immutable
class GoldenVariant {
  /// Creates a variant for [brightness] and [textDirection].
  const GoldenVariant(this.brightness, this.textDirection);

  /// The theme brightness.
  final Brightness brightness;

  /// The ambient text direction.
  final TextDirection textDirection;

  /// `light` or `dark`, as used in golden file names.
  String get themeName => brightness == Brightness.light ? 'light' : 'dark';

  /// `ltr` or `rtl`, as used in golden file names.
  String get directionName =>
      textDirection == TextDirection.ltr ? 'ltr' : 'rtl';

  @override
  String toString() => '${themeName}_$directionName';
}

/// The light, left-to-right variant.
const GoldenVariant lightLtr =
    GoldenVariant(Brightness.light, TextDirection.ltr);

/// The light, right-to-left variant.
const GoldenVariant lightRtl =
    GoldenVariant(Brightness.light, TextDirection.rtl);

/// Theme x direction combinations: light and dark, each in LTR and, when
/// [includeRtl] is `true`, RTL.
List<GoldenVariant> goldenMatrix({bool includeRtl = true}) {
  return <GoldenVariant>[
    for (final Brightness brightness in Brightness.values.reversed)
      for (final TextDirection direction in <TextDirection>[
        TextDirection.ltr,
        if (includeRtl) TextDirection.rtl,
      ])
        GoldenVariant(brightness, direction),
  ];
}

/// The golden file path relative to the test file:
/// `goldens/<component>/<state>_<theme>_<dir>[_<platform>].png`.
///
/// [component] is the snake_case indicator name (`base_header`), [state] the
/// status enum name (`canRefresh`). Pass [platform] only for states that look
/// different per platform, such as the refreshing spinner.
String goldenPath(
  String component,
  String state,
  GoldenVariant variant, {
  TargetPlatform? platform,
}) {
  final String platformSuffix = platform == null
      ? ''
      // Enum.name needs Dart 2.15, above the declared language floor.
      : '_${platform.toString().split('.').last.toLowerCase()}';
  return 'goldens/$component/${state}_${variant.themeName}_'
      '${variant.directionName}$platformSuffix.png';
}

/// Pumps a refresher for a golden capture on the [kGoldenSurfaceSize]
/// surface, in the Material host with [variant]'s theme and direction.
Future<RefreshHarness> pumpForGolden(
  WidgetTester tester,
  GoldenVariant variant, {
  RefreshController? controller,
  Widget? header,
  Widget? footer,
  bool enablePullUp = false,
  bool enableTwoLevel = false,
  ConfigurationWrapper? configuration,
  Widget? child,
  int itemCount = 30,
  double textScale = 1.0,
  Size surfaceSize = kGoldenSurfaceSize,
}) {
  return pumpRefresher(
    tester,
    controller: controller,
    header: header,
    footer: footer,
    enablePullUp: enablePullUp,
    enableTwoLevel: enableTwoLevel,
    configuration: configuration,
    child: child,
    itemCount: itemCount,
    textScale: textScale,
    theme: variant.brightness,
    textDirection: variant.textDirection,
    surfaceSize: surfaceSize,
  );
}

/// Compares the refresher's repaint boundary with the golden file at [path].
Future<void> expectGolden(WidgetTester tester, String path) {
  return expectLater(
    find.byKey(refresherBoundaryKey),
    matchesGoldenFile(path),
  );
}

/// Declares a group of golden tests that loads the SDK fonts once in
/// `setUpAll`.
///
/// Off macOS the group is skipped with a reason. When the SDK fonts are
/// missing it is skipped locally, but on CI (the `CI` environment variable is
/// `true`) its `setUpAll` throws instead, so a broken font setup fails the
/// run rather than silently dropping every golden check.
///
/// The file must still be tagged with `@Tags(<String>['golden'])`.
void goldenGroup(String description, void Function() body) {
  group(
    description,
    () {
      setUpAll(loadGoldenFonts);
      body();
    },
    skip: goldenSkipReason(),
  );
}

const String _missingFontsMessage = 'Roboto and MaterialIcons were not found '
    'under <flutter root>/bin/cache/artifacts/material_fonts.';

bool get _isCi => Platform.environment['CI'] == 'true';

/// Why golden tests cannot run here, or `null` when they can.
///
/// Goldens are recorded and verified on macOS only, with Roboto and
/// MaterialIcons from the Flutter SDK cache. Missing fonts are a reason to
/// skip only outside CI; on CI this returns `null` and [loadGoldenFonts]
/// fails the group.
String? goldenSkipReason() {
  if (!Platform.isMacOS) {
    return 'Goldens are recorded and verified on macOS only.';
  }
  if (materialFontsDirectory() == null && !_isCi) {
    return _missingFontsMessage;
  }
  return null;
}

/// The Flutter SDK's `bin/cache/artifacts/material_fonts` directory, or
/// `null` when it cannot be found.
///
/// The SDK root comes from `FLUTTER_ROOT` or, failing that, from the parents
/// of the running `flutter_tester` executable.
Directory? materialFontsDirectory() {
  final List<String> roots = <String>[];
  final String? flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot != null && flutterRoot.isNotEmpty) {
    roots.add(flutterRoot);
  }
  Directory current = File(Platform.resolvedExecutable).parent;
  while (current.parent.path != current.path) {
    roots.add(current.path);
    current = current.parent;
  }
  for (final String root in roots) {
    final Directory fonts = Directory(
      '$root${Platform.pathSeparator}bin${Platform.pathSeparator}cache'
      '${Platform.pathSeparator}artifacts${Platform.pathSeparator}'
      'material_fonts',
    );
    if (File('${fonts.path}${Platform.pathSeparator}Roboto-Regular.ttf')
            .existsSync() &&
        File('${fonts.path}${Platform.pathSeparator}MaterialIcons-Regular.otf')
            .existsSync()) {
      return fonts;
    }
  }
  return null;
}

// Material typography asks for these families on iOS, macOS and Windows; the
// SDK ships none of them, so they get Roboto too and text never falls back to
// the box-glyph test font.
const List<String> _robotoAliases = <String>[
  'Roboto',
  'CupertinoSystemText',
  'CupertinoSystemDisplay',
  '.AppleSystemUIFont',
  'Segoe UI',
];

bool _goldenFontsLoaded = false;

/// Loads Roboto (also under the platform font names) and MaterialIcons from
/// the Flutter SDK cache. Safe to call more than once.
///
/// Call it from `setUpAll` of golden files only (or use [goldenGroup]):
/// real fonts change text metrics, so other tests keep the default test font.
/// Throws a [StateError] when the fonts are not in the SDK cache.
Future<void> loadGoldenFonts() async {
  if (_goldenFontsLoaded) {
    return;
  }
  TestWidgetsFlutterBinding.ensureInitialized();
  final Directory? directory = materialFontsDirectory();
  if (directory == null) {
    throw StateError(
      '$_missingFontsMessage Golden tests cannot run without them'
      '${_isCi ? ' and are not skipped on CI.' : '.'}',
    );
  }
  final List<File> robotoFiles =
      directory.listSync().whereType<File>().where((File file) {
    final String name = file.uri.pathSegments.last;
    return name.startsWith('Roboto-') && name.endsWith('.ttf');
  }).toList();
  final List<ByteData> roboto = <ByteData>[
    for (final File file in robotoFiles) _byteData(await file.readAsBytes()),
  ];
  for (final String family in _robotoAliases) {
    final FontLoader loader = FontLoader(family);
    for (final ByteData font in roboto) {
      loader.addFont(Future<ByteData>.value(font));
    }
    await loader.load();
  }
  final File icons = File(
    '${directory.path}${Platform.pathSeparator}MaterialIcons-Regular.otf',
  );
  final FontLoader iconLoader = FontLoader('MaterialIcons')
    ..addFont(Future<ByteData>.value(_byteData(await icons.readAsBytes())));
  await iconLoader.load();
  _goldenFontsLoaded = true;
}

ByteData _byteData(Uint8List bytes) => ByteData.sublistView(bytes);
