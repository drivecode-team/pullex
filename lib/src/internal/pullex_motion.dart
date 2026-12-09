/*
    Based on original work by Jpeng (peng8350@gmail.com)
    Original repository: https://github.com/xxzj990-game/flutter_pulltorefresh

    Modified and maintained by Drivecode Team
    Modifications include bug fixes, refactoring, enhancements
    This file is part of the pullex package.
 */

import 'package:flutter/animation.dart';

/// Durations and curves of the built-in indicators, from the Material 3
/// motion system.
class PullexMotion {
  PullexMotion._();

  /// How long a new status takes to fade in.
  static const Duration statusFadeIn = Duration(milliseconds: 200);

  /// How long the previous status takes to fade out.
  static const Duration statusFadeOut = Duration(milliseconds: 100);

  /// The Material 3 emphasized decelerate curve, for content that enters.
  ///
  /// It rises fast, so a status that changes back and forth under the finger
  /// never fades to blank.
  static const Curve emphasizedDecelerate = Cubic(0.05, 0.7, 0.1, 1.0);
}
