import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex_example/demo/demo_config.dart';

DemoConfig _parse(String location) => DemoConfig.fromUri(Uri.parse(location));

void main() {
  group('DemoConfig', () {
    test('reads every key', () {
      expect(
        _parse('/two-level?theme=dark&dir=rtl&platform=android&textScale=2'),
        const DemoConfig(
          slug: 'two-level',
          theme: Brightness.dark,
          direction: TextDirection.rtl,
          platform: TargetPlatform.android,
          textScale: 2,
        ),
      );
      expect(
        _parse('/two-level?theme=light&dir=ltr&platform=ios&textScale=1'),
        const DemoConfig(
          slug: 'two-level',
          theme: Brightness.light,
          direction: TextDirection.ltr,
          platform: TargetPlatform.iOS,
          textScale: 1,
        ),
      );
    });

    test('leaves absent keys unset, so they follow the device', () {
      expect(_parse('/'), const DemoConfig());
      expect(_parse(''), const DemoConfig());
      expect(_parse('/load-more'), const DemoConfig(slug: 'load-more'));
      expect(
        _parse('/load-more?theme=dark'),
        const DemoConfig(slug: 'load-more', theme: Brightness.dark),
      );
    });

    for (final query in const [
      'theme=blue',
      'theme=',
      'dir=up',
      'platform=windows',
      'textScale=big',
      'textScale=',
      'textScale=NaN',
      'lang=uk',
      // Not valid UTF-8: decoding the query throws.
      'theme=%FF',
    ]) {
      test('ignores $query', () {
        expect(
          _parse('/load-more?$query'),
          const DemoConfig(slug: 'load-more'),
        );
      });
    }

    test('ignores an invalid value without losing the valid ones', () {
      expect(
        _parse('/load-more?theme=blue&dir=rtl&lang=uk'),
        const DemoConfig(slug: 'load-more', direction: TextDirection.rtl),
      );
    });

    for (final (value, expected) in const [
      ('0.5', 1.0),
      ('-3', 1.0),
      ('1.5', 1.5),
      ('2.01', 2.0),
      ('40', 2.0),
    ]) {
      test('reads textScale=$value as $expected', () {
        expect(_parse('/load-more?textScale=$value').textScale, expected);
      });
    }

    test('keeps an unknown slug, so the app can say it does not exist', () {
      expect(_parse('/no-such-demo').slug, 'no-such-demo');
    });

    test('writes only the keys that are set', () {
      expect(const DemoConfig().toUri().toString(), '/');
      expect(
        const DemoConfig(slug: 'water-drop').toUri().toString(),
        '/water-drop',
      );
      expect(
        const DemoConfig(
          slug: 'water-drop',
          theme: Brightness.dark,
        ).toUri().toString(),
        '/water-drop?theme=dark',
      );
    });

    test('writes whole text scales without a fraction', () {
      expect(
        const DemoConfig(slug: 'water-drop', textScale: 2).toUri().toString(),
        '/water-drop?textScale=2',
      );
      expect(
        const DemoConfig(slug: 'water-drop', textScale: 1.5).toUri().toString(),
        '/water-drop?textScale=1.5',
      );
    });

    test('survives the round trip through a URL', () {
      for (final slug in [null, 'base-header', 'no-such-demo']) {
        for (final theme in [null, ...Brightness.values]) {
          for (final direction in [null, ...TextDirection.values]) {
            for (final platform in [
              null,
              TargetPlatform.iOS,
              TargetPlatform.android,
            ]) {
              for (final textScale in [null, 1.0, 1.5, 2.0]) {
                final config = DemoConfig(
                  slug: slug,
                  theme: theme,
                  direction: direction,
                  platform: platform,
                  textScale: textScale,
                );
                final uri = config.toUri();
                expect(_parse(uri.toString()), config, reason: '$uri');
              }
            }
          }
        }
      }
    });
  });
}
