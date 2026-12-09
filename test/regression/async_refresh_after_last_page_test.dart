import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../helpers/helpers.dart';

// The README recipe for onRefreshAsync with a footer: the refresh reloads the
// first page and the load calls loadNoData() on the last page. An async
// refresh completes with refreshCompleted(), which leaves the footer alone, so
// the recipe has to call resetNoData() itself after the reload. These tests
// run the recipe with that call, pin what happens without it, and check that
// refreshCompleted(resetFooterState: true) on onRefresh still resets the
// footer.

const int _pageSize = 20;

const int _pageCount = 2;

const Duration _latency = Duration(milliseconds: 100);

enum _Recipe {
  asyncWithResetNoData,
  asyncWithoutResetNoData,
  syncWithResetFooterState,
}

// A paged backend with [_pageCount] pages of [_pageSize] items. The first
// page is shown before any fetch, so the next page to serve starts at 1.
class _PagedRepository {
  int _nextPage = 1;

  int nextPageCalls = 0;

  static List<String> page(int index) => List<String>.generate(
        _pageSize,
        (int i) => 'Item ${index * _pageSize + i}',
      );

  Future<List<String>> fetchFirstPage() async {
    await Future<void>.delayed(_latency);
    _nextPage = 1;
    return page(0);
  }

  Future<List<String>> fetchNextPage() async {
    nextPageCalls++;
    await Future<void>.delayed(_latency);
    if (_nextPage >= _pageCount) return <String>[];
    return page(_nextPage++);
  }
}

class _FeedScreen extends StatefulWidget {
  const _FeedScreen({
    required this.controller,
    required this.repository,
    required this.recipe,
  });

  final RefreshController controller;
  final _PagedRepository repository;
  final _Recipe recipe;

  @override
  State<_FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<_FeedScreen> {
  List<String> _items = _PagedRepository.page(0);

  RefreshController get _controller => widget.controller;
  _PagedRepository get _repository => widget.repository;

  Future<void> _refreshAsync() async {
    final List<String> items = await _repository.fetchFirstPage();
    if (!mounted) return;
    setState(() => _items = items);
    if (widget.recipe == _Recipe.asyncWithResetNoData) {
      _controller.resetNoData();
    }
  }

  Future<void> _loadAsync() async {
    final List<String> page = await _repository.fetchNextPage();
    if (!mounted) return;
    setState(() => _items.addAll(page));
    if (page.isEmpty) _controller.loadNoData();
  }

  Future<void> _refreshSync() async {
    final List<String> items = await _repository.fetchFirstPage();
    if (!mounted) return;
    setState(() => _items = items);
    _controller.refreshCompleted(resetFooterState: true);
  }

  Future<void> _loadSync() async {
    final List<String> page = await _repository.fetchNextPage();
    if (!mounted) return;
    setState(() => _items.addAll(page));
    if (page.isEmpty) {
      _controller.loadNoData();
    } else {
      _controller.loadComplete();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isAsync = widget.recipe != _Recipe.syncWithResetFooterState;
    return PullexRefresh(
      controller: _controller,
      enablePullUp: true,
      onRefreshAsync: isAsync ? _refreshAsync : null,
      onLoadingAsync: isAsync ? _loadAsync : null,
      onRefresh: isAsync ? null : _refreshSync,
      onLoading: isAsync ? null : _loadSync,
      child: ListView.builder(
        itemCount: _items.length,
        itemBuilder: (BuildContext context, int i) =>
            ListTile(title: Text(_items[i])),
      ),
    );
  }
}

class _Feed {
  _Feed(this.tester, this.controller, this.repository);

  final WidgetTester tester;
  final RefreshController controller;
  final _PagedRepository repository;

  String describe() => 'header: ${controller.headerStatus}, '
      'footer: ${controller.footerStatus}, '
      'next page calls: ${repository.nextPageCalls}';

  Future<void> waitUntilScrollStops() {
    return pumpUntil(
      tester,
      () {
        final ScrollPosition? position = controller.position;
        return position == null ||
            (!position.outOfRange && !position.isScrollingNotifier.value);
      },
      reason: 'the list kept scrolling. ${describe()}',
    );
  }

  // Flings to the end, waits for the load it starts and returns once the
  // footer shows [expected] and the list has stopped.
  Future<void> loadNextPage({required LoadStatus expected}) async {
    final int calls = repository.nextPageCalls;
    await flingToEnd(tester);
    await pumpUntil(
      tester,
      () => repository.nextPageCalls == calls + 1,
      reason: 'a fling to the end did not start a load. ${describe()}',
    );
    await pumpUntil(
      tester,
      () => controller.footerStatus == expected,
      reason: 'the load did not end with $expected. ${describe()}',
    );
    await pumpFor(tester, kBaseFooterCompleteDuration + kFrame);
    await waitUntilScrollStops();
  }

  Future<void> loadToLastPage() async {
    for (int page = 1; page < _pageCount; page++) {
      await loadNextPage(expected: LoadStatus.idle);
    }
    await loadNextPage(expected: LoadStatus.noMore);
    expect(controller.footerStatus, LoadStatus.noMore);
    expect(repository.nextPageCalls, _pageCount);
  }

  Future<void> refreshByPull() async {
    controller.position!.jumpTo(0);
    await tester.pump();
    await pull(tester, kPullToRefresh);
    await pumpUntil(
      tester,
      () => controller.headerStatus == RefreshStatus.refreshing,
      reason: 'the pull did not start a refresh. ${describe()}',
    );
    await pumpUntil(
      tester,
      () => controller.headerStatus == RefreshStatus.idle,
      reason: 'the refresh did not complete. ${describe()}',
    );
    // On Android the header can report idle from a post-frame callback, and
    // the refresher lifts its drag lock with the rebuild of the next frame.
    await tester.pump(kFrame);
    await waitUntilScrollStops();
  }
}

Future<_Feed> _pumpFeed(WidgetTester tester, _Recipe recipe) async {
  tester.view.physicalSize = kDefaultSurfaceSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final RefreshController controller = RefreshController();
  addTearDown(controller.dispose);
  final _PagedRepository repository = _PagedRepository();
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: _FeedScreen(
        controller: controller,
        repository: repository,
        recipe: recipe,
      ),
    ),
  ));
  return _Feed(tester, controller, repository);
}

void main() {
  group('onRefreshAsync with a footer that reached the last page', () {
    testWidgets(
      'resetNoData() after the reload returns the footer to idle and '
      'page 2 loads again',
      (WidgetTester tester) async {
        final _Feed feed =
            await _pumpFeed(tester, _Recipe.asyncWithResetNoData);
        await feed.loadToLastPage();

        await feed.refreshByPull();

        expect(feed.controller.footerStatus, LoadStatus.idle,
            reason: feed.describe());
        await feed.loadNextPage(expected: LoadStatus.idle);
        expect(feed.repository.nextPageCalls, _pageCount + 1);
        expect(
            find.text('Item $_pageSize', skipOffstage: false), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'without resetNoData() the footer stays noMore and no load starts',
      (WidgetTester tester) async {
        final _Feed feed =
            await _pumpFeed(tester, _Recipe.asyncWithoutResetNoData);
        await feed.loadToLastPage();

        await feed.refreshByPull();

        expect(feed.controller.footerStatus, LoadStatus.noMore,
            reason: 'an async refresh completes without resetting the footer');
        await flingToEnd(tester);
        await feed.waitUntilScrollStops();
        expect(feed.controller.footerStatus, LoadStatus.noMore);
        expect(feed.repository.nextPageCalls, _pageCount,
            reason: 'a footer in noMore does not load');
        expect(tester.takeException(), isNull);
      },
      variant: bothPlatforms,
    );
  });

  group('onRefresh with refreshCompleted(resetFooterState: true)', () {
    testWidgets(
      'returns the footer to idle after the last page and page 2 loads again',
      (WidgetTester tester) async {
        final _Feed feed =
            await _pumpFeed(tester, _Recipe.syncWithResetFooterState);
        await feed.loadToLastPage();

        await feed.refreshByPull();

        expect(feed.controller.footerStatus, LoadStatus.idle,
            reason: feed.describe());
        await feed.loadNextPage(expected: LoadStatus.idle);
        expect(feed.repository.nextPageCalls, _pageCount + 1);
        expect(tester.takeException(), isNull);
      },
      variant: bothPlatforms,
    );
  });
}
