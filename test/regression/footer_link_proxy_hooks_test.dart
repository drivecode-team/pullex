import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pullex/pullex.dart';
// FooterLinkProxy forwards to a State that is a LoadingProcessor; the barrel
// does not export that type.
import 'package:pullex/src/internal/indicator_wrap.dart' show LoadingProcessor;

import '../helpers/helpers.dart';

// FooterLinkProxy forwards every LoadingProcessor hook to the linked footer,
// as HeaderLinkProxy does for a linked header.

class _LinkedFooter extends StatefulWidget {
  const _LinkedFooter({super.key});

  @override
  _LinkedFooterState createState() => _LinkedFooterState();
}

class _LinkedFooterState extends State<_LinkedFooter> with LoadingProcessor {
  final List<String> calls = <String>[];

  @override
  Future<void> readyToLoad() async => calls.add('readyToLoad');

  @override
  Future<void> endLoading() async => calls.add('endLoading');

  @override
  void resetValue() => calls.add('resetValue');

  @override
  Widget build(BuildContext context) => const SizedBox(height: 40);
}

class _SlowLinkedFooter extends StatefulWidget {
  const _SlowLinkedFooter({super.key});

  @override
  _SlowLinkedFooterState createState() => _SlowLinkedFooterState();
}

class _SlowLinkedFooterState extends State<_SlowLinkedFooter>
    with LoadingProcessor {
  final Completer<void> ready = Completer<void>();

  @override
  Future<void> readyToLoad() => ready.future;

  @override
  Widget build(BuildContext context) => const SizedBox(height: 40);
}

void main() {
  group('FooterLinkProxy', () {
    testWidgets(
      'forwards readyToLoad, endLoading and resetValue to the linked footer',
      (WidgetTester tester) async {
        final GlobalKey<_LinkedFooterState> linkKey =
            GlobalKey<_LinkedFooterState>();
        final RefreshHarness harness = await pumpRefresher(
          tester,
          enablePullUp: true,
          footer: FooterLinkProxy(linkKey: linkKey),
          configuration: (Widget child) => Column(
            children: <Widget>[
              Expanded(child: child),
              _LinkedFooter(key: linkKey),
            ],
          ),
        );
        final _LinkedFooterState linked = linkKey.currentState!;

        await flingToEnd(tester);
        expect(harness.footerStatus, LoadStatus.loading,
            reason: harness.describe());
        expect(linked.calls, <String>['resetValue', 'readyToLoad']);

        await completeLoad(harness);

        expect(linked.calls, <String>[
          'resetValue',
          'readyToLoad',
          'resetValue',
          'endLoading',
        ]);
        expect(harness.loadCalls, 1);
      },
      variant: bothPlatforms,
    );

    testWidgets(
      'waits for the linked readyToLoad before calling onLoading',
      (WidgetTester tester) async {
        final GlobalKey<_SlowLinkedFooterState> linkKey =
            GlobalKey<_SlowLinkedFooterState>();
        final RefreshHarness harness = await pumpRefresher(
          tester,
          enablePullUp: true,
          footer: FooterLinkProxy(linkKey: linkKey),
          configuration: (Widget child) => Column(
            children: <Widget>[
              Expanded(child: child),
              _SlowLinkedFooter(key: linkKey),
            ],
          ),
        );

        await flingToEnd(tester);
        expect(harness.loadCalls, 0, reason: harness.describe());

        linkKey.currentState!.ready.complete();
        await tester.pump();

        expect(harness.footerStatus, LoadStatus.loading);
        expect(harness.loadCalls, 1);
        await completeLoad(harness);
      },
      variant: bothPlatforms,
    );
  });
}
