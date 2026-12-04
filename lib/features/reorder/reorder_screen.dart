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
  final Map<String, int> _packsOverride = {};

  /// Set after the list was sent to the store.
  bool _sentToStore = false;
  bool _importBannerDismissed = false;

  void _changePacks(
    ({String id, String name, String subtitle, int packs, bool isCustom}) entry,
    ReorderEdits edits,
    int delta,
  ) {
    setState(() {
      if (entry.isCustom) {
        edits.custom.firstWhere((c) => c.id == entry.id).packs =
            entry.packs + delta;
      } else {
        _packsOverride[entry.id] = entry.packs + delta;
      }
    });
  }

  void _removeEntry(
    ({String id, String name, String subtitle, int packs, bool isCustom}) entry,
  ) {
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

  List<({String id, String name, String subtitle, int packs, bool isCustom})>
  _buildEntries(List<dynamic> repoItems, ReorderEdits edits) {
    final entries =
        <
          ({String id, String name, String subtitle, int packs, bool isCustom})
        >[];

    for (final item in repoItems) {
      final id = item.product.id as String;
      if (edits.removedIds.contains(id)) continue;

      final lastPacks = item.closedBatches.isNotEmpty
          ? (item.closedBatches.first.packs as int)
          : 1;
      final packs = _packsOverride[id] ?? (lastPacks > 0 ? lastPacks : 1);
      final unitLabel = PantryUnits.formatQuantity(
        item.product.defaultQty as double,
        item.product.defaultUnit as String,
      );
      final reason = (item.product.isStaple as bool)
          ? 'Staple'
          : 'Recently finished';

      entries.add((
        id: id,
        name: item.product.name as String,
        subtitle: '$unitLabel • $reason',
        packs: packs,
        isCustom: false,
      ));
    }

    for (final custom in edits.custom) {
      entries.add((
        id: custom.id,
        name: custom.name,
        subtitle: 'Added manually',
        packs: custom.packs,
        isCustom: true,
      ));
    }

    return entries;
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

  Future<void> _export(
    _ExportFormat format,
    List<({String id, String name, String subtitle, int packs, bool isCustom})>
    entries,
  ) async {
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Shop'),
        actions: [
          IconButton(
            onPressed: _addCustomItem,
            icon: const Icon(Icons.add),
            tooltip: 'Add item',
          ),
        ],
      ),
      bottomNavigationBar: reorderAsync.maybeWhen(
        data: (repoItems) {
          final entries = _buildEntries(repoItems, edits);
          if (entries.isEmpty) return null;
          return _buildShopBar(entries, shopEnabled);
        },
        orElse: () => null,
      ),
      body: reorderAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (repoItems) {
          final entries = _buildEntries(repoItems, edits);
          if (entries.isEmpty) {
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

          final offset = shopEnabled ? 1 : 0; // feature: shop-on-store
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            itemCount: entries.length + offset,
            separatorBuilder: (_, _) => const SizedBox(height: 6),
            itemBuilder: (context, index) => index < offset
                ? const StorePicker()
                : _buildRow(entries[index - offset], edits, shopEnabled),
          );
        },
      ),
    );
  }

  Widget _buildRow(
    ({String id, String name, String subtitle, int packs, bool isCustom}) entry,
    ReorderEdits edits,
    bool shopEnabled,
  ) {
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
                    ? () => _changePacks(entry, edits, -1)
                    : null,
              ),
              Text('${entry.packs}', style: theme.textTheme.titleSmall),
              IconButton(
                visualDensity: dense,
                icon: const Icon(Icons.add, size: 18),
                tooltip: 'More packs',
                onPressed: () => _changePacks(entry, edits, 1),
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

  Widget _buildShopBar(
    List<({String id, String name, String subtitle, int packs, bool isCustom})>
    entries,
    bool canFindItems,
  ) {
    final theme = Theme.of(context);
    final unticked = entries.where((e) => !_tickedIds.contains(e.id)).length;
    final store = ref.watch(selectedStoreProvider);
    final showImport =
        store.importsInvoices &&
        !_importBannerDismissed &&
        (_sentToStore || _tickedIds.isNotEmpty);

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
