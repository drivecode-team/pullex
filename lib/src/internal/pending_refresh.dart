/*
    Based on original work by Jpeng (peng8350@gmail.com)
    Original repository: https://github.com/xxzj990-game/flutter_pulltorefresh

    Modified and maintained by Drivecode Team
    Modifications include bug fixes, refactoring, enhancements
    This file is part of the pullex package.
 */

import 'dart:async';

import 'package:flutter/widgets.dart';

/// A `RefreshController.requestRefresh` that has not finished scrolling to
/// the header of its `PullexRefresh`.
///
/// The controller starts and ends it; the header keeps a result shown until
/// it ends.
class PendingRefresh {
  PendingRefresh._(this._owner);

  static final Expando<PendingRefresh> _latest = Expando<PendingRefresh>();

  final State<StatefulWidget> _owner;
  final Completer<void> _ended = Completer<void>();

  /// Registers a request on [owner], in place of an earlier one still pending.
  static PendingRefresh start(State<StatefulWidget> owner) =>
      _latest[owner] = PendingRefresh._(owner);

  /// The latest request pending on [owner], or null when there is none.
  static PendingRefresh? of(State<StatefulWidget>? owner) =>
      owner == null ? null : _latest[owner];

  /// Completes after [end], once the code that called it has set the status.
  Future<void> get ended => _ended.future;

  /// Ends this request; a newer one on the same owner stays pending.
  void end() {
    if (identical(_latest[_owner], this)) _latest[_owner] = null;
    _ended.complete();
  }
}
