import 'dart:convert';
import 'dart:io' show gzip;
import 'dart:math' as math;

import 'package:drift/drift.dart';

import '../data/database.dart';
import 'sync_schema.dart';

/// One changed row, as sent to and received from the server.
///
/// `prev` is only set for stock batches that existed before the change: the
/// remaining amount before it. Receivers apply `prev - row.remaining` as an
/// amount used, so two people using the same item at once are both counted.
class SyncItem {
  const SyncItem({
    required this.table,
    required this.id,
    required this.op,
    this.row,
    this.prev,
    required this.ms,
    required this.device,
  });

  factory SyncItem.fromJson(Map<String, dynamic> j) => SyncItem(
    table: j['t'] as String,
    id: j['id'] as String,
    op: j['op'] as String,
    row: (j['row'] as Map?)?.cast<String, dynamic>(),
    prev: (j['prev'] as num?)?.toDouble(),
    ms: (j['ms'] as num).toInt(),
    device: (j['dv'] as String?) ?? '',
  );

  final String table;
  final String id;

  /// 'u' (upsert) or 'd' (delete).
  final String op;
  final Map<String, dynamic>? row;
  final double? prev;
  final int ms;
  final String device;

  Map<String, dynamic> toJson() => {
    't': table,
    'id': id,
    'op': op,
    'row': row,
    'prev': prev,
    'ms': ms,
    'dv': device,
  };
}

/// Local changes ready to push; [ack] removes them once the server has them.
class OutboxBatch {
  OutboxBatch(this.items, this._acks);

  final List<SyncItem> items;
  final List<(String, String, int)> _acks; // table, id, last outbox seq
}

class SyncState {
  const SyncState({
    required this.enabled,
    required this.deviceId,
    this.familyId,
    this.familyJson,
    required this.cursor,
    this.lastSyncAt,
  });

  final bool enabled;
  final String deviceId;
  final String? familyId;
  final String? familyJson;
  final int cursor;
  final DateTime? lastSyncAt;
}

/// The local side of family sharing: the outbox, applying remote changes and
/// the one-time snapshot a new phone starts from.
class SyncStore {
  SyncStore(this._db);

  final AppDatabase _db;
  static const _json = ValueSerializer.defaults();

  // ---- state -------------------------------------------------------------

  Future<SyncState> state() async {
    final r = await _db
        .customSelect('SELECT * FROM sync_state WHERE id = 1')
        .getSingle();
    final last = r.read<int?>('last_sync_ms');
    return SyncState(
      enabled: r.read<int>('enabled') == 1,
      deviceId: r.read<String>('device_id'),
      familyId: r.read<String?>('family_id'),
      familyJson: r.read<String?>('family_json'),
      cursor: r.read<int>('cursor'),
      lastSyncAt: last == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(last),
    );
  }

  Future<void> setCursor(int cursor, {DateTime? syncedAt}) =>
      _db.customStatement(
        'UPDATE sync_state SET cursor = ?, last_sync_ms = ? WHERE id = 1',
        [cursor, (syncedAt ?? DateTime.now()).millisecondsSinceEpoch],
      );

  Future<void> setFamilyJson(String json) => _db.customStatement(
    'UPDATE sync_state SET family_json = ? WHERE id = 1',
    [json],
  );

  /// Starts recording changes for [familyId]. Earlier local data is not sent:
  /// new phones get it from an invite's snapshot.
  Future<void> enable(String familyId, String familyJson, int cursor) =>
      _db.transaction(() async {
        await _clearSyncTables();
        await _db.customStatement(
          'UPDATE sync_state SET enabled = 1, family_id = ?, family_json = ?, '
          'cursor = ?, last_sync_ms = ? WHERE id = 1',
          [familyId, familyJson, cursor, DateTime.now().millisecondsSinceEpoch],
        );
      });

  /// Stops sharing. The pantry on this phone is kept.
  Future<void> disable() => _db.transaction(() async {
    await _clearSyncTables();
    await _db.customStatement(
      'UPDATE sync_state SET enabled = 0, family_id = NULL, '
      'family_json = NULL, cursor = 0, last_sync_ms = NULL WHERE id = 1',
    );
  });

  Future<void> _clearSyncTables() async {
    await _db.customStatement('DELETE FROM sync_outbox');
    await _db.customStatement('DELETE FROM sync_rows');
    await _db.customStatement('DELETE FROM sync_aliases');
  }

  Future<int> pendingCount() async {
    final r = await _db
        .customSelect('SELECT COUNT(*) AS n FROM sync_outbox')
        .getSingle();
    return r.read<int>('n');
  }

  /// Whether this phone has any pantry data (a join would replace it).
  Future<bool> hasLocalData() async {
    final r = await _db
        .customSelect(
          'SELECT (SELECT COUNT(*) FROM products) + (SELECT COUNT(*) FROM orders) AS n',
        )
        .getSingle();
    return r.read<int>('n') > 0;
  }

  // ---- outbox --------------------------------------------------------------

  /// Up to [limit] changed rows, oldest first, each with its current content.
  Future<OutboxBatch> collect({int limit = 500}) => _db.transaction(() async {
    final groups = await _db
        .customSelect(
          '''
      SELECT g.tbl, g.row_id, g.last_seq, f.op AS first_op,
             f.prev_remaining AS first_prev, r.ms, r.device
      FROM (SELECT tbl, row_id, MIN(seq) AS first_seq, MAX(seq) AS last_seq
            FROM sync_outbox GROUP BY tbl, row_id) g
      JOIN sync_outbox f ON f.seq = g.first_seq
      LEFT JOIN sync_rows r ON r.tbl = g.tbl AND r.row_id = g.row_id
      WHERE NOT EXISTS (SELECT 1 FROM sync_aliases a
                        WHERE a.tbl = g.tbl AND a.from_id = g.row_id)
      ORDER BY g.first_seq
      LIMIT ?''',
          variables: [Variable.withInt(limit)],
        )
        .get();

    final st = await state();
    final items = <SyncItem>[];
    final acks = <(String, String, int)>[];
    for (final g in groups) {
      final table = g.read<String>('tbl');
      final id = g.read<String>('row_id');
      final row = await _rowJson(table, id);
      final isNew = g.read<String>('first_op') == 'i';
      items.add(
        SyncItem(
          table: table,
          id: id,
          op: row == null ? 'd' : 'u',
          row: row,
          prev: row == null || isNew ? null : g.read<double?>('first_prev'),
          ms: g.read<int?>('ms') ?? DateTime.now().millisecondsSinceEpoch,
          device: g.read<String?>('device') ?? st.deviceId,
        ),
      );
      acks.add((table, id, g.read<int>('last_seq')));
    }
    // Rows merged away locally never go out.
    await _db.customStatement(
      'DELETE FROM sync_outbox WHERE EXISTS (SELECT 1 FROM sync_aliases a '
      'WHERE a.tbl = sync_outbox.tbl AND a.from_id = sync_outbox.row_id)',
    );
    return OutboxBatch(items, acks);
  });

  /// The server has [batch]: drop it from the outbox. Edits made since stay.
  Future<void> ack(OutboxBatch batch) => _db.transaction(() async {
    for (final (table, id, lastSeq) in batch._acks) {
      await _db.customStatement(
        'DELETE FROM sync_outbox WHERE tbl = ? AND row_id = ? AND seq <= ?',
        [table, id, lastSeq],
      );
    }
  });

  // ---- applying remote changes ------------------------------------------------

  /// Applies other phones' changes in server order. Changes made here meanwhile
  /// (still in the outbox) win when they are newer.
  Future<void> apply(List<SyncItem> items) async {
    if (items.isEmpty) return;
    await _db.transaction(() async {
      await _db.customStatement(
        'UPDATE sync_state SET applying = 1 WHERE id = 1',
      );
      for (final item in items) {
        if (syncedTables.contains(item.table)) await _applyOne(item);
      }
      await _db.customStatement(
        'UPDATE sync_state SET applying = 0 WHERE id = 1',
      );
    });
  }

  Future<void> _applyOne(SyncItem item) async {
    final t = item.table;
    // A row this phone merged or dropped as a duplicate.
    if (await _alias(t, item.id) case (true, _)) return;

    final stamp = await _stamp(t, item.id);
    final newer =
        stamp == null ||
        item.ms > stamp.ms ||
        (item.ms == stamp.ms && item.device.compareTo(stamp.device) > 0);

    if (item.op == 'd') {
      if (!newer) return;
      await _deleteRow(t, item.id);
      await _setStamp(t, item.id, item.ms, item.device, deleted: true);
      return;
    }

    final row = await _remapRefs(t, Map<String, dynamic>.of(item.row!));
    if (row == null) {
      await _setAlias(t, item.id, null); // belongs to a dropped duplicate
      return;
    }

    if (t == 'stock_batches' && item.prev != null) {
      final local = await (_db.select(
        _db.stockBatches,
      )..where((b) => b.id.equals(item.id))).getSingleOrNull();
      final incoming = StockBatch.fromJson(row, serializer: _json);
      if (local != null &&
          local.state == 'active' &&
          incoming.state == 'active' &&
          local.unit == incoming.unit) {
        await _applyUseDelta(local, incoming, item, newer);
        return;
      }
    }

    if (!newer) return;
    if (t == 'products' && !await _resolveProductClash(row)) return;
    if (t == 'orders' && !await _resolveOrderClash(row)) return;
    await _upsertJson(t, row);
    await _setStamp(t, item.id, item.ms, item.device);
  }

  /// "Used 250 g" from another phone: subtract it from what this phone has,
  /// whichever edit is newer. Other fields follow the newer edit.
  Future<void> _applyUseDelta(
    StockBatch local,
    StockBatch incoming,
    SyncItem item,
    bool newer,
  ) async {
    final used = item.prev! - incoming.remaining;
    final remaining = math.max(0.0, local.remaining - used);
    // A local edit not yet pushed must not carry the other phone's use too.
    await _db.customStatement(
      'UPDATE sync_outbox SET prev_remaining = prev_remaining - ? '
      "WHERE tbl = 'stock_batches' AND row_id = ? AND prev_remaining IS NOT NULL",
      [used, item.id],
    );
    if (newer) {
      await _db
          .into(_db.stockBatches)
          .insertOnConflictUpdate(incoming.copyWith(remaining: remaining));
      await _setStamp('stock_batches', item.id, item.ms, item.device);
    } else {
      await (_db.update(_db.stockBatches)..where((b) => b.id.equals(local.id)))
          .write(StockBatchesCompanion(remaining: Value(remaining)));
    }
  }

  /// Points references at merged rows; null if the row hangs off a dropped one.
  Future<Map<String, dynamic>?> _remapRefs(
    String t,
    Map<String, dynamic> row,
  ) async {
    Future<bool> remap(String key, String refTable) async {
      final ref = row[key];
      if (ref is! String) return true;
      final (found, to) = await _alias(refTable, ref);
      if (!found) return true;
      if (to == null) return false;
      row[key] = to;
      return true;
    }

    switch (t) {
      case 'stock_batches':
        if (!await remap('productId', 'products')) return null;
        if (!await remap('orderId', 'orders')) return null;
      case 'consumption_events':
        if (!await remap('productId', 'products')) return null;
        if (!await remap('batchId', 'stock_batches')) return null;
    }
    return row;
  }

  /// Two phones created the same product (same name key or UPC) separately.
  /// Both keep the one with the smaller id, so every phone ends up the same.
  /// Returns whether the incoming row should be written.
  Future<bool> _resolveProductClash(Map<String, dynamic> row) async {
    final incoming = Product.fromJson(row, serializer: _json);
    final clash =
        await (_db.select(_db.products)..where(
              (p) =>
                  p.id.equals(incoming.id).not() &
                  (p.matchKey.equals(incoming.matchKey) |
                      (incoming.upc == null
                          ? const Constant(false)
                          : p.upc.equals(incoming.upc!))),
            ))
            .getSingleOrNull();
    if (clash == null) return true;

    if (clash.id.compareTo(incoming.id) < 0) {
      await _setAlias('products', incoming.id, clash.id);
      return false;
    }
    // The incoming product wins: move this phone's stock and usage onto it.
    await (_db.delete(_db.products)..where((p) => p.id.equals(clash.id))).go();
    await (_db.update(_db.stockBatches)
          ..where((b) => b.productId.equals(clash.id)))
        .write(StockBatchesCompanion(productId: Value(incoming.id)));
    await (_db.update(_db.consumptionEvents)
          ..where((e) => e.productId.equals(clash.id)))
        .write(ConsumptionEventsCompanion(productId: Value(incoming.id)));
    await _setAlias('products', clash.id, incoming.id);
    return true;
  }

  /// The same invoice was imported on two phones. The order with the smaller
  /// id stays; the other is dropped with its stock, so nothing is counted twice.
  Future<bool> _resolveOrderClash(Map<String, dynamic> row) async {
    final incoming = Order.fromJson(row, serializer: _json);
    if (incoming.externalOrderId == null) return true;
    final clash =
        await (_db.select(_db.orders)..where(
              (o) =>
                  o.id.equals(incoming.id).not() &
                  o.externalOrderId.equals(incoming.externalOrderId!),
            ))
            .getSingleOrNull();
    if (clash == null) return true;

    if (clash.id.compareTo(incoming.id) < 0) {
      await _setAlias('orders', incoming.id, null);
      return false;
    }
    await _dropOrder(clash.id);
    return true;
  }

  Future<void> _dropOrder(String orderId) async {
    final batches = await (_db.select(
      _db.stockBatches,
    )..where((b) => b.orderId.equals(orderId))).get();
    for (final b in batches) {
      final events = await (_db.select(
        _db.consumptionEvents,
      )..where((e) => e.batchId.equals(b.id))).get();
      for (final e in events) {
        await _setAlias('consumption_events', e.id, null);
      }
      await (_db.delete(
        _db.consumptionEvents,
      )..where((e) => e.batchId.equals(b.id))).go();
      await _setAlias('stock_batches', b.id, null);
    }
    await (_db.delete(
      _db.stockBatches,
    )..where((b) => b.orderId.equals(orderId))).go();
    await (_db.delete(_db.orders)..where((o) => o.id.equals(orderId))).go();
    await _setAlias('orders', orderId, null);
  }

  // ---- snapshot (for a new phone) ------------------------------------------------

  /// Everything a new phone needs, at [SyncState.cursor]. Call with an empty
  /// outbox, so the snapshot matches what the server has.
  Future<({String data, int cursor})> exportSnapshot() =>
      _db.transaction(() async {
        if (await pendingCount() > 0) {
          throw StateError('Push local changes before taking a snapshot');
        }
        final st = await state();
        List<Map<String, dynamic>> rows(List<DataClass> list) => [
          for (final r in list) r.toJson(serializer: _json),
        ];
        final stamps = await _db.customSelect('SELECT * FROM sync_rows').get();
        final aliases = await _db
            .customSelect('SELECT * FROM sync_aliases')
            .get();
        final payload = {
          'v': 1,
          'orders': rows(await _db.select(_db.orders).get()),
          'products': rows(await _db.select(_db.products).get()),
          'stock_batches': rows(await _db.select(_db.stockBatches).get()),
          'consumption_events': rows(
            await _db.select(_db.consumptionEvents).get(),
          ),
          'stamps': [
            for (final s in stamps)
              [
                s.read<String>('tbl'),
                s.read<String>('row_id'),
                s.read<int>('ms'),
                s.read<String>('device'),
                s.read<int>('deleted'),
              ],
          ],
          'aliases': [
            for (final a in aliases)
              [
                a.read<String>('tbl'),
                a.read<String>('from_id'),
                a.read<String?>('to_id'),
              ],
          ],
        };
        final bytes = gzip.encode(utf8.encode(jsonEncode(payload)));
        return (data: base64Encode(bytes), cursor: st.cursor);
      });

  /// Replaces this phone's pantry with a family snapshot and starts sharing.
  Future<void> importSnapshot(
    String data, {
    required String familyId,
    required String familyJson,
    required int cursor,
  }) async {
    final payload = jsonDecode(
      utf8.decode(gzip.decode(base64Decode(data))),
    ) as Map<String, dynamic>;
    if (payload['v'] != 1) throw const FormatException('Unknown snapshot');
    List<Map<String, dynamic>> rows(String key) =>
        (payload[key] as List).cast<Map<String, dynamic>>();

    await _db.transaction(() async {
      await _db.customStatement(
        'UPDATE sync_state SET enabled = 0 WHERE id = 1',
      );
      await _db.delete(_db.consumptionEvents).go();
      await _db.delete(_db.stockBatches).go();
      await _db.delete(_db.products).go();
      await _db.delete(_db.orders).go();
      await _clearSyncTables();

      await _db.batch((b) {
        b.insertAll(_db.orders, [
          for (final r in rows('orders')) Order.fromJson(r, serializer: _json),
        ]);
        b.insertAll(_db.products, [
          for (final r in rows('products'))
            Product.fromJson(r, serializer: _json),
        ]);
        b.insertAll(_db.stockBatches, [
          for (final r in rows('stock_batches'))
            StockBatch.fromJson(r, serializer: _json),
        ]);
        b.insertAll(_db.consumptionEvents, [
          for (final r in rows('consumption_events'))
            ConsumptionEvent.fromJson(r, serializer: _json),
        ]);
      });
      for (final s in payload['stamps'] as List) {
        await _db.customStatement(
          'INSERT OR REPLACE INTO sync_rows (tbl, row_id, ms, device, deleted) '
          'VALUES (?, ?, ?, ?, ?)',
          s as List,
        );
      }
      for (final a in payload['aliases'] as List) {
        await _db.customStatement(
          'INSERT OR REPLACE INTO sync_aliases (tbl, from_id, to_id) '
          'VALUES (?, ?, ?)',
          a as List,
        );
      }
      await _db.customStatement(
        'UPDATE sync_state SET enabled = 1, family_id = ?, family_json = ?, '
        'cursor = ?, last_sync_ms = ? WHERE id = 1',
        [familyId, familyJson, cursor, DateTime.now().millisecondsSinceEpoch],
      );
    });
  }

  // ---- row helpers --------------------------------------------------------------

  Future<Map<String, dynamic>?> _rowJson(String t, String id) async {
    final DataClass? row = switch (t) {
      'orders' => await (_db.select(
        _db.orders,
      )..where((r) => r.id.equals(id))).getSingleOrNull(),
      'products' => await (_db.select(
        _db.products,
      )..where((r) => r.id.equals(id))).getSingleOrNull(),
      'stock_batches' => await (_db.select(
        _db.stockBatches,
      )..where((r) => r.id.equals(id))).getSingleOrNull(),
      'consumption_events' => await (_db.select(
        _db.consumptionEvents,
      )..where((r) => r.id.equals(id))).getSingleOrNull(),
      _ => null,
    };
    return row?.toJson(serializer: _json);
  }

  Future<void> _upsertJson(String t, Map<String, dynamic> j) async {
    switch (t) {
      case 'orders':
        await _db
            .into(_db.orders)
            .insertOnConflictUpdate(Order.fromJson(j, serializer: _json));
      case 'products':
        await _db
            .into(_db.products)
            .insertOnConflictUpdate(Product.fromJson(j, serializer: _json));
      case 'stock_batches':
        await _db
            .into(_db.stockBatches)
            .insertOnConflictUpdate(StockBatch.fromJson(j, serializer: _json));
      case 'consumption_events':
        await _db
            .into(_db.consumptionEvents)
            .insertOnConflictUpdate(
              ConsumptionEvent.fromJson(j, serializer: _json),
            );
    }
  }

  Future<void> _deleteRow(String t, String id) async {
    switch (t) {
      case 'orders':
        await (_db.delete(_db.orders)..where((r) => r.id.equals(id))).go();
      case 'products':
        await (_db.delete(_db.products)..where((r) => r.id.equals(id))).go();
      case 'stock_batches':
        await (_db.delete(
          _db.stockBatches,
        )..where((r) => r.id.equals(id))).go();
      case 'consumption_events':
        await (_db.delete(
          _db.consumptionEvents,
        )..where((r) => r.id.equals(id))).go();
    }
  }

  Future<({int ms, String device})?> _stamp(String t, String id) async {
    final r = await _db
        .customSelect(
          'SELECT ms, device FROM sync_rows WHERE tbl = ? AND row_id = ?',
          variables: [Variable.withString(t), Variable.withString(id)],
        )
        .getSingleOrNull();
    if (r == null) return null;
    return (ms: r.read<int>('ms'), device: r.read<String>('device'));
  }

  Future<void> _setStamp(
    String t,
    String id,
    int ms,
    String device, {
    bool deleted = false,
  }) => _db.customStatement(
    'INSERT OR REPLACE INTO sync_rows (tbl, row_id, ms, device, deleted) '
    'VALUES (?, ?, ?, ?, ?)',
    [t, id, ms, device, deleted ? 1 : 0],
  );

  /// (found, to): to is null for a dropped row.
  Future<(bool, String?)> _alias(String t, String id) async {
    final r = await _db
        .customSelect(
          'SELECT to_id FROM sync_aliases WHERE tbl = ? AND from_id = ?',
          variables: [Variable.withString(t), Variable.withString(id)],
        )
        .getSingleOrNull();
    return r == null ? (false, null) : (true, r.read<String?>('to_id'));
  }

  Future<void> _setAlias(String t, String from, String? to) =>
      _db.customStatement(
        'INSERT OR REPLACE INTO sync_aliases (tbl, from_id, to_id) VALUES (?, ?, ?)',
        [t, from, to],
      );
}
