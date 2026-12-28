import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../domain/reorder_exporter.dart';
import '../../domain/units.dart';
import '../../services/reorder_image_renderer.dart';
import '../../services/store_launcher.dart'; // feature: shop-on-store
import '../inventory/stock_sheets.dart' show pickInvoicePdf;
import '../providers.dart';
import 'reorder_list_state.dart';
import 'shop_on_store.dart'; // feature: shop-on-store

/// One row of the Shop list.
/// The Shop list split into what is still to buy and what was ordered.
typedef _Lists = ({List<_Entry> toBuy, List<_Entry> ordered});

typedef _Entry = ({
  String id,
  String name,
  String subtitle,
  int packs,
  bool isCustom,
});

enum _ExportFormat {
  png,
  txt,
  copy,
  findItems, // feature: shop-on-store
}

/// The Shop tab: the re-order list, with "Find all on [store]" and the
/// Copy / Photo / Text exports at the bottom.
class ReorderScreen extends ConsumerStatefulWidget {
  const ReorderScreen({super.key});

  @override
  ConsumerState<ReorderScreen> createState() => _ReorderScreenState();
}

class _ReorderScreenState extends ConsumerState<ReorderScreen> {
  final Set<String> _tickedIds = {};

  /// Set after the list was sent to the store.
  bool _sentToStore = false;
  bool _importBannerDismissed = false;

  void _changePacks(_Entry entry, int delta) {
    ref
        .read(reorderEditsProvider.notifier)
        .setPacks(entry.id, entry.packs + delta, isCustom: entry.isCustom);
  }

  /// Runs [change] on the list edits and offers Undo.
  void _editWithUndo(
    String message,
    void Function(ReorderEditsNotifier) change,
  ) {
    final notifier = ref.read(reorderEditsProvider.notifier);
    final before = ref.read(reorderEditsProvider);
    final ticksBefore = {..._tickedIds};
    change(notifier);
    setState(() => _tickedIds.clear());
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              notifier.restore(before);
              if (mounted) {
                setState(
                  () => _tickedIds
                    ..clear()
                    ..addAll(ticksBefore),
                );
              }
            },
          ),
        ),
      );
  }

  void _markOrdered(List<_Entry> entries) {
    if (entries.isEmpty) return;
    final n = entries.length;
    _editWithUndo(
      'Marked $n ${n == 1 ? 'item' : 'items'} as ordered.',
      (notifier) => notifier.markOrdered(entries.map((e) => e.id)),
    );
  }

  Future<void> _clearList(_Lists lists) async {
    final total = lists.toBuy.length + lists.ordered.length;
    if (total == 0) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear the Shop list?'),
        content: Text(
          'Removes all $total ${total == 1 ? 'item' : 'items'}, ordered ones '
          'too. Import your latest invoice to update the pantry. Items come '
          'back on the list the next time they run out.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear list'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    _editWithUndo(
      'Shop list cleared.',
      (notifier) => notifier.clearAll([
        for (final e in [...lists.toBuy, ...lists.ordered])
          if (!e.isCustom) e.id,
      ]),
    );
  }

  void _clearOrdered(int count) {
    _editWithUndo(
      'Cleared $count ordered ${count == 1 ? 'item' : 'items'}.',
      (notifier) => notifier.clearOrdered(),
    );
  }

  void _removeEntry(_Entry entry) {
    ref
        .read(reorderEditsProvider.notifier)
        .remove(entry.id, isCustom: entry.isCustom);
    setState(() => _tickedIds.remove(entry.id));
  }

  void _setTicked(String id, bool ticked) {
    setState(() {
      if (ticked) {
        _tickedIds.add(id);
      } else {
        _tickedIds.remove(id);
      }
    });
  }

  _Lists _buildLists(List<dynamic> repoItems, ReorderEdits edits) {
    final entries = <_Entry>[];
    final ordered = <_Entry>[];

    for (final item in repoItems) {
      final id = item.product.id as String;
      if (edits.removedIds.contains(id)) continue;

      final lastPacks = item.closedBatches.isNotEmpty
          ? (item.closedBatches.first.packs as int)
          : 1;
      final packs = edits.packs[id] ?? (lastPacks > 0 ? lastPacks : 1);
      final unitLabel = PantryUnits.formatQuantity(
        item.product.defaultQty as double,
        item.product.defaultUnit as String,
      );
      final reason = (item.product.isStaple as bool)
          ? 'Staple'
          : 'Recently finished';

      (edits.orderedIds.contains(id) ? ordered : entries).add((
        id: id,
        name: item.product.name as String,
        subtitle: '$unitLabel • $reason',
        packs: packs,
        isCustom: false,
      ));
    }

    for (final custom in edits.custom) {
      (custom.ordered ? ordered : entries).add((
        id: custom.id,
        name: custom.name,
        subtitle: 'Added manually',
        packs: custom.packs,
        isCustom: true,
      ));
    }

    return (toBuy: entries, ordered: ordered);
  }

  Future<void> _addCustomItem() async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add to re-order list'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Item name',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    ctrl.dispose();

    if (name != null && name.isNotEmpty && mounted) {
      ref.read(reorderEditsProvider.notifier).addCustom(name);
    }
  }

  Future<void> _export(_ExportFormat format, List<_Entry> entries) async {
    final inputs = entries
        .map(
          (e) => ReorderItemInput(
            name: e.name,
            packs: e.packs,
            isTicked: _tickedIds.contains(e.id),
          ),
        )
        .toList();

    final lines = ReorderExporter.toLines(inputs);
    if (lines.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No unticked items to export.')),
      );
      return;
    }

    switch (format) {
      // feature: shop-on-store
      case _ExportFormat.findItems:
        // Ticks are kept: nothing has been bought yet.
        return findItemsInStore(context, ref, [
          for (final e in entries)
            if (!_tickedIds.contains(e.id)) e.name,
        ]);

      case _ExportFormat.copy:
        await Clipboard.setData(ClipboardData(text: lines.join('\n')));
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Copied ${lines.length - 1} items.')),
        );

      case _ExportFormat.txt:
        final dir = await getTemporaryDirectory();
        final file = File('${dir.path}/pantry_reorder.txt');
        await file.writeAsBytes(utf8.encode(lines.join('\n')));
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(file.path, mimeType: 'text/plain')],
            subject: 'Pantry re-order list',
          ),
        );

      case _ExportFormat.png:
        final dir = await getTemporaryDirectory();
        final pages = ReorderExporter.paginateForImages(lines);
        final files = <XFile>[];
        for (var i = 0; i < pages.length; i++) {
          final pngBytes = await ReorderImageRenderer.renderPagePng(pages[i]);
          final file = File('${dir.path}/pantry_reorder_${i + 1}.png');
          await file.writeAsBytes(pngBytes);
          files.add(XFile(file.path, mimeType: 'image/png'));
        }
        // feature: shop-on-store. BigBasket picks the photo from the gallery.
        if (ref.read(shopOnStoreEnabledProvider) &&
            ref.read(selectedStoreProvider).usesListPhoto &&
            mounted &&
            await photoToStore(context, ref, [for (final f in files) f.path])) {
          break;
        }
        await SharePlus.instance.share(
          ShareParams(files: files, subject: 'Pantry re-order list'),
        );
    }

    if (mounted) {
      setState(() => _tickedIds.clear());
    }
  }

  @override
  Widget build(BuildContext context) {
    final reorderAsync = ref.watch(reorderProvider);
    final edits = ref.watch(reorderEditsProvider);
    // feature: shop-on-store
    final shopEnabled = ref.watch(shopOnStoreEnabledProvider);
    final repoItems = reorderAsync.value;
    final lists = repoItems == null ? null : _buildLists(repoItems, edits);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Shop'),
        actions: [
          IconButton(
            onPressed: _addCustomItem,
            icon: const Icon(Icons.add),
            tooltip: 'Add item',
          ),
          if (lists != null &&
              (lists.toBuy.isNotEmpty || lists.ordered.isNotEmpty))
            PopupMenuButton<String>(
              tooltip: 'List options',
              onSelected: (value) => switch (value) {
                'ordered' => _markOrdered(lists.toBuy),
                _ => _clearList(lists),
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'ordered',
                  enabled: lists.toBuy.isNotEmpty,
                  child: const ListTile(
                    leading: Icon(Icons.local_shipping_outlined),
                    title: Text('Mark all as ordered'),
                  ),
                ),
                const PopupMenuItem(
                  value: 'clear',
                  child: ListTile(
                    leading: Icon(Icons.remove_shopping_cart_outlined),
                    title: Text('Clear list'),
                  ),
                ),
              ],
            ),
        ],
      ),
      bottomNavigationBar: lists == null || lists.toBuy.isEmpty
          ? null
          : _buildShopBar(lists, shopEnabled),
      body: reorderAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (_) {
          final l = lists!;
          if (l.toBuy.isEmpty && l.ordered.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Nothing to re-order.\nStaples out of stock or recently finished items appear here.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: _addCustomItem,
                      icon: const Icon(Icons.add),
                      label: const Text('Add item'),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            children: [
              if (l.toBuy.isNotEmpty) ...[
                if (shopEnabled) ...[
                  const StorePicker(), // feature: shop-on-store
                  const SizedBox(height: 6),
                ],
                for (final entry in l.toBuy) ...[
                  _buildRow(entry, shopEnabled),
                  const SizedBox(height: 6),
                ],
              ] else
                _AllOrderedCard(onImport: () => pickInvoicePdf(context)),
              if (l.ordered.isNotEmpty)
                _OrderedSection(
                  entries: l.ordered,
                  onNotOrdered: (e) => ref
                      .read(reorderEditsProvider.notifier)
                      .markNotOrdered(e.id),
                  onClear: () => _clearOrdered(l.ordered.length),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildRow(_Entry entry, bool shopEnabled) {
    final theme = Theme.of(context);
    final ticked = _tickedIds.contains(entry.id);
    const dense = VisualDensity(horizontal: -4, vertical: -4);
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _setTicked(entry.id, !ticked),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Row(
            children: [
              Checkbox(
                value: ticked,
                onChanged: (val) => _setTicked(entry.id, val == true),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      ReorderExporter.cleanName(entry.name),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ticked
                          ? TextStyle(
                              decoration: TextDecoration.lineThrough,
                              color: theme.colorScheme.onSurfaceVariant,
                            )
                          : const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      entry.subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                visualDensity: dense,
                icon: const Icon(Icons.remove, size: 18),
                tooltip: 'Fewer packs',
                onPressed: entry.packs > 1
                    ? () => _changePacks(entry, -1)
                    : null,
              ),
              Text('${entry.packs}', style: theme.textTheme.titleSmall),
              IconButton(
                visualDensity: dense,
                icon: const Icon(Icons.add, size: 18),
                tooltip: 'More packs',
                onPressed: () => _changePacks(entry, 1),
              ),
              if (shopEnabled) // feature: shop-on-store
                ShopItemButton(
                  name: entry.name,
                  onOpened: () {
                    if (mounted) setState(() => _tickedIds.add(entry.id));
                  },
                ),
              IconButton(
                visualDensity: dense,
                icon: const Icon(Icons.close, size: 18),
                tooltip: 'Remove from list',
                onPressed: () => _removeEntry(entry),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildShopBar(_Lists lists, bool canFindItems) {
    final theme = Theme.of(context);
    final entries = lists.toBuy;
    final ticked = entries.where((e) => _tickedIds.contains(e.id)).toList();
    final unticked = entries.length - ticked.length;
    final store = ref.watch(selectedStoreProvider);
    final showImport =
        store.importsInvoices &&
        !_importBannerDismissed &&
        (_sentToStore || ticked.isNotEmpty || lists.ordered.isNotEmpty);

    // A photo of the list is only used by stores that search by photo.
    final photoDisabled = canFindItems && !store.usesListPhoto;

    Widget link(
      IconData icon,
      String label,
      _ExportFormat format, {
      String? disabledReason,
    }) {
      final button = TextButton.icon(
        onPressed: disabledReason != null
            ? null
            : () => _export(format, entries),
        icon: Icon(icon, size: 18),
        label: Text(label),
      );
      return disabledReason == null
          ? button
          : Tooltip(message: disabledReason, child: button);
    }

    return Material(
      color: theme.colorScheme.surface,
      elevation: 8,
      shadowColor: Colors.black26,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showImport)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.only(left: 12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.receipt_long_outlined,
                        size: 18,
                        color: theme.colorScheme.onSecondaryContainer,
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text('Got your ${store.label} order?')),
                      TextButton(
                        onPressed: () => pickInvoicePdf(context),
                        child: const Text('Import invoice'),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        tooltip: 'Dismiss',
                        onPressed: () =>
                            setState(() => _importBannerDismissed = true),
                      ),
                    ],
                  ),
                ),
              // Ticked = put in the store's cart. Once the order is placed,
              // move them to Ordered until the invoice comes.
              if (ticked.isNotEmpty) ...[
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                  ),
                  onPressed: () => _markOrdered(ticked),
                  icon: const Icon(Icons.local_shipping_outlined),
                  label: Text('Mark ticked as ordered (${ticked.length})'),
                ),
                const SizedBox(height: 8),
              ],
              if (canFindItems) // feature: shop-on-store
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: unticked == 0
                      ? null
                      : () async {
                          await _export(_ExportFormat.findItems, entries);
                          if (mounted) {
                            setState(() {
                              _sentToStore = true;
                              _importBannerDismissed = false;
                            });
                          }
                        },
                  icon: const Icon(Icons.storefront_outlined),
                  label: Text('Find all on ${store.label} ($unticked)'),
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  link(Icons.copy, 'Copy', _ExportFormat.copy),
                  link(
                    Icons.image_outlined,
                    'Photo',
                    _ExportFormat.png,
                    disabledReason: photoDisabled
                        ? _photoDisabledReason(store)
                        : null,
                  ),
                  link(Icons.description_outlined, 'Text', _ExportFormat.txt),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _photoDisabledReason(GroceryStore store) =>
    'Not used by ${store.label}: photo upload is for BigBasket';

/// Shown when everything still on the list has been ordered.
class _AllOrderedCard extends StatelessWidget {
  const _AllOrderedCard({required this.onImport});

  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Everything on your list is ordered',
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Text(
              'Import the invoice when it arrives. Delivered items leave '
              'the list and go into your pantry.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onImport,
                icon: const Icon(Icons.receipt_long_outlined, size: 18),
                label: const Text('Import invoice'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Items marked as ordered, waiting for the invoice.
class _OrderedSection extends StatelessWidget {
  const _OrderedSection({
    required this.entries,
    required this.onNotOrdered,
    required this.onClear,
  });

  final List<_Entry> entries;
  final ValueChanged<_Entry> onNotOrdered;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 0, 4),
          child: Row(
            children: [
              Icon(Icons.local_shipping_outlined, size: 18, color: muted),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Ordered · waiting for invoice (${entries.length})',
                  style: theme.textTheme.labelLarge?.copyWith(color: muted),
                ),
              ),
              TextButton(onPressed: onClear, child: const Text('Clear')),
            ],
          ),
        ),
        Card(
          margin: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (i, e) in entries.indexed) ...[
                if (i > 0) const Divider(height: 1, indent: 16),
                ListTile(
                  dense: true,
                  title: Text(
                    ReorderExporter.cleanName(e.name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    '${e.packs} ${e.packs == 1 ? 'pack' : 'packs'}',
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.undo, size: 20),
                    tooltip: 'Not ordered',
                    onPressed: () => onNotOrdered(e),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
