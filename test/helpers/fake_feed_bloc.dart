import 'dart:async';

/// What the feed screen of the Bloc recipes shows.
class FeedState {
  /// Creates a state; the defaults are an empty, settled feed.
  const FeedState({
    this.isRefreshing = false,
    this.items = 0,
    this.hasError = false,
  });

  /// Whether the first page is loading.
  final bool isRefreshing;

  /// Number of items loaded.
  final int items;

  /// Whether the last load of the first page failed.
  final bool hasError;

  /// A copy with the given fields replaced.
  FeedState copyWith({bool? isRefreshing, int? items, bool? hasError}) {
    return FeedState(
      isRefreshing: isRefreshing ?? this.isRefreshing,
      items: items ?? this.items,
      hasError: hasError ?? this.hasError,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is FeedState &&
        other.isRefreshing == isRefreshing &&
        other.items == items &&
        other.hasError == hasError;
  }

  @override
  int get hashCode => Object.hash(isRefreshing, items, hasError);

  @override
  String toString() {
    return 'FeedState(isRefreshing: $isRefreshing, items: $items, '
        'hasError: $hasError)';
  }
}

/// An event of [FakeFeedBloc].
sealed class FeedEvent {
  const FeedEvent();
}

/// Loads the first page when the screen opens.
class FeedStarted extends FeedEvent {
  /// Creates the event.
  const FeedStarted();
}

/// Reloads the first page; completes or fails [done] when the load settles.
class FeedRefreshed extends FeedEvent {
  /// Creates the event; [done] is the handle of the `Completer` recipe.
  const FeedRefreshed([this.done]);

  /// Settled with the load, or null in the stream recipe.
  final Completer<void>? done;
}

/// Appends a page that load-more fetched: a state change that is not the
/// result of a refresh.
class FeedNextPageAdded extends FeedEvent {
  /// Creates the event with the page's [items].
  const FeedNextPageAdded(this.items);

  /// Number of items the page adds.
  final int items;
}

/// First-page requests the test answers by hand.
class FakeFeedRepository {
  /// Requests in the order they were made.
  final List<Completer<int>> requests = <Completer<int>>[];

  /// Asks for the first page; completes with its number of items.
  Future<int> fetchFirstPage() {
    final Completer<int> request = Completer<int>();
    requests.add(request);
    return request.future;
  }
}

/// A dependency-free stand-in for `Bloc<FeedEvent, FeedState>` with the
/// behaviours the recipes depend on.
///
/// States go out on a broadcast stream, a state equal to the current one is
/// dropped, events are handled concurrently, [add] after [close] throws, and
/// a handler still running when the bloc closes keeps running but its emits
/// are dropped, or throw when [emitThrowsWhenClosed] is set. A failed load of
/// any type becomes an error state and fails the event's `Completer` with the
/// original error. The handler is the documented `Completer` recipe line for
/// line: it completes the `Completer` before it emits.
class FakeFeedBloc {
  /// Creates the bloc in [initial] state.
  FakeFeedBloc(
    this._repository, {
    FeedState initial = const FeedState(),
    this.emitThrowsWhenClosed = false,
  }) : _state = initial;

  /// Whether an emit after [close] throws a [StateError] instead of being
  /// dropped.
  final bool emitThrowsWhenClosed;

  /// Errors that escaped a handler, as `Bloc.onError` would see them.
  final List<Object> handlerErrors = <Object>[];

  final FakeFeedRepository _repository;
  final StreamController<FeedState> _states =
      StreamController<FeedState>.broadcast();
  FeedState _state;

  /// The current state.
  FeedState get state => _state;

  /// The states emitted from now on.
  Stream<FeedState> get stream => _states.stream;

  /// Whether [close] has been called.
  bool get isClosed => _states.isClosed;

  /// Handles [event].
  void add(FeedEvent event) {
    if (isClosed) {
      throw StateError('Cannot add new events after calling close');
    }
    unawaited(_handle(event).catchError(handlerErrors.add));
  }

  /// Closes the stream; listeners get done.
  Future<void> close() => _states.close();

  Future<void> _handle(FeedEvent event) async {
    switch (event) {
      case FeedStarted():
        await _loadFirstPage(null);
      case FeedRefreshed(:final Completer<void>? done):
        await _loadFirstPage(done);
      case FeedNextPageAdded(:final int items):
        _emit(_state.copyWith(items: _state.items + items));
    }
  }

  Future<void> _loadFirstPage(Completer<void>? done) async {
    try {
      _emit(_state.copyWith(isRefreshing: true, hasError: false));
      final int items = await _repository.fetchFirstPage();
      done?.complete();
      _emit(FeedState(items: items));
    } catch (error, stack) {
      if (done != null && !done.isCompleted) done.completeError(error, stack);
      _emit(_state.copyWith(isRefreshing: false, hasError: true));
    }
  }

  void _emit(FeedState next) {
    if (isClosed) {
      if (emitThrowsWhenClosed) {
        throw StateError('Cannot emit new states after calling close');
      }
      return;
    }
    if (next == _state) return;
    _state = next;
    _states.add(next);
  }
}
