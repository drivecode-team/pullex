@Tags(<String>['gif'])
// Every scene encodes over a hundred PNG frames, well past the 30 second
// limit that dart_test.yaml sets for regular tests.
@Timeout(Duration(minutes: 5))
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../test/helpers/golden.dart' show loadGoldenFonts;
import 'studio.dart';

// Where every pull starts: on the list, below the app bar, with room for the
// finger to travel down.
const Offset _pullStart = Offset(180, 200);

const Duration _pullTime = Duration(milliseconds: 900);
const Duration _refreshTime = Duration(milliseconds: 1500);
const Duration _lead = Duration(milliseconds: 400);
const Duration _tail = Duration(milliseconds: 500);

void main() {
  setUpAll(loadGoldenFonts);

  testWidgets('base_header', (WidgetTester tester) async {
    await _recordRefresh(
      tester,
      'base_header',
      look: const SceneLook('BaseHeader'),
      header: const BaseHeader(),
    );
  });

  testWidgets('base_header_dark', (WidgetTester tester) async {
    await _recordRefresh(
      tester,
      'base_header_dark',
      look: const SceneLook('BaseHeader', brightness: Brightness.dark),
      header: const BaseHeader(),
    );
  });

  testWidgets('base_header_text_scale_2', (WidgetTester tester) async {
    await _recordRefresh(
      tester,
      'base_header_text_scale_2',
      look: const SceneLook('Text scale 2.0', textScale: 2.0),
      header: const BaseHeader(),
    );
  });

  testWidgets('refresh_failed', (WidgetTester tester) async {
    await _recordRefresh(
      tester,
      'refresh_failed',
      look: const SceneLook('Failed refresh'),
      header: const BaseHeader(),
      result: RefreshStatus.failed,
      onRefreshAsync: () async {
        await Future<void>.delayed(_refreshTime);
        throw Exception('Network unreachable');
      },
    );
  });

  testWidgets('material_header', (WidgetTester tester) async {
    await _recordRefresh(
      tester,
      'material_header',
      look: const SceneLook('MaterialHeader'),
      header: const MaterialHeader(),
    );
  });

  testWidgets('material_header_dark', (WidgetTester tester) async {
    await _recordRefresh(
      tester,
      'material_header_dark',
      look: const SceneLook('MaterialHeader', brightness: Brightness.dark),
      header: const MaterialHeader(),
    );
  });

  testWidgets('water_drop_header', (WidgetTester tester) async {
    await _recordRefresh(
      tester,
      'water_drop_header',
      look: const SceneLook('WaterDropHeader'),
      header: const WaterDropHeader(),
    );
  });

  testWidgets('stretch_header', (WidgetTester tester) async {
    await _recordRefresh(
      tester,
      'stretch_header',
      look: const SceneLook('StretchCircleHeader'),
      header: StretchCircleHeader(),
    );
  });

  testWidgets('custom_header', (WidgetTester tester) async {
    final ValueNotifier<double> offset = ValueNotifier<double>(0);
    addTearDown(offset.dispose);
    await _recordRefresh(
      tester,
      'custom_header',
      look: const SceneLook('CustomHeader'),
      header: CustomHeader(
        height: 80,
        onOffsetChange: (double value) => offset.value = value,
        builder: (BuildContext context, RefreshStatus? status) =>
            _OffsetReadout(offset: offset, status: status),
      ),
    );
  });

  testWidgets('load_more_base_header', (WidgetTester tester) async {
    final RefreshController controller = _controller();
    final Studio studio = await Studio.open(
      tester,
      'load_more_base_header',
      look: const SceneLook('BaseFooter'),
      body: _LoadMoreList(controller: controller),
    );
    final ScrollPosition? position = controller.position;
    if (position == null) {
      fail('The refresher bound no scroll position.');
    }
    position.jumpTo(position.maxScrollExtent - 120);
    await tester.pump();

    await studio.wait(_lead);
    await _pullUp(studio, 220);
    await studio.waitUntil(
      () => controller.footerStatus == LoadStatus.idle,
      reason: 'the first page loaded',
    );
    await studio.wait(const Duration(milliseconds: 300));
    await _pullUp(studio, 400);
    await studio.waitUntil(
      () => controller.footerStatus == LoadStatus.noMore,
      reason: 'the footer showed no more data',
    );
    await studio.wait(const Duration(milliseconds: 1200));
  });

  testWidgets(
    'two_level_refresh',
    (WidgetTester tester) async {
      final RefreshController controller = _controller();
      final Studio studio = await Studio.open(
        tester,
        'two_level_refresh',
        look: const SceneLook('TwoLevelHeader'),
        body: PullexRefresh(
          controller: controller,
          enableTwoLevel: true,
          header: TwoLevelHeader(
            twoLevelWidget: _SecondFloor(onClose: controller.twoLevelComplete),
          ),
          onRefreshAsync: () => Future<void>.delayed(_refreshTime),
          child: _itemList(),
        ),
      );

      await studio.wait(_lead);
      final TestGesture gesture = await studio.press(_pullStart);
      await studio.moveBy(
        gesture,
        const Offset(0, 420),
        const Duration(milliseconds: 1400),
      );
      await studio.wait(const Duration(milliseconds: 400));
      expect(controller.headerStatus, RefreshStatus.canTwoLevel);
      await studio.lift(gesture);
      await studio.waitUntil(
        () => controller.headerStatus == RefreshStatus.twoLeveling,
        reason: 'the second floor opened',
      );
      await studio.wait(const Duration(milliseconds: 1200));
      await studio.tap(find.text('Back to list'));
      await studio.waitUntil(
        () => controller.headerStatus == RefreshStatus.idle,
        reason: 'the second floor closed',
      );
      await studio.wait(_tail);
    },
    // Bouncing physics let the pull reach the second floor in one gesture.
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}

RefreshController _controller() {
  final RefreshController controller = RefreshController();
  addTearDown(controller.dispose);
  return controller;
}

Future<void> _recordRefresh(
  WidgetTester tester,
  String name, {
  required SceneLook look,
  required Widget header,
  RefreshStatus result = RefreshStatus.completed,
  AsyncCallback? onRefreshAsync,
}) async {
  final RefreshController controller = _controller();
  final Studio studio = await Studio.open(
    tester,
    name,
    look: look,
    body: PullexRefresh(
      controller: controller,
      header: header,
      onRefreshAsync:
          onRefreshAsync ?? () => Future<void>.delayed(_refreshTime),
      child: _itemList(),
    ),
  );

  await studio.wait(_lead);
  final TestGesture gesture = await studio.press(_pullStart);
  await studio.moveBy(gesture, const Offset(0, 260), _pullTime);
  await studio.wait(const Duration(milliseconds: 300));
  expect(controller.headerStatus, RefreshStatus.canRefresh);
  await studio.lift(gesture);
  await studio.waitUntil(
    () => controller.headerStatus == result,
    reason: 'the header showed ${result.name}',
  );
  await studio.waitUntil(
    () => controller.headerStatus == RefreshStatus.idle,
    reason: 'the header went back to idle',
  );
  await studio.wait(_tail);
}

Future<void> _pullUp(Studio studio, double distance) async {
  final TestGesture gesture = await studio.press(const Offset(180, 560));
  await studio.moveBy(
    gesture,
    Offset(0, -distance),
    const Duration(milliseconds: 700),
  );
  await studio.lift(gesture);
}

// A function, not a widget: PullexRefresh attaches to a ScrollView child
// directly and would nest any other widget inside a scroll view of its own.
ListView _itemList({int itemCount = 30}) {
  return ListView.builder(
    itemCount: itemCount,
    itemBuilder: (BuildContext context, int index) =>
        ListTile(title: Text('Item $index')),
  );
}

class _LoadMoreList extends StatefulWidget {
  const _LoadMoreList({required this.controller});

  final RefreshController controller;

  @override
  State<_LoadMoreList> createState() => _LoadMoreListState();
}

class _LoadMoreListState extends State<_LoadMoreList> {
  static const int _pageSize = 5;
  static const int _lastPageEnd = 25;

  int _itemCount = 20;

  Future<void> _loadMore() async {
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    if (!mounted) {
      return;
    }
    if (_itemCount >= _lastPageEnd) {
      widget.controller.loadNoData();
      return;
    }
    setState(() => _itemCount += _pageSize);
  }

  @override
  Widget build(BuildContext context) {
    return PullexRefresh(
      controller: widget.controller,
      enablePullUp: true,
      header: const BaseHeader(),
      footer: const BaseFooter(),
      onRefreshAsync: () => Future<void>.delayed(_refreshTime),
      onLoadingAsync: _loadMore,
      child: _itemList(itemCount: _itemCount),
    );
  }
}

class _OffsetReadout extends StatelessWidget {
  const _OffsetReadout({required this.offset, required this.status});

  final ValueListenable<double> offset;
  final RefreshStatus? status;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final TextStyle? style = Theme.of(context)
        .textTheme
        .bodySmall
        ?.copyWith(color: colors.onSecondaryContainer);
    return ColoredBox(
      color: colors.secondaryContainer,
      child: SizedBox(
        height: 80,
        child: ValueListenableBuilder<double>(
          valueListenable: offset,
          builder: (BuildContext context, double value, _) => Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              SizedBox.square(
                dimension: 24,
                child: _statusIcon(colors, value),
              ),
              const SizedBox(height: 8),
              Text(
                '${value.toStringAsFixed(0)} px · ${status?.name ?? 'idle'}',
                style: style,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusIcon(ColorScheme colors, double value) {
    switch (status) {
      case RefreshStatus.completed:
        return Icon(Icons.check, size: 24, color: colors.primary);
      case RefreshStatus.failed:
        return Icon(Icons.error_outline, size: 24, color: colors.error);
      case RefreshStatus.refreshing:
        return CircularProgressIndicator(
            strokeWidth: 2.5, color: colors.primary);
      case RefreshStatus.idle:
      case RefreshStatus.canRefresh:
      case RefreshStatus.canTwoLevel:
      case RefreshStatus.twoLevelOpening:
      case RefreshStatus.twoLeveling:
      case RefreshStatus.twoLevelClosing:
      case null:
        return CircularProgressIndicator(
          value: (value / 80).clamp(0.0, 1.0),
          strokeWidth: 2.5,
          color: colors.primary,
          backgroundColor: colors.primary.withValues(alpha: 0.2),
        );
    }
  }
}

class _SecondFloor extends StatelessWidget {
  const _SecondFloor({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFF3F51B5),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Text(
                'Second floor',
                style: TextStyle(fontSize: 24, color: Color(0xFFFFFFFF)),
              ),
              const SizedBox(height: 16),
              FilledButton.tonal(
                onPressed: onClose,
                child: const Text('Back to list'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
