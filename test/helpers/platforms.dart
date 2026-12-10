import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Both platforms whose default physics differ: bouncing (iOS) and clamping
/// (Android).
const TargetPlatformVariant bothPlatforms =
    TargetPlatformVariant(<TargetPlatform>{
  TargetPlatform.iOS,
  TargetPlatform.android,
});

/// The desktop platforms, where the refresher adds no screen reader action
/// and no live region.
const TargetPlatformVariant desktopPlatforms =
    TargetPlatformVariant(<TargetPlatform>{
  TargetPlatform.macOS,
  TargetPlatform.windows,
  TargetPlatform.linux,
});

/// The platforms whose default physics bounce.
const TargetPlatformVariant applePlatforms =
    TargetPlatformVariant(<TargetPlatform>{
  TargetPlatform.iOS,
  TargetPlatform.macOS,
});

/// Every mobile and desktop platform pullex supports.
final TargetPlatformVariant mobileAndDesktopPlatforms =
    TargetPlatformVariant(<TargetPlatform>{
  ...bothPlatforms.values,
  ...desktopPlatforms.values,
});
