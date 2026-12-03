import 'package:flutter/foundation.dart';

import '../data/database.dart';
import '../data/pantry_repository.dart';
import '../domain/catalog.dart';
import '../domain/invoice_parser.dart';
import '../domain/name_normalizer.dart';
import 'pdf_text_extractor.dart';

class EditableDraftItem {
  EditableDraftItem({
    this.upc,
    required this.name,
    required this.category,
    required this.shelfLifeDays,
    required this.storage,
    required this.isStaple,
    required this.packs,
    required this.packSize,
    required this.unit,
    this.pricePaise,
    this.rememberPackSize = false,
  });

  final String? upc;
  String name;
  String category;
  int shelfLifeDays;
  String storage;
  bool isStaple;
  int packs;
  double packSize;
  String unit;
  int? pricePaise;
  bool rememberPackSize;

  OrderDraftItem toOrderDraftItem() {
    return OrderDraftItem(
      upc: upc,
      name: name.trim(),
      category: category,
      shelfLifeDays: shelfLifeDays,
      storage: storage,
      isStaple: isStaple,
      packs: packs,
      packSize: packSize,
      unit: unit,
      pricePaise: pricePaise,
      rememberPackSize: rememberPackSize,
    );
  }
}

class ImportDraft {
  const ImportDraft({
    required this.source,
    required this.invoiceNumbers,
    required this.orderedAt,
    required this.items,
    this.externalOrderId,
    this.itemUnits,
    this.totalAmountPaise,
    this.duplicateOrder,
    this.appendToOrderId,
    this.selfCheckWarnings = const [],
    this.parseErrorMessage,
    this.hasMixedOrderIds = false,
  });

  final String source;
  final String? externalOrderId;
  final List<String> invoiceNumbers;
  final int? itemUnits;
  final int? totalAmountPaise;
  final DateTime orderedAt;
  final Order? duplicateOrder;
  final String? appendToOrderId;
  final List<String> selfCheckWarnings;
  final String? parseErrorMessage;
  final bool hasMixedOrderIds;
  final List<EditableDraftItem> items;
}

class InvoiceImporter {
  InvoiceImporter({
    required this.repository,
    required this.catalog,
    required this.pdfTextExtractor,
  });

  final PantryRepository repository;
  final PantryCatalog catalog;
  final PdfTextExtractor pdfTextExtractor;

  Future<ImportDraft> prepareFromPdfBytes(Uint8List pdfBytes) async {
    try {
      final text = await pdfTextExtractor.extractText(pdfBytes);
      return await prepareFromExtractedText(text, useIsolate: true);
    } on PdfExtractionException catch (e) {
      return ImportDraft(
        source: InvoiceStore.blinkit.source,
        invoiceNumbers: const [],
        orderedAt: DateTime.now(),
        items: [],
        parseErrorMessage: e.message,
      );
    }
  }

  Future<ImportDraft> prepareFromExtractedText(
    String text, {
    bool useIsolate = false,
  }) async {
    final ParsedInvoiceBundle bundle;
    try {
      bundle = useIsolate
          ? await compute(InvoiceParser.parse, text)
          : InvoiceParser.parse(text);
    } on InvoiceParseException catch (e) {
      return ImportDraft(
        source: InvoiceStore.blinkit.source,
        invoiceNumbers: const [],
        orderedAt: DateTime.now(),
        items: [],
        parseErrorMessage:
            "${e.message}. Couldn't read this invoice. Add items manually.",
      );
    }

    final allInvoiceNumbers = bundle.invoices
        .map((inv) => inv.invoiceNumber)
        .toList();
    final dupCheck = await repository.checkOrderImport(
      bundle.orderId,
      allInvoiceNumbers,
    );

    if (dupCheck.allAlreadyImported && dupCheck.existingOrder != null) {
      return ImportDraft(
        source: bundle.store.source,
        externalOrderId: bundle.orderId,
        invoiceNumbers: allInvoiceNumbers,
        itemUnits: bundle.totalUnits,
        totalAmountPaise: bundle.totalAmountPaise,
        orderedAt: bundle.invoiceDate,
        duplicateOrder: dupCheck.existingOrder,
        items: const [],
      );
    }

    final invoicesToImport = dupCheck.existingOrder == null
        ? bundle.invoices
        : bundle.invoices
              .where(
                (inv) => dupCheck.newInvoiceNumbers.contains(inv.invoiceNumber),
              )
              .toList();

    final items = <EditableDraftItem>[];
    for (final inv in invoicesToImport) {
      for (final line in inv.lines) {
        items.add(await _buildDraftItem(line));
      }
    }

    final units = invoicesToImport.fold(0, (s, i) => s + i.effectiveUnits);
    final totalPaise = invoicesToImport.fold(
      0,
      (s, i) => s + i.effectiveTotalPaise,
    );
    final warnings = invoicesToImport
        .map((i) => i.selfCheckWarning)
        .whereType<String>()
        .toList();

    return ImportDraft(
      source: bundle.store.source,
      externalOrderId: bundle.orderId,
      invoiceNumbers: invoicesToImport.map((i) => i.invoiceNumber).toList(),
      itemUnits: units,
      totalAmountPaise: totalPaise,
      orderedAt: bundle.invoiceDate,
      appendToOrderId: dupCheck.existingOrder?.id,
      selfCheckWarnings: warnings,
      hasMixedOrderIds: bundle.hasMixedOrderIds,
      items: items,
    );
  }

  Future<EditableDraftItem> _buildDraftItem(ParsedInvoiceLine line) async {
    final norm = NameNormalizer.normalize(line.name);
    final existing = await repository.findProductForImport(
      upc: line.upc,
      matchKey: norm.matchKey,
    );

    if (existing != null) {
      return EditableDraftItem(
        upc: line.upc,
        name: norm.displayName,
        category: existing.category,
        shelfLifeDays: existing.shelfLifeDays,
        storage: existing.storage,
        isStaple: existing.isStaple,
        packs: line.packs,
        packSize: existing.defaultQty,
        unit: existing.defaultUnit,
        pricePaise: line.totalPaise,
      );
    }

    final match = catalog.lookup(norm.matchKey);
    return EditableDraftItem(
      upc: line.upc,
      name: norm.displayName,
      category: match.category,
      shelfLifeDays: match.shelfLifeDays,
      storage: match.storage,
      isStaple: match.isStaple,
      packs: line.packs,
      packSize: norm.extractedQty ?? match.defaultQty,
      unit: norm.extractedUnit ?? match.defaultUnit,
      pricePaise: line.totalPaise,
    );
  }
}
