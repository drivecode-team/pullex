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
    await Future.delayed(const Duration(milliseconds: 2000));

    if (!mounted) return;

    setState(() {
      items = List.generate(20, (index) => index);
    });
    _refreshController.refreshCompleted();
  }

  Widget _buildHeader() {
    switch (_headerType) {
      case MaterialHeaderType.classic:
        return const MaterialHeader(
          color: Colors.blue,
          backgroundColor: Colors.white,
        );
      case MaterialHeaderType.waterDrop:
        return const WaterDropMaterialHeader(
          color: Colors.blue,
          backgroundColor: Colors.white,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Material Header Example')),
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
