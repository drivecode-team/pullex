import 'package:flutter/material.dart';
import 'package:pullex/pullex.dart';

class TwoLevelRefreshExample extends StatefulWidget {
  const TwoLevelRefreshExample({super.key});

  @override
  State<TwoLevelRefreshExample> createState() => _TwoLevelRefreshExampleState();
}

class _TwoLevelRefreshExampleState extends State<TwoLevelRefreshExample> {
  final RefreshController _controller = RefreshController();

  List<int> items = List.generate(20, (index) => index);

  void _onRefresh() async {
    await Future.delayed(const Duration(milliseconds: 1500));

    if (!mounted) return;

    setState(() {
      items = List.generate(20, (index) => index);
    });
    _controller.refreshCompleted();
  }

  void _onLoading() async {
    await Future.delayed(const Duration(milliseconds: 1500));

    if (!mounted) return;

    setState(() {
      final nextIndex = items.length;
      items.addAll(List.generate(10, (index) => nextIndex + index));
    });
    _controller.loadComplete();
  }

  Widget _buildTwoLevelView(ColorScheme colors) {
    return Container(
      color: colors.primary,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            // The second level grows with the overscroll while it opens and
            // closes, so its content scrolls instead of overflowing.
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Second Level View 🚀',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 24, color: colors.onPrimary),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () {
                    _controller.twoLevelComplete();
                  },
                  child: const Text('Back to list'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Two Level'),
        actions: [
          IconButton(
            tooltip: 'Open second level',
            icon: const Icon(Icons.keyboard_double_arrow_down),
            onPressed: _controller.requestTwoLevel,
          ),
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: _controller.requestRefresh,
          ),
        ],
      ),
      body: PullexRefresh(
        controller: _controller,
        enablePullDown: true,
        enablePullUp: true,
        enableTwoLevel: true,
        header: TwoLevelHeader(
          displayAlignment: TwoLevelDisplayAlignment.fromTop,
          height: 100,
          canTwoLevelText: "Pull even harder for a secret level 🚀",
          twoLevelWidget: _buildTwoLevelView(colors),
          decoration: BoxDecoration(color: colors.primary),
          textStyle: TextStyle(color: colors.onPrimary),
          idleIcon: Icon(Icons.arrow_downward, color: colors.onPrimary),
          releaseIcon: Icon(Icons.refresh, color: colors.onPrimary),
          refreshingIcon: SizedBox.square(
            dimension: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: colors.onPrimary,
            ),
          ),
          completeIcon: Icon(Icons.done, color: colors.onPrimary),
        ),
        onTwoLevel: (isOpened) {
          // You can perform actions when the second level is opened or closed
        },
        onRefresh: _onRefresh,
        onLoading: _onLoading,
        child: ListView.builder(
          itemBuilder: (context, index) => ListTile(title: Text('Item $index')),
          itemCount: items.length,
        ),
      ),
    );
  }
}
