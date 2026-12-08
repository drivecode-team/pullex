import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Both platforms whose default physics differ: bouncing (iOS) and clamping
/// (Android).
const TargetPlatformVariant bothPlatforms =
    TargetPlatformVariant(<TargetPlatform>{
  TargetPlatform.iOS,
  TargetPlatform.android,
});
