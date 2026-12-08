import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import 'pump_until.dart';

/// A frame of 50 ms, the slow frame rate the async callback tests also run
/// with.
const Duration kSlowFrame = Duration(milliseconds: 50);

/// Fake time after which every built-in header has shown `completed` or
/// `failed` and sprung back to `idle`.
const Duration kResultSettle = Duration(seconds: 2);

/// An async callback whose futures the test settles: every call adds a
/// [Completer] to [calls] and returns its future.
///
/// Pass [call] as `onRefreshAsync` or `onLoadingAsync`, then settle a call
/// with `callback.single.complete()` or `callback[0].completeError(error)`.
class ControlledCallback {
  /// Creates a callback; [onCall] runs inside every call, before the future
  /// is returned, like code before the first `await`.
  ControlledCallback({this.onCall});

  /// Runs synchronously inside every call, before the future is returned.
  final VoidCallback? onCall;

  /// The completer of every call, oldest first.
  final List<Completer<void>> calls = <Completer<void>>[];

  /// How many times the callback was called.
  int get count => calls.length;

  /// The completer of the only call; fails the test unless there was exactly
  /// one call.
  Completer<void> get single {
    if (calls.length != 1) {
      fail('Expected the callback to be called once, '
          'it was called ${calls.length} times.');
    }
    return calls.single;
  }

  /// The completer of call number [index], counting from 0; fails the test
  /// when there was no such call.
  Completer<void> operator [](int index) {
    if (index >= calls.length) {
      fail('Expected call #$index of the callback, '
          'it was called ${calls.length} times.');
    }
    return calls[index];
  }

  /// Starts a call and returns its future.
  Future<void> call() {
    final Completer<void> completer = Completer<void>();
    calls.add(completer);
    onCall?.call();
    return completer.future;
  }
}

/// Runs [body] with [FlutterError.onError] recording reports instead of
/// failing the test, and returns the reports in order.
///
/// The previous handler is restored before this returns, inside the test
/// body, as flutter_test requires. [onReport] runs at the moment of each
/// report, for example to read a status then.
Future<List<FlutterErrorDetails>> captureFlutterErrors(
  Future<void> Function() body, {
  ValueChanged<FlutterErrorDetails>? onReport,
}) async {
  final FlutterExceptionHandler? previous = FlutterError.onError;
  final List<FlutterErrorDetails> reports = <FlutterErrorDetails>[];
  FlutterError.onError = (FlutterErrorDetails details) {
    reports.add(details);
    onReport?.call(details);
  };
  try {
    await body();
  } finally {
    FlutterError.onError = previous;
  }
  return reports;
}

/// Starts listening to [controller] from a widget outside the refresher, the
/// way an app's status banner does: every notification is logged and calls
/// `setState`.
///
/// Mount it with [OutsideListener.wrap], typically as the `configuration` of
/// `pumpRefresher`, so it stays mounted while the refresher is unmounted or
/// re-keyed. A `setState` during build or while the tree is locked is
/// reported as an exception, which `tester.takeException()` returns.
OutsideListener listenOutside(RefreshController controller) {
  return OutsideListener._(controller);
}

/// The log of a listener made by [listenOutside].
class OutsideListener {
  OutsideListener._(this.controller);

  /// The controller listened to.
  final RefreshController controller;

  /// Every header status heard, in order.
  final List<RefreshStatus> headerLog = <RefreshStatus>[];

  /// Every footer status heard, in order.
  final List<LoadStatus> footerLog = <LoadStatus>[];

  /// Wraps [child] in the listening widget.
  ///
  /// The listeners are added when the widget is first built, before the
  /// [child] mounts.
  Widget wrap(Widget child) {
    return _OutsideListenerHost(listener: this, child: child);
  }
}

class _OutsideListenerHost extends StatefulWidget {
  const _OutsideListenerHost({required this.listener, required this.child});

  final OutsideListener listener;
  final Widget child;

  @override
  State<_OutsideListenerHost> createState() => _OutsideListenerHostState();
}

class _OutsideListenerHostState extends State<_OutsideListenerHost> {
  // Kept so the listeners are removed from the same notifiers after the
  // controller was disposed and its fields cleared.
  RefreshNotifier<RefreshStatus>? _header;
  RefreshNotifier<LoadStatus>? _footer;

  @override
  void initState() {
    super.initState();
    _header = widget.listener.controller.headerMode
      ?..addListener(_onHeaderChanged);
    _footer = widget.listener.controller.footerMode
      ?..addListener(_onFooterChanged);
  }

  @override
  void dispose() {
    _header?.removeListener(_onHeaderChanged);
    _footer?.removeListener(_onFooterChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;

  void _onHeaderChanged() {
    final RefreshNotifier<RefreshStatus>? header = _header;
    if (header == null) return;
    widget.listener.headerLog.add(header.value);
    setState(() {});
  }

  void _onFooterChanged() {
    final RefreshNotifier<LoadStatus>? footer = _footer;
    if (footer == null) return;
    widget.listener.footerLog.add(footer.value);
    setState(() {});
  }
}

/// Disposes [controller] when it leaves the tree, in the same frame as the
/// subtree below it, the way a screen that owns its controller does.
class ControllerOwner extends StatefulWidget {
  /// Creates an owner of [controller] above [child].
  const ControllerOwner({
    super.key,
    required this.controller,
    required this.child,
  });

  /// The controller disposed with this widget.
  final RefreshController controller;

  /// The subtree, typically the app with the refresher.
  final Widget child;

  @override
  State<ControllerOwner> createState() => _ControllerOwnerState();
}

class _ControllerOwnerState extends State<ControllerOwner> {
  @override
  void dispose() {
    widget.controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// A platform and the frame length a test pumps with.
@immutable
class PlatformFrame {
  /// Creates a combination of [platform] and [frame].
  const PlatformFrame(this.platform, this.frame);

  /// The target platform, which decides the default header and physics.
  final TargetPlatform platform;

  /// The fake time of one pumped frame.
  final Duration frame;

  @override
  String toString() => '${platform.name}, ${frame.inMilliseconds} ms frames';
}

/// Runs a test on iOS and Android, each with 16 ms and with 50 ms frames.
///
/// Read [frame] inside the test for the step to pump with.
class PlatformFrameVariant extends TestVariant<PlatformFrame> {
  /// Creates the variant.
  PlatformFrameVariant();

  PlatformFrame? _current;

  @override
  final Set<PlatformFrame> values = const <PlatformFrame>{
    PlatformFrame(TargetPlatform.iOS, kFrame),
    PlatformFrame(TargetPlatform.iOS, kSlowFrame),
    PlatformFrame(TargetPlatform.android, kFrame),
    PlatformFrame(TargetPlatform.android, kSlowFrame),
  };

  /// The frame length of the running variant.
  Duration get frame => _current?.frame ?? kFrame;

  @override
  String describeValue(PlatformFrame value) => value.toString();

  @override
  Future<TargetPlatform?> setUp(PlatformFrame value) async {
    final TargetPlatform? previous = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = value.platform;
    _current = value;
    return previous;
  }

  @override
  Future<void> tearDown(
      PlatformFrame value, covariant TargetPlatform? memento) async {
    debugDefaultTargetPlatformOverride = memento;
    _current = null;
  }
}

/// Calls `requestRefresh()` on [controller] and pumps frames of [step] until
/// the returned future completes, that is until the header has reached
/// `refreshing` and the refresh callback has been called.
Future<void> startRefresh(
  WidgetTester tester,
  RefreshController controller, {
  Duration step = kFrame,
  bool needCallback = true,
}) {
  return _pumpUntilDone(
    tester,
    controller.requestRefresh(needCallback: needCallback),
    'requestRefresh()',
    step,
  );
}

/// Calls `requestLoading()` on [controller] and pumps frames of [step] until
/// the returned future completes, that is until the footer has reached
/// `loading` and the loading callback has been called.
Future<void> startLoad(
  WidgetTester tester,
  RefreshController controller, {
  Duration step = kFrame,
  bool needCallback = true,
}) {
  return _pumpUntilDone(
    tester,
    controller.requestLoading(needCallback: needCallback),
    'requestLoading()',
    step,
  );
}

Future<void> _pumpUntilDone(
  WidgetTester tester,
  Future<void>? request,
  String name,
  Duration step,
) async {
  if (request == null) {
    fail('$name returned null: the refresher has no such indicator or no '
        'scroll position.');
  }
  bool done = false;
  unawaited(request.whenComplete(() => done = true));
  await pumpUntil(
    tester,
    () => done,
    step: step,
    reason: '$name did not complete',
  );
}
