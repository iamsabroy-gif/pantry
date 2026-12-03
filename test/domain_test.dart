import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:testapp/domain/catalog.dart';
import 'package:testapp/domain/invoice_parser.dart';
import 'package:testapp/domain/name_normalizer.dart';
import 'package:testapp/domain/notification_schedule_builder.dart';
import 'package:testapp/domain/reorder_exporter.dart';
import 'package:testapp/domain/status_rules.dart';
import 'package:testapp/domain/units.dart';

void main() {
  group('PantryUnits', () {
    test('converts g <-> kg and ml <-> l', () {
      expect(PantryUnits.canConvert('g', 'kg'), isTrue);
      expect(PantryUnits.canConvert('ml', 'l'), isTrue);
      expect(PantryUnits.canConvert('pc', 'g'), isFalse);
      expect(PantryUnits.canConvert('pack', 'pc'), isFalse);

      expect(PantryUnits.convert(500, 'g', 'kg'), 0.5);
      expect(PantryUnits.convert(1.5, 'kg', 'g'), 1500.0);
      expect(PantryUnits.convert(500, 'ml', 'l'), 0.5);
      expect(PantryUnits.convert(2, 'l', 'ml'), 2000.0);
      expect(PantryUnits.convert(1, 'pack', 'pc'), isNull);
    });

    test('formats quantities and paise cleanly', () {
      expect(PantryUnits.formatQuantity(500, 'ml'), '500 mL');
      expect(PantryUnits.formatQuantity(1.5, 'kg'), '1.5 kg');
      expect(PantryUnits.formatQuantity(6, 'pc'), '6 pc');
      expect(PantryUnits.formatPaise(92500), '₹925');
      expect(PantryUnits.formatPaise(92550), '₹925.50');
    });
  });

  group('NameNormalizer', () {
    test('extracts case-insensitive sizes and dedupes match keys', () {
      final a = NameNormalizer.normalize('Amul Taaza 500 ml');
      final b = NameNormalizer.normalize('Amul Taaza 1 L');
      final c = NameNormalizer.normalize('Amul Taaza 500 ML');

      expect(a.matchKey, 'amul taaza');
      expect(b.matchKey, 'amul taaza');
      expect(c.matchKey, 'amul taaza');

      expect(a.extractedQty, 500);
      expect(a.extractedUnit, 'ml');
      expect(b.extractedQty, 1);
      expect(b.extractedUnit, 'l');
      expect(c.extractedQty, 500);
      expect(c.extractedUnit, 'ml');
    });

    test('normalizes unit aliases and preserves display casing', () {
      final res = NameNormalizer.normalize('  Desi   Tomato  250 gm ');
      expect(res.displayName, 'Desi Tomato 250 gm');
      expect(res.matchKey, 'desi tomato');
      expect(res.extractedQty, 250);
      expect(res.extractedUnit, 'g');
    });
  });

  group('InvoiceParser', () {
    test('parses redacted Blinkit invoice fixture matching expected.json', () {
      final text = File('test/fixtures/blinkit_invoice_4147929743.txt')
          .readAsStringSync();
      final expected = json.decode(
        File('test/fixtures/blinkit_invoice_4147929743.expected.json')
            .readAsStringSync(),
      ) as Map<String, dynamic>;

      final bundle = InvoiceParser.parse(text);

      expect(bundle.orderId, expected['order_id']);
      expect(bundle.invoiceDate, DateTime(2026, 11, 26));
      expect(bundle.invoices.length, 2);
      expect(bundle.allLines.length, 15);
      expect(bundle.totalUnits, 16);
      expect(bundle.totalAmountPaise, 92500);
      expect(bundle.selfCheckWarnings, isEmpty);
      expect(bundle.hasMixedOrderIds, isFalse);

      // Wrapped UPC & pack stripping
      final potato = bundle.allLines.first;
      expect(potato.upc, '3600288010000');
      expect(potato.name, 'New Chandramukhi Potato');
      expect(potato.packs, 1);
      expect(potato.totalPaise, 2700);

      // 12-digit UPC
      final papaya = bundle.allLines[2];
      expect(papaya.upc, '551105906090');
      expect(papaya.name, 'Raw Papaya');

      // Preserves inner parentheses
      expect(bundle.allLines[9].name, 'Sweet Lime (Mosambi)');

      // Milk: 2 packs
      final milk = bundle.allLines[11];
      expect(milk.name, 'Amul Taaza Homogenised Toned Milk');
      expect(milk.packs, 2);
      expect(milk.totalPaise, 16000);

      // Cucumber: no pack type
      expect(bundle.allLines[13].name, 'Organically Grown Green Cucumber');

      // Second invoice: Poha with discount & tax
      final poha = bundle.allLines[14];
      expect(poha.name, 'Tata Sampann High In Fibre Poha (Thick)');
      expect(poha.mrpPaise, 11700);
      expect(poha.discountPaise, 2400);
      expect(poha.totalPaise, 9300);
    });

    test('self-check reports missing units when a line is deleted', () {
      var text = File('test/fixtures/blinkit_invoice_4147929743.txt')
          .readAsStringSync();
      // Remove line 1's HSN so row 1 fails to match
      text = text.replaceFirst('(HSN-07011000)', '');

      final bundle = InvoiceParser.parse(text);
      expect(bundle.allLines.length, 14);
      expect(
        bundle.selfCheckWarnings,
        contains(
          'Invoice C373351T27088138: read 14 of 15 units. Add the rest manually.',
        ),
      );
    });

    test('reads every row when pdfrx marks the wrapped "HSN-" as U+0002', () {
      // On the phone, PDFium emits "(HSN\u000207091000)" where pdftotext has
      // "(HSN-07091000)"; before the fix only 5 of 15 units were read.
      final text = File('test/fixtures/blinkit_invoice_4147929743.txt')
          .readAsStringSync()
          .replaceAll(RegExp(r'\(HSN-?(?=\d)'), '(HSN\u0002');

      final bundle = InvoiceParser.parse(text);
      expect(bundle.selfCheckWarnings, isEmpty);
      expect(bundle.allLines, hasLength(15));
      expect(bundle.totalUnits, 16);
      expect(bundle.totalAmountPaise, 92500);
    });

    test('keeps leading digits in product names like 24 Mantra Atta', () {
      const sample = '''
Tax Invoice
Invoice Number: INV001
Order Id : 999888777
Invoice Date : 2026-12-01
1 8901234567 890
24 Mantra Organic Whole Wheat Atta(Pouch) (HSN-11010000)
120.00 0.00 1 120.00 0.00 0.00 0.00 0.00 0.00 0.00 120.00
Total 1 120.00 0.00 0.00 120.00
''';
      final bundle = InvoiceParser.parse(sample);
      expect(bundle.allLines.length, 1);
      expect(bundle.allLines.first.upc, '8901234567890');
      expect(bundle.allLines.first.name, '24 Mantra Organic Whole Wheat Atta');
    });

    test('rejects non-Blinkit text', () {
      expect(
        () => InvoiceParser.parse('Hello world random PDF'),
        throwsA(isA<InvoiceParseException>()),
      );
    });
  });

  group('PantryCatalog', () {
    late PantryCatalog catalog;

    setUpAll(() {
      final jsonStr = File('assets/catalog.json').readAsStringSync();
      catalog = PantryCatalog.fromJsonString(jsonStr);
    });

    test('matches whole words and respects specificity order', () {
      final ketchup = catalog.lookup('tomato ketchup');
      expect(ketchup.category, 'other');
      expect(ketchup.shelfLifeDays, 90);

      final coconutMilk = catalog.lookup('coconut milk');
      expect(coconutMilk.category, 'other');
      expect(coconutMilk.shelfLifeDays, 180);

      final sweetPotato = catalog.lookup('sweet potato');
      expect(sweetPotato.category, 'vegetable');
      expect(sweetPotato.shelfLifeDays, 10);

      final potato = catalog.lookup('new chandramukhi potato');
      expect(potato.category, 'vegetable');
      expect(potato.shelfLifeDays, 21);

      final milk = catalog.lookup('amul taaza homogenised toned milk');
      expect(milk.category, 'dairy');
      expect(milk.defaultQty, 1);
      expect(milk.defaultUnit, 'l');

      final price = catalog.lookup('price');
      expect(price.category, 'other');
      expect(price.shelfLifeDays, 7);
      expect(price.defaultUnit, 'pack');
    });
  });

  group('StatusRules', () {
    test('handles 11 pm vs 1 am boundary and shelf-life thresholds', () {
      final purchased = DateTime(2026, 12, 1, 23, 30);
      final milkExpiry = StatusRules.computeExpiresAt(purchased, 2);
      expect(milkExpiry, DateTime(2026, 12, 3));

      expect(
        StatusRules.computeStatus(
          milkExpiry,
          2,
          now: DateTime(2026, 12, 1, 23, 0),
        ),
        ExpiryStatus.fresh,
      );

      expect(
        StatusRules.computeStatus(
          milkExpiry,
          2,
          now: DateTime(2026, 12, 2, 1, 0),
        ),
        ExpiryStatus.useSoon,
      );

      expect(
        StatusRules.computeStatus(
          milkExpiry,
          2,
          now: DateTime(2026, 12, 4, 1, 0),
        ),
        ExpiryStatus.expired,
      );

      final pohaExpiry = DateTime(2026, 12, 31);
      expect(
        StatusRules.computeStatus(
          pohaExpiry,
          120,
          now: DateTime(2026, 12, 1, 10, 0),
        ),
        ExpiryStatus.useSoon,
      );
    });
  });

  group('NotificationScheduleBuilder', () {
    test('builds 30-day schedule skipping empty days and formatting lists', () {
      final now = DateTime(2026, 12, 1, 8, 0);
      final schedule = NotificationScheduleBuilder.build(
        activeBatches: [
          ReminderBatchInput(
            productName: 'Milk',
            expiresAt: DateTime(2026, 12, 2),
            shelfLifeDays: 2,
          ),
          ReminderBatchInput(
            productName: 'Banana',
            expiresAt: DateTime(2026, 12, 2),
            shelfLifeDays: 4,
          ),
          ReminderBatchInput(
            productName: 'Tomato',
            expiresAt: DateTime(2026, 12, 3),
            shelfLifeDays: 6,
          ),
          ReminderBatchInput(
            productName: 'Spinach',
            expiresAt: DateTime(2026, 12, 3),
            shelfLifeDays: 5,
          ),
        ],
        now: now,
        reminderHour: 9,
        reminderMinute: 0,
      );

      // Expired items keep being reminded about, so every day has one.
      expect(schedule.length, 30);
      expect(schedule.last.scheduledAt, DateTime(2026, 12, 30, 9, 0));
      expect(schedule.first.scheduledAt, DateTime(2026, 12, 1, 9, 0));
      expect(schedule.first.body, '2 items to use today: Milk, Banana');
      expect(schedule[1].body, '4 items to use today: Milk, Banana, Tomato, …');
    });
  });

  group('ReorderExporter', () {
    test('formats unticked items, strips pack types, and paginates 15 lines per image', () {
      final lines = ReorderExporter.toLines(const [
        ReorderItemInput(
          name: 'Amul Taaza Homogenised Toned Milk(Tetra Pak)',
          packs: 2,
        ),
        ReorderItemInput(
          name: 'Sweet Lime (Mosambi)(Pack)',
          packs: 1,
          isTicked: true,
        ),
        ReorderItemInput(name: 'Desi Tomato', packs: 3),
      ], date: DateTime(2026, 12, 1));

      expect(lines, [
        'Pantry re-order, 2026-12-01',
        'Amul Taaza Homogenised Toned Milk × 2',
        'Desi Tomato × 3',
      ]);

      final manyItems = List.generate(
        20,
        (i) => ReorderItemInput(name: 'Item ${i + 1}', packs: 1),
      );
      final manyLines = ReorderExporter.toLines(
        manyItems,
        date: DateTime(2026, 12, 1),
      );
      expect(manyLines.length, 21); // header + 20 items
      final pages = ReorderExporter.paginateForImages(manyLines);
      expect(pages.length, 2);
      expect(pages[0].length, 15);
      expect(pages[1].length, 6);
    });
  });
}
