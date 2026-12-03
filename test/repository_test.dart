import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:testapp/data/database.dart';
import 'package:testapp/data/pantry_repository.dart';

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

  test(
    're-buying product with same UPC but new name adds batch to same product',
    () async {
      final t1 = DateTime(2026, 11, 26);
      final t2 = DateTime(2026, 12, 1);

      await repo.saveImportedOrder(
        source: 'blinkit_invoice',
        externalOrderId: '4147929743',
        invoiceNumbers: const ['INV1'],
        itemUnits: 2,
        totalAmountPaise: 16000,
        orderedAt: t1,
        items: const [
          OrderDraftItem(
            upc: '8901262150064',
            name: 'Amul Taaza Homogenised Toned Milk',
            category: 'dairy',
            shelfLifeDays: 2,
            storage: 'fridge',
            isStaple: true,
            packs: 2,
            packSize: 1,
            unit: 'l',
            pricePaise: 16000,
          ),
        ],
      );

      await repo.saveImportedOrder(
        source: 'blinkit_invoice',
        externalOrderId: '4147929999',
        invoiceNumbers: const ['INV2'],
        itemUnits: 1,
        totalAmountPaise: 8000,
        orderedAt: t2,
        items: const [
          OrderDraftItem(
            upc: '8901262150064',
            name: 'Amul Taaza Toned Milk Fresh',
            category: 'dairy',
            shelfLifeDays: 2,
            storage: 'fridge',
            isStaple: true,
            packs: 1,
            packSize: 1,
            unit: 'l',
            pricePaise: 8000,
          ),
        ],
      );

      final inventory = await repo.watchInventory().first;
      expect(inventory.length, 1);
      expect(inventory.first.product.name, 'Amul Taaza Toned Milk Fresh');
      expect(inventory.first.activeBatches.length, 2);
      expect(inventory.first.formattedRemaining(), '3 L');
    },
  );

  test('detects duplicate order and supports partial invoice append', () async {
    await repo.saveImportedOrder(
      source: 'blinkit_invoice',
      externalOrderId: '4147929743',
      invoiceNumbers: const ['C373351T27088138'],
      itemUnits: 15,
      totalAmountPaise: 83057,
      orderedAt: DateTime(2026, 11, 26),
      items: const [
        OrderDraftItem(
          upc: '3600288010000',
          name: 'New Chandramukhi Potato',
          category: 'vegetable',
          shelfLifeDays: 21,
          storage: 'pantry',
          isStaple: true,
          packs: 1,
          packSize: 1,
          unit: 'kg',
          pricePaise: 2700,
        ),
      ],
    );

    // Same invoice -> allAlreadyImported
    final dupCheck = await repo.checkOrderImport('4147929743', const [
      'C373351T27088138',
    ]);
    expect(dupCheck.allAlreadyImported, isTrue);
    expect(dupCheck.existingOrder, isNotNull);

    // Second invoice of same order -> partialNewInvoices
    final partialCheck = await repo.checkOrderImport('4147929743', const [
      'C17945T270140567',
    ]);
    expect(partialCheck.allAlreadyImported, isFalse);
    expect(partialCheck.newInvoiceNumbers, ['C17945T270140567']);

    await repo.saveImportedOrder(
      source: 'blinkit_invoice',
      externalOrderId: '4147929743',
      invoiceNumbers: partialCheck.newInvoiceNumbers,
      itemUnits: 1,
      totalAmountPaise: 9443,
      orderedAt: DateTime(2026, 11, 26),
      appendToOrderId: partialCheck.existingOrder!.id,
      items: const [
        OrderDraftItem(
          upc: '8904043904061',
          name: 'Tata Sampann High In Fibre Poha (Thick)',
          category: 'staple',
          shelfLifeDays: 120,
          storage: 'pantry',
          isStaple: true,
          packs: 1,
          packSize: 500,
          unit: 'g',
          pricePaise: 9300,
        ),
      ],
    );

    final orders = await repo.watchOrders().first;
    expect(orders.length, 1);
    expect(orders.first.itemUnits, 16);
    expect(orders.first.totalAmountPaise, 92500);
  });

  test('FIFO consume across two batches in different units (500 g + 1 kg, use 700 g)', () async {
    final d1 = DateTime(2026, 11, 26);
    final d2 = DateTime(2026, 12, 1);

    await repo.saveImportedOrder(
      source: 'blinkit_invoice',
      externalOrderId: 'ORD1',
      invoiceNumbers: const ['INV1'],
      itemUnits: 1,
      totalAmountPaise: 2800,
      orderedAt: d1,
      items: const [
        OrderDraftItem(
          upc: '5512418005000',
          name: 'Desi Tomato',
          category: 'vegetable',
          shelfLifeDays: 6,
          storage: 'counter',
          isStaple: true,
          packs: 1,
          packSize: 500,
          unit: 'g',
          pricePaise: 2800,
        ),
      ],
    );

    await repo.saveImportedOrder(
      source: 'blinkit_invoice',
      externalOrderId: 'ORD2',
      invoiceNumbers: const ['INV2'],
      itemUnits: 1,
      totalAmountPaise: 5600,
      orderedAt: d2,
      items: const [
        OrderDraftItem(
          upc: '5512418005000',
          name: 'Desi Tomato',
          category: 'vegetable',
          shelfLifeDays: 6,
          storage: 'counter',
          isStaple: true,
          packs: 1,
          packSize: 1,
          unit: 'kg',
          pricePaise: 5600,
        ),
      ],
    );

    var inventory = await repo.watchInventory().first;
    final productId = inventory.first.product.id;

    await repo.consumeProductFifo(productId, 700, 'g');

    inventory = await repo.watchInventory().first;
    final item = inventory.first;
    expect(item.activeBatches.length, 1);
    expect(item.activeBatches.first.unit, 'kg');
    expect(item.activeBatches.first.remaining, closeTo(0.8, 1e-6));
    expect(item.formattedRemaining(), '800 g');
    expect(item.closedBatches.length, 1);
    expect(item.closedBatches.first.state, 'used');
  });
}
