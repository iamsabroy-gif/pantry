import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../domain/categories.dart';
import '../domain/monthly_stats.dart';
import '../domain/name_normalizer.dart';
import '../domain/notification_schedule_builder.dart';
import '../domain/status_rules.dart';
import '../domain/units.dart';
import 'database.dart';

class OrderDraftItem {
  const OrderDraftItem({
    this.upc,
    required this.name,
    required this.category,
    required this.shelfLifeDays,
    required this.storage,
    required this.isStaple,
    this.packs = 1,
    required this.packSize,
    required this.unit,
    this.pricePaise,
    this.rememberPackSize = false,
    this.rememberCategory = false,
  });

  final String? upc;
  final String name;
  final String category;
  final int shelfLifeDays;
  final String storage;
  final bool isStaple;
  final int packs;
  final double packSize;
  final String unit;
  final int? pricePaise;
  final bool rememberPackSize;

  /// The category was changed on review: store it (and its shelf life) on
  /// an existing product too.
  final bool rememberCategory;

  double get totalQuantity => packs * packSize;
}

class OrderImportCheck {
  const OrderImportCheck({
    this.existingOrder,
    required this.allAlreadyImported,
    required this.newInvoiceNumbers,
  });

  final Order? existingOrder;
  final bool allAlreadyImported;
  final List<String> newInvoiceNumbers;
}

class OrderBatchItem {
  const OrderBatchItem({required this.batch, required this.product});

  final StockBatch batch;
  final Product product;
}

class ProductWithBatches {
  ProductWithBatches({required this.product, required List<StockBatch> batches})
    : batches = List.unmodifiable(batches);

  final Product product;
  final List<StockBatch> batches;

  List<StockBatch> get activeBatches {
    final active = batches.where((b) => b.state == 'active').toList();
    active.sort((a, b) => a.expiresAt.compareTo(b.expiresAt));
    return active;
  }

  List<StockBatch> get closedBatches {
    final closed = batches.where((b) => b.state != 'active').toList();
    closed.sort(
      (a, b) =>
          (b.closedAt ?? b.purchasedAt).compareTo(a.closedAt ?? a.purchasedAt),
    );
    return closed;
  }

  bool get hasActive => activeBatches.isNotEmpty;

  /// Household goods: never expire.
  bool get neverExpires => isNeverExpiring(product.category);

  DateTime? get earliestExpiry =>
      activeBatches.isNotEmpty ? activeBatches.first.expiresAt : null;

  ExpiryStatus? status({DateTime? now}) {
    final exp = earliestExpiry;
    if (exp == null) return null;
    if (neverExpires) return ExpiryStatus.fresh;
    return StatusRules.computeStatus(exp, product.shelfLifeDays, now: now);
  }

  /// Null when out of stock or when the item never expires.
  int? daysLeft({DateTime? now}) {
    final exp = earliestExpiry;
    if (exp == null || neverExpires) return null;
    return StatusRules.daysLeft(exp, now: now);
  }

  String formattedRemaining() {
    final active = activeBatches;
    if (active.isEmpty) return '0 ${PantryUnits.display(product.defaultUnit)}';

    var defaultTotal = 0.0;
    var hasDefaultConvertible = false;
    final otherTotals = <String, double>{};

    for (final batch in active) {
      final converted = PantryUnits.convert(
        batch.remaining,
        batch.unit,
        product.defaultUnit,
      );
      if (converted != null) {
        defaultTotal += converted;
        hasDefaultConvertible = true;
      } else {
        otherTotals[batch.unit] =
            (otherTotals[batch.unit] ?? 0.0) + batch.remaining;
      }
    }

    final parts = <String>[];
    if (hasDefaultConvertible) {
      parts.add(PantryUnits.formatQuantity(defaultTotal, product.defaultUnit));
    }
    for (final entry in otherTotals.entries) {
      parts.add(PantryUnits.formatQuantity(entry.value, entry.key));
    }
    return parts.join(' + ');
  }

  double totalRemainingInDefaultUnit() {
    var total = 0.0;
    for (final batch in activeBatches) {
      final converted = PantryUnits.convert(
        batch.remaining,
        batch.unit,
        product.defaultUnit,
      );
      if (converted != null) {
        total += converted;
      }
    }
    return total;
  }
}

/// What a stock action changed, so it can be undone.
class StockChange {
  StockChange({List<StockBatch>? before, List<String>? eventIds})
    : before = before ?? [],
      eventIds = eventIds ?? [];

  /// Batch rows as they were before the action.
  final List<StockBatch> before;

  /// Consumption events the action recorded.
  final List<String> eventIds;

  bool get isEmpty => before.isEmpty && eventIds.isEmpty;
}

class PantryRepository {
  PantryRepository(this._db);

  final AppDatabase _db;
  static const _uuid = Uuid();

  Future<Product?> findProductForImport({
    String? upc,
    required String matchKey,
  }) async {
    if (upc != null && upc.trim().isNotEmpty) {
      final byUpc = await (_db.select(
        _db.products,
      )..where((p) => p.upc.equals(upc.trim()))).getSingleOrNull();
      if (byUpc != null) return byUpc;
    }

    return (_db.select(
      _db.products,
    )..where((p) => p.matchKey.equals(matchKey))).getSingleOrNull();
  }

  Future<OrderImportCheck> checkOrderImport(
    String externalOrderId,
    List<String> incomingInvoiceNumbers,
  ) async {
    final existing =
        await (_db.select(_db.orders)
              ..where((o) => o.externalOrderId.equals(externalOrderId)))
            .getSingleOrNull();

    if (existing == null) {
      return OrderImportCheck(
        existingOrder: null,
        allAlreadyImported: false,
        newInvoiceNumbers: incomingInvoiceNumbers,
      );
    }

    final existingSet = existing.invoiceNumbers
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet();

    final newOnes = incomingInvoiceNumbers
        .where((inv) => !existingSet.contains(inv.trim()))
        .toList();

    return OrderImportCheck(
      existingOrder: existing,
      allAlreadyImported: newOnes.isEmpty,
      newInvoiceNumbers: newOnes,
    );
  }

  Future<String> saveImportedOrder({
    required String source,
    required String? externalOrderId,
    required List<String> invoiceNumbers,
    required int? itemUnits,
    required int? totalAmountPaise,
    required DateTime orderedAt,
    required List<OrderDraftItem> items,
    DateTime? importedAt,
    String? appendToOrderId,
  }) async {
    return _db.transaction(() async {
      final now = importedAt ?? DateTime.now();
      late final String orderId;

      if (appendToOrderId != null) {
        orderId = appendToOrderId;
        final existing = await (_db.select(
          _db.orders,
        )..where((o) => o.id.equals(orderId))).getSingle();

        final mergedInv = <String>{
          ...existing.invoiceNumbers
              .split(',')
              .map((s) => s.trim())
              .where((s) => s.isNotEmpty),
          ...invoiceNumbers.map((s) => s.trim()).where((s) => s.isNotEmpty),
        }.join(',');

        final nextUnits = (existing.itemUnits ?? 0) + (itemUnits ?? 0);
        final nextTotal =
            (existing.totalAmountPaise ?? 0) + (totalAmountPaise ?? 0);

        await (_db.update(
          _db.orders,
        )..where((o) => o.id.equals(orderId))).write(
          OrdersCompanion(
            invoiceNumbers: Value(mergedInv),
            itemUnits: Value(nextUnits),
            totalAmountPaise: Value(nextTotal),
          ),
        );
      } else {
        orderId = _uuid.v4();
        await _db
            .into(_db.orders)
            .insert(
              OrdersCompanion.insert(
                id: orderId,
                source: source,
                externalOrderId: Value(externalOrderId),
                invoiceNumbers: Value(invoiceNumbers.join(',')),
                itemUnits: Value(itemUnits),
                totalAmountPaise: Value(totalAmountPaise),
                orderedAt: orderedAt,
                importedAt: now,
              ),
            );
      }

      for (final item in items) {
        final product = await _getOrCreateProduct(item);
        final expiresAt = StatusRules.computeExpiresAt(
          orderedAt,
          product.shelfLifeDays,
        );
        final qty = item.totalQuantity;

        await _db
            .into(_db.stockBatches)
            .insert(
              StockBatchesCompanion.insert(
                id: _uuid.v4(),
                productId: product.id,
                orderId: Value(orderId),
                packs: Value(item.packs),
                quantity: qty,
                unit: item.unit,
                remaining: qty,
                pricePaise: Value(item.pricePaise),
                purchasedAt: orderedAt,
                expiresAt: expiresAt,
                state: 'active',
              ),
            );
      }

      return orderId;
    });
  }

  Future<String> addManualItem({
    required OrderDraftItem item,
    DateTime? purchasedAt,
    DateTime? expiresAtOverride,
  }) async {
    return _db.transaction(() async {
      final now = purchasedAt ?? DateTime.now();
      final product = await _getOrCreateProduct(item);
      final expiresAt = expiresAtOverride != null
          ? StatusRules.localMidnight(expiresAtOverride)
          : StatusRules.computeExpiresAt(now, product.shelfLifeDays);
      final qty = item.totalQuantity;

      final batchId = _uuid.v4();
      await _db
          .into(_db.stockBatches)
          .insert(
            StockBatchesCompanion.insert(
              id: batchId,
              productId: product.id,
              orderId: const Value(null),
              packs: Value(item.packs),
              quantity: qty,
              unit: item.unit,
              remaining: qty,
              pricePaise: Value(item.pricePaise),
              purchasedAt: now,
              expiresAt: expiresAt,
              state: 'active',
            ),
          );
      return batchId;
    });
  }

  Future<Product> _getOrCreateProduct(OrderDraftItem item) async {
    final normalized = NameNormalizer.normalize(item.name);
    final upc = item.upc?.trim();
    final existing = await findProductForImport(
      upc: upc,
      matchKey: normalized.matchKey,
    );

    if (existing != null) {
      final needsUpc =
          upc != null &&
          upc.isNotEmpty &&
          (existing.upc == null || existing.upc!.isEmpty);
      final needsNameUpdate =
          upc != null &&
          upc.isNotEmpty &&
          normalized.displayName != existing.name;
      final needsPackUpdate = item.rememberPackSize;
      final needsCategoryUpdate =
          item.rememberCategory && item.category != existing.category;

      if (needsUpc ||
          needsNameUpdate ||
          needsPackUpdate ||
          needsCategoryUpdate) {
        await (_db.update(
          _db.products,
        )..where((p) => p.id.equals(existing.id))).write(
          ProductsCompanion(
            upc: needsUpc ? Value(upc) : const Value.absent(),
            name: needsNameUpdate
                ? Value(normalized.displayName)
                : const Value.absent(),
            defaultQty: needsPackUpdate
                ? Value(item.packSize)
                : const Value.absent(),
            defaultUnit: needsPackUpdate
                ? Value(item.unit)
                : const Value.absent(),
            category: needsCategoryUpdate
                ? Value(item.category)
                : const Value.absent(),
            shelfLifeDays: needsCategoryUpdate
                ? Value(
                    shelfLifeForCategoryChange(
                      existing.category,
                      item.category,
                      existing.shelfLifeDays,
                    ),
                  )
                : const Value.absent(),
          ),
        );
        return (_db.select(
          _db.products,
        )..where((p) => p.id.equals(existing.id))).getSingle();
      }
      return existing;
    }

    final id = _uuid.v4();
    await _db
        .into(_db.products)
        .insert(
          ProductsCompanion.insert(
            id: id,
            upc: Value(upc != null && upc.isNotEmpty ? upc : null),
            name: normalized.displayName,
            matchKey: normalized.matchKey,
            category: item.category,
            shelfLifeDays: item.shelfLifeDays,
            storage: item.storage,
            isStaple: Value(item.isStaple),
            defaultQty: item.packSize,
            defaultUnit: item.unit,
          ),
        );
    return (_db.select(
      _db.products,
    )..where((p) => p.id.equals(id))).getSingle();
  }

  Future<StockChange> consumeProductFifo(
    String productId,
    double amount,
    String amountUnit, {
    DateTime? now,
  }) async {
    final change = StockChange();
    if (amount <= 0) return change;
    final closeTime = now ?? DateTime.now();

    await _db.transaction(() async {
      final active =
          await (_db.select(_db.stockBatches)
                ..where(
                  (b) =>
                      b.productId.equals(productId) & b.state.equals('active'),
                )
                ..orderBy([(b) => OrderingTerm.asc(b.expiresAt)]))
              .get();

      var remainingToConsume = amount;

      for (final batch in active) {
        if (remainingToConsume <= 1e-6) break;

        final converted = PantryUnits.convert(
          remainingToConsume,
          amountUnit,
          batch.unit,
        );
        if (converted == null) continue;

        if (converted >= batch.remaining - 1e-6) {
          final consumedInAmountUnit = PantryUnits.convert(
            batch.remaining,
            batch.unit,
            amountUnit,
          )!;
          remainingToConsume -= consumedInAmountUnit;
          change.before.add(batch);
          await _logConsumption(
            batch,
            'used',
            batch.remaining,
            closeTime,
            change: change,
          );
          await (_db.update(
            _db.stockBatches,
          )..where((b) => b.id.equals(batch.id))).write(
            StockBatchesCompanion(
              remaining: const Value(0),
              state: const Value('used'),
              closedAt: Value(closeTime),
            ),
          );
        } else {
          final nextRemaining = batch.remaining - converted;
          remainingToConsume = 0;
          change.before.add(batch);
          await _logConsumption(
            batch,
            'used',
            converted,
            closeTime,
            change: change,
          );
          await (_db.update(_db.stockBatches)
                ..where((b) => b.id.equals(batch.id)))
              .write(StockBatchesCompanion(remaining: Value(nextRemaining)));
        }
      }
    });
    return change;
  }

  Future<StockChange> closeAllActiveBatches(
    String productId,
    String state, {
    DateTime? now,
  }) async {
    final closeTime = now ?? DateTime.now();
    final change = StockChange();
    await _db.transaction(() async {
      final active =
          await (_db.select(_db.stockBatches)..where(
                (b) => b.productId.equals(productId) & b.state.equals('active'),
              ))
              .get();
      change.before.addAll(active);
      for (final batch in active) {
        await _logConsumption(
          batch,
          state,
          batch.remaining,
          closeTime,
          change: change,
        );
      }
      await (_db.update(_db.stockBatches)..where(
            (b) => b.productId.equals(productId) & b.state.equals('active'),
          ))
          .write(
            StockBatchesCompanion(
              remaining: const Value(0),
              state: Value(state),
              closedAt: Value(closeTime),
            ),
          );
    });
    return change;
  }

  Future<StockChange> closeBatch(
    String batchId,
    String state, {
    DateTime? now,
  }) async {
    final closeTime = now ?? DateTime.now();
    final change = StockChange();
    await _db.transaction(() async {
      final batch = await (_db.select(
        _db.stockBatches,
      )..where((b) => b.id.equals(batchId))).getSingleOrNull();
      if (batch != null) change.before.add(batch);
      if (batch != null && batch.state == 'active') {
        await _logConsumption(
          batch,
          state,
          batch.remaining,
          closeTime,
          change: change,
        );
      }
      await (_db.update(
        _db.stockBatches,
      )..where((b) => b.id.equals(batchId))).write(
        StockBatchesCompanion(
          remaining: const Value(0),
          state: Value(state),
          closedAt: Value(closeTime),
        ),
      );
    });
    return change;
  }

  /// Restores the batches and drops the usage recorded by [change].
  Future<void> undo(StockChange change) async {
    if (change.isEmpty) return;
    await _db.transaction(() async {
      if (change.eventIds.isNotEmpty) {
        await (_db.delete(
          _db.consumptionEvents,
        )..where((e) => e.id.isIn(change.eventIds))).go();
      }
      for (final batch in change.before) {
        await _db.update(_db.stockBatches).replace(batch);
      }
    });
  }

  /// Records [amount] (in the batch's unit) taken out of [batch].
  Future<void> _logConsumption(
    StockBatch batch,
    String kind,
    double amount,
    DateTime at, {
    StockChange? change,
  }) async {
    if (amount.abs() <= 1e-9) return;
    final price = batch.pricePaise;
    final value = price != null && batch.quantity > 0
        ? (price * amount / batch.quantity).round()
        : null;
    final id = _uuid.v4();
    change?.eventIds.add(id);
    await _db
        .into(_db.consumptionEvents)
        .insert(
          ConsumptionEventsCompanion.insert(
            id: id,
            productId: batch.productId,
            batchId: Value(batch.id),
            kind: kind,
            amount: amount,
            unit: batch.unit,
            valuePaise: Value(value),
            occurredAt: at,
          ),
        );
  }

  Future<StockChange> updateBatch(
    String batchId, {
    double? remaining,
    String? unit,
    DateTime? expiresAt,
    DateTime? now,
  }) async {
    final change = StockChange();
    await _db.transaction(() async {
      final batch = await (_db.select(
        _db.stockBatches,
      )..where((b) => b.id.equals(batchId))).getSingleOrNull();
      if (batch != null) change.before.add(batch);
      if (remaining != null) {
        // A lower remaining amount means some was used; a higher one is a
        // correction and is recorded as a negative use.
        if (batch != null &&
            batch.state == 'active' &&
            (unit == null || unit == batch.unit)) {
          await _logConsumption(
            batch,
            'used',
            batch.remaining - remaining,
            now ?? DateTime.now(),
            change: change,
          );
        }
      }
      await (_db.update(
        _db.stockBatches,
      )..where((b) => b.id.equals(batchId))).write(
        StockBatchesCompanion(
          remaining: remaining != null
              ? Value(remaining)
              : const Value.absent(),
          unit: unit != null ? Value(unit) : const Value.absent(),
          expiresAt: expiresAt != null
              ? Value(StatusRules.localMidnight(expiresAt))
              : const Value.absent(),
        ),
      );
    });
    return change;
  }

  Future<void> updateProduct(
    String productId, {
    int? shelfLifeDays,
    bool? isStaple,
    double? defaultQty,
    String? defaultUnit,
    String? category,
    String? storage,
  }) async {
    await (_db.update(
      _db.products,
    )..where((p) => p.id.equals(productId))).write(
      ProductsCompanion(
        shelfLifeDays: shelfLifeDays != null
            ? Value(shelfLifeDays)
            : const Value.absent(),
        isStaple: isStaple != null ? Value(isStaple) : const Value.absent(),
        defaultQty: defaultQty != null
            ? Value(defaultQty)
            : const Value.absent(),
        defaultUnit: defaultUnit != null
            ? Value(defaultUnit)
            : const Value.absent(),
        category: category != null ? Value(category) : const Value.absent(),
        storage: storage != null ? Value(storage) : const Value.absent(),
      ),
    );
  }

  Future<void> deleteOrder(String orderId) async {
    await _db.transaction(() async {
      final batchIds = _db.selectOnly(_db.stockBatches)
        ..addColumns([_db.stockBatches.id])
        ..where(_db.stockBatches.orderId.equals(orderId));
      await (_db.delete(
        _db.consumptionEvents,
      )..where((e) => e.batchId.isInQuery(batchIds))).go();
      await (_db.delete(
        _db.stockBatches,
      )..where((b) => b.orderId.equals(orderId))).go();
      await (_db.delete(_db.orders)..where((o) => o.id.equals(orderId))).go();
    });
  }

  Stream<List<ProductWithBatches>> watchInventory() {
    final query = _db.select(_db.products).join([
      leftOuterJoin(
        _db.stockBatches,
        _db.stockBatches.productId.equalsExp(_db.products.id),
      ),
    ]);

    return query.watch().map((rows) {
      final grouped = <String, ({Product product, List<StockBatch> batches})>{};
      for (final row in rows) {
        final product = row.readTable(_db.products);
        final batch = row.readTableOrNull(_db.stockBatches);
        final entry = grouped.putIfAbsent(
          product.id,
          () => (product: product, batches: <StockBatch>[]),
        );
        if (batch != null) {
          entry.batches.add(batch);
        }
      }
      return grouped.values
          .map(
            (e) => ProductWithBatches(product: e.product, batches: e.batches),
          )
          .toList();
    });
  }

  Stream<ProductWithBatches?> watchProduct(String productId) {
    final query =
        (_db.select(_db.products)..where((p) => p.id.equals(productId))).join([
          leftOuterJoin(
            _db.stockBatches,
            _db.stockBatches.productId.equalsExp(_db.products.id),
          ),
        ]);

    return query.watch().map((rows) {
      if (rows.isEmpty) return null;
      final product = rows.first.readTable(_db.products);
      final batches = rows
          .map((r) => r.readTableOrNull(_db.stockBatches))
          .whereType<StockBatch>()
          .toList();
      return ProductWithBatches(product: product, batches: batches);
    });
  }

  /// Spending and consumption for the month containing [month].
  Future<MonthlyReport> getMonthlyReport(DateTime month) async {
    final start = MonthlyStats.monthStart(month);
    final end = MonthlyStats.nextMonth(start);

    final products = await _db.select(_db.products).get();
    final batches = await _db.select(_db.stockBatches).get();
    final events =
        await (_db.select(_db.consumptionEvents)..where(
              (e) =>
                  e.occurredAt.isBiggerOrEqualValue(start) &
                  e.occurredAt.isSmallerThanValue(end),
            ))
            .get();
    final orders =
        await (_db.select(_db.orders)..where(
              (o) =>
                  o.orderedAt.isBiggerOrEqualValue(start) &
                  o.orderedAt.isSmallerThanValue(end),
            ))
            .get();

    return MonthlyStats.compute(
      month: start,
      products: [
        for (final p in products)
          StatsProduct(
            id: p.id,
            name: p.name,
            category: p.category,
            defaultUnit: p.defaultUnit,
          ),
      ],
      batches: [
        for (final b in batches)
          StatsBatch(
            productId: b.productId,
            quantity: b.quantity,
            remaining: b.remaining,
            unit: b.unit,
            pricePaise: b.pricePaise,
            purchasedAt: b.purchasedAt,
            isActive: b.state == 'active',
          ),
      ],
      events: [
        for (final e in events)
          StatsEvent(
            productId: e.productId,
            kind: e.kind,
            amount: e.amount,
            unit: e.unit,
            valuePaise: e.valuePaise,
            occurredAt: e.occurredAt,
          ),
      ],
      orders: [
        for (final o in orders)
          StatsOrder(orderedAt: o.orderedAt, totalPaise: o.totalAmountPaise),
      ],
    );
  }

  /// [getMonthlyReport], re-run whenever stock, orders or usage change.
  Stream<MonthlyReport> watchMonthlyReport(DateTime month) async* {
    yield await getMonthlyReport(month);
    await for (final _ in _db.tableUpdates(
      TableUpdateQuery.onAllTables([
        _db.products,
        _db.stockBatches,
        _db.consumptionEvents,
        _db.orders,
      ]),
    )) {
      yield await getMonthlyReport(month);
    }
  }

  Stream<List<Order>> watchOrders() {
    return (_db.select(
      _db.orders,
    )..orderBy([(o) => OrderingTerm.desc(o.orderedAt)])).watch();
  }

  Stream<List<OrderBatchItem>> watchOrderItems(String orderId) {
    final query =
        (_db.select(
          _db.stockBatches,
        )..where((b) => b.orderId.equals(orderId))).join([
          innerJoin(
            _db.products,
            _db.products.id.equalsExp(_db.stockBatches.productId),
          ),
        ]);

    return query.watch().map(
      (rows) => rows
          .map(
            (r) => OrderBatchItem(
              batch: r.readTable(_db.stockBatches),
              product: r.readTable(_db.products),
            ),
          )
          .toList(),
    );
  }

  Stream<List<ProductWithBatches>> watchReorderItems({DateTime? now}) {
    return watchInventory().map((all) {
      final cutoff = (now ?? DateTime.now()).subtract(const Duration(days: 14));
      return all.where((item) {
        if (item.hasActive) return false;
        if (item.product.isStaple) return true;
        return item.closedBatches.any(
          (b) => (b.closedAt ?? b.purchasedAt).isAfter(cutoff),
        );
      }).toList()..sort((a, b) => a.product.name.compareTo(b.product.name));
    });
  }

  Future<List<ReminderBatchInput>> getActiveBatchesForReminders() async {
    final query =
        (_db.select(
          _db.stockBatches,
        )..where((b) => b.state.equals('active'))).join([
          innerJoin(
            _db.products,
            _db.products.id.equalsExp(_db.stockBatches.productId),
          ),
        ]);

    final rows = await query.get();
    return [
      for (final row in rows)
        if (!isNeverExpiring(row.readTable(_db.products).category))
          ReminderBatchInput(
            productName: row.readTable(_db.products).name,
            expiresAt: row.readTable(_db.stockBatches).expiresAt,
            shelfLifeDays: row.readTable(_db.products).shelfLifeDays,
          ),
    ];
  }

  /// Items the user chose to always skip on import, newest first.
  Stream<List<SkippedItem>> watchSkippedItems() {
    return (_db.select(
      _db.skippedItems,
    )..orderBy([(s) => OrderingTerm.desc(s.skippedAt)])).watch();
  }

  Future<Set<String>> skippedMatchKeys() async {
    final rows = await _db.select(_db.skippedItems).get();
    return {for (final r in rows) r.matchKey};
  }

  /// Skips [name] on every future import.
  Future<void> skipOnImport(String name) async {
    final norm = NameNormalizer.normalize(name);
    if (norm.matchKey.isEmpty) return;
    await _db
        .into(_db.skippedItems)
        .insertOnConflictUpdate(
          SkippedItemsCompanion.insert(
            matchKey: norm.matchKey,
            name: norm.displayName,
            skippedAt: DateTime.now(),
          ),
        );
  }

  Future<void> stopSkipping(String matchKey) async {
    await (_db.delete(
      _db.skippedItems,
    )..where((s) => s.matchKey.equals(matchKey))).go();
  }

  Future<AppSetting> getSettings() async {
    final existing = await (_db.select(
      _db.appSettings,
    )..where((s) => s.id.equals(1))).getSingleOrNull();
    if (existing != null) return existing;

    await _db
        .into(_db.appSettings)
        .insert(AppSettingsCompanion.insert(id: const Value(1)));
    return (_db.select(
      _db.appSettings,
    )..where((s) => s.id.equals(1))).getSingle();
  }

  Stream<AppSetting> watchSettings() {
    return (_db.select(_db.appSettings)..where((s) => s.id.equals(1)))
        .watchSingleOrNull()
        .asyncMap((s) async => s ?? await getSettings());
  }

  Future<void> updateSettings({
    bool? notificationsEnabled,
    int? reminderHour,
    int? reminderMinute,
    bool? shopEnabled, // feature: shop-on-store
    String? shopStore, // feature: shop-on-store
    bool? onlineEnabled,
    String? serverUrl,
    bool clearServerUrl = false,
    bool? requireSignIn,
  }) async {
    await getSettings();
    await (_db.update(_db.appSettings)..where((s) => s.id.equals(1))).write(
      AppSettingsCompanion(
        notificationsEnabled: notificationsEnabled != null
            ? Value(notificationsEnabled)
            : const Value.absent(),
        reminderHour: reminderHour != null
            ? Value(reminderHour)
            : const Value.absent(),
        reminderMinute: reminderMinute != null
            ? Value(reminderMinute)
            : const Value.absent(),
        shopEnabled: shopEnabled != null
            ? Value(shopEnabled)
            : const Value.absent(),
        shopStore: shopStore != null ? Value(shopStore) : const Value.absent(),
        onlineEnabled: onlineEnabled != null
            ? Value(onlineEnabled)
            : const Value.absent(),
        serverUrl: clearServerUrl
            ? const Value(null)
            : serverUrl != null
            ? Value(serverUrl)
            : const Value.absent(),
        requireSignIn: requireSignIn != null
            ? Value(requireSignIn)
            : const Value.absent(),
      ),
    );
  }
}
