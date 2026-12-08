import 'package:flutter_test/flutter_test.dart';

/// Checks the Android and iOS tap target, labeled tap target and text
/// contrast guidelines on the current frame.
Future<void> expectA11yGuidelines(WidgetTester tester) async {
  final SemanticsHandle handle = tester.ensureSemantics();
  try {
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
  } finally {
    handle.dispose();
  }
}

/// The messages announced since the last call, in order.
List<String> announcements(WidgetTester tester) {
  return tester
      .takeAnnouncements()
      .map((CapturedAccessibilityAnnouncement announcement) =>
          announcement.message)
      .toList();
}
