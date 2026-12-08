import 'package:flutter/material.dart'
    hide RefreshIndicator, RefreshIndicatorState;
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

// Defaults must stay the very Material constants 1.0 shipped: apps compare
// them, and `Colors.grey` is a MaterialColor, which a plain `Color` with the
// same ARGB does not equal. Const widgets are not compared by identity because
// widget creation tracking in tests gives each call site its own instance.
Matcher _icon(IconData icon, {double? size, required Color color}) {
  return isA<Icon>()
      .having((widget) => widget.icon, 'icon', icon)
      .having((widget) => widget.size, 'size', size)
      .having((widget) => widget.color, 'color', color)
      .having((widget) => widget.color.runtimeType, 'color type',
          color.runtimeType);
}

void main() {
  group('BaseHeader defaults', () {
    test('are the Material constants', () {
      const BaseHeader header = BaseHeader();

      expect(header.textStyle, const TextStyle(color: Colors.grey));
      expect(header.textStyle.color, isA<MaterialColor>());
      expect(header.failedIcon, _icon(Icons.error, color: Colors.grey));
      expect(header.completeIcon, _icon(Icons.done, color: Colors.grey));
      expect(header.idleIcon, _icon(Icons.arrow_downward, color: Colors.grey));
      expect(header.releaseIcon, _icon(Icons.refresh, color: Colors.grey));
    });
  });

  group('BaseFooter defaults', () {
    test('are the Material constants', () {
      const BaseFooter footer = BaseFooter();

      expect(footer.textStyle, const TextStyle(color: Colors.grey));
      expect(footer.failedIcon, _icon(Icons.error, color: Colors.grey));
      expect(footer.canLoadingIcon, _icon(Icons.autorenew, color: Colors.grey));
      expect(footer.idleIcon, _icon(Icons.arrow_upward, color: Colors.grey));
    });
  });

  group('WaterDropHeader defaults', () {
    test('are the Material constants', () {
      const WaterDropHeader header = WaterDropHeader();

      expect(header.waterDropColor, Colors.grey);
      expect(header.waterDropColor, isA<MaterialColor>());
      expect(
        header.idleIcon,
        _icon(Icons.autorenew, size: 15, color: Colors.white),
      );
    });
  });

  group('WaterDropMaterialHeader defaults', () {
    test('color is Colors.white', () {
      expect(const WaterDropMaterialHeader().color, Colors.white);
    });
  });

  group('StretchCircleHeader defaults', () {
    test('circleColor is Colors.white', () {
      expect(StretchCircleHeader().circleColor, Colors.white);
    });
  });

  group('TwoLevelHeader defaults', () {
    test('are the Material constants', () {
      const TwoLevelHeader header = TwoLevelHeader();

      expect(header.failedIcon, _icon(Icons.error, color: Colors.grey));
      expect(header.completeIcon, _icon(Icons.done, color: Colors.grey));
      expect(header.idleIcon, _icon(Icons.arrow_downward, color: Colors.grey));
      expect(header.releaseIcon, _icon(Icons.refresh, color: Colors.grey));
    });
  });
}
