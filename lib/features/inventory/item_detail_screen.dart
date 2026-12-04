import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/database.dart';
import '../../domain/categories.dart';
import '../../domain/units.dart';
import '../providers.dart';
import '../undo_snackbar.dart';

class ItemDetailScreen extends ConsumerWidget {
  const ItemDetailScreen({super.key, required this.productId});

  final String productId;

  Future<void> _editShelfLife(
    BuildContext context,
    WidgetRef ref,
    Product product,
  ) async {
    final ctrl = TextEditingController(text: product.shelfLifeDays.toString());
    final next = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Shelf life (days)'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final val = int.tryParse(ctrl.text.trim());
              Navigator.pop(ctx, val);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (next != null && next > 0) {
      await ref
          .read(repositoryProvider)
          .updateProduct(product.id, shelfLifeDays: next);
      await ref.read(reminderServiceProvider).rescheduleAll();
    }
  }

  Future<void> _editBatchRemaining(
    BuildContext context,
    WidgetRef ref,
    StockBatch batch,
  ) async {
    final ctrl = TextEditingController(
      text: PantryUnits.formatNumber(batch.remaining),
    );
    final next = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remaining (${PantryUnits.display(batch.unit)})'),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final val = double.tryParse(ctrl.text.trim());
              Navigator.pop(ctx, val);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (next != null && next >= 0 && context.mounted) {
      await StockActions(context, ref).run(
        (repo) => next == 0
            ? repo.closeBatch(batch.id, 'used')
            : repo.updateBatch(batch.id, remaining: next),
        message: next == 0
            ? 'Marked as used up.'
            : 'Remaining set to ${PantryUnits.formatQuantity(next, batch.unit)}.',
      );
    }
  }

  Future<void> _editBatchExpiry(
    BuildContext context,
    WidgetRef ref,
    StockBatch batch,
  ) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: batch.expiresAt,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );
    if (picked != null && context.mounted) {
      await StockActions(context, ref).run(
        (repo) => repo.updateBatch(batch.id, expiresAt: picked),
        message: 'Expiry changed to ${DateFormat.yMMMd().format(picked)}.',
      );
    }
  }

  Future<void> _changeCategory(
    WidgetRef ref,
    Product product,
    String category,
  ) async {
    if (category == product.category) return;
    await ref
        .read(repositoryProvider)
        .updateProduct(
          product.id,
          category: category,
          shelfLifeDays: shelfLifeForCategoryChange(
            product.category,
            category,
            product.shelfLifeDays,
          ),
        );
    await ref.read(reminderServiceProvider).rescheduleAll();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(productDetailProvider(productId));

    return detailAsync.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text('Error: $e')),
      ),
      data: (item) {
        if (item == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('Product not found')),
          );
        }

        final p = item.product;
        final scheme = Theme.of(context).colorScheme;
        return Scaffold(
          appBar: AppBar(title: Text(p.name)),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.hasActive
                                  ? '${item.formattedRemaining()} left'
                                  : 'Out of stock',
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              children: [
                                PopupMenuButton<String>(
                                  tooltip: 'Change category',
                                  initialValue: p.category,
                                  onSelected: (cat) =>
                                      _changeCategory(ref, p, cat),
                                  itemBuilder: (_) => [
                                    for (final c in kCategories)
                                      PopupMenuItem(value: c, child: Text(c)),
                                  ],
                                  child: Chip(
                                    avatar: const Icon(
                                      Icons.edit_outlined,
                                      size: 16,
                                    ),
                                    label: Text(p.category),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ),
                                Chip(
                                  label: Text(p.storage),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                margin: EdgeInsets.zero,
                child: Column(
                  children: [
                    if (isNeverExpiring(p.category))
                      const ListTile(
                        leading: Icon(Icons.all_inclusive),
                        title: Text('Never expires'),
                        subtitle: Text(
                          'Household item: no use-soon alerts or reminders',
                        ),
                      )
                    else
                      ListTile(
                        leading: const Icon(Icons.schedule_outlined),
                        title: const Text('Default shelf life'),
                        subtitle: Text('${p.shelfLifeDays} days'),
                        trailing: const Icon(Icons.edit_outlined),
                        onTap: () => _editShelfLife(context, ref, p),
                      ),
                    const Divider(height: 1),
                    SwitchListTile(
                      secondary: const Icon(Icons.star_outline),
                      title: const Text('Staple item'),
                      subtitle: const Text(
                        'Suggest for re-order when out of stock',
                      ),
                      value: p.isStaple,
                      onChanged: (val) {
                        ref
                            .read(repositoryProvider)
                            .updateProduct(p.id, isStaple: val);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'BATCHES',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(height: 8),
              if (item.batches.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text('No batches recorded.'),
                )
              else
                for (final batch in item.batches)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                PantryUnits.formatQuantity(
                                  batch.remaining,
                                  batch.unit,
                                ),
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              Text(
                                ' / ${PantryUnits.formatQuantity(batch.quantity, batch.unit)}',
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(color: scheme.onSurfaceVariant),
                              ),
                              const Spacer(),
                              Chip(
                                label: Text(batch.state),
                                visualDensity: VisualDensity.compact,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Bought: ${DateFormat.yMMMd().format(batch.purchasedAt)}'
                            '${batch.pricePaise != null ? '  •  ${PantryUnits.formatPaise(batch.pricePaise!)}' : ''}'
                            '${isNeverExpiring(p.category) ? '' : '  •  Expires: ${DateFormat.yMMMd().format(batch.expiresAt)}'}',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                          if (batch.state == 'active') ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                OutlinedButton(
                                  onPressed: () =>
                                      _editBatchRemaining(context, ref, batch),
                                  child: const Text('Edit qty'),
                                ),
                                if (!isNeverExpiring(p.category))
                                  OutlinedButton(
                                    onPressed: () =>
                                        _editBatchExpiry(context, ref, batch),
                                    child: const Text('Edit expiry'),
                                  ),
                                FilledButton.tonal(
                                  onPressed: () =>
                                      StockActions(context, ref).run(
                                        (repo) =>
                                            repo.closeBatch(batch.id, 'used'),
                                        message: 'Marked as used up.',
                                      ),
                                  child: const Text('Used'),
                                ),
                                TextButton(
                                  onPressed: () =>
                                      StockActions(context, ref).run(
                                        (repo) =>
                                            repo.closeBatch(batch.id, 'wasted'),
                                        message: 'Marked as wasted.',
                                      ),
                                  child: const Text('Wasted'),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
            ],
          ),
        );
      },
    );
  }
}
