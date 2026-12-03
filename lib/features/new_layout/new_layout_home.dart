// feature: new-layout
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';
import '../reorder/reorder_list_state.dart';
import '../reorder/reorder_screen.dart';
import 'pantry_tab.dart';
import 'today_tab.dart';

/// Three tabs: Today · Pantry · Shop.
class NewLayoutHome extends ConsumerStatefulWidget {
  const NewLayoutHome({super.key});

  @override
  ConsumerState<NewLayoutHome> createState() => _NewLayoutHomeState();
}

class _NewLayoutHomeState extends ConsumerState<NewLayoutHome> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final useSoonCount = ref.watch(useSoonCountProvider);
    final shopCount = ref.watch(reorderCountProvider);

    Widget badged(IconData icon, int count) => Badge(
      isLabelVisible: count > 0,
      label: Text('$count'),
      child: Icon(icon),
    );

    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          TodayTab(
            onOpenShop: () => setState(() => _index = 2),
            onOpenPantry: () => setState(() => _index = 1),
          ),
          const PantryTab(),
          const ReorderScreen(compact: true),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          NavigationDestination(
            icon: badged(Icons.today_outlined, useSoonCount),
            selectedIcon: badged(Icons.today, useSoonCount),
            label: 'Today',
          ),
          const NavigationDestination(
            icon: Icon(Icons.kitchen_outlined),
            selectedIcon: Icon(Icons.kitchen),
            label: 'Pantry',
          ),
          NavigationDestination(
            icon: badged(Icons.shopping_bag_outlined, shopCount),
            selectedIcon: badged(Icons.shopping_bag, shopCount),
            label: 'Shop',
          ),
        ],
      ),
    );
  }
}
