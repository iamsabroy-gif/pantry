import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/database.dart';
import '../../domain/invoice_parser.dart';
import '../../domain/units.dart';
import '../providers.dart';

class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ordersAsync = ref.watch(ordersProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Orders')),
      body: ordersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (orders) {
          if (orders.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'No imported orders yet.\nImport a Blinkit, Instamart or Zepto invoice to get started.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: orders.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final order = orders[index];
              final unitsText = order.itemUnits != null
                  ? '${order.itemUnits} units'
                  : 'Manual';
              final store = InvoiceStore.fromSource(order.source);
              final orderLabel = [
                ?store?.label,
                if (order.externalOrderId != null)
                  'Order #${order.externalOrderId}',
                unitsText,
              ].join(' • ');
              final totalText = order.totalAmountPaise != null
                  ? PantryUnits.formatPaise(order.totalAmountPaise!)
                  : '';

              return Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor:
                        Theme.of(context).colorScheme.primaryContainer,
                    child: Icon(
                      Icons.receipt_long,
                      color: Theme.of(context).colorScheme.onPrimaryContainer,
                    ),
                  ),
                  title: Text(
                    DateFormat.yMMMd().format(order.orderedAt),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(orderLabel),
                  trailing: totalText.isNotEmpty
                      ? Text(
                          totalText,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        )
                      : const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => OrderDetailScreen(order: order),
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class OrderDetailScreen extends ConsumerWidget {
  const OrderDetailScreen({super.key, required this.order});

  final Order order;

  Future<void> _deleteOrder(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete order?'),
        content: const Text(
          'This removes the order and its stock batches from Pantry.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(repositoryProvider).deleteOrder(order.id);
      await ref.read(reminderServiceProvider).rescheduleAll();
      if (context.mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final itemsAsync = ref.watch(orderItemsProvider(order.id));

    return Scaffold(
      appBar: AppBar(
        title: Text(DateFormat.yMMMd().format(order.orderedAt)),
        actions: [
          IconButton(
            onPressed: () => _deleteOrder(context, ref),
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Delete order',
          ),
        ],
      ),
      body: Column(
        children: [
          ListTile(
            title: Text(
              order.totalAmountPaise != null
                  ? 'Total: ${PantryUnits.formatPaise(order.totalAmountPaise!)}'
                  : 'Source: ${order.source}',
            ),
            subtitle: order.itemUnits != null
                ? Text(
                    [
                      ?InvoiceStore.fromSource(order.source)?.label,
                      if (order.externalOrderId != null)
                        'Order #${order.externalOrderId}',
                      '${order.itemUnits} units',
                    ].join(' • '),
                  )
                : null,
          ),
          const Divider(height: 1),
          Expanded(
            child: itemsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e')),
              data: (items) {
                if (items.isEmpty) {
                  return const Center(child: Text('No items in this order.'));
                }
                return ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return ListTile(
                      title: Text(item.product.name),
                      subtitle: Text(
                        '${item.batch.packs} × ${PantryUnits.formatQuantity(item.batch.quantity / (item.batch.packs > 0 ? item.batch.packs : 1), item.batch.unit)}'
                        '${item.batch.pricePaise != null ? ' • ${PantryUnits.formatPaise(item.batch.pricePaise!)}' : ''}'
                        ' • ${item.batch.state}',
                      ),
                      trailing: Text(
                        PantryUnits.formatQuantity(
                          item.batch.remaining,
                          item.batch.unit,
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
