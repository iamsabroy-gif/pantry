import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'database.g.dart';

class Orders extends Table {
  TextColumn get id => text()();
  TextColumn get source => text()(); // 'blinkit_invoice' or 'manual'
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

class AppSettings extends Table {
  IntColumn get id => integer().withDefault(const Constant(1))();
  BoolColumn get notificationsEnabled =>
      boolean().withDefault(const Constant(true))();
  IntColumn get reminderHour => integer().withDefault(const Constant(9))();
  IntColumn get reminderMinute => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(tables: [Orders, Products, StockBatches, AppSettings])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? _openConnection());

  AppDatabase.forTesting(super.e);

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.deleteTable('stock_batches');
            await m.deleteTable('orders');
            await m.deleteTable('products');
            await m.createAll();
          }
        },
      );

  static QueryExecutor _openConnection() {
    return driftDatabase(name: 'pantry_db');
  }
}
