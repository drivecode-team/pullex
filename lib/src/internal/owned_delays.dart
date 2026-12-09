/*
    Based on original work by Jpeng (peng8350@gmail.com)
    Original repository: https://github.com/xxzj990-game/flutter_pulltorefresh

    Modified and maintained by Drivecode Team
    Modifications include bug fixes, refactoring, enhancements
    This file is part of the pullex package.
 */

import 'dart:async';

import 'package:flutter/widgets.dart';

/// Delays owned by a [State] that end when it is disposed.
///
/// The timer of a [Future.delayed] cannot be cancelled, so one still running
/// after its [State] left the tree fails the app's widget tests with "A Timer
/// is still pending even after the widget tree was disposed".
class OwnedDelays {
  OwnedDelays._();

  static final Expando<OwnedDelays> _byOwner = Expando<OwnedDelays>();

  // Each running timer with the completer of the future waiting on it.
  final Map<Timer, Completer<void>> _running = <Timer, Completer<void>>{};

  /// Completes after [duration], or as soon as [owner] is disposed, so code
  /// awaiting it always resumes and has to check whether [owner] is mounted.
  static Future<void> waitAtMost(
    State<StatefulWidget> owner,
    Duration duration,
  ) {
    final Completer<void> done = Completer<void>();
    if (!owner.mounted) {
      done.complete();
      return done.future;
    }
    final OwnedDelays delays = _byOwner[owner] ??= OwnedDelays._();
    late final Timer timer;
    timer = Timer(duration, () {
      delays._running.remove(timer);
      done.complete();
    });
    delays._running[timer] = done;
    return done.future;
  }

  /// Cancels the running delays of [owner] and completes their futures;
  /// called from its [State.dispose].
  static void cancel(State<StatefulWidget> owner) {
    final OwnedDelays? delays = _byOwner[owner];
    if (delays == null) return;
    _byOwner[owner] = null;
    delays._running.forEach((Timer timer, Completer<void> done) {
      timer.cancel();
      done.complete();
    });
    delays._running.clear();
  }
}
