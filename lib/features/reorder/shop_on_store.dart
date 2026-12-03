// Feature: shop on Blinkit from the Re-order list.
//
// Turned on/off in Settings ("Shop from Re-order list"). To remove the feature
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

/// The store the Re-order list shops on (Blinkit is the only one).
final selectedStoreProvider = Provider<GroceryStore>(
  (ref) => GroceryStore.blinkit,
);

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

/// Makes a PDF of [itemNames] and sends it to the selected store's app,
/// where e.g. Blinkit offers "Find items". The names are also copied.
Future<void> findItemsInStore(
  BuildContext context,
  WidgetRef ref,
  List<String> itemNames,
) async {
  final store = ref.read(selectedStoreProvider);
  final launcher = ref.read(storeLauncherProvider);
  final messenger = ScaffoldMessenger.of(context);
  final names = [for (final n in itemNames) ReorderExporter.cleanName(n)];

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

/// Opens the item's search in the selected store. Calls [onOpened] when
/// something opened (so the list can tick the item off).
class ShopItemButton extends ConsumerWidget {
  const ShopItemButton({
    super.key,
    required this.name,
    required this.onOpened,
    this.compact = false,
  });

  final String name;
  final VoidCallback onOpened;

  /// Icon only (feature: new-layout).
  final bool compact;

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
    if (compact) {
      return IconButton.filledTonal(
        visualDensity: const VisualDensity(horizontal: -4, vertical: -4),
        onPressed: () => _shop(context, ref),
        icon: const Icon(Icons.shopping_bag_outlined, size: 18),
        tooltip: 'Search on ${store.label}',
      );
    }
    return FilledButton.tonalIcon(
      onPressed: () => _shop(context, ref),
      icon: const Icon(Icons.shopping_bag_outlined, size: 18),
      label: Text(store.label),
    );
  }
}
