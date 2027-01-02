/*
    Based on original work by Jpeng (peng8350@gmail.com)
    Original repository: https://github.com/xxzj990-game/flutter_pulltorefresh

    Modified and maintained by Drivecode Team
    Modifications include bug fixes, refactoring, enhancements
    This file is part of the pullex package.
 */

import 'dart:async';

import 'package:flutter/widgets.dart';

/// Tells a scroll action of a screen reader from a drag by the user.
///
/// Flutter performs the action as a drag that starts, moves and ends in one
/// synchronous call. The distance it goes past the edge is no pull, so the
/// header must not react to it.
class SemanticsScroll {
  SemanticsScroll._();

  static final Expando<bool> _running = Expando<bool>();

  /// Whether a scroll action is running in the refresher of [owner].
  static bool isRunning(State<StatefulWidget>? owner) =>
      owner != null && (_running[owner] ?? false);

  /// Notes a scroll action from the [notification] its drag starts with.
  static void handleScrollStart(
    State<StatefulWidget> owner,
    ScrollStartNotification notification,
  ) {
    final DragStartDetails? details = notification.dragDetails;
    // Only a drag that comes from pointer events has a time stamp.
    if (details == null || details.sourceTimeStamp != null) return;
    _running[owner] = true;
    // An app can also drive a drag without a time stamp. Such a drag goes on
    // after this call and may refresh.
    scheduleMicrotask(() => _running[owner] = null);
  }
}
