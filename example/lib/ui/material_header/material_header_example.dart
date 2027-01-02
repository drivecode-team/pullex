import 'package:flutter/material.dart';
import 'package:pullex/pullex.dart';

enum MaterialHeaderType { classic, waterDrop }

class MaterialHeaderExample extends StatefulWidget {
  const MaterialHeaderExample({super.key});

  @override
  State<MaterialHeaderExample> createState() => _MaterialHeaderExampleState();
}

class _MaterialHeaderExampleState extends State<MaterialHeaderExample> {
  final RefreshController _refreshController =
      RefreshController(initialRefresh: false);

  MaterialHeaderType _headerType = MaterialHeaderType.classic;

  List<int> items = List.generate(20, (index) => index);

  void _onRefresh() async {
    await Future.delayed(const Duration(milliseconds: 1500));

    if (!mounted) return;

    setState(() {
      items = List.generate(20, (index) => index);
    });
    _refreshController.refreshCompleted();
  }

  Widget _buildHeader() {
    final colors = Theme.of(context).colorScheme;
    switch (_headerType) {
      case MaterialHeaderType.classic:
        return MaterialHeader(
          color: colors.primary,
          backgroundColor: colors.surface,
        );
      case MaterialHeaderType.waterDrop:
        return WaterDropMaterialHeader(
          color: colors.onPrimary,
          backgroundColor: colors.primary,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Material'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: _refreshController.requestRefresh,
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              'Select Header Type',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: SegmentedButton<MaterialHeaderType>(
              showSelectedIcon: false,
              segments: [
                for (final type in MaterialHeaderType.values)
                  ButtonSegment(value: type, label: Text(type.name)),
              ],
              selected: {_headerType},
              onSelectionChanged: (selection) {
                setState(() {
                  _headerType = selection.single;
                });
              },
            ),
          ),
          const Divider(),
          // The classic header floats over the top of the list, so the
          // selector is not a part of it.
          Expanded(
            child: PullexRefresh(
              controller: _refreshController,
              enablePullDown: true,
              enablePullUp: false,
              header: _buildHeader(),
              onRefresh: _onRefresh,
              child: ListView.builder(
                itemBuilder: (context, index) =>
                    ListTile(title: Text('Item ${items[index]}')),
                itemCount: items.length,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _refreshController.dispose();
    super.dispose();
  }
}
