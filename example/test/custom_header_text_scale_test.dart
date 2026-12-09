import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';
import 'package:pullex_example/ui/custom_header/custom_header_example.dart';

const _frame = Duration(milliseconds: 16);

void main() {
  for (final scale in <double>[2.0, 3.0]) {
    testWidgets('the custom header fits its text at text scale $scale',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: const CustomHeaderExample(),
      ));
      await tester.pump();

      final controller =
          tester.widget<PullexRefresh>(find.byType(PullexRefresh)).controller;
      final gesture = await tester
          .startGesture(tester.getCenter(find.byType(PullexRefresh)));
      addTearDown(gesture.removePointer);
      var timeStamp = Duration.zero;
      for (var step = 0;
          step < 40 && controller.headerStatus != RefreshStatus.canRefresh;
          step++) {
        timeStamp += _frame;
        await gesture.moveBy(const Offset(0, 10), timeStamp: timeStamp);
        await tester.pump(_frame);
      }

      expect(controller.headerStatus, RefreshStatus.canRefresh);
      expect(tester.takeException(), isNull);
    });
  }
}
