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
            _OptionChips(
              options: StretchDismissType.values,
              selected: _dismissType,
              onSelected: (type) => setState(() => _dismissType = type),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                'Circle Type',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            _OptionChips(
              options: StretchCircleType.values,
              selected: _circleType,
              onSelected: (type) => setState(() => _circleType = type),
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

// Chips move to the next line when the names do not fit into one.
class _OptionChips<T extends Enum> extends StatelessWidget {
  const _OptionChips({
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final List<T> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final option in options)
            // Screen readers then present the chips as a choice of one.
            MergeSemantics(
              child: Semantics(
                inMutuallyExclusiveGroup: true,
                child: ChoiceChip(
                  label: Text(option.name),
                  selected: option == selected,
                  onSelected: (_) => onSelected(option),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
