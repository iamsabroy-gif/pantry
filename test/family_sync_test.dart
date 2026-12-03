import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:testapp/data/database.dart';
import 'package:testapp/data/pantry_repository.dart';
import 'package:testapp/services/family_api.dart';
import 'package:testapp/sync/family_sync.dart';
import 'package:testapp/sync/sync_store.dart';

import 'support/fake_family_server.dart';

class Phone {
  Phone(FakeFamilyServer server, String email)
    : db = AppDatabase.forTesting(NativeDatabase.memory()) {
    repo = PantryRepository(db);
    store = SyncStore(db);
    sync = FamilySync(store: store, api: server.client(email));
  }

  final AppDatabase db;
  late final PantryRepository repo;
  late final SyncStore store;
  late final FamilySync sync;

  Future<List<StockBatch>> batches() => db.select(db.stockBatches).get();
  Future<List<Product>> products() => db.select(db.products).get();
  Future<List<ConsumptionEvent>> events() =>
      db.select(db.consumptionEvents).get();

  Future<Product> product(String name) async =>
      (await products()).singleWhere((p) => p.name == name);

  Future<StockBatch> batchOf(String name) async {
    final p = await product(name);
    return (await batches()).singleWhere((b) => b.productId == p.id);
  }
}

OrderDraftItem _item(
  String name, {
  double size = 1,
  String unit = 'kg',
  bool staple = false,
}) => OrderDraftItem(
  name: name,
  category: 'staples',
  shelfLifeDays: 30,
  storage: 'pantry',
  isStaple: staple,
  packSize: size,
  unit: unit,
  pricePaise: 10000,
);

void main() {
  late FakeFamilyServer server;
  late Phone owner;
  late Phone kid;
  final phones = <Phone>[];

  Phone phone(String email) {
    final p = Phone(server, email);
    phones.add(p);
    return p;
  }

  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  setUp(() {
    server = FakeFamilyServer();
    phones.clear();
    owner = phone('owner@x.com');
    kid = phone('kid@x.com');
  });

  tearDown(() async {
    for (final p in phones) {
      await p.db.close();
    }
  });

  Future<void> familyOfTwo() async {
    await owner.sync.create();
    final invite = await owner.sync.invite();
    await kid.sync.join(invite.code);
  }

  /// Everyone syncs twice, so all changes reach all phones.
  Future<void> syncAll() async {
    for (var i = 0; i < 2; i++) {
      for (final p in phones) {
        if ((await p.store.state()).enabled) await p.sync.sync();
      }
    }
  }

  test('nothing is recorded outside a family', () async {
    await owner.repo.addManualItem(item: _item('Rice'));
    expect(await owner.store.pendingCount(), 0);

    await owner.sync.create();
    await owner.repo.addManualItem(item: _item('Dal'));
    expect(await owner.store.pendingCount(), greaterThan(0));
  });

  test('joining replaces the new phone\'s pantry with the family\'s', () async {
    await owner.repo.addManualItem(
      item: _item('Toned Milk', size: 1, unit: 'l'),
    );
    await kid.repo.addManualItem(item: _item('Old Kid Item'));

    await familyOfTwo();

    expect((await kid.products()).map((p) => p.name), ['Toned Milk']);
    expect((await kid.batches()).single.id, (await owner.batches()).single.id);
    expect(
      await kid.store.pendingCount(),
      0,
      reason: 'applied rows are not echoed',
    );
    final info = await kid.sync.currentFamily();
    expect(info!.members, ['owner@x.com', 'kid@x.com']);
    expect(info.isOwner, isFalse);
    expect(
      server.invites,
      isEmpty,
      reason: 'the snapshot is gone from the server',
    );
  });

  test(
    'edits flow both ways and leave the server once everyone has them',
    () async {
      await familyOfTwo();

      await owner.repo.addManualItem(item: _item('Basmati Rice', staple: true));
      await owner.sync.sync();
      expect(server.changeCount, 1);
      await kid.sync.sync();
      expect((await kid.product('Basmati Rice')).isStaple, isTrue);
      expect(
        server.changeCount,
        0,
        reason: 'kid acknowledged it at the end of its sync',
      );

      final rice = await kid.product('Basmati Rice');
      await kid.repo.closeAllActiveBatches(rice.id, 'used');
      await syncAll();
      expect((await owner.batchOf('Basmati Rice')).state, 'used');
      expect((await owner.events()).single.kind, 'used');
      expect(server.changeCount, 0);
      expect(await owner.store.pendingCount(), 0);
      expect(await kid.store.pendingCount(), 0);
    },
  );

  test('"use some" on two phones at once: both amounts count', () async {
    await owner.repo.addManualItem(item: _item('Atta', size: 1000, unit: 'g'));
    await familyOfTwo();
    final atta = await owner.product('Atta');

    // Neither phone has synced in between.
    await owner.repo.consumeProductFifo(atta.id, 200, 'g');
    await kid.repo.consumeProductFifo(atta.id, 300, 'g');
    await syncAll();

    expect((await owner.batchOf('Atta')).remaining, 500);
    expect((await kid.batchOf('Atta')).remaining, 500);
    expect((await owner.events()).length, 2);
    expect((await kid.events()).length, 2);
  });

  test(
    'an unsynced local use is not double-counted after a remote one',
    () async {
      await owner.repo.addManualItem(
        item: _item('Sugar', size: 1000, unit: 'g'),
      );
      await familyOfTwo();
      final sugar = await owner.product('Sugar');

      await kid.repo.consumeProductFifo(sugar.id, 300, 'g');
      await kid.sync.sync();
      await owner.repo.consumeProductFifo(sugar.id, 200, 'g'); // pending here
      await owner.sync.sync(); // pushes 200 and applies the kid's 300
      await kid.sync.sync();

      expect((await owner.batchOf('Sugar')).remaining, 500);
      expect((await kid.batchOf('Sugar')).remaining, 500);
    },
  );

  test('the newer edit of a field wins on every phone', () async {
    await owner.repo.addManualItem(item: _item('Paneer'));
    await familyOfTwo();
    final paneer = await owner.product('Paneer');

    await owner.repo.updateProduct(paneer.id, shelfLifeDays: 5);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await kid.repo.updateProduct(paneer.id, shelfLifeDays: 7);
    await syncAll();

    expect((await owner.product('Paneer')).shelfLifeDays, 7);
    expect((await kid.product('Paneer')).shelfLifeDays, 7);
  });

  test('undo on one phone is undone on the other', () async {
    await owner.repo.addManualItem(item: _item('Curd', size: 400, unit: 'g'));
    await familyOfTwo();
    final curd = await kid.product('Curd');

    final change = await kid.repo.closeAllActiveBatches(curd.id, 'wasted');
    await syncAll();
    expect((await owner.batchOf('Curd')).state, 'wasted');

    await kid.repo.undo(change);
    await syncAll();
    final batch = await owner.batchOf('Curd');
    expect(batch.state, 'active');
    expect(batch.remaining, 400);
    expect(await owner.events(), isEmpty);
  });

  test('the same new product added on two phones ends up as one', () async {
    await familyOfTwo();
    await owner.repo.addManualItem(
      item: _item('Green Chilli', size: 100, unit: 'g'),
    );
    await kid.repo.addManualItem(
      item: _item('Green Chilli', size: 100, unit: 'g'),
    );
    await syncAll();

    for (final p in [owner, kid]) {
      final chilli = await p.products();
      expect(chilli, hasLength(1));
      final batches = await p.batches();
      expect(batches, hasLength(2));
      expect(batches.every((b) => b.productId == chilli.single.id), isTrue);
    }
    expect(
      (await owner.products()).single.id,
      (await kid.products()).single.id,
    );
  });

  test('the same invoice imported on two phones is counted once', () async {
    await familyOfTwo();
    Future<void> import(Phone p) => p.repo.saveImportedOrder(
      source: 'blinkit_invoice',
      externalOrderId: 'ORD123',
      invoiceNumbers: const ['INV1'],
      itemUnits: 2,
      totalAmountPaise: 20000,
      orderedAt: DateTime(2026, 12, 1),
      items: [
        _item('Milk', size: 1, unit: 'l'),
        _item('Bread', size: 1, unit: 'pc'),
      ],
    );
    await import(owner);
    await import(kid);
    await syncAll();

    for (final p in [owner, kid]) {
      expect(await p.db.select(p.db.orders).get(), hasLength(1));
      expect(await p.batches(), hasLength(2));
      expect(await p.products(), hasLength(2));
    }
    expect(
      (await owner.batches()).map((b) => b.id).toSet(),
      (await kid.batches()).map((b) => b.id).toSet(),
    );
  });

  test('deleting an order removes it everywhere', () async {
    await familyOfTwo();
    final id = await owner.repo.saveImportedOrder(
      source: 'zepto_invoice',
      externalOrderId: 'Z1',
      invoiceNumbers: const ['A'],
      itemUnits: 1,
      totalAmountPaise: 5000,
      orderedAt: DateTime(2026, 12, 2),
      items: [_item('Banana', size: 6, unit: 'pc')],
    );
    await syncAll();
    expect(await kid.db.select(kid.db.orders).get(), hasLength(1));

    await owner.repo.deleteOrder(id);
    await syncAll();
    expect(await kid.db.select(kid.db.orders).get(), isEmpty);
    expect(await kid.batches(), isEmpty);
  });

  test(
    'a phone joining later gets the snapshot plus what changed since',
    () async {
      await owner.repo.addManualItem(item: _item('Ghee'));
      await familyOfTwo();
      final invite = await owner.sync.invite();

      await owner.repo.addManualItem(item: _item('Jaggery'));
      await syncAll();

      final gran = phone('gran@x.com');
      await gran.sync.join(invite.code);
      expect((await gran.products()).map((p) => p.name).toSet(), {
        'Ghee',
        'Jaggery',
      });
      await syncAll();
      expect(server.changeCount, 0);
    },
  );

  test('offline edits wait in the outbox and go out later', () async {
    await familyOfTwo();
    final client = kid.sync.api as FakeFamilyClient;
    client.offline = true;
    await kid.repo.addManualItem(item: _item('Poha'));
    await expectLater(kid.sync.sync(), throwsA(isA<FamilyFailure>()));
    expect(await kid.store.pendingCount(), greaterThan(0));

    client.offline = false;
    await syncAll();
    expect((await owner.products()).map((p) => p.name), ['Poha']);
  });

  test('a removed member stops sharing but keeps the pantry', () async {
    await owner.repo.addManualItem(item: _item('Tea'));
    await familyOfTwo();
    await owner.sync.removeMember('kid@x.com');
    expect((await owner.sync.currentFamily())!.members, ['owner@x.com']);

    await expectLater(
      kid.sync.sync(),
      throwsA(
        isA<FamilyFailure>().having((e) => e.code, 'code', 'not_in_family'),
      ),
    );
    expect((await kid.store.state()).enabled, isFalse);
    expect(await kid.sync.currentFamily(), isNull);
    expect((await kid.products()).single.name, 'Tea');
  });

  test('leaving keeps the pantry and stops recording changes', () async {
    await familyOfTwo();
    await kid.sync.leave();
    expect(await kid.sync.currentFamily(), isNull);
    await kid.repo.addManualItem(item: _item('Salt'));
    expect(await kid.store.pendingCount(), 0);
    expect((await owner.sync.currentFamily())!.members, ['owner@x.com']);

    // Changes recorded through raw SQL updates are captured too.
    await owner.repo.addManualItem(item: _item('Oil'));
    await owner.db.customUpdate(
      'UPDATE products SET shelf_life_days = 99',
      updates: {owner.db.products},
      updateKind: UpdateKind.update,
    );
    expect(await owner.store.pendingCount(), greaterThan(1));
  });

  test('upgrading from v5 adds the sync tables, switched off', () async {
    final executor = NativeDatabase.memory(
      setup: (raw) {
        raw.execute('''
          CREATE TABLE app_settings (id INTEGER NOT NULL DEFAULT 1 PRIMARY KEY);
          CREATE TABLE orders (id TEXT PRIMARY KEY);
          CREATE TABLE products (id TEXT PRIMARY KEY);
          CREATE TABLE stock_batches (id TEXT PRIMARY KEY, remaining REAL);
          CREATE TABLE consumption_events (id TEXT PRIMARY KEY);
        ''');
        raw.execute('PRAGMA user_version = 5;');
      },
    );
    final db = AppDatabase.forTesting(executor);
    addTearDown(db.close);
    final store = SyncStore(db);
    final st = await store.state();
    expect(st.enabled, isFalse);
    expect(st.deviceId, matches(RegExp(r'^[0-9a-f]{24}$')));
    await db.customStatement("INSERT INTO products (id) VALUES ('p1')");
    expect(await store.pendingCount(), 0);
  });
}
