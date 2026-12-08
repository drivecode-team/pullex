/*
    Based on original work by Jpeng (peng8350@gmail.com)
    Original repository: https://github.com/xxzj990-game/flutter_pulltorefresh

    Modified and maintained by Drivecode Team
    Modifications include bug fixes, refactoring, enhancements
    This file is part of the pullex package.
 */

import 'package:flutter/foundation.dart';
import 'package:pullex/src/internal/refresh_runs.dart';

class RefreshNotifier<T> extends ChangeNotifier implements ValueListenable<T> {
  RefreshNotifier(this._value);

  T _value;

  @override
  T get value => _value;

  set value(T newValue) {
    if (_value == newValue) return;
    _value = newValue;
    notifyListeners();
  }

  void setValueWithNoNotify(T newValue) {
    if (_value == newValue) return;
    _value = newValue;
    // An async run ends when its side leaves the busy status, heard or not.
    RefreshRuns.noteSilentChange(this);
  }

  @override
  String toString() => '${describeIdentity(this)}($value)';
}
