import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart'
    hide RefreshIndicator, RefreshIndicatorState;
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/contrast.dart';
import '../../helpers/helpers.dart';
import '../../helpers/indicator_visuals.dart';

// Flutter's default ThemeData.primaryColor is as dark as the background in
// dark themes: Material 3 derives it from the surface color (1.00:1), and
// the Material 2 dark theme uses Colors.grey[900] on Colors.grey[850]
// (1.22:1). A shape painted with it is invisible.

// A held 180 pixel drag, past the 80 pixel trigger distance; every shape
// covers this point then.
const double _pull = 180;
const Offset _insideShape = Offset(150, 4);

const Color _white = Color(0xFFFFFFFF);

final ThemeData _material3Dark =
    ThemeData(useMaterial3: true, brightness: Brightness.dark);
final ThemeData _material3Light =
    ThemeData(useMaterial3: true, brightness: Brightness.light);
final ThemeData _material2Dark =
    ThemeData(useMaterial3: false, brightness: Brightness.dark);
final ThemeData _material2Light =
    ThemeData(useMaterial3: false, brightness: Brightness.light);

/// A header whose filled shape defaults to a theme color.
class _ShapeHeader {
  const _ShapeHeader(
    this.name,
    this.build, {
    this.hasWhiteIndicator = true,
    this.opaqueIndicatorAt,
  });

  final String name;

  /// Builds the header with [color] as its shape color, or the default.
  final Widget Function(Color? color) build;

  /// Whether the header draws its indicator over the shape in white by
  /// default.
  final bool hasWhiteIndicator;

  /// Where the pulled header paints its indicator opaque, or null when the
  /// indicator is still fading in there.
  final Offset? opaqueIndicatorAt;

  @override
  String toString() => name;
}

final List<_ShapeHeader> _headers = <_ShapeHeader>[
  _ShapeHeader(
    'WaterDropMaterialHeader',
    (Color? color) => WaterDropMaterialHeader(backgroundColor: color),
  ),
  _ShapeHeader(
    'StretchHeader',
    (Color? color) => StretchHeader(stretchColor: color),
    hasWhiteIndicator: false,
  ),
  _ShapeHeader(
    'StretchCircleHeader',
    (Color? color) => StretchCircleHeader(stretchColor: color),
    opaqueIndicatorAt: const Offset(200, 72),
  ),
];

Future<void> _pumpPulled(
  WidgetTester tester,
  ThemeData theme,
  Widget header,
) async {
  await pumpRefresher(
    tester,
    header: header,
    theme: theme.brightness,
    configuration: (Widget child) => Theme(data: theme, child: child),
  );
  final TestGesture gesture = await pullAndHold(tester, _pull);
  addTearDown(() async {
    await release(tester, gesture);
    await pumpFor(tester, const Duration(seconds: 2));
  });
}

Future<Color> _pixelAt(WidgetTester tester, Offset position) async {
  final Element boundary = find.byKey(refresherBoundaryKey).evaluate().single;
  final Color? color = await tester.runAsync<Color>(() async {
    final ui.Image image = await captureImage(boundary);
    try {
      final ByteData bytes =
          (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      final int index =
          (position.dy.round() * image.width + position.dx.round()) * 4;
      return Color.fromARGB(
        bytes.getUint8(index + 3),
        bytes.getUint8(index),
        bytes.getUint8(index + 1),
        bytes.getUint8(index + 2),
      );
    } finally {
      image.dispose();
    }
  });
  return color!;
}

void main() {
  final Map<String, ThemeData> darkDefaults = <String, ThemeData>{
    'a Material 3 dark theme': _material3Dark,
    'a high-contrast seeded Material 3 dark theme': ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: Colors.blue,
        brightness: Brightness.dark,
        contrastLevel: 1.0,
      ),
    ),
    'a monochrome Material 3 dark theme': ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: Colors.blue,
        brightness: Brightness.dark,
        dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
      ),
    ),
    'the default Material 2 dark theme': _material2Dark,
  };

  for (final _ShapeHeader header in _headers) {
    group('$header default shape color', () {
      for (final MapEntry<String, ThemeData> theme in darkDefaults.entries) {
        testWidgets('reaches 3:1 against the background of ${theme.key}',
            (WidgetTester tester) async {
          await _pumpPulled(tester, theme.value, header.build(null));

          final Color shape = await _pixelAt(tester, _insideShape);
          final Color background = refresherBackground(tester);
          final double ratio = contrastRatio(shape, background);
          expect(
            ratio,
            greaterThanOrEqualTo(kMinIconContrast),
            reason: 'shape ${hexColor(shape)} on ${hexColor(background)} is '
                '${ratio.toStringAsFixed(2)}:1',
          );
        });

        if (header.hasWhiteIndicator) {
          testWidgets(
              'keeps the white indicator at 3:1 on the shape in '
              '${theme.key}', (WidgetTester tester) async {
            await _pumpPulled(tester, theme.value, header.build(null));

            final Color shape = await _pixelAt(tester, _insideShape);
            final Offset? indicatorAt = header.opaqueIndicatorAt;
            final Color indicator = indicatorAt == null
                ? _white
                : await _pixelAt(tester, indicatorAt);
            expect(hexColor(indicator), hexColor(_white));
            final double ratio = contrastRatio(indicator, shape);
            expect(
              ratio,
              greaterThanOrEqualTo(kMinIconContrast),
              reason: 'white on ${hexColor(shape)} is '
                  '${ratio.toStringAsFixed(2)}:1',
            );
          });
        }
      }

      for (final MapEntry<String, ThemeData> theme in <String, ThemeData>{
        'a Material 3 light': _material3Light,
        'a Material 2 light': _material2Light,
      }.entries) {
        testWidgets('is ThemeData.primaryColor in ${theme.key} theme',
            (WidgetTester tester) async {
          await _pumpPulled(tester, theme.value, header.build(null));

          expect(
            hexColor(await _pixelAt(tester, _insideShape)),
            hexColor(theme.value.primaryColor),
          );
        });
      }

      for (final bool useMaterial3 in <bool>[true, false]) {
        testWidgets(
            'is ThemeData.primaryColor when a Material ${useMaterial3 ? 3 : 2} '
            'dark theme sets it explicitly', (WidgetTester tester) async {
          const Color primaryColor = Color(0xFF00897B);
          await _pumpPulled(
            tester,
            ThemeData(
              useMaterial3: useMaterial3,
              brightness: Brightness.dark,
              primaryColor: primaryColor,
            ),
            header.build(null),
          );

          expect(
            hexColor(await _pixelAt(tester, _insideShape)),
            hexColor(primaryColor),
          );
        });
      }

      for (final MapEntry<String, ThemeData> theme in <String, ThemeData>{
        'a Material 3 dark theme': ThemeData(
          useMaterial3: true,
          colorScheme: const ColorScheme.dark(primary: Color(0xFF3F51B5)),
        ),
        'a Material 2 dark theme': ThemeData(
          useMaterial3: false,
          brightness: Brightness.dark,
          primarySwatch: Colors.indigo,
        ),
      }.entries) {
        testWidgets(
            'is ThemeData.primaryColor in ${theme.key} where no blend of the '
            'primary color reaches 3:1 against the background',
            (WidgetTester tester) async {
          await _pumpPulled(tester, theme.value, header.build(null));

          expect(
            hexColor(await _pixelAt(tester, _insideShape)),
            hexColor(theme.value.primaryColor),
          );
        });
      }

      testWidgets(
          'gives way to an explicit color, even one that matches the '
          'Material 3 dark surface', (WidgetTester tester) async {
        final Color surface = _material3Dark.colorScheme.surface;
        await _pumpPulled(tester, _material3Dark, header.build(surface));

        expect(
          hexColor(await _pixelAt(tester, _insideShape)),
          hexColor(surface),
        );
      });
    });
  }
}
