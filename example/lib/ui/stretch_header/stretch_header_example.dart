import 'package:flutter/material.dart';
import 'package:pullex/pullex.dart';

class StretchHeaderExample extends StatefulWidget {
  const StretchHeaderExample({super.key});

  @override
  State<StretchHeaderExample> createState() => _StretchHeaderExampleState();
}

class _StretchHeaderExampleState extends State<StretchHeaderExample> {
  final RefreshController _refreshController =
      RefreshController(initialRefresh: false);

  StretchDismissType _dismissType = StretchDismissType.rectSpread;
  StretchCircleType _circleType = StretchCircleType.progress;

  List<int> items = List.generate(20, (index) => index);

  void _onRefresh() async {
    await Future.delayed(const Duration(milliseconds: 1500));

    if (!mounted) return;

    setState(() {
      items = List.generate(20, (index) => index);
    });
    _refreshController.refreshCompleted();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Stretch'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: _refreshController.requestRefresh,
          ),
        ],
      ),
      body: PullexRefresh(
        controller: _refreshController,
        enablePullDown: true,
        enablePullUp: false,
        header: StretchCircleHeader(
          stretchColor: colors.primary,
          circleColor: colors.onPrimary,
          circleRadius: 16,
          dismissType: _dismissType,
          circleType: _circleType,
        ),
        onRefresh: _onRefresh,
        child: ListView(
          children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                'Dismiss Type',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            _ScrollableRow(
              child: SegmentedButton<StretchDismissType>(
                showSelectedIcon: false,
                segments: [
                  for (final type in StretchDismissType.values)
                    ButtonSegment(value: type, label: Text(type.name)),
                ],
                selected: {_dismissType},
                onSelectionChanged: (selection) {
                  setState(() {
                    _dismissType = selection.single;
                  });
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                'Circle Type',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            _ScrollableRow(
              child: SegmentedButton<StretchCircleType>(
                showSelectedIcon: false,
                segments: [
                  for (final type in StretchCircleType.values)
                    ButtonSegment(value: type, label: Text(type.name)),
                ],
                selected: {_circleType},
                onSelectionChanged: (selection) {
                  setState(() {
                    _circleType = selection.single;
                  });
                },
              ),
            ),
            Divider(),
            ...items.map((index) {
              return ListTile(
                title: Text('Item $index'),
              );
            }),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _refreshController.dispose();
    super.dispose();
  }
}

// Keeps a row as wide as the screen while it fits, and lets it scroll
// sideways instead of wrapping its labels when large text makes it wider.
class _ScrollableRow extends StatelessWidget {
  const _ScrollableRow({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    const padding = EdgeInsets.symmetric(horizontal: 8);
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: padding,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: constraints.maxWidth - padding.horizontal,
          ),
          child: child,
        ),
      ),
    );
  }
}
