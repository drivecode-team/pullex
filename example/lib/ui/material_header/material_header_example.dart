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
        children: [
          Expanded(
            child: PullexRefresh(
              controller: _refreshController,
              enablePullDown: true,
              enablePullUp: false,
              header: _buildHeader(),
              onRefresh: _onRefresh,
              child: ListView(
                padding: const EdgeInsets.all(8),
                children: [
                  const Text(
                    'Select Header Type',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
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
                  ...items.map((i) => ListTile(title: Text('Item $i'))),
                ],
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
