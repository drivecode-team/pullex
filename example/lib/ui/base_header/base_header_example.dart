import 'package:flutter/material.dart';
import 'package:pullex/pullex.dart';

class BaseHeaderExample extends StatefulWidget {
  const BaseHeaderExample({super.key});

  @override
  State<BaseHeaderExample> createState() => _BaseHeaderExampleState();
}

class _BaseHeaderExampleState extends State<BaseHeaderExample> {
  final RefreshController _refreshController =
      RefreshController(initialRefresh: false);

  List<int> items = List.generate(20, (index) => index);
  bool _failNextRefresh = false;

  Future<void> _onRefresh() async {
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    if (!mounted) return;

    if (_failNextRefresh) {
      setState(() => _failNextRefresh = false);
      throw Exception('The server could not be reached.');
    }
    setState(() {
      items = List.generate(20, (index) => index);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Base Header'),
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
          SwitchListTile(
            title: const Text('Fail the next refresh'),
            value: _failNextRefresh,
            onChanged: (value) => setState(() => _failNextRefresh = value),
          ),
          Expanded(
            child: PullexRefresh(
              controller: _refreshController,
              enablePullDown: true,
              enablePullUp: false,
              header: BaseHeader(),
              onRefreshAsync: _onRefresh,
              child: ListView.builder(
                itemBuilder: (c, i) => ListTile(
                  title: Text('Item ${items[i]}'),
                ),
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
