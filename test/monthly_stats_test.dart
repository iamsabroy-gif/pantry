import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:testapp/data/database.dart';
import 'package:testapp/data/pantry_repository.dart';
import 'package:testapp/domain/monthly_stats.dart';

OrderDraftItem _item(
  String name, {
  String category = 'dairy',
  int packs = 1,
  double packSize = 1,
  String unit = 'l',
  int? pricePaise,
}) => OrderDraftItem(
  name: name,
  category: category,
  shelfLifeDays: 30,
  storage: 'fridge',
  isStaple: false,
  packs: packs,
  packSize: packSize,
  unit: unit,
  pricePaise: pricePaise,
);

void main() {
  late AppDatabase db;
  late PantryRepository repo;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = PantryRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<String> productId(String name) async => (await (db.select(
    db.products,
  )..where((p) => p.name.equals(name))).getSingle()).id;

  test('monthly report: spend, partial use, waste and statuses', () async {
    final nov = DateTime(2026, 11, 5);
    final dec = DateTime(2026, 12, 3);

    // November: one order, used in December.
    await repo.saveImportedOrder(
      source: 'blinkit_invoice',
      externalOrderId: 'A',
      invoiceNumbers: const ['I1'],
      itemUnits: 1,
      totalAmountPaise: 10000,
      orderedAt: nov,
      items: [_item('Milk', pricePaise: 10000)],
    );

    // December order with delivery charges in the total.
    await repo.saveImportedOrder(
      source: 'blinkit_invoice',
      externalOrderId: 'B',
      invoiceNumbers: const ['I2'],
      itemUnits: 3,
      totalAmountPaise: 52000,
      orderedAt: dec,
      items: [
        _item(
          'Rice',
          category: 'staples',
          packSize: 2,
          unit: 'kg',
          pricePaise: 20000,
        ),
        _item('Paneer', packSize: 200, unit: 'g', pricePaise: 10000),
        _item('Bread', category: 'bakery', unit: 'pack', pricePaise: 5000),
        _item('Curd', packSize: 400, unit: 'g', pricePaise: 6000),
      ],
    );

    final milk = await productId('Milk');
    final rice = await productId('Rice');
    final paneer = await productId('Paneer');

    // Milk (Nov batch): used 0.5 L, then the rest thrown away in December.
    await repo.consumeProductFifo(milk, 500, 'ml', now: DateTime(2026, 12, 4));
    await repo.closeAllActiveBatches(
      milk,
      'wasted',
      now: DateTime(2026, 12, 6),
    );
    // Rice: 500 g used, still in stock.
    await repo.consumeProductFifo(rice, 0.5, 'kg', now: DateTime(2026, 12, 7));
    // Paneer: finished via "remaining" edit to 50 g, then marked used.
    final paneerBatch = await (db.select(
      db.stockBatches,
    )..where((b) => b.productId.equals(paneer))).getSingle();
    await repo.updateBatch(
      paneerBatch.id,
      remaining: 50,
      now: DateTime(2026, 12, 8),
    );
    await repo.closeBatch(paneerBatch.id, 'used', now: DateTime(2026, 12, 9));

    final report = await repo.getMonthlyReport(DateTime(2026, 12, 20));

    expect(report.month, DateTime(2026, 12));
    expect(report.itemSpendPaise, 41000);
    expect(report.ordersPaidPaise, 52000);
    expect(report.orderCount, 1);
    expect(report.previousItemSpendPaise, 10000);
    expect(report.spendChange, closeTo(3.1, 1e-9));
    // Used: milk ₹50 + rice ₹50 + paneer (₹75 + ₹25).
    expect(report.usedPaise, 5000 + 5000 + 7500 + 2500);
    expect(report.wastedPaise, 5000);

    final byName = {for (final i in report.items) i.name: i};
    expect(byName.keys, containsAll(['Milk', 'Rice', 'Paneer', 'Bread']));

    final m = byName['Milk']!;
    expect(m.boughtPaise, 0); // bought in November
    expect(m.usedQty, closeTo(0.5, 1e-9));
    expect(m.wastedQty, closeTo(0.5, 1e-9));
    expect(m.status, ConsumptionStatus.wasted);

    final r = byName['Rice']!;
    expect(r.boughtQty, 2);
    expect(r.usedQty, closeTo(0.5, 1e-9));
    expect(r.remainingNow, closeTo(1.5, 1e-9));
    expect(r.status, ConsumptionStatus.inUse);

    final p = byName['Paneer']!;
    expect(p.usedQty, closeTo(200, 1e-9));
    expect(p.status, ConsumptionStatus.finished);

    expect(byName['Bread']!.status, ConsumptionStatus.unused);

    expect(report.categories.first.category, 'staples');
    expect(report.categories.map((c) => c.category), [
      'staples',
      'dairy',
      'bakery',
    ]);

    // November only sees the milk purchase, no usage.
    final novReport = await repo.getMonthlyReport(nov);
    expect(novReport.itemSpendPaise, 10000);
    expect(novReport.usedPaise, 0);
    expect(novReport.items.single.status, ConsumptionStatus.unused);
  });

  test('raising remaining is recorded as a negative use', () async {
    final t = DateTime(2026, 12, 1);
    await repo.addManualItem(
      item: _item('Oil', packSize: 1, unit: 'l', pricePaise: 20000),
      purchasedAt: t,
    );
    final batch = await db.select(db.stockBatches).getSingle();
    await repo.updateBatch(batch.id, remaining: 0.4, now: t);
    await repo.updateBatch(batch.id, remaining: 0.5, now: t);

    final report = await repo.getMonthlyReport(t);
    expect(report.items.single.usedQty, closeTo(0.5, 1e-9));
    expect(report.usedPaise, 10000);
  });

  test('deleting an order removes its usage', () async {
    final t = DateTime(2026, 12, 2);
    final orderId = await repo.saveImportedOrder(
      source: 'blinkit_invoice',
      externalOrderId: 'X',
      invoiceNumbers: const ['I'],
      itemUnits: 1,
      totalAmountPaise: 1000,
      orderedAt: t,
      items: [_item('Eggs', unit: 'pc', packSize: 6, pricePaise: 6000)],
    );
    await repo.consumeProductFifo(await productId('Eggs'), 2, 'pc', now: t);
    expect(await db.select(db.consumptionEvents).get(), hasLength(1));

    await repo.deleteOrder(orderId);
    expect(await db.select(db.consumptionEvents).get(), isEmpty);
  });

  test('v2 to v3 migration backfills closed batches', () async {
    final executor = NativeDatabase.memory(
      setup: (raw) {
        raw.execute('''
        CREATE TABLE products (id TEXT NOT NULL PRIMARY KEY, upc TEXT UNIQUE,
          name TEXT NOT NULL, match_key TEXT NOT NULL UNIQUE,
          category TEXT NOT NULL, shelf_life_days INTEGER NOT NULL,
          storage TEXT NOT NULL, is_staple INTEGER NOT NULL DEFAULT 0,
          default_qty REAL NOT NULL, default_unit TEXT NOT NULL);
        CREATE TABLE orders (id TEXT NOT NULL PRIMARY KEY, source TEXT NOT NULL,
          external_order_id TEXT UNIQUE, invoice_numbers TEXT NOT NULL DEFAULT '',
          item_units INTEGER, total_amount_paise INTEGER,
          ordered_at INTEGER NOT NULL, imported_at INTEGER NOT NULL);
        CREATE TABLE stock_batches (id TEXT NOT NULL PRIMARY KEY,
          product_id TEXT NOT NULL, order_id TEXT, packs INTEGER NOT NULL DEFAULT 1,
          quantity REAL NOT NULL, unit TEXT NOT NULL, remaining REAL NOT NULL,
          price_paise INTEGER, purchased_at INTEGER NOT NULL,
          expires_at INTEGER NOT NULL, state TEXT NOT NULL, closed_at INTEGER);
        CREATE TABLE app_settings (id INTEGER NOT NULL DEFAULT 1 PRIMARY KEY,
          notifications_enabled INTEGER NOT NULL DEFAULT 1,
          reminder_hour INTEGER NOT NULL DEFAULT 9,
          reminder_minute INTEGER NOT NULL DEFAULT 0);
      ''');
        final closed = DateTime(2026, 11, 20).millisecondsSinceEpoch ~/ 1000;
        final bought = DateTime(2026, 11, 1).millisecondsSinceEpoch ~/ 1000;
        raw.execute('''
        INSERT INTO products VALUES ('p1', NULL, 'Milk', 'milk', 'dairy', 2,
          'fridge', 1, 1, 'l');
        INSERT INTO stock_batches VALUES
          ('b1', 'p1', NULL, 1, 1, 'l', 0, 6000, $bought, $bought, 'wasted', $closed),
          ('b2', 'p1', NULL, 1, 1, 'l', 1, 6000, $bought, $bought, 'active', NULL);
      ''');
        raw.execute('PRAGMA user_version = 2;');
      },
    );
    final migrated = AppDatabase.forTesting(executor);
    addTearDown(migrated.close);

    final report = await PantryRepository(migrated)
        .getMonthlyReport(DateTime(2026, 11));
    expect(report.wastedPaise, 6000);
    expect(report.items.single.wastedQty, 1);
    expect(report.itemSpendPaise, 12000);
    expect(
      await migrated
          .customSelect('PRAGMA user_version')
          .getSingle()
          .then((r) => r.data.values.first),
      migrated.schemaVersion,
    );
  });
}
