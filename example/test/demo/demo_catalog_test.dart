import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pullex_example/demo/demo_catalog.dart';

import 'helpers.dart';

void main() {
  group('demoCatalog', () {
    test('lists the permanent slugs and their titles in order', () {
      expect(
        [for (final demo in demoCatalog) (demo.slug, demo.title)],
        [for (final MapEntry(:key, :value) in demos.entries) (key, value.$1)],
      );
    });

    test('gives every demo a hint of its own', () {
      final hints = {for (final demo in demoCatalog) demo.hint};
      expect(hints, hasLength(demos.length));
      expect(hints, isNot(contains(isEmpty)));
    });

    test('says how to pull with a finger as well as with a mouse', () {
      expect(demoCatalog.first.hint, 'Pull the list down, then let go.');
    });

    test('tells where to start the long pull of the second level', () {
      final twoLevel = demoCatalog.singleWhere(
        (demo) => demo.slug == 'two-level',
      );
      expect(twoLevel.hint, contains('Start near the top and keep pulling.'));
    });

    test('points "View source" at the file that declares the screen', () {
      for (final demo in demoCatalog) {
        expect(demo.sourcePath, startsWith('example/lib/ui/'));
        expect(
          File('../${demo.sourcePath}').readAsStringSync(),
          contains('class ${demos[demo.slug]!.$2} '),
          reason: demo.sourcePath,
        );
      }
    });
  });
}
