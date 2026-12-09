import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const String _bridgePath = 'lib/src/internal/theme_bridge.dart';

// Matches directives on `material.dart`/`cupertino.dart` and their `src/` parts.
final RegExp _materialDirective = RegExp(
  r'''^\s*(import|export)\s+['"]package:flutter/(src/)?(material|cupertino)\b''',
);

const String _ignoreComment = '// ignore: deprecated_member_use';

List<File> _libFiles() {
  return Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.endsWith('.dart'))
      .toList();
}

String _normalized(String path) => path.replaceAll(r'\', '/');

void main() {
  group('lib/ sources', () {
    test('only the theme bridge imports material or cupertino', () {
      final List<String> offenders = <String>[];
      for (final File file in _libFiles()) {
        if (_normalized(file.path) == _bridgePath) {
          continue;
        }
        final List<String> lines = file.readAsLinesSync();
        for (int i = 0; i < lines.length; i++) {
          if (_materialDirective.hasMatch(lines[i])) {
            offenders.add('${file.path}:${i + 1}: ${lines[i].trim()}');
          }
        }
      }

      expect(offenders, isEmpty);
    });

    test('every material or cupertino import in the bridge is suppressed', () {
      final List<String> lines = File(_bridgePath).readAsLinesSync();
      final List<int> directives = <int>[
        for (int i = 0; i < lines.length; i++)
          if (_materialDirective.hasMatch(lines[i])) i,
      ];

      expect(directives, hasLength(2));
      for (final int i in directives) {
        expect(
          i > 0 && lines[i - 1].trim() == _ignoreComment,
          isTrue,
          reason: '$_bridgePath:${i + 1} needs `$_ignoreComment` above it.',
        );
      }
    });

    test('the theme bridge is not exported', () {
      final bool exported = _libFiles().any(
        (file) => file.readAsLinesSync().any(
            (line) => RegExp(r'^\s*export\b.*theme_bridge').hasMatch(line)),
      );

      expect(exported, isFalse);
    });
  });
}
