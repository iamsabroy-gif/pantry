// Feature: shop on Blinkit or BigBasket from the Shop tab.
//
// Turned on/off in Settings ("Shop on Blinkit or BigBasket"). To remove the feature
// entirely, delete this file and lib/services/store_launcher.dart, then remove
// the lines tagged `feature: shop-on-store` (search the repo for that tag).

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../domain/reorder_exporter.dart';
import '../../services/shopping_list_pdf.dart';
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

/// The list as BigBasket's "Shopping List" box wants it: one product per
/// line. That box also splits on commas, so commas inside a name become
/// spaces ("Mint - Cleaned, without roots" stays one product).
String pastedListText(List<String> names) => [
  for (final n in names)
    n.replaceAll(',', ' ').replaceAll(RegExp(r'\s+'), ' ').trim(),
].where((n) => n.isNotEmpty).join('\n');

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

/// Folder for the list PDF. Must be the cache "shared/" folder that
/// res/xml/pantry_file_paths.xml lets store apps read.
final shareDirProvider = Provider<Future<Directory>>((ref) async {
  return Directory('${(await getTemporaryDirectory()).path}/shared');
});

Future<File> writeShoppingListPdf(Directory dir, List<String> itemNames) async {
  await dir.create(recursive: true);
  final file = File('${dir.path}/pantry_shopping_list.pdf');
  await file.writeAsBytes(await ShoppingListPdf.build(itemNames));
  return file;
}

/// Hands the whole list to the selected store's app: Blinkit gets a PDF
/// ("Find items"), BigBasket gets the names to paste into its Shopping List.
/// The names are copied either way.
Future<void> findItemsInStore(
  BuildContext context,
  WidgetRef ref,
  List<String> itemNames,
) async {
  final store = ref.read(selectedStoreProvider);
  final launcher = ref.read(storeLauncherProvider);
  final messenger = ScaffoldMessenger.of(context);
  final names = [for (final n in itemNames) ReorderExporter.cleanName(n)];

  if (store.listHandoff == ListHandoff.pastedText) {
    await Clipboard.setData(ClipboardData(text: pastedListText(names)));
    if (!context.mounted) return;
    // Said before leaving the app: a snackbar would be gone by the time
    // the user is in the store app.
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.content_paste),
        title: Text('List copied for ${store.label}'),
        content: Text(
          '${names.length} ${names.length == 1 ? 'item is' : 'items are'} '
          'on the clipboard, one per line.\n\n'
          'In ${store.label}, open Shopping List and paste them into '
          '"Add items", then tap Proceed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Open ${store.label}'),
          ),
        ],
      ),
    );
    if (go != true) return;
    final result = await launcher.openHome(store);
    final message = switch (result) {
      StoreOpenResult.search || StoreOpenResult.app => null,
      StoreOpenResult.web =>
        '${store.label} app not found, so opened its website. '
            'The list is copied.',
      StoreOpenResult.none =>
        "Couldn't open ${store.label}. The list is copied.",
    };
    if (message == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
    return;
  }

  await Clipboard.setData(ClipboardData(text: names.join('\n')));
  final file = await writeShoppingListPdf(
    await ref.read(shareDirProvider),
    names,
  );
  final result = await launcher.shareFile(store, file.path);

  final message = switch (result) {
    ShareFileResult.app => null,
    ShareFileResult.chooser =>
      "${store.label} didn't take the file. Pick an app to share the list "
          'with (list also copied).',
    ShareFileResult.none =>
      "Couldn't share the list. It's copied: paste it in ${store.label}.",
  };
  if (message == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// "Shop on [Blinkit | BigBasket]" switch for the Re-order list.
class StorePicker extends ConsumerWidget {
  const StorePicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final store = ref.watch(selectedStoreProvider);

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Text('Shop on', style: TextStyle(fontWeight: FontWeight.w600)),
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
    return IconButton.filledTonal(
      visualDensity: const VisualDensity(horizontal: -4, vertical: -4),
      onPressed: () => _shop(context, ref),
      icon: const Icon(Icons.shopping_bag_outlined, size: 18),
      tooltip: 'Search on ${store.label}',
    );
  }
}

/// The list photo for a store that searches by photo (BigBasket). Its app
/// doesn't take shared images, so the photos are saved to the gallery and
/// the app is opened for its own photo search. Returns false if they
/// couldn't be saved (the caller shares them instead).
Future<bool> photoToStore(
  BuildContext context,
  WidgetRef ref,
  List<String> pngPaths,
) async {
  final store = ref.read(selectedStoreProvider);
  final launcher = ref.read(storeLauncherProvider);
  final saved = await launcher.saveImages(pngPaths);
  if (saved == 0) return false;
  if (!context.mounted) return true;
  final photos = saved == 1 ? 'The list photo is' : '$saved list photos are';
  final go = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      icon: const Icon(Icons.photo_library_outlined),
      title: const Text('Saved to your gallery'),
      content: Text(
        '$photos in Pictures › Pantry.\n\n'
        'In ${store.label}, tap the camera icon in search, choose Gallery, '
        'and pick the photo.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Close'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text('Open ${store.label}'),
        ),
      ],
    ),
  );
  if (go == true) await launcher.openHome(store);
  return true;
}
