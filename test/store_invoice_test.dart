import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:testapp/data/database.dart';
import 'package:testapp/data/pantry_repository.dart';
import 'package:testapp/domain/catalog.dart';
import 'package:testapp/domain/invoice_parser.dart';
import 'package:testapp/domain/store_invoice_parsers.dart';
import 'package:testapp/services/import_service.dart';
import 'package:testapp/services/pdf_text_extractor.dart';

/// Fixtures are the pdfrx (on-phone) text of real invoices, with the buyer's
/// name and address replaced by REDACTED.
String _fixture(String name) =>
    File('test/fixtures/$name.txt').readAsStringSync();

final _instamart = _fixture('instamart_invoice_248464074982005');
final _zepto = _fixture('zepto_invoice_9A25AKSPC62713');

class _NoPdf implements PdfTextExtractor {
  @override
  Future<String> extractText(_) => throw UnimplementedError();
}

void main() {
  group('Store detection', () {
    test('each fixture is read by its own store parser', () {
      expect(InvoiceParser.parse(_instamart).store, InvoiceStore.instamart);
      expect(InvoiceParser.parse(_zepto).store, InvoiceStore.zepto);
      expect(
        InvoiceParser.parse(
          _fixture('blinkit_invoice_4147929743'),
        ).store,
        InvoiceStore.blinkit,
      );
    });

    test('unknown text names the supported stores', () {
      expect(
        () => InvoiceParser.parse('Hello world random PDF'),
        throwsA(
          isA<InvoiceParseException>().having(
            (e) => e.message,
            'message',
            InvoiceParser.notSupportedMessage,
          ),
        ),
      );
    });

    test('order sources round-trip', () {
      for (final store in InvoiceStore.values) {
        expect(InvoiceStore.fromSource(store.source), store);
      }
      expect(InvoiceStore.fromSource('manual'), isNull);
    });
  });

  group('InstamartInvoiceParser', () {
    test('reads the goods invoice and counts the fee invoice in the total', () {
      final bundle = InvoiceParser.parse(_instamart);

      expect(bundle.orderId, '248464074982005');
      expect(bundle.invoiceDate, DateTime(2026, 9, 15));
      expect(bundle.hasMixedOrderIds, isFalse);
      expect(bundle.selfCheckWarnings, isEmpty);
      expect(
        bundle.invoices.map((i) => i.invoiceNumber),
        ['260915IMPJW32850', '260915SWIM156038'],
      );

      // Name wraps over three lines above the numbers.
      final milk = bundle.allLines.single;
      expect(milk.name, 'Amul Gold Pasteurised Full Cream Milk');
      expect(milk.upc, isNull);
      expect(milk.hsn, '04011000');
      expect(milk.packs, 2);
      expect(milk.mrpPaise, 3600);
      expect(milk.discountPaise, 0);
      expect(milk.totalPaise, 7200);

      // Goods ₹72 + handling ₹12, plus small-cart and delivery fees ₹69.62.
      expect(bundle.invoices[0].effectiveTotalPaise, 8400);
      expect(bundle.invoices[1].lines, isEmpty);
      expect(bundle.invoices[1].effectiveTotalPaise, 6962);
      expect(bundle.totalAmountPaise, 15362);
      expect(bundle.totalUnits, 2);
    });

    test('self-check reports a row it could not read', () {
      final text = _instamart.replaceFirst('04011000', 'XXXX');
      final bundle = InvoiceParser.parse(text);
      expect(bundle.allLines, isEmpty);
      expect(
        bundle.selfCheckWarnings,
        [
          'Invoice 260915IMPJW32850: read items worth ₹0 of ₹72. '
              'Add the rest manually.',
        ],
      );
    });
  });

  group('ZeptoInvoiceParser', () {
    test('reads all 34 goods lines and skips the Zepto Pass fee', () {
      final bundle = InvoiceParser.parse(_zepto);

      expect(bundle.orderId, '9A25AKSPC62713');
      expect(bundle.invoiceDate, DateTime(2024, 6, 29));
      expect(bundle.hasMixedOrderIds, isFalse);
      expect(bundle.selfCheckWarnings, isEmpty);
      expect(
        bundle.invoices.map((i) => i.invoiceNumber),
        ['C190624-626197', 'ZPWB062400167350'],
      );

      final lines = bundle.allLines;
      expect(lines, hasLength(34));
      expect(lines.map((l) => l.srNo), List.generate(34, (i) => i + 1));
      expect(lines.any((l) => l.name.contains('Zepto Pass')), isFalse);
      expect(lines.every((l) => l.upc == null), isTrue);
      expect(bundle.totalUnits, 40);

      // Items ₹4,231 + handling ₹6.26, plus the ₹1 Zepto Pass invoice.
      expect(bundle.invoices[0].effectiveTotalPaise, 423726);
      expect(bundle.invoices[1].effectiveTotalPaise, 100);
      expect(bundle.totalAmountPaise, 423826);

      final first = lines.first;
      expect(first.name, 'Amul Butter - Pasteurised 100 g');
      expect(first.hsn, '04051000');
      expect(first.mrpPaise, 5179);
      expect(first.discountPaise, 0);
      expect(first.totalPaise, 5800);
    });

    test('joins wrapped names and drops the "(Approx. …)" weight range', () {
      final byNo = {
        for (final l in InvoiceParser.parse(_zepto).allLines) l.srNo: l,
      };
      expect(byNo[4]!.name, 'Cauliflower 1 pc');
      expect(byNo[21]!.name, 'Tender Coconut 1 pc');
      expect(byNo[26]!.name, 'MAGGI 2- Minute Instant Masala Noodles 560g');
      expect(byNo[28]!.name, 'Mint - Cleaned, without roots 100 g');
      expect(byNo[29]!.name, 'Guava 4 pcs');
      expect(byNo[32]!.name, 'Cucumber Kheera');
      expect(
        byNo[34]!.name,
        'Nan Pro Stage 3 Follow-Up Formula After 12 Months 400 g',
      );
      // Names on one line are untouched.
      expect(byNo[17]!.name, 'Jk Poppy Seed(Posta) 100 g');
      expect(byNo[9]!.name, 'Banana Elaichi / Yelakki 500 g');
    });

    test('quantity is packs; discount is the rate × qty minus taxable', () {
      final byNo = {
        for (final l in InvoiceParser.parse(_zepto).allLines) l.srNo: l,
      };
      final pomegranate = byNo[10]!;
      expect(pomegranate.packs, 2);
      expect(pomegranate.mrpPaise, 18300);
      expect(pomegranate.discountPaise, 36600 - 26400);
      expect(pomegranate.totalPaise, 26400);

      final coconut = byNo[21]!;
      expect(coconut.packs, 3);
      expect(coconut.totalPaise, 22500);
    });

    test('self-check reports a row it could not read', () {
      final text = _zepto.replaceFirst(
        RegExp(r'2 Gooseberry \(Amla\) 250 g 08103000[^\n]*\n'),
        '',
      );
      final bundle = InvoiceParser.parse(text);
      expect(bundle.allLines, hasLength(33));
      expect(
        bundle.selfCheckWarnings,
        [
          'Invoice C190624-626197: read items worth ₹4150 of ₹4231. '
              'Add the rest manually.',
        ],
      );
    });

    test('line endings do not matter (CRLF from pdfrx, LF elsewhere)', () {
      final lf = _zepto.replaceAll('\r\n', '\n');
      expect(lf.contains('\r'), isFalse);
      final bundle = ZeptoInvoiceParser.parse(lf);
      expect(bundle.allLines, hasLength(34));
      expect(bundle.totalUnits, 40);
      expect(bundle.selfCheckWarnings, isEmpty);
    });
  });

  test('cleanStoreItemName', () {
    expect(
      cleanStoreItemName('Apple Shimla 4 pcs (Approx. 450g - 550g)'),
      'Apple Shimla 4 pcs',
    );
    expect(
      cleanStoreItemName('Pomegranate 2 pcs (Approx. 350g -'),
      'Pomegranate 2 pcs',
    );
    expect(cleanStoreItemName('Gooseberry (Amla) 250 g'),
        'Gooseberry (Amla) 250 g');
  });

  group('InvoiceImporter with Instamart and Zepto', () {
    late AppDatabase db;
    late PantryRepository repo;
    late InvoiceImporter importer;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      repo = PantryRepository(db);
      importer = InvoiceImporter(
        repository: repo,
        catalog: PantryCatalog.fromJsonString(
          File('assets/catalog.json').readAsStringSync(),
        ),
        pdfTextExtractor: _NoPdf(),
      );
    });

    tearDown(() => db.close());

    Future<void> save(ImportDraft draft) => repo.saveImportedOrder(
          source: draft.source,
          externalOrderId: draft.externalOrderId,
          invoiceNumbers: draft.invoiceNumbers,
          itemUnits: draft.itemUnits,
          totalAmountPaise: draft.totalAmountPaise,
          orderedAt: draft.orderedAt,
          items: draft.items.map((i) => i.toOrderDraftItem()).toList(),
          appendToOrderId: draft.appendToOrderId,
        );

    test('Zepto: store source, pack sizes from names, duplicate check',
        () async {
      final draft = await importer.prepareFromExtractedText(_zepto);
      expect(draft.parseErrorMessage, isNull);
      expect(draft.source, 'zepto_invoice');
      expect(draft.externalOrderId, '9A25AKSPC62713');
      expect(draft.items, hasLength(34));
      expect(draft.itemUnits, 40);
      expect(draft.totalAmountPaise, 423826);

      final tomato =
          draft.items.firstWhere((i) => i.name == 'Organic Tomato 500 g');
      expect(tomato.upc, isNull);
      expect(tomato.packSize, 500);
      expect(tomato.unit, 'g');
      expect(tomato.category, 'vegetable');

      final pomegranate =
          draft.items.firstWhere((i) => i.name == 'Pomegranate 2 pcs');
      expect(pomegranate.packs, 2);
      expect(pomegranate.packSize, 2);
      expect(pomegranate.unit, 'pc');

      await save(draft);
      final orders = await repo.watchOrders().first;
      expect(orders.single.source, 'zepto_invoice');
      expect(orders.single.totalAmountPaise, 423826);

      final again = await importer.prepareFromExtractedText(_zepto);
      expect(again.duplicateOrder, isNotNull);
      expect(again.items, isEmpty);
    });

    test('Instamart: one item, order total includes fees', () async {
      final draft = await importer.prepareFromExtractedText(_instamart);
      expect(draft.source, 'instamart_invoice');
      expect(draft.items.single.name, 'Amul Gold Pasteurised Full Cream Milk');
      expect(draft.items.single.packs, 2);
      expect(draft.items.single.category, 'dairy');
      expect(draft.invoiceNumbers, hasLength(2));

      await save(draft);
      final again = await importer.prepareFromExtractedText(_instamart);
      expect(again.duplicateOrder, isNotNull);
    });

    test('a product bought on Zepto is reused when bought again', () async {
      await save(await importer.prepareFromExtractedText(_zepto));
      final before = await db.select(db.products).get();

      // Same invoice under a new order number: products match by name.
      final reorder = _zepto
          .replaceAll('9A25AKSPC62713', '9B00AAAAA00001')
          .replaceAll('C190624-626197', 'C010724-000001')
          .replaceAll('ZPWB062400167350', 'ZPWB070100000001');
      await save(await importer.prepareFromExtractedText(reorder));

      final after = await db.select(db.products).get();
      expect(after.length, before.length);
      expect(await db.select(db.stockBatches).get(), hasLength(68));
    });
  });
}
