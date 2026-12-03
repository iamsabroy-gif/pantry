import 'dart:async';
import 'dart:convert';

import '../services/family_api.dart';
import 'sync_store.dart';

class FamilyInfo {
  const FamilyInfo({
    required this.id,
    required this.owner,
    required this.members,
    required this.isOwner,
  });

  factory FamilyInfo.fromJson(Map<String, dynamic> j) => FamilyInfo(
    id: j['id'] as String,
    owner: j['owner'] as String,
    members: (j['members'] as List).cast<String>(),
    isOwner: j['isOwner'] as bool? ?? false,
  );

  final String id;
  final String owner;
  final List<String> members;
  final bool isOwner;

  Map<String, dynamic> toJson() => {
    'id': id,
    'owner': owner,
    'members': members,
    'isOwner': isOwner,
  };
}

/// Family sharing on this phone: creates, joins and leaves a family, and
/// trades changes with the server. Calls run one at a time.
class FamilySync {
  FamilySync({required this.store, required this.api});

  final SyncStore store;
  final FamilyApi api;

  /// Most rounds per sync; each pushes up to 500 rows and pulls 50 change sets.
  static const maxRounds = 20;

  Future<void> _last = Future.value();

  Future<T> _locked<T>(Future<T> Function() task) {
    final run = _last.then((_) => task());
    _last = run.then((_) {}, onError: (_) {});
    return run;
  }

  Future<FamilyInfo?> currentFamily() async {
    final st = await store.state();
    if (!st.enabled || st.familyJson == null) return null;
    return FamilyInfo.fromJson(
      jsonDecode(st.familyJson!) as Map<String, dynamic>,
    );
  }

  /// Starts a family with this phone's pantry as its pantry.
  Future<FamilyInfo> create() => _locked(() async {
    final st = await store.state();
    final res = await api.call('create', {'deviceId': st.deviceId});
    final family = FamilyInfo.fromJson(res['family'] as Map<String, dynamic>);
    await store.enable(family.id, jsonEncode(family), 0);
    return family;
  });

  /// An invite code for one new phone. It carries a snapshot of the pantry,
  /// which the server deletes when the code is used or expires (7 days).
  Future<({String code, DateTime expiresAt})> invite() => _locked(() async {
    for (var attempt = 0; attempt < 3; attempt++) {
      await _sync();
      if (await store.pendingCount() > 0) continue; // edited meanwhile
      final st = await store.state();
      final snap = await store.exportSnapshot();
      final res = await api.call('invite', {
        'deviceId': st.deviceId,
        'snapshot': snap.data,
        'baseSeq': snap.cursor,
      });
      return (
        code: res['code'] as String,
        expiresAt: DateTime.parse(res['expiresAt'] as String),
      );
    }
    throw const FamilyFailure('busy');
  });

  /// Joins with [code]. This phone's pantry is replaced by the family's.
  Future<FamilyInfo> join(String code) => _locked(() async {
    final st = await store.state();
    final res = await api.call('join', {'code': code, 'deviceId': st.deviceId});
    final family = FamilyInfo.fromJson(res['family'] as Map<String, dynamic>);
    await store.importSnapshot(
      res['snapshot'] as String,
      familyId: family.id,
      familyJson: jsonEncode(family),
      cursor: (res['cursor'] as num).toInt(),
    );
    try {
      await _sync(); // changes made since the invite
    } on FamilyFailure catch (e) {
      if (e.code != 'offline') rethrow;
    }
    return family;
  });

  /// Leaves the family. The pantry stays on this phone.
  Future<void> leave() => _locked(() async {
    final st = await store.state();
    if (st.enabled) {
      await _sync().catchError((Object _) {}); // send last edits if possible
      await api.call('leave', {'deviceId': st.deviceId});
    }
    await store.disable();
  });

  /// Owner only.
  Future<FamilyInfo> removeMember(String email) => _locked(() async {
    final res = await api.call('remove', {'email': email});
    final family = FamilyInfo.fromJson(res['family'] as Map<String, dynamic>);
    await store.setFamilyJson(jsonEncode(family));
    return family;
  });

  /// Pushes this phone's changes and applies everyone else's. Does nothing
  /// outside a family.
  Future<void> sync() => _locked(_sync);

  Future<void> _sync() async {
    var st = await store.state();
    if (!st.enabled) return;
    var acked = st.cursor; // what the server was last told this phone has
    try {
      for (var round = 0; round < maxRounds; round++) {
        final batch = await store.collect();
        acked = st.cursor;
        final res = await api.call('sync', {
          'deviceId': st.deviceId,
          'cursor': st.cursor,
          'push': [for (final i in batch.items) i.toJson()],
        });
        await store.ack(batch);
        for (final set
            in (res['changes'] as List).cast<Map<String, dynamic>>()) {
          await store.apply([
            for (final i in (set['items'] as List).cast<Map<String, dynamic>>())
              SyncItem.fromJson(i),
          ]);
        }
        await store.setCursor((res['upTo'] as num).toInt());
        if (res['family'] is Map<String, dynamic>) {
          await store.setFamilyJson(jsonEncode(res['family']));
        }
        st = await store.state();
        final more =
            res['more'] == true ||
            batch.items.length >= 500 ||
            await store.pendingCount() > 0;
        if (!more) break;
      }
      // Tell the server what was applied, so it can delete what all phones have.
      if (st.cursor != acked) {
        await api.call('sync', {
          'deviceId': st.deviceId,
          'cursor': st.cursor,
          'push': const [],
        });
      }
    } on FamilyFailure catch (e) {
      if (e.code == 'not_in_family' || e.code == 'resync_needed') {
        await store.disable();
      }
      rethrow;
    }
  }
}
