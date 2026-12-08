import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';

import '../../helpers/fake_feed_bloc.dart';
import '../../helpers/helpers.dart';

// The documented recipes for onRefreshAsync, run against a stand-in bloc with
// no dependencies: the Bloc recipes (a Completer in the event, the primary
// one, and waiting on the state stream, the alternative) and the recipe that
// shows a SnackBar on failure.

const Duration _recipeTimeout = Duration(seconds: 15);

enum _BlocRecipe {
  completer,
  stream,
}

class _BlocFeedScreen extends StatefulWidget {
  const _BlocFeedScreen({
    required this.bloc,
    required this.controller,
    required this.recipe,
  });

  final FakeFeedBloc bloc;
  final RefreshController controller;
  final _BlocRecipe recipe;

  @override
  State<_BlocFeedScreen> createState() => _BlocFeedScreenState();
}

class _BlocFeedScreenState extends State<_BlocFeedScreen> {
  Future<void> _refreshWithCompleter() {
    final Completer<void> done = Completer<void>();
    widget.bloc.add(FeedRefreshed(done));
    return done.future.timeout(_recipeTimeout);
  }

  Future<void> _refreshWithStream() async {
    final FakeFeedBloc bloc = widget.bloc;
    final Future<FeedState> settled = bloc.stream
        .skipWhile((FeedState state) => !state.isRefreshing)
        .firstWhere(
          (FeedState state) => !state.isRefreshing,
          orElse: () => bloc.state,
        )
        .timeout(_recipeTimeout);
    bloc.add(const FeedRefreshed());
    final FeedState state = await settled;
    if (!mounted) return;
    if (state.hasError) widget.controller.refreshFailed();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: PullexRefresh(
          controller: widget.controller,
          header: const BaseHeader(),
          onRefreshAsync: switch (widget.recipe) {
            _BlocRecipe.completer => _refreshWithCompleter,
            _BlocRecipe.stream => _refreshWithStream,
          },
          child: ListView.builder(
            itemCount: 30,
            itemExtent: 50,
            itemBuilder: (BuildContext context, int index) =>
                Text('Item $index'),
          ),
        ),
      ),
    );
  }
}

class _SnackBarFeedScreen extends StatefulWidget {
  const _SnackBarFeedScreen({
    required this.repository,
    required this.controller,
    required this.rethrows,
  });

  final FakeFeedRepository repository;
  final RefreshController controller;
  final bool rethrows;

  @override
  State<_SnackBarFeedScreen> createState() => _SnackBarFeedScreenState();
}

class _SnackBarFeedScreenState extends State<_SnackBarFeedScreen> {
  int _items = 30;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (BuildContext context) => PullexRefresh(
            controller: widget.controller,
            header: const BaseHeader(),
            onRefreshAsync: () async {
              try {
                final int items = await widget.repository.fetchFirstPage();
                if (!mounted) return;
                setState(() => _items = items);
              } on Exception {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Could not refresh')),
                  );
                }
                if (widget.rethrows) rethrow;
              }
            },
            child: ListView.builder(
              itemCount: _items,
              itemExtent: 50,
              itemBuilder: (BuildContext context, int index) =>
                  Text('Item $index'),
            ),
          ),
        ),
      ),
    );
  }
}

// A controller with an app listener on the header, added before any
// refresher mounts.
class _ListenedController {
  _ListenedController() {
    controller.headerMode!.addListener(() {
      final RefreshStatus? status = controller.headerStatus;
      if (status != null) heard.add(status);
    });
  }

  final RefreshController controller = RefreshController();
  final List<RefreshStatus> heard = <RefreshStatus>[];
}

const List<RefreshStatus> _completedCycle = <RefreshStatus>[
  RefreshStatus.refreshing,
  RefreshStatus.completed,
  RefreshStatus.idle,
];

const List<RefreshStatus> _failedCycle = <RefreshStatus>[
  RefreshStatus.refreshing,
  RefreshStatus.failed,
  RefreshStatus.idle,
];

void main() {
  group('The Bloc recipes for onRefreshAsync', () {
    late FakeFeedRepository repository;
    late FakeFeedBloc bloc;
    late _ListenedController listened;

    setUp(() {
      repository = FakeFeedRepository();
      bloc = FakeFeedBloc(repository);
      listened = _ListenedController();
    });

    tearDown(() async {
      listened.controller.dispose();
      if (!bloc.isClosed) await bloc.close();
    });

    Future<void> pumpScreen(WidgetTester tester, _BlocRecipe recipe) {
      return tester.pumpWidget(
        _BlocFeedScreen(
          bloc: bloc,
          controller: listened.controller,
          recipe: recipe,
        ),
      );
    }

    Future<void> start(WidgetTester tester) async {
      final int requestsBefore = repository.requests.length;
      await startRefresh(tester, listened.controller);
      expect(repository.requests, hasLength(requestsBefore + 1),
          reason: 'onRefreshAsync did not reach the bloc');
    }

    for (final _BlocRecipe recipe in _BlocRecipe.values) {
      for (final bool answered in <bool>[true, false]) {
        testWidgets(
          '${recipe.name}: a screen closed mid-refresh with its bloc, the '
          'request ${answered ? 'answered' : 'never answered'}, reports '
          'nothing and the listener hears idle once (AC 19a)',
          (WidgetTester tester) async {
            await pumpScreen(tester, recipe);

            final List<FlutterErrorDetails> reports =
                await captureFlutterErrors(() async {
              await start(tester);
              final int heardBefore = listened.heard.length;

              await tester.pumpWidget(const SizedBox());
              await bloc.close();
              if (answered) repository.requests.single.complete(10);
              await pumpFor(
                tester,
                _recipeTimeout + const Duration(seconds: 1),
                step: kSlowFrame,
              );

              expect(listened.heard.skip(heardBefore), <RefreshStatus>[
                RefreshStatus.idle,
              ]);
            });

            expect(reports, isEmpty);
            expect(tester.takeException(), isNull);
          },
          variant: bothPlatforms,
          // Rule 11, which returns the header to idle, lands with T21d.
          skip: true,
        );
      }

      testWidgets(
        '${recipe.name}: a handler that never settles fails the refresh '
        'quietly after the timeout (AC 19b)',
        (WidgetTester tester) async {
          await pumpScreen(tester, recipe);

          final List<FlutterErrorDetails> reports =
              await captureFlutterErrors(() async {
            await start(tester);
            await pumpFor(tester, _recipeTimeout - const Duration(seconds: 2),
                step: kSlowFrame);
            expect(listened.controller.headerStatus, RefreshStatus.refreshing);
            await pumpFor(tester, const Duration(seconds: 4), step: kSlowFrame);
          });

          expect(reports, isEmpty);
          expect(tester.takeException(), isNull);
          expect(listened.heard, _failedCycle);
        },
        variant: bothPlatforms,
      );

      testWidgets(
        '${recipe.name}: a state that is not the result of this refresh does '
        'not settle it; its own result completes it (AC 19c)',
        (WidgetTester tester) async {
          await pumpScreen(tester, recipe);
          await start(tester);

          bloc.add(const FeedNextPageAdded(10));
          await pumpFor(tester, const Duration(milliseconds: 500));
          expect(listened.controller.headerStatus, RefreshStatus.refreshing);

          repository.requests.single.complete(30);
          await tester.pump();
          expect(listened.controller.headerStatus, RefreshStatus.completed);
          await pumpFor(tester, kResultSettle, step: kSlowFrame);

          expect(listened.heard, _completedCycle);
          expect(tester.takeException(), isNull);
        },
        variant: bothPlatforms,
      );
    }

    testWidgets(
      'completer: a bloc that is already loading completes the refresh as '
      'soon as its data arrives (AC 19d)',
      (WidgetTester tester) async {
        bloc.add(const FeedStarted());
        await pumpScreen(tester, _BlocRecipe.completer);
        await start(tester);
        expect(bloc.state.isRefreshing, isTrue);
        expect(repository.requests, hasLength(2));

        repository.requests.last.complete(30);
        await tester.pump();
        expect(listened.controller.headerStatus, RefreshStatus.completed);
        await pumpFor(tester, kResultSettle, step: kSlowFrame);
        expect(listened.heard, _completedCycle);

        repository.requests.first.complete(30);
        await tester.pump();
        expect(listened.controller.headerStatus, RefreshStatus.idle);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'stream: a bloc that is already loading drops the loading state, so '
      'the data is missed and the timeout fails the refresh (AC 19d, a '
      'known limit of the alternative)',
      (WidgetTester tester) async {
        bloc.add(const FeedStarted());
        await pumpScreen(tester, _BlocRecipe.stream);

        final List<FlutterErrorDetails> reports =
            await captureFlutterErrors(() async {
          await start(tester);
          repository.requests.last.complete(30);
          await pumpFor(tester, kResultSettle, step: kSlowFrame);
          expect(bloc.state.isRefreshing, isFalse);
          expect(listened.controller.headerStatus, RefreshStatus.refreshing);

          await pumpFor(tester, _recipeTimeout, step: kSlowFrame);
        });

        expect(listened.heard, _failedCycle);
        expect(reports, isEmpty);
      },
      variant: bothPlatforms,
    );

    for (final _BlocRecipe recipe in _BlocRecipe.values) {
      final bool reportsError = recipe == _BlocRecipe.completer;
      testWidgets(
        reportsError
            ? 'completer: an Error of the handler fails the refresh and is '
                'reported once with library pullex (rule 8)'
            : 'stream: an Error of the handler fails the refresh only as '
                'hasError, so nothing is reported (rule 8)',
        (WidgetTester tester) async {
          await pumpScreen(tester, recipe);
          final StateError error = StateError('repository closed');

          final List<FlutterErrorDetails> reports =
              await captureFlutterErrors(() async {
            await start(tester);
            repository.requests.single.completeError(error);
            await tester.pump();
            expect(listened.controller.headerStatus, RefreshStatus.failed);
            expect(bloc.state.hasError, isTrue);
            await pumpFor(tester, kResultSettle, step: kSlowFrame);
          });

          expect(listened.heard, _failedCycle);
          if (reportsError) {
            expect(reports, hasLength(1), reason: 'reports: $reports');
            expect(reports.single.exception, same(error));
            expect(reports.single.library, 'pullex');
          } else {
            expect(reports, isEmpty);
          }
        },
        variant: bothPlatforms,
      );
    }

    for (final bool answered in <bool>[true, false]) {
      testWidgets(
        answered
            ? 'completer: when the bloc closed mid-handler and the data '
                'arrives, the refresh completes although the emit after it '
                'throws'
            : 'completer: when the bloc closed mid-handler and the request '
                'fails, the refresh fails quietly although the emit after it '
                'throws',
        (WidgetTester tester) async {
          bloc = FakeFeedBloc(repository, emitThrowsWhenClosed: true);
          await pumpScreen(tester, _BlocRecipe.completer);

          final List<FlutterErrorDetails> reports =
              await captureFlutterErrors(() async {
            await start(tester);
            await bloc.close();
            if (answered) {
              repository.requests.single.complete(30);
            } else {
              repository.requests.single
                  .completeError(TimeoutException('request timed out'));
            }
            await tester.pump();
            expect(
              listened.controller.headerStatus,
              answered ? RefreshStatus.completed : RefreshStatus.failed,
            );
            expect(bloc.handlerErrors.single, isA<StateError>());
            await pumpFor(tester, kResultSettle, step: kSlowFrame);
          });

          expect(listened.heard, answered ? _completedCycle : _failedCycle);
          expect(reports, isEmpty);
          expect(tester.takeException(), isNull);
        },
        variant: bothPlatforms,
      );
    }
  });

  group('The SnackBar recipe for onRefreshAsync', () {
    late FakeFeedRepository repository;
    late _ListenedController listened;

    setUp(() {
      repository = FakeFeedRepository();
      listened = _ListenedController();
    });

    tearDown(() {
      listened.controller.dispose();
    });

    for (final bool rethrows in <bool>[true, false]) {
      testWidgets(
        rethrows
            ? 'with rethrow shows the SnackBar and fails the refresh without '
                'a report (AC 26)'
            : 'without rethrow shows the SnackBar and completes the refresh: '
                'a swallowed Exception is a success (AC 26)',
        (WidgetTester tester) async {
          await tester.pumpWidget(
            _SnackBarFeedScreen(
              repository: repository,
              controller: listened.controller,
              rethrows: rethrows,
            ),
          );

          final List<FlutterErrorDetails> reports =
              await captureFlutterErrors(() async {
            await startRefresh(tester, listened.controller);
            expect(repository.requests, hasLength(1),
                reason: 'onRefreshAsync was not called');
            repository.requests.single
                .completeError(TimeoutException('request timed out'));
            await tester.pump();
            expect(
              listened.controller.headerStatus,
              rethrows ? RefreshStatus.failed : RefreshStatus.completed,
            );
            await pumpFor(tester, kResultSettle, step: kSlowFrame);
          });

          expect(find.byType(SnackBar), findsOneWidget);
          expect(find.text('Could not refresh'), findsOneWidget);
          expect(listened.heard, rethrows ? _failedCycle : _completedCycle);
          expect(reports, isEmpty);
        },
        variant: bothPlatforms,
      );
    }
  });
}
