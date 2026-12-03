import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/pantry_repository.dart';
import '../../domain/catalog.dart';
import '../../domain/name_normalizer.dart';
import '../../domain/status_rules.dart';
import '../../domain/units.dart';
import '../import/review_screen.dart';
import '../providers.dart';
import '../undo_snackbar.dart';
import 'item_detail_screen.dart';

class InventoryScreen extends ConsumerStatefulWidget {
  const InventoryScreen({super.key});

  @override
  ConsumerState<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends ConsumerState<InventoryScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  bool _searching = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickInvoicePdf(BuildContext context) => pickInvoicePdf(context);

  Future<void> _openManualAddSheet(BuildContext context) =>
      openManualAddSheet(context, ref);

  List<ProductWithBatches> _filterQuery(List<ProductWithBatches> items) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return items;
    return items
        .where(
          (i) =>
              i.product.name.toLowerCase().contains(q) ||
              i.product.category.toLowerCase().contains(q),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final inventoryAsync = ref.watch(inventoryProvider);
    ref.watch(todayProvider); // rebuild when the date changes

    final now = DateTime.now();
    final filteredAll = _filterQuery(inventoryAsync.value ?? const []);
    final activeCount = filteredAll.where((i) => i.hasActive).length;
    final useSoonCount = filteredAll.where((i) {
      if (!i.hasActive) return false;
      final s = i.status(now: now);
      return s == ExpiryStatus.expired || s == ExpiryStatus.useSoon;
    }).length;
    final finishedCount = filteredAll.length - activeCount;
    String tabLabel(String name, int count) =>
        inventoryAsync.hasValue ? '$name ($count)' : name;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: _searching
              ? TextField(
                  controller: _searchCtrl,
                  autofocus: true,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(
                    hintText: 'Search pantry...',
                    border: InputBorder.none,
                    filled: false,
                    contentPadding: EdgeInsets.zero,
                  ),
                )
              : const Text('Pantry'),
          actions: [
            IconButton(
              onPressed: () {
                setState(() {
                  if (_searching) {
                    _searching = false;
                    _query = '';
                    _searchCtrl.clear();
                  } else {
                    _searching = true;
                  }
                });
              },
              icon: Icon(_searching ? Icons.close : Icons.search),
              tooltip: _searching ? 'Clear search' : 'Search',
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton.tonalIcon(
                onPressed: () => _pickInvoicePdf(context),
                icon: const Icon(Icons.upload_file, size: 18),
                label: const Text('Import'),
              ),
            ),
          ],
          bottom: TabBar(
            tabs: [
              Tab(text: tabLabel('Use soon', useSoonCount)),
              Tab(text: tabLabel('All', activeCount)),
              Tab(text: tabLabel('Finished', finishedCount)),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _openManualAddSheet(context),
          icon: const Icon(Icons.add),
          label: const Text('Add item'),
        ),
        body: inventoryAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error loading inventory: $e')),
          data: (items) {
            final filtered = _filterQuery(items);
            final active = filtered.where((i) => i.hasActive).toList();
            final useSoon = active.where((i) {
              final s = i.status(now: now);
              return s == ExpiryStatus.expired || s == ExpiryStatus.useSoon;
            }).toList();
            final finished = filtered.where((i) => !i.hasActive).toList();

            return TabBarView(
              children: [
                _InventoryList(
                  items: useSoon,
                  emptyIcon: Icons.check_circle_outline,
                  emptyTitle: _query.isNotEmpty
                      ? 'No matching items expiring soon'
                      : 'All caught up!',
                  emptyMessage: _query.isNotEmpty
                      ? 'Try a different search term.'
                      : 'Nothing is expiring soon right now.',
                  isFinishedTab: false,
                ),
                _InventoryList(
                  items: active,
                  emptyIcon: Icons.kitchen_outlined,
                  emptyTitle: _query.isNotEmpty
                      ? 'No matching items'
                      : 'Your pantry is empty',
                  emptyMessage: _query.isNotEmpty
                      ? 'Try a different search term.'
                      : 'Download the order invoice PDF in Blinkit, Instamart or Zepto (Orders → the order → Invoice), then tap Import.',
                  isFinishedTab: false,
                  onImportPressed:
                      _query.isEmpty ? () => _pickInvoicePdf(context) : null,
                ),
                _InventoryList(
                  items: finished,
                  emptyIcon: Icons.history,
                  emptyTitle: 'No finished items yet',
                  emptyMessage:
                      'Items you mark as used up or wasted will appear here.',
                  isFinishedTab: true,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _InventoryList extends ConsumerWidget {
  const _InventoryList({
    required this.items,
    required this.emptyIcon,
    required this.emptyTitle,
    required this.emptyMessage,
    required this.isFinishedTab,
    this.onImportPressed,
  });

  final List<ProductWithBatches> items;
  final IconData emptyIcon;
  final String emptyTitle;
  final String emptyMessage;
  final bool isFinishedTab;
  final VoidCallback? onImportPressed;

  IconData _categoryIcon(String category) {
    switch (category) {
      case 'dairy':
        return Icons.local_drink_outlined;
      case 'vegetable':
        return Icons.eco_outlined;
      case 'fruit':
        return Icons.energy_savings_leaf_outlined;
      case 'egg':
        return Icons.egg_outlined;
      case 'staple':
        return Icons.rice_bowl_outlined;
      case 'bakery':
        return Icons.bakery_dining_outlined;
      default:
        return Icons.inventory_2_outlined;
    }
  }

  String _categoryTitle(String category) {
    if (category.isEmpty) return 'Other';
    return category[0].toUpperCase() + category.substring(1);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (items.isEmpty) {
      final scheme = Theme.of(context).colorScheme;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 32,
                backgroundColor: scheme.primaryContainer,
                child: Icon(
                  emptyIcon,
                  size: 32,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                emptyTitle,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                emptyMessage,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
              if (onImportPressed != null) ...[
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: onImportPressed,
                  icon: const Icon(Icons.upload_file),
                  label: const Text('Import invoice'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    final grouped = <String, List<ProductWithBatches>>{};
    for (final item in items) {
      grouped.putIfAbsent(item.product.category, () => []).add(item);
    }
    final categories = grouped.keys.toList()..sort();

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
      itemCount: categories.length,
      itemBuilder: (context, catIdx) {
        final category = categories[catIdx];
        final catItems = grouped[category]!
          ..sort((a, b) {
            final aExp = a.earliestExpiry;
            final bExp = b.earliestExpiry;
            if (aExp == null && bExp == null) {
              return a.product.name.compareTo(b.product.name);
            }
            if (aExp == null) return 1;
            if (bExp == null) return -1;
            return aExp.compareTo(bExp);
          });

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
              child: Row(
                children: [
                  Icon(
                    _categoryIcon(category),
                    size: 18,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _categoryTitle(category),
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .primaryContainer
                          .withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${catItems.length}',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context)
                                .colorScheme
                                .onPrimaryContainer,
                          ),
                    ),
                  ),
                ],
              ),
            ),
            for (final item in catItems)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _InventoryRow(
                  item: item,
                  isFinishedTab: isFinishedTab,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _InventoryRow extends ConsumerWidget {
  const _InventoryRow({
    required this.item,
    required this.isFinishedTab,
  });

  final ProductWithBatches item;
  final bool isFinishedTab;

  Color _statusColor(BuildContext context, ExpiryStatus? status) {
    switch (status) {
      case ExpiryStatus.expired:
        return Colors.red.shade600;
      case ExpiryStatus.useSoon:
        return Colors.orange.shade700;
      case ExpiryStatus.fresh:
        return Colors.green.shade600;
      case null:
        return Theme.of(context).colorScheme.outline;
    }
  }

  String _expiryLabel(int? days) {
    if (days == null) return 'No active stock';
    if (days < 0) {
      final ago = -days;
      return 'Expired ${ago}d ago';
    }
    if (days == 0) return 'Expires today';
    if (days == 1) return '1 day left';
    return '$days days left';
  }

  Future<void> _showUseSomeSheet(BuildContext context, WidgetRef ref) =>
      showUseSomeSheet(context, ref, item);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = item.status();
    final days = item.daysLeft();
    final color = _statusColor(context, status);
    final scheme = Theme.of(context).colorScheme;

    final card = Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ItemDetailScreen(productId: item.product.id),
            ),
          );
        },
        child: IntrinsicHeight(
          child: Row(
            children: [
              if (!isFinishedTab)
                Container(width: 5, color: color),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.product.name,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 6),
                            if (isFinishedTab)
                              Text(
                                item.closedBatches.isNotEmpty
                                    ? 'Last marked ${item.closedBatches.first.state}'
                                    : 'Finished',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(color: scheme.onSurfaceVariant),
                              )
                            else
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    '${item.formattedRemaining()} left',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.w500,
                                        ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: color.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      _expiryLabel(days),
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            color: color,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                      if (!isFinishedTab) ...[
                        const SizedBox(width: 8),
                        FilledButton.tonal(
                          onPressed: () => _showUseSomeSheet(context, ref),
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                          ),
                          child: const Text('Use'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (isFinishedTab) return card;

    return Dismissible(
      key: ValueKey('inv_${item.product.id}'),
      background: Container(
        decoration: BoxDecoration(
          color: Colors.green.shade600,
          borderRadius: BorderRadius.circular(14),
        ),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: const Row(
          children: [
            Icon(Icons.check, color: Colors.white),
            SizedBox(width: 8),
            Text(
              'Used up',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
      secondaryBackground: Container(
        decoration: BoxDecoration(
          color: Colors.red.shade600,
          borderRadius: BorderRadius.circular(14),
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(
              'Wasted',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(width: 8),
            Icon(Icons.delete_outline, color: Colors.white),
          ],
        ),
      ),
      onDismissed: (direction) {
        final state =
            direction == DismissDirection.startToEnd ? 'used' : 'wasted';
        StockActions(context, ref).run(
          (repo) => repo.closeAllActiveBatches(item.product.id, state),
          message:
              '${item.product.name} marked as ${state == 'used' ? 'used up' : 'wasted'}.',
        );
      },
      child: card,
    );
  }
}

class _ManualAddSheet extends ConsumerStatefulWidget {
  const _ManualAddSheet({required this.onAdd});

  final Future<void> Function(OrderDraftItem item) onAdd;

  @override
  ConsumerState<_ManualAddSheet> createState() => _ManualAddSheetState();
}

class _ManualAddSheetState extends ConsumerState<_ManualAddSheet> {
  final _nameCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController(text: '1');
  final _daysCtrl = TextEditingController(text: '7');
  String _unit = 'pc';
  String _category = 'other';
  bool _saving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _qtyCtrl.dispose();
    _daysCtrl.dispose();
    super.dispose();
  }

  void _applyCatalogDefaults(String rawName) {
    final catalog = ref.read(catalogProvider).asData?.value;
    if (catalog == null) return;
    final norm = NameNormalizer.normalize(rawName);
    final match = catalog.lookup(norm.matchKey);
    if (match != CatalogMatch.fallback) {
      setState(() {
        _category = match.category;
        _daysCtrl.text = match.shelfLifeDays.toString();
        _qtyCtrl.text = PantryUnits.formatNumber(
          norm.extractedQty ?? match.defaultQty,
        );
        _unit = norm.extractedUnit ?? match.defaultUnit;
      });
    }
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty || _saving) return;
    setState(() => _saving = true);

    final qty = double.tryParse(_qtyCtrl.text.trim()) ?? 1;
    final days = int.tryParse(_daysCtrl.text.trim()) ?? 7;

    await widget.onAdd(
      OrderDraftItem(
        name: name,
        category: _category,
        shelfLifeDays: days > 0 ? days : 7,
        storage: 'counter',
        isStaple: false,
        packSize: qty > 0 ? qty : 1,
        unit: _unit,
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        24 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Add item manually',
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _nameCtrl,
            autofocus: true,
            onChanged: _applyCatalogDefaults,
            decoration: const InputDecoration(
              labelText: 'Item name',
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _qtyCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Qty',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              DropdownButton<String>(
                value: _unit,
                items: PantryUnits.all
                    .map(
                      (u) => DropdownMenuItem(
                        value: u,
                        child: Text(PantryUnits.display(u)),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _unit = v);
                },
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _daysCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Shelf life (days)',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _category,
            decoration: const InputDecoration(
              labelText: 'Category',
            ),
            items: kCategories
                .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _category = v);
            },
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _saving ? null : _submit,
            child: const Text('Add to Pantry'),
          ),
        ],
      ),
    );
  }
}

/// Lets the user pick a Blinkit, Instamart or Zepto invoice PDF and opens the
/// review screen.
Future<void> pickInvoicePdf(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  final files = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: const ['pdf'],
  );
  if (files.isEmpty) return;

  final file = files.first;
  final bytes = file.path != null
      ? await File(file.path!).readAsBytes()
      : await file.xFile.readAsBytes();
  if (!context.mounted) return;
  if (bytes.isEmpty) {
    messenger.showSnackBar(
      const SnackBar(content: Text("Couldn't read the selected file.")),
    );
    return;
  }

  navigator.push(
    MaterialPageRoute(
      builder: (_) => ReviewScreen(pdfBytes: bytes),
    ),
  );
}

/// Sheet for adding an item by hand.
Future<void> openManualAddSheet(BuildContext context, WidgetRef ref) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _ManualAddSheet(
      onAdd: (item) async {
        await ref.read(repositoryProvider).addManualItem(item: item);
        await ref.read(reminderServiceProvider).rescheduleAll();
      },
    ),
  );
}

/// Sheet for using part (or all) of [item], with Undo.
Future<void> showUseSomeSheet(
  BuildContext context,
  WidgetRef ref,
  ProductWithBatches item,
) async {
  final total = item.totalRemainingInDefaultUnit();
  final unit = item.product.defaultUnit;
  final customController = TextEditingController();
  var selectedUnit = unit;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetCtx) => StatefulBuilder(
      builder: (sheetCtx, setSheetState) {
        Future<void> applyConsume(double amount, String u) async {
          final actions = StockActions(context, ref);
          final usedAll = (PantryUnits.convert(amount, u, unit) ?? 0) >=
              total - 1e-6;
          if (sheetCtx.mounted) Navigator.pop(sheetCtx);
          await actions.run(
            (repo) => repo.consumeProductFifo(item.product.id, amount, u),
            message: usedAll
                ? '${item.product.name} marked as used up.'
                : 'Used ${PantryUnits.formatQuantity(amount, u)} of ${item.product.name}.',
          );
        }

        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            24 + MediaQuery.of(sheetCtx).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Use ${item.product.name}',
                style: Theme.of(sheetCtx)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                'Available: ${item.formattedRemaining()}',
                style: Theme.of(sheetCtx).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(sheetCtx).colorScheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 16),
              if (total > 0) ...[
                Text(
                  'Quick amount',
                  style: Theme.of(sheetCtx).textTheme.labelMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    ActionChip(
                      label: Text(
                        '¼ (${PantryUnits.formatQuantity(total * 0.25, unit)})',
                      ),
                      onPressed: () => applyConsume(total * 0.25, unit),
                    ),
                    ActionChip(
                      label: Text(
                        '½ (${PantryUnits.formatQuantity(total * 0.5, unit)})',
                      ),
                      onPressed: () => applyConsume(total * 0.5, unit),
                    ),
                    ActionChip(
                      label: const Text('All'),
                      onPressed: () => applyConsume(total, unit),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: customController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Custom amount',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  DropdownButton<String>(
                    value: selectedUnit,
                    items: PantryUnits.all
                        .where((u) => PantryUnits.canConvert(u, unit))
                        .map(
                          (u) => DropdownMenuItem(
                            value: u,
                            child: Text(PantryUnits.display(u)),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setSheetState(() => selectedUnit = val);
                      }
                    },
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () {
                      final amount =
                          double.tryParse(customController.text.trim());
                      if (amount != null && amount > 0) {
                        applyConsume(amount, selectedUnit);
                      }
                    },
                    child: const Text('Use'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    ),
  );
  customController.dispose();
}
