import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:testapp/data/database.dart';
import 'package:testapp/data/pantry_repository.dart';
import 'package:testapp/domain/catalog.dart';
import 'package:testapp/domain/categories.dart';
import 'package:testapp/domain/status_rules.dart';
import 'package:testapp/services/import_service.dart';
import 'package:testapp/services/pdf_text_extractor.dart';

class _NoPdf extends PdfTextExtractor {
  @override
  Future<String> extractText(_) => throw UnimplementedError();
}

final _catalog = PantryCatalog.fromJsonString(
  File('assets/catalog.json').readAsStringSync(),
);

OrderDraftItem _item(
  String name, {
  String category = 'other',
  int shelf = 7,
  bool rememberCategory = false,
  int price = 10000,
}) => OrderDraftItem(
  name: name,
  category: category,
  shelfLifeDays: shelf,
  storage: 'pantry',
  isStaple: false,
  packSize: 1,
  unit: 'pack',
  pricePaise: price,
  rememberCategory: rememberCategory,
);

void main() {
  group('catalog', () {
    test('non-food items are household and never expire', () {
      for (final name in [
        'surf excel matic liquid detergent',
        'dove cream beauty bathing soap',
        'parachute coconut hair oil',
        'origami kitchen towel',
        'vim dishwash gel lemon',
        'harpic toilet cleaner',
      ]) {
        final m = _catalog.lookup(name);
        expect(m.category, kHouseholdCategory, reason: name);
        expect(m.shelfLifeDays, kNoExpiryShelfLifeDays, reason: name);
      }
      expect(_catalog.lookup('surf excel detergent').isStaple, isTrue);
    });

    test('food items are unchanged', () {
      expect(_catalog.lookup('fortune sunflower oil').category, 'staple');
      expect(_catalog.lookup('amul taaza toned milk').category, 'dairy');
      expect(_catalog.lookup('coconut milk').category, 'other');
    });
  });

  test('changing category on review sets the shelf life and remembers it', () {
    final item = EditableDraftItem(
      name: 'Dettol Liquid',
      category: 'other',
      shelfLifeDays: 7,
      storage: 'counter',
      isStaple: false,
      packs: 1,
      packSize: 1,
      unit: 'pack',
    );
    item.changeCategory(kHouseholdCategory);
    expect(item.shelfLifeDays, kNoExpiryShelfLifeDays);
    expect(item.rememberCategory, isTrue);
    item.changeCategory('other');
    expect(item.shelfLifeDays, kDefaultShelfLifeDays);
  });

  group('repository', () {
    late AppDatabase db;
    late PantryRepository repo;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      repo = PantryRepository(db);
    });
    tearDown(() => db.close());

    Future<ProductWithBatches> find(String name) async =>
        (await repo.watchInventory().first).firstWhere(
          (i) => i.product.name == name,
        );

    test('household items never expire and get no reminders', () async {
      await repo.addManualItem(
        item: _item(
          'Surf Excel Detergent',
          category: kHouseholdCategory,
          shelf: kNoExpiryShelfLifeDays,
        ),
      );
      await repo.addManualItem(item: _item('Toned Milk', shelf: 1));

      final surf = await find('Surf Excel Detergent');
      expect(surf.neverExpires, isTrue);
      expect(surf.status(), ExpiryStatus.fresh);
      expect(surf.daysLeft(), isNull);

      final reminders = await repo.getActiveBatchesForReminders();
      expect(reminders.map((r) => r.productName), ['Toned Milk']);
    });

    test('moving a food item to household stops its expiry', () async {
      await repo.addManualItem(
        item: _item('Phenyl'),
        purchasedAt: DateTime.now().subtract(const Duration(days: 30)),
      );
      expect((await find('Phenyl')).status(), ExpiryStatus.expired);

      final p = (await find('Phenyl')).product;
      await repo.updateProduct(p.id, category: kHouseholdCategory);
      expect((await find('Phenyl')).status(), ExpiryStatus.fresh);
      expect(await repo.getActiveBatchesForReminders(), isEmpty);
    });

    test('a category changed on review is stored on the product', () async {
      Future<void> import(OrderDraftItem item, String id) =>
          repo.saveImportedOrder(
            source: 'zepto_invoice',
            externalOrderId: id,
            invoiceNumbers: [id],
            itemUnits: 1,
            totalAmountPaise: 10000,
            orderedAt: DateTime.now(),
            items: [item],
          );

      await import(_item('Dettol Liquid'), 'A');
      await import(
        _item(
          'Dettol Liquid',
          category: kHouseholdCategory,
          shelf: kNoExpiryShelfLifeDays,
          rememberCategory: true,
        ),
        'B',
      );
      final dettol = await find('Dettol Liquid');
      expect(dettol.product.category, kHouseholdCategory);
      expect(dettol.product.shelfLifeDays, kNoExpiryShelfLifeDays);
      expect(dettol.activeBatches, hasLength(2));
      expect(dettol.status(), ExpiryStatus.fresh);
    });

    test('household waste stays out of the monthly totals', () async {
      await repo.addManualItem(
        item: _item(
          'Tissues',
          category: kHouseholdCategory,
          shelf: kNoExpiryShelfLifeDays,
          price: 5000,
        ),
      );
      await repo.addManualItem(item: _item('Bread', price: 4000));
      await repo.closeAllActiveBatches(
        (await find('Tissues')).product.id,
        'wasted',
      );
      await repo.closeAllActiveBatches((await find('Bread')).product.id, 'used');

      final report = await repo.getMonthlyReport(DateTime.now());
      expect(report.wastedPaise, 0);
      expect(report.usedPaise, 4000);
      expect(report.itemSpendPaise, 9000); // spend still counts
      final tissues = report.items.firstWhere((i) => i.name == 'Tissues');
      expect(tissues.wastedPaise, 5000);
    });

    test('always-skipped items are left out of the next import', () async {
      final importer = InvoiceImporter(
        repository: repo,
        catalog: _catalog,
        pdfTextExtractor: _NoPdf(),
      );
      final text = File(
        'test/fixtures/zepto_invoice_9A25AKSPC62713.txt',
      ).readAsStringSync();

      await repo.skipOnImport('Organic Tomato 500 g');
      expect(await repo.watchSkippedItems().first, hasLength(1));

      final draft = await importer.prepareFromExtractedText(text);
      expect(draft.items, hasLength(33));
      expect(draft.items.any((i) => i.name == 'Organic Tomato 500 g'), isFalse);
      expect(draft.skippedItems.single.name, 'Organic Tomato 500 g');

      final key = (await repo.watchSkippedItems().first).single.matchKey;
      await repo.stopSkipping(key);
      final again = await importer.prepareFromExtractedText(text);
      expect(again.items, hasLength(34));
      expect(again.skippedItems, isEmpty);
    });
  });
}
