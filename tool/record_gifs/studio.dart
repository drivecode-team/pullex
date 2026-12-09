import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

/// The recorded screen in logical pixels.
const Size kSurfaceSize = Size(360, 640);

/// Physical pixels per logical pixel in the recorded frames.
const double kPixelRatio = 1.5;

/// The frame rate of every GIF.
const int kFramesPerSecond = 30;

/// Where scenes write their frames, relative to the package root.
const String kFramesDirectory = 'build/record_gifs';

const Duration _frameInterval =
    Duration(microseconds: Duration.microsecondsPerSecond ~/ kFramesPerSecond);

const Key _boundaryKey = ValueKey<String>('record-gifs-boundary');

/// The app shell around a recorded screen.
@immutable
class SceneLook {
  /// Creates a look with an app bar showing [title].
  const SceneLook(
    this.title, {
    this.brightness = Brightness.light,
    this.textScale = 1.0,
  });

  /// The app bar title.
  final String title;

  /// The theme brightness.
  final Brightness brightness;

  /// The text scale factor applied to the whole app.
  final double textScale;
}

/// Pumps a screen frame by frame at [kFramesPerSecond] and saves every frame
/// as a PNG under `kFramesDirectory/<name>/`.
///
/// Frames are captured only by [wait], [waitUntil], [press], [moveBy],
/// [lift] and [tap], so set-up pumps before the first of them stay out of the
/// GIF.
class Studio {
  Studio._(this.tester, this._directory);

  /// The tester that pumps the screen.
  final WidgetTester tester;

  final Directory _directory;
  final ValueNotifier<Offset?> _touch = ValueNotifier<Offset?>(null);
  int _frameCount = 0;

  /// Pumps [body] under an app bar with [look] and returns a studio that
  /// records it into the frame folder [name], emptied first.
  static Future<Studio> open(
    WidgetTester tester,
    String name, {
    required SceneLook look,
    required Widget body,
  }) async {
    tester.view.physicalSize = kSurfaceSize * kPixelRatio;
    tester.view.devicePixelRatio = kPixelRatio;
    addTearDown(tester.view.reset);

    final Directory directory = Directory('$kFramesDirectory/$name');
    await tester.runAsync(() async {
      if (directory.existsSync()) {
        await directory.delete(recursive: true);
      }
      await directory.create(recursive: true);
    });
    final Studio studio = Studio._(tester, directory);
    addTearDown(studio._touch.dispose);
    await tester.pumpWidget(studio._buildApp(look, body));
    return studio;
  }

  /// Records [duration] of frames without input.
  Future<void> wait(Duration duration) async {
    final int frames = duration.inMicroseconds ~/ _frameInterval.inMicroseconds;
    for (int i = 0; i < frames; i++) {
      await _recordFrame();
    }
  }

  /// Records frames until [condition] holds, failing after [timeout].
  Future<void> waitUntil(
    bool Function() condition, {
    String? reason,
    Duration timeout = const Duration(seconds: 5),
  }) async {
    Duration elapsed = Duration.zero;
    while (!condition()) {
      if (elapsed >= timeout) {
        fail('Timed out after $timeout waiting until ${reason ?? 'ready'}.');
      }
      await _recordFrame();
      elapsed += _frameInterval;
    }
  }

  /// Puts a finger down at [position] and records one frame.
  Future<TestGesture> press(Offset position) async {
    final TestGesture gesture = await tester.startGesture(position);
    addTearDown(gesture.removePointer);
    _touch.value = position;
    await _recordFrame();
    return gesture;
  }

  /// Moves [gesture] by [offset] over [duration], one step per frame, eased
  /// with [curve] like a finger that speeds up and slows down.
  Future<void> moveBy(
    TestGesture gesture,
    Offset offset,
    Duration duration, {
    Curve curve = Curves.easeInOut,
  }) async {
    final int frames = duration.inMicroseconds ~/ _frameInterval.inMicroseconds;
    final Offset start = _touch.value ?? Offset.zero;
    Offset moved = Offset.zero;
    for (int i = 1; i <= frames; i++) {
      final Offset target = offset * curve.transform(i / frames);
      await gesture.moveBy(target - moved);
      moved = target;
      _touch.value = start + moved;
      await _recordFrame();
    }
  }

  /// Lifts [gesture] and records one frame.
  Future<void> lift(TestGesture gesture) async {
    await gesture.up();
    _touch.value = null;
    await _recordFrame();
  }

  /// Taps the center of [finder], holding the finger down for a few frames
  /// so the touch shows in the GIF.
  Future<void> tap(Finder finder) async {
    final TestGesture gesture = await press(tester.getCenter(finder));
    await wait(const Duration(milliseconds: 150));
    await lift(gesture);
  }

  Widget _buildApp(SceneLook look, Widget body) {
    return RepaintBoundary(
      key: _boundaryKey,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: <Widget>[
            MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: ThemeData(brightness: look.brightness),
              localizationsDelegates: const <LocalizationsDelegate<Object>>[
                PullexLocalizations.delegate,
              ],
              builder: (BuildContext context, Widget? child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(look.textScale),
                ),
                child: child ?? const SizedBox.shrink(),
              ),
              home: Scaffold(
                appBar: AppBar(title: Text(look.title)),
                body: body,
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: ValueListenableBuilder<Offset?>(
                  valueListenable: _touch,
                  builder: (BuildContext context, Offset? position, _) =>
                      CustomPaint(painter: _TouchPainter(position)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _recordFrame() async {
    await tester.pump(_frameInterval);
    final RenderRepaintBoundary boundary =
        tester.renderObject<RenderRepaintBoundary>(find.byKey(_boundaryKey));
    final File file = File(
      '${_directory.path}/${_frameCount.toString().padLeft(4, '0')}.png',
    );
    _frameCount++;
    await tester.runAsync(() async {
      final ui.Image image = await boundary.toImage(pixelRatio: kPixelRatio);
      final ByteData? png =
          await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (png == null) {
        throw StateError('Could not encode ${file.path}.');
      }
      await file.writeAsBytes(png.buffer.asUint8List());
    });
  }
}

// A neutral grey reads on light and dark themes alike.
class _TouchPainter extends CustomPainter {
  const _TouchPainter(this.position);

  final Offset? position;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset? center = position;
    if (center == null) {
      return;
    }
    canvas
      ..drawCircle(center, 18, Paint()..color = const Color(0x55888888))
      ..drawCircle(
        center,
        18,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0x99888888),
      );
  }

  @override
  bool shouldRepaint(_TouchPainter oldDelegate) =>
      oldDelegate.position != position;
}
