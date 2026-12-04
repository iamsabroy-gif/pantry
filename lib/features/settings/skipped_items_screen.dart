import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';

/// Invoice items the user chose to always skip, with a way to stop skipping.
class SkippedItemsScreen extends ConsumerWidget {
  const SkippedItemsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skipped = ref.watch(skippedItemsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Skipped on import')),
      body: skipped.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (items) => items.isEmpty
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'Nothing is skipped.\nOn the invoice review screen, tap '
                    'the bin on an item and choose "Always skip this item".',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                children: [
                  Card(
                    margin: EdgeInsets.zero,
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        for (var i = 0; i < items.length; i++) ...[
                          if (i > 0) const Divider(height: 1),
                          ListTile(
                            leading: const Icon(Icons.block),
                            title: Text(items[i].name),
                            trailing: TextButton(
                              onPressed: () => ref
                                  .read(repositoryProvider)
                                  .stopSkipping(items[i].matchKey),
                              child: const Text('Stop skipping'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
