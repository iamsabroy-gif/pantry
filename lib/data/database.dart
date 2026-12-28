import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../sync/sync_schema.dart';

part 'database.g.dart';

class Orders extends Table {
  TextColumn get id => text()();
  TextColumn get source => text()(); // InvoiceStore.source ('blinkit_invoice', 'instamart_invoice', 'zepto_invoice') or 'manual'
  TextColumn get externalOrderId => text().nullable().unique()();
  TextColumn get invoiceNumbers => text().withDefault(const Constant(''))();
  IntColumn get itemUnits => integer().nullable()();
  IntColumn get totalAmountPaise => integer().nullable()();
  DateTimeColumn get orderedAt => dateTime()();
  DateTimeColumn get importedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class Products extends Table {
  TextColumn get id => text()();
  TextColumn get upc => text().nullable().unique()();
  TextColumn get name => text()();
  TextColumn get matchKey => text().unique()();
  TextColumn get category => text()();
  IntColumn get shelfLifeDays => integer()();
  TextColumn get storage => text()();
  BoolColumn get isStaple => boolean().withDefault(const Constant(false))();
  RealColumn get defaultQty => real()();
  TextColumn get defaultUnit => text()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('StockBatch')
class StockBatches extends Table {
  TextColumn get id => text()();
  TextColumn get productId =>
      text().references(Products, #id, onDelete: KeyAction.cascade)();
  TextColumn get orderId =>
      text().nullable().references(Orders, #id, onDelete: KeyAction.setNull)();
  IntColumn get packs => integer().withDefault(const Constant(1))();
  RealColumn get quantity => real()();
  TextColumn get unit => text()();
  RealColumn get remaining => real()();
  IntColumn get pricePaise => integer().nullable()();
  DateTimeColumn get purchasedAt => dateTime()();
  DateTimeColumn get expiresAt => dateTime()();
  TextColumn get state => text()(); // 'active', 'used', 'wasted'
  DateTimeColumn get closedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// One row per amount taken out of a batch: partial use, finishing it, or
/// throwing it away. Feeds the monthly consumption stats.
@DataClassName('ConsumptionEvent')
class ConsumptionEvents extends Table {
  TextColumn get id => text()();
  TextColumn get productId =>
      text().references(Products, #id, onDelete: KeyAction.cascade)();
  TextColumn get batchId => text().nullable().references(
        StockBatches,
        #id,
        onDelete: KeyAction.setNull,
      )();
  TextColumn get kind => text()(); // 'used' or 'wasted'
  /// In [unit]. Negative when a manual edit raised the remaining amount.
  RealColumn get amount => real()();
  TextColumn get unit => text()();
  /// Share of the batch price this amount represents.
  IntColumn get valuePaise => integer().nullable()();
  DateTimeColumn get occurredAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class AppSettings extends Table {
  IntColumn get id => integer().withDefault(const Constant(1))();
  BoolColumn get notificationsEnabled =>
      boolean().withDefault(const Constant(true))();
  IntColumn get reminderHour => integer().withDefault(const Constant(9))();
  IntColumn get reminderMinute => integer().withDefault(const Constant(0))();
  // feature: shop-on-store
  BoolColumn get shopEnabled => boolean().withDefault(const Constant(true))();
  /// The store the Re-order list shops on: a [GroceryStore] name.
  TextColumn get shopStore =>
      text().withDefault(const Constant('blinkit'))();
  // Unused since the classic layout was removed; kept so no migration is
  // needed.
  BoolColumn get newLayout => boolean().withDefault(const Constant(false))();
  // Online features (sign-in and family sharing). Off: no server calls.
  BoolColumn get onlineEnabled =>
      boolean().withDefault(const Constant(false))();
  /// Server address set in the app; null uses AUTH_BASE_URL from the build.
  TextColumn get serverUrl => text().nullable()();
  /// Ask for sign-in before the app opens (only while online is on).
  BoolColumn get requireSignIn =>
      boolean().withDefault(const Constant(false))();
  /// Accent colour: an [AppColor] name.
  TextColumn get themeColor => text().withDefault(const Constant('green'))();
  /// 'system', 'light' or 'dark'.
  TextColumn get themeMode => text().withDefault(const Constant('system'))();

  @override
  Set<Column> get primaryKey => {id};
}

/// The Shop tab's edits to the suggested list (removed and ordered items,
/// pack counts, items added by hand), as one JSON document. One row (id 1).
/// Kept on this device only: not part of family sync.
class ShopListStates extends Table {
  IntColumn get id => integer().withDefault(const Constant(1))();
  TextColumn get data => text()();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(
  tables: [
    Orders,
    Products,
    StockBatches,
    ConsumptionEvents,
    AppSettings,
    ShopListStates,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? _openConnection());

  AppDatabase.forTesting(super.e);

  @override
  int get schemaVersion => 9;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _installSync();
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.deleteTable('stock_batches');
            await m.deleteTable('orders');
            await m.deleteTable('products');
            await m.createAll();
            return;
          }
          if (from < 3) {
            await m.createTable(consumptionEvents);
            // Batches closed before events were recorded: count the whole
            // batch at its close date (earlier partial use wasn't dated).
            await customStatement('''
              INSERT INTO consumption_events
                (id, product_id, batch_id, kind, amount, unit, value_paise, occurred_at)
              SELECT lower(hex(randomblob(16))), product_id, id, state,
                     quantity, unit, price_paise, closed_at
              FROM stock_batches
              WHERE state IN ('used', 'wasted') AND closed_at IS NOT NULL
            ''');
          }
          if (from < 4) {
            // feature: shop-on-store
            await m.addColumn(appSettings, appSettings.shopEnabled);
            await m.addColumn(appSettings, appSettings.shopStore);
          }
          if (from < 5) {
            await m.addColumn(appSettings, appSettings.newLayout);
          }
          if (from < 6) {
            await _installSync(); // family sharing
          }
          if (from < 7) {
            await m.addColumn(appSettings, appSettings.onlineEnabled);
            await m.addColumn(appSettings, appSettings.serverUrl);
            await m.addColumn(appSettings, appSettings.requireSignIn);
          }
          if (from < 8) {
            await m.addColumn(appSettings, appSettings.themeColor);
            await m.addColumn(appSettings, appSettings.themeMode);
          }
          if (from < 9) {
            await m.createTable(shopListStates);
          }
        },
      );

  Future<void> _installSync() async {
    for (final sql in syncSchemaStatements()) {
      await customStatement(sql);
    }
  }

  static QueryExecutor _openConnection() {
    return driftDatabase(name: 'pantry_db');
  }
}
