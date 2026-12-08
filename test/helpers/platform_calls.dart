import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Records every call on [SystemChannels.platform], which carries haptics.
///
/// Create it with [recordPlatformCalls]; the mock handler is removed in
/// teardown.
class PlatformCallRecorder {
  PlatformCallRecorder._();

  /// Every recorded call, in order.
  final List<MethodCall> calls = <MethodCall>[];

  /// The `HapticFeedback.vibrate` calls, which carry every haptic pattern.
  List<MethodCall> get haptics => calls
      .where((MethodCall call) => call.method == 'HapticFeedback.vibrate')
      .toList();

  /// The haptic types in call order: `null` for [HapticFeedback.vibrate], or
  /// the pattern name such as `HapticFeedbackType.lightImpact`.
  List<String?> get hapticTypes =>
      haptics.map((MethodCall call) => call.arguments as String?).toList();

  /// Forgets every recorded call.
  void clear() => calls.clear();
}

/// Installs a mock handler on [SystemChannels.platform] that records calls
/// and answers `null`.
PlatformCallRecorder recordPlatformCalls(WidgetTester tester) {
  final PlatformCallRecorder recorder = PlatformCallRecorder._();
  final TestDefaultBinaryMessenger messenger =
      tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (MethodCall call) async {
      recorder.calls.add(call);
      return null;
    },
  );
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return recorder;
}
