import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';
import 'package:pullex_example/main.dart';

void main() {
  for (final locale in const <Locale>[
    Locale.fromSubtags(
        languageCode: 'zh', scriptCode: 'Hant', countryCode: 'TW'),
    Locale.fromSubtags(languageCode: 'zh', countryCode: 'HK'),
  ]) {
    testWidgets('a $locale device shows Traditional Chinese texts',
        (tester) async {
      tester.platformDispatcher.localesTestValue = <Locale>[locale];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      await tester.pumpWidget(const MyApp());
      await tester.tap(find.text('Base Header'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      final strings =
          PullexLocalizations.of(tester.element(find.byType(PullexRefresh)))
              ?.currentLocalization;
      expect(strings?.idleRefreshText, ZhHantRefreshString().idleRefreshText);
    });
  }
}
