import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/pantry_repository.dart';
import '../inventory/stock_sheets.dart'
    show openManualAddSheet, showUseSomeSheet;
import '../inventory/item_detail_screen.dart';
import '../orders/orders_screen.dart';
import '../providers.dart';
import '../staggered_entry.dart';
import 'common.dart';

enum _PantrySort { expiry, name, recent }

enum _ItemAction { useSome, usedUp, wasted, edit }

/// Everything in stock: search, filter by category, sort.
class PantryTab extends ConsumerStatefulWidget {
  const PantryTab({super.key});

  @override
  ConsumerState<PantryTab> createState() => _PantryTabState();
}

class _PantryTabState extends ConsumerState<PantryTab> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  String? _category;
  _PantrySort _sort = _PantrySort.expiry;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  static DateTime _lastBought(ProductWithBatches i) => i.activeBatches
      .map((b) => b.purchasedAt)
      .reduce((a, b) => a.isAfter(b) ? a : b);

  List<ProductWithBatches> _visible(List<ProductWithBatches> active) {
    final q = _query.trim().toLowerCase();
    final list = active.where((i) {
      if (_category != null && i.product.category != _category) return false;
      if (q.isEmpty) return true;
      return i.product.name.toLowerCase().contains(q) ||
          i.product.category.toLowerCase().contains(q);
    }).toList();
    switch (_sort) {
      case _PantrySort.expiry:
        list.sort((a, b) => a.earliestExpiry!.compareTo(b.earliestExpiry!));
      case _PantrySort.name:
        list.sort(
          (a, b) => a.product.name.toLowerCase().compareTo(
            b.product.name.toLowerCase(),
          ),
        );
      case _PantrySort.recent:
        list.sort((a, b) => _lastBought(b).compareTo(_lastBought(a)));
    }
    return list;
  }

  static String _titleCase(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  @override
  Widget build(BuildContext context) {
    ref.watch(todayProvider); // rebuild when the date changes
    final inventoryAsync = ref.watch(inventoryProvider);
    final all = inventoryAsync.value ?? const <ProductWithBatches>[];
    final active = all.where((i) => i.hasActive).toList();
    final finished = all.where((i) => !i.hasActive).toList();
    final categories = {for (final i in active) i.product.category}.toList()
      ..sort();
    if (_category != null && !categories.contains(_category)) _category = null;
    final visible = _visible(active);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          inventoryAsync.hasValue ? 'Pantry (${active.length})' : 'Pantry',
        ),
        actions: [
          PopupMenuButton<_PantrySort>(
            icon: const Icon(Icons.sort),
            tooltip: 'Sort',
            initialValue: _sort,
            onSelected: (s) => setState(() => _sort = s),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: _PantrySort.expiry,
                child: Text('Expiring soonest'),
              ),
              PopupMenuItem(value: _PantrySort.name, child: Text('Name')),
              PopupMenuItem(
                value: _PantrySort.recent,
                child: Text('Recently bought'),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => openManualAddSheet(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Add item'),
      ),
      body: inventoryAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error loading inventory: $e')),
        data: (_) => EntryGate(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
            children: [
              TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'Search pantry',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close),
                          tooltip: 'Clear search',
                          onPressed: () => setState(() {
                            _query = '';
                            _searchCtrl.clear();
                          }),
                        ),
                ),
              ),
              if (categories.length > 1)
                SizedBox(
                  height: 48,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.only(top: 8),
                    children: [
                      for (final c in [null, ...categories])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(c == null ? 'All' : _titleCase(c)),
                            selected: _category == c,
                            onSelected: (_) => setState(() => _category = c),
                          ),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              if (visible.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Text(
                    active.isEmpty
                        ? 'Your pantry is empty.\nImport an invoice (Blinkit, Instamart or Zepto) from '
                              'Today, or add an item.'
                        : 'No matching items.',
                    textAlign: TextAlign.center,
                  ),
                )
              else
                Card(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (var i = 0; i < visible.length; i++) ...[
                        if (i > 0) const Divider(height: 1, indent: 66),
                        // Rows fade in one after the other on first show.
                        StaggeredEntry(
                          index: i,
                          child: _PantryRow(item: visible[i]),
                        ),
                      ],
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              Card(
                margin: EdgeInsets.zero,
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.history),
                      title: Text('Finished items (${finished.length})'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const _FinishedScreen(),
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.receipt_long_outlined),
                      title: const Text('Purchase history'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const OrdersScreen()),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PantryRow extends ConsumerWidget {
  const _PantryRow({required this.item});

  final ProductWithBatches item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final color = expiryColor(context, item.status());
    final heroTag = itemHeroTag(HeroSource.pantry, item.product.id);
    void openDetail() => Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            ItemDetailScreen(productId: item.product.id, heroTag: heroTag),
      ),
    );

    return ListTile(
      contentPadding: const EdgeInsets.only(left: 14, right: 0),
      horizontalTitleGap: 12,
      minLeadingWidth: 40,
      leading: ItemIcon(
        category: item.product.category,
        color: color,
        heroTag: heroTag,
      ),
      title: Text(
        item.product.name,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: '${item.formattedRemaining()} left · '),
            TextSpan(
              text: expiryLabel(item.daysLeft()),
              style: TextStyle(color: color, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        style: theme.textTheme.bodySmall,
      ),
      onTap: openDetail,
      trailing: PopupMenuButton<_ItemAction>(
        tooltip: 'Actions',
        onSelected: (a) {
          switch (a) {
            case _ItemAction.useSome:
              showUseSomeSheet(context, ref, item);
            case _ItemAction.usedUp:
              closeItem(context, ref, item, 'used');
            case _ItemAction.wasted:
              closeItem(context, ref, item, 'wasted');
            case _ItemAction.edit:
              openDetail();
          }
        },
        itemBuilder: (_) => const [
          PopupMenuItem(
            value: _ItemAction.useSome,
            child: ListTile(
              leading: Icon(Icons.remove_circle_outline),
              title: Text('Use some'),
              contentPadding: EdgeInsets.zero,
            ),
          ),
          PopupMenuItem(
            value: _ItemAction.usedUp,
            child: ListTile(
              leading: Icon(Icons.check),
              title: Text('Used up'),
              contentPadding: EdgeInsets.zero,
            ),
          ),
          PopupMenuItem(
            value: _ItemAction.wasted,
            child: ListTile(
              leading: Icon(Icons.delete_outline),
              title: Text('Wasted'),
              contentPadding: EdgeInsets.zero,
            ),
          ),
          PopupMenuItem(
            value: _ItemAction.edit,
            child: ListTile(
              leading: Icon(Icons.edit_outlined),
              title: Text('Details & edit'),
              contentPadding: EdgeInsets.zero,
            ),
          ),
        ],
      ),
    );
  }
}

class _FinishedScreen extends ConsumerWidget {
  const _FinishedScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final finished = (ref.watch(inventoryProvider).value ?? const [])
        .where((i) => !i.hasActive)
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Finished items')),
      body: finished.isEmpty
          ? const Center(
              child: Text('Items you mark as used up or wasted appear here.'),
            )
          : ListView.separated(
              itemCount: finished.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final item = finished[i];
                final heroTag = itemHeroTag(
                  HeroSource.finished,
                  item.product.id,
                );
                return ListTile(
                  leading: ItemIcon(
                    category: item.product.category,
                    color: expiryColor(context, null),
                    heroTag: heroTag,
                  ),
                  title: Text(item.product.name),
                  subtitle: Text(
                    item.closedBatches.isNotEmpty
                        ? 'Last marked ${item.closedBatches.first.state}'
                        : 'Finished',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ItemDetailScreen(
                        productId: item.product.id,
                        heroTag: heroTag,
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
