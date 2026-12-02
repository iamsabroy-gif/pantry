import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';

class CustomReorderEntry {
  CustomReorderEntry({required this.id, required this.name}) : packs = 1;

  final String id;
  final String name;
  int packs;
}

/// Edits the user made to the suggested re-order list. Kept outside the
/// screen so the tab badge counts exactly what the list shows.
class ReorderEdits {
  const ReorderEdits({this.removedIds = const {}, this.custom = const []});

  final Set<String> removedIds;
  final List<CustomReorderEntry> custom;
}

class ReorderEditsNotifier extends Notifier<ReorderEdits> {
  int _counter = 0;

  @override
  ReorderEdits build() {
    // Forget removals once an item leaves the suggestions (e.g. restocked),
    // so it is suggested again the next time it runs out.
    ref.listen(reorderProvider, (_, next) {
      final ids = next.value?.map((i) => i.product.id).toSet();
      if (ids == null) return;
      final kept = state.removedIds.where(ids.contains).toSet();
      if (kept.length != state.removedIds.length) {
        state = ReorderEdits(removedIds: kept, custom: state.custom);
      }
    });
    return const ReorderEdits();
  }

  void addCustom(String name) {
    _counter++;
    state = ReorderEdits(
      removedIds: state.removedIds,
      custom: [
        ...state.custom,
        CustomReorderEntry(id: 'custom_$_counter', name: name),
      ],
    );
  }

  void remove(String id, {required bool isCustom}) {
    state = isCustom
        ? ReorderEdits(
            removedIds: state.removedIds,
            custom: state.custom.where((c) => c.id != id).toList(),
          )
        : ReorderEdits(
            removedIds: {...state.removedIds, id},
            custom: state.custom,
          );
  }
}

final reorderEditsProvider =
    NotifierProvider<ReorderEditsNotifier, ReorderEdits>(
      ReorderEditsNotifier.new,
    );

/// Number of entries the Re-order list shows.
final reorderCountProvider = Provider<int>((ref) {
  final edits = ref.watch(reorderEditsProvider);
  final suggested = ref.watch(reorderProvider).value ?? const [];
  return suggested
          .where((i) => !edits.removedIds.contains(i.product.id))
          .length +
      edits.custom.length;
});
