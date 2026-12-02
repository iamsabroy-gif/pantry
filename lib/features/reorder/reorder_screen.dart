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
import '../providers.dart';
import 'reorder_list_state.dart';
import 'shop_on_store.dart'; // feature: shop-on-store

enum _ExportFormat {
  png,
  txt,
  copy,
  findItems, // feature: shop-on-store
}

class ReorderScreen extends ConsumerStatefulWidget {
  const ReorderScreen({super.key});

  @override
  ConsumerState<ReorderScreen> createState() => _ReorderScreenState();
}

class _ReorderScreenState extends ConsumerState<ReorderScreen> {
  final Set<String> _tickedIds = {};
  final Map<String, int> _packsOverride = {};

  List<({String id, String name, String subtitle, int packs, bool isCustom})>
      _buildEntries(List<dynamic> repoItems, ReorderEdits edits) {
    final entries =
        <({String id, String name, String subtitle, int packs, bool isCustom})>[];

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

  Future<void> _copySingleName(String name) async {
    final cleaned = ReorderExporter.cleanName(name);
    await Clipboard.setData(ClipboardData(text: cleaned));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Copied "$cleaned" for Blinkit search.')),
    );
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
        await SharePlus.instance.share(
          ShareParams(
            files: files,
            subject: 'Pantry re-order list',
          ),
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
    final canFindItems =
        shopEnabled && ref.watch(selectedStoreProvider).acceptsListFile;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Re-order'),
        actions: [
          IconButton(
            onPressed: _addCustomItem,
            icon: const Icon(Icons.add),
            tooltip: 'Add item',
          ),
          reorderAsync.maybeWhen(
            data: (repoItems) {
              final entries = _buildEntries(repoItems, edits);
              if (entries.isEmpty) return const SizedBox.shrink();
              return PopupMenuButton<_ExportFormat>(
                onSelected: (fmt) => _export(fmt, entries),
                itemBuilder: (context) => [
                  // feature: shop-on-store
                  if (canFindItems) ...[
                    PopupMenuItem(
                      value: _ExportFormat.findItems,
                      child: ListTile(
                        leading: const Icon(Icons.storefront_outlined),
                        title: Text(
                          'Find items on '
                          '${ref.read(selectedStoreProvider).label}',
                        ),
                        subtitle: const Text('Sends the list as a PDF'),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                    const PopupMenuDivider(),
                  ],
                  const PopupMenuItem(
                    value: _ExportFormat.png,
                    child: ListTile(
                      leading: Icon(Icons.image_outlined),
                      title: Text('Export as photo (.png)'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  const PopupMenuItem(
                    value: _ExportFormat.txt,
                    child: ListTile(
                      leading: Icon(Icons.description_outlined),
                      title: Text('Export as text file (.txt)'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  const PopupMenuItem(
                    value: _ExportFormat.copy,
                    child: ListTile(
                      leading: Icon(Icons.copy),
                      title: Text('Copy text'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ],
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.ios_share, size: 20),
                      SizedBox(width: 4),
                      Text('Export'),
                    ],
                  ),
                ),
              );
            },
            orElse: () => const SizedBox.shrink(),
          ),
        ],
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

          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: entries.length + 1,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              if (index == 0) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context)
                        .colorScheme
                        .primaryContainer
                        .withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.lightbulb_outline,
                        size: 18,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          shopEnabled // feature: shop-on-store
                              ? 'Tap Blinkit on an item to search it there; it gets ticked off. Or use Export > Find items on Blinkit.'
                              : 'Tap an item to copy its name for Blinkit search, or use Export above.',
                        ),
                      ),
                    ],
                  ),
                );
              }
              final entry = entries[index - 1];
              final ticked = _tickedIds.contains(entry.id);

              final tile = ListTile(
                  onTap: () => _copySingleName(entry.name),
                  leading: Checkbox(
                    value: ticked,
                    onChanged: (val) {
                      setState(() {
                        if (val == true) {
                          _tickedIds.add(entry.id);
                        } else {
                          _tickedIds.remove(entry.id);
                        }
                      });
                    },
                  ),
                  title: Text(
                    ReorderExporter.cleanName(entry.name),
                    style: ticked
                        ? const TextStyle(
                            decoration: TextDecoration.lineThrough,
                          )
                        : const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  subtitle: Text(entry.subtitle),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline, size: 20),
                        onPressed: entry.packs > 1
                            ? () {
                                setState(() {
                                  if (entry.isCustom) {
                                    edits.custom
                                        .firstWhere((c) => c.id == entry.id)
                                        .packs = entry.packs - 1;
                                  } else {
                                    _packsOverride[entry.id] = entry.packs - 1;
                                  }
                                });
                              }
                            : null,
                      ),
                      Text(
                        '${entry.packs}',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      IconButton(
                        icon: const Icon(Icons.add_circle_outline, size: 20),
                        onPressed: () {
                          setState(() {
                            if (entry.isCustom) {
                              edits.custom
                                  .firstWhere((c) => c.id == entry.id)
                                  .packs = entry.packs + 1;
                            } else {
                              _packsOverride[entry.id] = entry.packs + 1;
                            }
                          });
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        tooltip: 'Remove from list',
                        onPressed: () {
                          ref
                              .read(reorderEditsProvider.notifier)
                              .remove(entry.id, isCustom: entry.isCustom);
                          setState(() => _tickedIds.remove(entry.id));
                        },
                      ),
                    ],
                  ),
                );

              return Card(
                margin: EdgeInsets.zero,
                child: !shopEnabled
                    ? tile
                    // feature: shop-on-store
                    : Column(
                        children: [
                          tile,
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: ShopItemButton(
                                name: entry.name,
                                onOpened: () {
                                  if (mounted) {
                                    setState(() => _tickedIds.add(entry.id));
                                  }
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
              );
            },
          );
        },
      ),
    );
  }
}
