import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

// Apps fake RefreshController through `implements`. This fake implements
// every public member by hand, with no noSuchMethod, so a member added to
// RefreshController in 1.x breaks the compilation of this file, as it would
// break those fakes.
class _ManualController implements RefreshController {
  final List<String> calls = <String>[];

  @override
  RefreshNotifier<RefreshStatus>? headerMode =
      RefreshNotifier<RefreshStatus>(RefreshStatus.idle);

  @override
  RefreshNotifier<LoadStatus>? footerMode =
      RefreshNotifier<LoadStatus>(LoadStatus.idle);

  @override
  ScrollPosition? position;

  @override
  final bool initialRefresh = false;

  @override
  RefreshStatus? get headerStatus => headerMode?.value;

  @override
  LoadStatus? get footerStatus => footerMode?.value;

  @override
  bool get isRefresh => headerStatus == RefreshStatus.refreshing;

  @override
  bool get isTwoLevel => headerStatus == RefreshStatus.twoLeveling;

  @override
  bool get isLoading => footerStatus == LoadStatus.loading;

  @override
  void bindState(PullexRefreshState state) => calls.add('bindState');

  @override
  void onPositionUpdated(ScrollPosition newPosition) {
    calls.add('onPositionUpdated');
  }

  @override
  void detachPosition() => calls.add('detachPosition');

  @override
  Future<void>? requestRefresh({
    bool needMove = true,
    bool needCallback = true,
    Duration duration = const Duration(milliseconds: 500),
    Curve curve = Curves.linear,
  }) {
    calls.add('requestRefresh');
    return null;
  }

  @override
  Future<void> requestTwoLevel({
    Duration duration = const Duration(milliseconds: 300),
    Curve curve = Curves.linear,
  }) async {
    calls.add('requestTwoLevel');
  }

  @override
  Future<void>? requestLoading({
    bool needMove = true,
    bool needCallback = true,
    Duration duration = const Duration(milliseconds: 300),
    Curve curve = Curves.linear,
  }) {
    calls.add('requestLoading');
    return null;
  }

  @override
  void refreshCompleted({bool resetFooterState = false}) {
    calls.add('refreshCompleted');
  }

  @override
  Future<void>? twoLevelComplete({
    Duration duration = const Duration(milliseconds: 500),
    Curve curve = Curves.linear,
  }) {
    calls.add('twoLevelComplete');
    return null;
  }

  @override
  void refreshFailed() => calls.add('refreshFailed');

  @override
  void refreshToIdle() => calls.add('refreshToIdle');

  @override
  void loadComplete() => calls.add('loadComplete');

  @override
  void loadFailed() => calls.add('loadFailed');

  @override
  void loadNoData() => calls.add('loadNoData');

  @override
  void resetNoData() => calls.add('resetNoData');

  @override
  void dispose() {
    headerMode?.dispose();
    footerMode?.dispose();
    headerMode = null;
    footerMode = null;
  }
}

void main() {
  group('RefreshController', () {
    test('can still be implemented member by member (rule 19)', () {
      final _ManualController manual = _ManualController();
      addTearDown(manual.dispose);
      final RefreshController controller = manual;

      controller
        ..refreshCompleted()
        ..refreshFailed()
        ..refreshToIdle()
        ..loadComplete()
        ..loadFailed()
        ..loadNoData()
        ..resetNoData();

      expect(controller.headerStatus, RefreshStatus.idle);
      expect(controller.isRefresh, isFalse);
      expect(manual.calls, <String>[
        'refreshCompleted',
        'refreshFailed',
        'refreshToIdle',
        'loadComplete',
        'loadFailed',
        'loadNoData',
        'resetNoData',
      ]);
    });
  });
}
