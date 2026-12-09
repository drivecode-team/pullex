import 'package:flutter/material.dart'
    hide RefreshIndicator, RefreshIndicatorState;
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/contrast.dart';

// The status text and icons of BaseHeader and BaseFooter default to a grey
// that follows the ambient brightness (painted #616161 on light themes and
// #9E9E9E on dark ones). The default holds #616161 in a private Color
// subclass, so it equals neither Colors.grey nor a plain Color a user writes.
// The other defaults stay the very Material constants 1.0 shipped. Const
// widgets are not compared by identity because widget creation tracking in
// tests gives each call site its own instance.
const int _defaultForeground = 0xFF616161;

Matcher _icon(IconData icon, {double? size, required Color color}) {
  return isA<Icon>()
      .having((widget) => widget.icon, 'icon', icon)
      .having((widget) => widget.size, 'size', size)
      .having((widget) => widget.color, 'color', color)
      .having((widget) => widget.color.runtimeType, 'color type',
          color.runtimeType);
}

Matcher _defaultForegroundColor() {
  return isA<Color>()
      .having((color) => argb(color), 'ARGB', _defaultForeground)
      .having((color) => color == const Color(_defaultForeground),
          'equals a plain Color', isFalse)
      .having((color) => color == Colors.grey, 'equals Colors.grey', isFalse);
}

Matcher _defaultIcon(IconData icon) {
  return isA<Icon>()
      .having((widget) => widget.icon, 'icon', icon)
      .having((widget) => widget.size, 'size', isNull)
      .having((widget) => widget.color, 'color', _defaultForegroundColor());
}

void main() {
  group('BaseHeader defaults', () {
    test('use the brightness-dependent grey', () {
      const BaseHeader header = BaseHeader();

      expect(header.textStyle.color, _defaultForegroundColor());
      expect(header.failedIcon, _defaultIcon(Icons.error));
      expect(header.completeIcon, _defaultIcon(Icons.done));
      expect(header.idleIcon, _defaultIcon(Icons.arrow_downward));
      expect(header.releaseIcon, _defaultIcon(Icons.refresh));
    });
  });

  group('BaseFooter defaults', () {
    test('use the brightness-dependent grey', () {
      const BaseFooter footer = BaseFooter();

      expect(footer.textStyle.color, _defaultForegroundColor());
      expect(footer.failedIcon, _defaultIcon(Icons.error));
      expect(footer.canLoadingIcon, _defaultIcon(Icons.autorenew));
      expect(footer.idleIcon, _defaultIcon(Icons.arrow_upward));
    });
  });

  group('WaterDropHeader defaults', () {
    test('are a mid grey drop and a white Material icon', () {
      const WaterDropHeader header = WaterDropHeader();

      expect(header.waterDropColor, const Color(0xFF858585));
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
    test('are near-black on the red decoration', () {
      const TwoLevelHeader header = TwoLevelHeader();
      const Color nearBlack = Color(0xFF212121);

      expect(header.textStyle, const TextStyle(color: nearBlack));
      expect(header.failedIcon, _icon(Icons.error, color: nearBlack));
      expect(header.completeIcon, _icon(Icons.done, color: nearBlack));
      expect(header.idleIcon, _icon(Icons.arrow_downward, color: nearBlack));
      expect(header.releaseIcon, _icon(Icons.refresh, color: nearBlack));
    });
  });
}
