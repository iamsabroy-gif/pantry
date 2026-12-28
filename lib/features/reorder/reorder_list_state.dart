import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';

/// An item the user added to the Shop list by hand.
class CustomReorderEntry {
  const CustomReorderEntry({
    required this.id,
    required this.name,
    this.packs = 1,
    this.ordered = false,
  });

  final String id;
  final String name;
  final int packs;

  /// Ordered from the store, waiting for the invoice.
  final bool ordered;

  CustomReorderEntry copyWith({int? packs, bool? ordered}) =>
      CustomReorderEntry(
        id: id,
        name: name,
        packs: packs ?? this.packs,
        ordered: ordered ?? this.ordered,
      );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'packs': packs,
    'ordered': ordered,
  };

  static CustomReorderEntry fromJson(Map<String, Object?> j) =>
      CustomReorderEntry(
        id: j['id'] as String,
        name: j['name'] as String,
        packs: (j['packs'] as num?)?.toInt() ?? 1,
        ordered: j['ordered'] as bool? ?? false,
      );
}

/// Edits the user made to the suggested Shop list. Kept outside the screen so
/// the tab badge counts exactly what the list shows, and saved in the database
/// so they survive a restart while an order is on its way.
///
/// Suggested items (out-of-stock staples, recently finished items) are keyed
/// by product id. When one leaves the suggestions (it was restocked, usually
/// by importing the invoice), its edits are forgotten, so it is suggested
/// afresh the next time it runs out.
class ReorderEdits {
  const ReorderEdits({
    this.removedIds = const {},
    this.orderedIds = const {},
    this.packs = const {},
    this.custom = const [],
  });

  /// Suggested items taken off the list (removed or cleared).
  final Set<String> removedIds;

  /// Suggested items ordered from the store, waiting for the invoice.
  final Set<String> orderedIds;

  /// Pack counts the user changed, for suggested items.
  final Map<String, int> packs;

  final List<CustomReorderEntry> custom;

  bool get isEmpty =>
      removedIds.isEmpty &&
      orderedIds.isEmpty &&
      packs.isEmpty &&
      custom.isEmpty;

  ReorderEdits copyWith({
    Set<String>? removedIds,
    Set<String>? orderedIds,
    Map<String, int>? packs,
    List<CustomReorderEntry>? custom,
  }) => ReorderEdits(
    removedIds: removedIds ?? this.removedIds,
    orderedIds: orderedIds ?? this.orderedIds,
    packs: packs ?? this.packs,
    custom: custom ?? this.custom,
  );

  /// Drops edits for suggested items that are no longer suggested.
  ReorderEdits keepOnly(Set<String> suggestedIds) => ReorderEdits(
    removedIds: removedIds.where(suggestedIds.contains).toSet(),
    orderedIds: orderedIds.where(suggestedIds.contains).toSet(),
    packs: {
      for (final e in packs.entries)
        if (suggestedIds.contains(e.key)) e.key: e.value,
    },
    custom: custom,
  );

  bool sameAs(ReorderEdits o) =>
      _sameSet(removedIds, o.removedIds) &&
      _sameSet(orderedIds, o.orderedIds) &&
      packs.length == o.packs.length &&
      packs.entries.every((e) => o.packs[e.key] == e.value) &&
      identical(custom, o.custom);

  static bool _sameSet(Set<String> a, Set<String> b) =>
      a.length == b.length && a.containsAll(b);

  String toJson() => jsonEncode({
    'v': 1,
    'removed': removedIds.toList(),
    'ordered': orderedIds.toList(),
    'packs': packs,
    'custom': [for (final c in custom) c.toJson()],
  });

  static ReorderEdits fromJson(String source) {
    final j = jsonDecode(source) as Map<String, Object?>;
    List<String> strings(Object? v) =>
        (v as List<Object?>? ?? const []).cast<String>();
    return ReorderEdits(
      removedIds: strings(j['removed']).toSet(),
      orderedIds: strings(j['ordered']).toSet(),
      packs: {
        for (final e
            in (j['packs'] as Map<String, Object?>? ?? const {}).entries)
          e.key: (e.value as num).toInt(),
      },
      custom: [
        for (final c in (j['custom'] as List<Object?>? ?? const []))
          CustomReorderEntry.fromJson(c as Map<String, Object?>),
      ],
    );
  }
}

class ReorderEditsNotifier extends Notifier<ReorderEdits> {
  /// Set once the user changes anything, so a slow load never overwrites it.
  bool _edited = false;

  @override
  ReorderEdits build() {
    ref.listen(reorderProvider, (_, next) {
      final ids = next.value?.map((i) => i.product.id).toSet();
      if (ids != null) _prune(ids);
    });
    unawaited(_load());
    return const ReorderEdits();
  }

  Future<void> _load() async {
    String? saved;
    try {
      saved = await ref.read(repositoryProvider).getShopListState();
    } catch (_) {
      return; // No database (some tests): start empty.
    }
    if (_edited || saved == null || !ref.mounted) return;
    try {
      state = ReorderEdits.fromJson(saved);
    } on Object {
      return; // Unreadable: start empty rather than fail.
    }
    final ids = ref
        .read(reorderProvider)
        .value
        ?.map((i) => i.product.id)
        .toSet();
    if (ids != null) _prune(ids);
  }

  void _prune(Set<String> suggestedIds) {
    final kept = state.keepOnly(suggestedIds);
    if (!kept.sameAs(state)) _set(kept);
  }

  void _set(ReorderEdits next) {
    _edited = true;
    state = next;
    final data = next.toJson();
    try {
      unawaited(
        ref
            .read(repositoryProvider)
            .saveShopListState(data)
            .catchError((Object _) {}),
      );
    } catch (_) {
      // No database (some tests): keep the edits in memory only.
    }
  }

  /// Puts back an earlier state, for Undo.
  void restore(ReorderEdits previous) => _set(previous);

  void addCustom(String name) {
    final id = 'custom_${DateTime.now().microsecondsSinceEpoch}';
    _set(
      state.copyWith(
        custom: [
          ...state.custom,
          CustomReorderEntry(id: id, name: name),
        ],
      ),
    );
  }

  void remove(String id, {required bool isCustom}) {
    _set(
      isCustom
          ? state.copyWith(
              custom: state.custom.where((c) => c.id != id).toList(),
            )
          : state.copyWith(
              removedIds: {...state.removedIds, id},
              orderedIds: {...state.orderedIds}..remove(id),
            ),
    );
  }

  void setPacks(String id, int packs, {required bool isCustom}) {
    if (packs < 1) return;
    _set(
      isCustom
          ? state.copyWith(
              custom: [
                for (final c in state.custom)
                  c.id == id ? c.copyWith(packs: packs) : c,
              ],
            )
          : state.copyWith(packs: {...state.packs, id: packs}),
    );
  }

  /// Marks items as ordered: they move to the Ordered section until the
  /// invoice restocks them.
  void markOrdered(Iterable<String> ids) => _setOrdered(ids.toSet(), true);

  /// Moves an item from Ordered back to the list.
  void markNotOrdered(String id) => _setOrdered({id}, false);

  void _setOrdered(Set<String> ids, bool ordered) {
    final custom = [
      for (final c in state.custom)
        ids.contains(c.id) ? c.copyWith(ordered: ordered) : c,
    ];
    final suggested = ids.where((id) => !custom.any((c) => c.id == id));
    _set(
      state.copyWith(
        orderedIds: ordered
            ? {...state.orderedIds, ...suggested}
            : ({...state.orderedIds}..removeAll(suggested)),
        custom: custom,
      ),
    );
  }

  /// Takes the ordered items off the list, for when the order is done.
  /// Suggested ones stay hidden until they are restocked and run out again.
  void clearOrdered() {
    _set(
      state.copyWith(
        removedIds: {...state.removedIds, ...state.orderedIds},
        orderedIds: const {},
        custom: state.custom.where((c) => !c.ordered).toList(),
      ),
    );
  }

  /// Empties the list. [suggestedIds] are the suggested items on it now; they
  /// stay hidden until they are restocked (for example from the invoice) and
  /// come back the next time they run out. Items added by hand are deleted.
  void clearAll(Iterable<String> suggestedIds) {
    _set(ReorderEdits(removedIds: {...state.removedIds, ...suggestedIds}));
  }
}

final reorderEditsProvider =
    NotifierProvider<ReorderEditsNotifier, ReorderEdits>(
      ReorderEditsNotifier.new,
    );

/// Number of entries still to buy on the Shop list (ordered ones excluded).
final reorderCountProvider = Provider<int>((ref) {
  final edits = ref.watch(reorderEditsProvider);
  final suggested = ref.watch(reorderProvider).value ?? const [];
  return suggested
          .where(
            (i) =>
                !edits.removedIds.contains(i.product.id) &&
                !edits.orderedIds.contains(i.product.id),
          )
          .length +
      edits.custom.where((c) => !c.ordered).length;
});
