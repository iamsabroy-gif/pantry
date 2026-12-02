// Feature: shop on store (Blinkit / Swiggy Instamart) from the Re-order list.
//
// Turned on/off in Settings ("Shop from Re-order list"). To remove the feature
// entirely, delete this file and lib/services/store_launcher.dart, then remove
// the lines tagged `feature: shop-on-store` (search the repo for that tag).

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/reorder_exporter.dart';
import '../../services/store_launcher.dart';
import '../providers.dart';

/// Whether the feature is switched on (Settings).
final shopOnStoreEnabledProvider = Provider<bool>((ref) {
  return ref.watch(settingsProvider).value?.shopEnabled ?? true;
});

final storeLauncherProvider = Provider<StoreLauncher>(
  (ref) => const StoreLauncher(),
);

/// The store the Re-order list shops on (saved in settings).
final selectedStoreProvider = Provider<GroceryStore>((ref) {
  final saved = ref.watch(settingsProvider).value?.shopStore;
  return GroceryStore.values.asNameMap()[saved] ?? GroceryStore.blinkit;
});

void _showResult(
  BuildContext context,
  GroceryStore store,
  StoreOpenResult result, {
  required String copied,
}) {
  final message = switch (result) {
    StoreOpenResult.search => null,
    StoreOpenResult.app =>
      'Opened ${store.label}. $copied copied: paste it in search.',
    StoreOpenResult.web =>
      '${store.label} app not found, so opened its website. $copied copied.',
    StoreOpenResult.none => "Couldn't open ${store.label}. $copied copied.",
  };
  if (message == null || !context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Copies [listText] and opens the selected store's app.
Future<void> copyListAndOpenStore(
  BuildContext context,
  WidgetRef ref,
  String listText,
) async {
  final store = ref.read(selectedStoreProvider);
  await Clipboard.setData(ClipboardData(text: listText));
  final result = await ref.read(storeLauncherProvider).openHome(store);
  if (!context.mounted) return;
  _showResult(
    context,
    store,
    result == StoreOpenResult.search ? StoreOpenResult.app : result,
    copied: 'List',
  );
}

/// "Shop on [Blinkit | Instamart]" header for the Re-order list.
class StorePicker extends ConsumerWidget {
  const StorePicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final store = ref.watch(selectedStoreProvider);

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'Shop on',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SegmentedButton<GroceryStore>(
                  showSelectedIcon: false,
                  segments: [
                    for (final s in GroceryStore.values)
                      ButtonSegment(value: s, label: Text(s.label)),
                  ],
                  selected: {store},
                  onSelectionChanged: (sel) => ref
                      .read(repositoryProvider)
                      .updateSettings(shopStore: sel.first.name),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Tap ${store.label} on an item to search it there; it gets '
            'ticked off. Tap the item name to copy it.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// Opens the item's search in the selected store. Calls [onOpened] when
/// something opened (so the list can tick the item off).
class ShopItemButton extends ConsumerWidget {
  const ShopItemButton({super.key, required this.name, required this.onOpened});

  final String name;
  final VoidCallback onOpened;

  Future<void> _shop(BuildContext context, WidgetRef ref) async {
    final store = ref.read(selectedStoreProvider);
    final query = ReorderExporter.cleanName(name);
    // Copied too, in case the app opens on its home screen instead.
    await Clipboard.setData(ClipboardData(text: query));
    final result = await ref.read(storeLauncherProvider).search(store, query);
    if (result != StoreOpenResult.none) onOpened();
    if (!context.mounted) return;
    _showResult(context, store, result, copied: '"$query"');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(selectedStoreProvider);
    return FilledButton.tonalIcon(
      onPressed: () => _shop(context, ref),
      icon: const Icon(Icons.shopping_bag_outlined, size: 18),
      label: Text(store.label),
    );
  }
}
