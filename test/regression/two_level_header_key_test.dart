import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// TwoLevelHeader takes a key like every other widget; the key must reach the
// widget so apps can find it and control its identity.

void main() {
  group('TwoLevelHeader key', () {
    testWidgets('the key passed to TwoLevelHeader is the key of the widget',
        (WidgetTester tester) async {
      const Key key = ValueKey<String>('two-level-header');
      await pumpRefresher(
        tester,
        header: const TwoLevelHeader(
          key: key,
          twoLevelWidget: Text('second floor'),
        ),
        enableTwoLevel: true,
      );

      expect(find.byKey(key, skipOffstage: false), findsOneWidget);
    });
  });
}
