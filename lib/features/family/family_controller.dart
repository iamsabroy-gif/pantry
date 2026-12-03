import 'dart:async';

import 'package:drift/drift.dart' show TableUpdateQuery;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/family_api.dart';
import '../../sync/family_sync.dart';
import '../../sync/sync_store.dart';
import '../providers.dart';

final syncStoreProvider = Provider<SyncStore>(
  (ref) => SyncStore(ref.watch(databaseProvider)),
);

/// The server for family sharing; empty while online features are off.
final familyServerUrlProvider = Provider<String>(
  (ref) => ref.watch(onlineEnabledProvider) ? ref.watch(serverUrlProvider) : '',
);

final familyApiProvider = Provider<FamilyApi>((ref) {
  final auth = ref.watch(authServiceProvider);
  return HttpFamilyApi(
    baseUrl: ref.watch(familyServerUrlProvider),
    token: auth.token,
  );
});

final familySyncProvider = Provider<FamilySync>(
  (ref) => FamilySync(
    store: ref.watch(syncStoreProvider),
    api: ref.watch(familyApiProvider),
  ),
);

class FamilyStatus {
  const FamilyStatus({
    this.family,
    this.lastSyncAt,
    this.pending = 0,
    this.syncing = false,
    this.error,
    this.online = true,
  });

  /// False while online features are off: no syncing (sharing is paused).
  final bool online;
  final FamilyInfo? family;
  final DateTime? lastSyncAt;

  /// Local changes not yet on the server.
  final int pending;
  final bool syncing;

  /// The last sync problem, shown on the Family screen.
  final String? error;

  bool get inFamily => family != null;
}

/// Family sharing state, plus automatic syncing while the app is open:
/// at start, on resume (see app.dart), every [interval], and a few seconds
/// after a local edit.
class FamilyController extends AsyncNotifier<FamilyStatus> {
  static const interval = Duration(minutes: 2);
  static const afterEdit = Duration(seconds: 4);

  Timer? _periodic;
  Timer? _debounce;

  FamilySync get _sync => ref.read(familySyncProvider);

  @override
  Future<FamilyStatus> build() async {
    final db = ref.watch(databaseProvider);
    final online = ref.watch(onlineEnabledProvider);
    final sub = db
        .tableUpdates(
          TableUpdateQuery.onAllTables([
            db.orders,
            db.products,
            db.stockBatches,
            db.consumptionEvents,
          ]),
        )
        .listen((_) => _onLocalEdit());
    ref.onDispose(() {
      sub.cancel();
      _periodic?.cancel();
      _debounce?.cancel();
    });

    final status = await _read();
    if (!online) return status;
    _schedule(status.inFamily);
    if (status.inFamily) Future.microtask(() => syncNow(quiet: true));
    return status;
  }

  bool get _online => ref.read(onlineEnabledProvider);

  Future<FamilyStatus> _read({String? error, bool syncing = false}) async {
    final store = ref.read(syncStoreProvider);
    final st = await store.state();
    return FamilyStatus(
      online: _online,
      family: await _sync.currentFamily(),
      lastSyncAt: st.lastSyncAt,
      pending: st.enabled ? await store.pendingCount() : 0,
      syncing: syncing,
      error: error,
    );
  }

  void _schedule(bool inFamily) {
    _periodic?.cancel();
    _periodic = inFamily && _online
        ? Timer.periodic(interval, (_) => syncNow(quiet: true))
        : null;
  }

  void _onLocalEdit() {
    if (state.value?.inFamily != true || !_online) return;
    _debounce?.cancel();
    _debounce = Timer(afterEdit, () async {
      if (await ref.read(syncStoreProvider).pendingCount() > 0) {
        await syncNow(quiet: true);
      }
    });
  }

  Future<void> _refresh({String? error}) async {
    final status = await _read(error: error);
    _schedule(status.inFamily);
    state = AsyncData(status);
  }

  /// Syncs now. With [quiet], problems are only shown on the Family screen.
  Future<void> syncNow({bool quiet = false}) async {
    final current = state.value;
    if (current == null || !current.inFamily || current.syncing || !_online) {
      return;
    }
    state = AsyncData(await _read(syncing: true));
    try {
      await _sync.sync();
      await _refresh();
    } on FamilyFailure catch (e) {
      await _refresh(error: e.message);
      if (!quiet) rethrow;
    }
  }

  Future<void> create() async {
    await _sync.create();
    await _refresh();
  }

  /// A one-time code for one new phone.
  Future<({String code, DateTime expiresAt})> invite() async {
    final invite = await _sync.invite();
    await _refresh();
    return invite;
  }

  Future<void> join(String code) async {
    await _sync.join(code);
    await _refresh();
  }

  Future<void> leave() async {
    await _sync.leave();
    await _refresh();
  }

  Future<void> removeMember(String email) async {
    await _sync.removeMember(email);
    await _refresh();
  }

  /// Whether joining would replace pantry data on this phone.
  Future<bool> hasLocalData() => ref.read(syncStoreProvider).hasLocalData();
}

final familyProvider = AsyncNotifierProvider<FamilyController, FamilyStatus>(
  FamilyController.new,
);
