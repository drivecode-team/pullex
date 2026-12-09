import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// StretchHeader takes a key like every other widget; the key must reach the
// widget so apps can find it and control its identity.

void main() {
  group('StretchHeader key', () {
    testWidgets('the key passed to StretchHeader is the key of the widget',
        (WidgetTester tester) async {
      const Key key = ValueKey<String>('stretch-header');
      await pumpRefresher(
        tester,
        header: StretchHeader(key: key),
      );

      expect(find.byKey(key, skipOffstage: false), findsOneWidget);
    });
  });
}
