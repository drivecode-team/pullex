// Since 1.1.0 the package is compiled at Dart 3.6, where a plain class can no
// longer be mixed in. These tests are compiled at the same language version as
// an app: they mix in every public class that 1.0.4 allowed as a mixin, and
// use the processors and string classes through `implements` and `extends`.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';
// HeaderLinkProxy and FooterLinkProxy forward to a State that is a
// RefreshProcessor or LoadingProcessor; the barrel exports neither type.
import 'package:pullex/src/internal/indicator_wrap.dart'
    show LoadingProcessor, RefreshProcessor;

import '../helpers/helpers.dart';

class _MixedRefreshProcessor with RefreshProcessor {}

class _ExtendedRefreshProcessor extends RefreshProcessor {
  final List<RefreshStatus?> modes = <RefreshStatus?>[];

  @override
  void onModeChange(RefreshStatus? mode) => modes.add(mode);
}

class _ImplementedRefreshProcessor implements RefreshProcessor {
  final List<String> calls = <String>[];

  @override
  void onOffsetChange(double offset) => calls.add('offset $offset');

  @override
  void onModeChange(RefreshStatus? mode) => calls.add('mode $mode');

  @override
  Future<void> readyToRefresh() async => calls.add('readyToRefresh');

  @override
  Future<void> endRefresh() async => calls.add('endRefresh');

  @override
  void resetValue() => calls.add('resetValue');
}

class _MixedLoadingProcessor with LoadingProcessor {}

class _ExtendedLoadingProcessor extends LoadingProcessor {
  final List<LoadStatus?> modes = <LoadStatus?>[];

  @override
  void onModeChange(LoadStatus? mode) => modes.add(mode);
}

class _ImplementedLoadingProcessor implements LoadingProcessor {
  final List<String> calls = <String>[];

  @override
  void onOffsetChange(double offset) => calls.add('offset $offset');

  @override
  void onModeChange(LoadStatus? mode) => calls.add('mode $mode');

  @override
  Future<void> readyToLoad() async => calls.add('readyToLoad');

  @override
  Future<void> endLoading() async => calls.add('endLoading');

  @override
  void resetValue() => calls.add('resetValue');
}

/// A header outside the scroll view that mixes [RefreshProcessor] into its
/// State, the way the built-in `RefreshIndicatorState` does.
class _MixinLinkedHeader extends StatefulWidget {
  const _MixinLinkedHeader({super.key});

  @override
  _MixinLinkedHeaderState createState() => _MixinLinkedHeaderState();
}

class _MixinLinkedHeaderState extends State<_MixinLinkedHeader>
    with RefreshProcessor {
  final List<RefreshStatus?> modes = <RefreshStatus?>[];

  @override
  void onModeChange(RefreshStatus? mode) => modes.add(mode);

  @override
  Widget build(BuildContext context) => const SizedBox(height: 40);
}

/// A footer outside the scroll view that mixes [LoadingProcessor] into its
/// State.
class _MixinLinkedFooter extends StatefulWidget {
  const _MixinLinkedFooter({super.key});

  @override
  _MixinLinkedFooterState createState() => _MixinLinkedFooterState();
}

class _MixinLinkedFooterState extends State<_MixinLinkedFooter>
    with LoadingProcessor {
  final List<LoadStatus?> modes = <LoadStatus?>[];

  @override
  void onModeChange(LoadStatus? mode) => modes.add(mode);

  @override
  Widget build(BuildContext context) => const SizedBox(height: 40);
}

class _MixedStrings with RefreshString {}

class _ExtendedStrings extends RefreshString {
  _ExtendedStrings() {
    noMoreText = 'That is all';
  }
}

class _MixedEnglish with EnRefreshString {
  _MixedEnglish() {
    noMoreText = 'That is all';
  }
}

class _ExtendedEnglish extends EnRefreshString {
  _ExtendedEnglish() {
    noMoreText = 'That is all';
  }
}

class _MixedCh with ChRefreshString {}

class _MixedZhHant with ZhHantRefreshString {}

class _MixedEn with EnRefreshString {}

class _MixedFr with FrRefreshString {}

class _MixedUk with UkRefreshString {}

class _MixedIt with ItRefreshString {}

class _MixedJp with JpRefreshString {}

class _MixedDe with DeRefreshString {}

class _MixedEs with EsRefreshString {}

class _MixedNl with NlRefreshString {}

class _MixedSv with SvRefreshString {}

class _MixedPt with PtRefreshString {}

class _MixedKr with KrRefreshString {}

class _ImplementedEnglish implements EnRefreshString {
  @override
  String? canLoadingText;

  @override
  String? canRefreshText;

  @override
  String? canTwoLevelText;

  @override
  String? idleLoadingText;

  @override
  String? idleRefreshText;

  @override
  String? loadFailedText;

  @override
  String? loadingText;

  @override
  String? noMoreText = 'That is all';

  @override
  String? refreshCompleteText;

  @override
  String? refreshFailedText;

  @override
  String? refreshingText;
}

void main() {
  group('RefreshProcessor', () {
    test('a class that mixes it in gets the no-op defaults', () async {
      final RefreshProcessor processor = _MixedRefreshProcessor();

      processor.onOffsetChange(12);
      processor.onModeChange(RefreshStatus.canRefresh);
      processor.resetValue();
      await expectLater(processor.readyToRefresh(), completes);
      await expectLater(processor.endRefresh(), completes);
    });

    test('a class that extends it overrides one member and keeps the rest',
        () async {
      final _ExtendedRefreshProcessor processor = _ExtendedRefreshProcessor();

      processor.onModeChange(RefreshStatus.refreshing);
      await expectLater(processor.readyToRefresh(), completes);
      expect(processor.modes, <RefreshStatus>[RefreshStatus.refreshing]);
    });

    test('a class that implements it receives every call', () async {
      final _ImplementedRefreshProcessor processor =
          _ImplementedRefreshProcessor();
      final RefreshProcessor asInterface = processor;

      asInterface.onOffsetChange(1);
      asInterface.onModeChange(RefreshStatus.idle);
      await asInterface.readyToRefresh();
      await asInterface.endRefresh();
      asInterface.resetValue();

      expect(processor.calls, <String>[
        'offset 1.0',
        'mode ${RefreshStatus.idle}',
        'readyToRefresh',
        'endRefresh',
        'resetValue',
      ]);
    });

    testWidgets(
      'a State that mixes it in is driven by HeaderLinkProxy',
      (WidgetTester tester) async {
        final GlobalKey<_MixinLinkedHeaderState> linkKey =
            GlobalKey<_MixinLinkedHeaderState>();
        final RefreshHarness harness = await pumpRefresher(
          tester,
          header: HeaderLinkProxy(linkKey: linkKey, height: 0),
          configuration: (Widget child) => Column(
            children: <Widget>[
              _MixinLinkedHeader(key: linkKey),
              Expanded(child: child),
            ],
          ),
        );

        final TestGesture gesture = await slowPull(tester, kPullToRefresh);
        await release(tester, gesture);
        await pumpUntil(
          tester,
          () => harness.headerStatus == RefreshStatus.refreshing,
          harness: harness,
        );
        await completeRefresh(harness);

        expect(linkKey.currentState!.modes, <RefreshStatus>[
          RefreshStatus.canRefresh,
          RefreshStatus.refreshing,
          RefreshStatus.completed,
          RefreshStatus.idle,
        ]);
        expect(harness.refreshCalls, 1);
      },
      variant: bothPlatforms,
    );
  });

  group('LoadingProcessor', () {
    test('a class that mixes it in gets the no-op defaults', () async {
      final LoadingProcessor processor = _MixedLoadingProcessor();

      processor.onOffsetChange(12);
      processor.onModeChange(LoadStatus.canLoading);
      processor.resetValue();
      await expectLater(processor.readyToLoad(), completes);
      await expectLater(processor.endLoading(), completes);
    });

    test('a class that extends it overrides one member and keeps the rest',
        () async {
      final _ExtendedLoadingProcessor processor = _ExtendedLoadingProcessor();

      processor.onModeChange(LoadStatus.loading);
      await expectLater(processor.readyToLoad(), completes);
      expect(processor.modes, <LoadStatus>[LoadStatus.loading]);
    });

    test('a class that implements it receives every call', () async {
      final _ImplementedLoadingProcessor processor =
          _ImplementedLoadingProcessor();
      final LoadingProcessor asInterface = processor;

      asInterface.onOffsetChange(1);
      asInterface.onModeChange(LoadStatus.idle);
      await asInterface.readyToLoad();
      await asInterface.endLoading();
      asInterface.resetValue();

      expect(processor.calls, <String>[
        'offset 1.0',
        'mode ${LoadStatus.idle}',
        'readyToLoad',
        'endLoading',
        'resetValue',
      ]);
    });

    testWidgets(
      'a State that mixes it in is driven by FooterLinkProxy',
      (WidgetTester tester) async {
        final GlobalKey<_MixinLinkedFooterState> linkKey =
            GlobalKey<_MixinLinkedFooterState>();
        final RefreshHarness harness = await pumpRefresher(
          tester,
          footer: FooterLinkProxy(linkKey: linkKey),
          enablePullUp: true,
          configuration: (Widget child) => Column(
            children: <Widget>[
              Expanded(child: child),
              _MixinLinkedFooter(key: linkKey),
            ],
          ),
        );

        harness.controller.requestLoading();
        await pumpUntil(
          tester,
          () => harness.footerStatus == LoadStatus.loading,
          harness: harness,
        );

        expect(linkKey.currentState!.modes, contains(LoadStatus.loading));
        expect(harness.loadCalls, 1);
      },
      variant: bothPlatforms,
    );
  });

  group('RefreshString', () {
    test('a class that mixes it in starts with every text unset', () {
      final RefreshString strings = _MixedStrings();

      expect(strings.noMoreText, isNull);
      expect(strings.refreshingText, isNull);
    });

    test('a class that extends it sets the texts it needs', () {
      final RefreshString strings = _ExtendedStrings();

      expect(strings.noMoreText, 'That is all');
      expect(strings.loadingText, isNull);
    });
  });

  group('built-in RefreshString classes', () {
    test('each one can be mixed in and keeps its texts', () {
      final Map<RefreshString, RefreshString> mixedToBuiltIn =
          <RefreshString, RefreshString>{
        _MixedCh(): ChRefreshString(),
        _MixedZhHant(): ZhHantRefreshString(),
        _MixedEn(): EnRefreshString(),
        _MixedFr(): FrRefreshString(),
        _MixedUk(): UkRefreshString(),
        _MixedIt(): ItRefreshString(),
        _MixedJp(): JpRefreshString(),
        _MixedDe(): DeRefreshString(),
        _MixedEs(): EsRefreshString(),
        _MixedNl(): NlRefreshString(),
        _MixedSv(): SvRefreshString(),
        _MixedPt(): PtRefreshString(),
        _MixedKr(): KrRefreshString(),
      };

      for (final MapEntry<RefreshString, RefreshString> entry
          in mixedToBuiltIn.entries) {
        expect(entry.key.idleRefreshText, entry.value.idleRefreshText);
        expect(entry.key.noMoreText, entry.value.noMoreText);
      }
    });

    test('a class that mixes one in keeps the texts it does not override', () {
      final EnRefreshString strings = _MixedEnglish();

      expect(strings.noMoreText, 'That is all');
      expect(strings.loadingText, EnRefreshString().loadingText);
    });

    test('a class that extends one keeps the texts it does not override', () {
      final EnRefreshString strings = _ExtendedEnglish();

      expect(strings.noMoreText, 'That is all');
      expect(strings.loadingText, EnRefreshString().loadingText);
    });

    test('a class that implements one provides every text itself', () {
      final RefreshString strings = _ImplementedEnglish();

      expect(strings.noMoreText, 'That is all');
      expect(strings.loadingText, isNull);
    });
  });
}
