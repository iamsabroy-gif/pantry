import 'store_invoice_parsers.dart';
import 'units.dart';

/// The grocery app an invoice comes from.
enum InvoiceStore {
  blinkit('Blinkit', 'blinkit_invoice'),
  instamart('Instamart', 'instamart_invoice'),
  zepto('Zepto', 'zepto_invoice');

  const InvoiceStore(this.label, this.source);

  final String label;

  /// Stored in `orders.source`.
  final String source;

  static InvoiceStore? fromSource(String source) {
    for (final store in values) {
      if (store.source == source) return store;
    }
    return null;
  }
}

class InvoiceParseException implements Exception {
  const InvoiceParseException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ParsedInvoiceLine {
  const ParsedInvoiceLine({
    required this.srNo,
    required this.upc,
    required this.name,
    required this.hsn,
    required this.mrpPaise,
    required this.discountPaise,
    required this.packs,
    required this.totalPaise,
  });

  final int srNo;

  /// Blinkit only; Instamart and Zepto invoices carry no barcode.
  final String? upc;
  final String name;
  final String hsn;
  final int mrpPaise;
  final int discountPaise;
  final int packs;
  final int totalPaise;
}

class ParsedInvoice {
  const ParsedInvoice({
    required this.invoiceNumber,
    required this.orderId,
    required this.invoiceDate,
    required this.lines,
    this.summaryUnits,
    this.summaryTotalPaise,
    this.expectedItemsPaise,
    this.readItemsPaise,
  });

  final String invoiceNumber;
  final String orderId;
  final DateTime invoiceDate;
  final List<ParsedInvoiceLine> lines;
  final int? summaryUnits;
  final int? summaryTotalPaise;

  /// The invoice's own items total ("Invoice Value", "Item Total"), for
  /// invoices that print no unit count (Instamart, Zepto).
  final int? expectedItemsPaise;

  /// Sum of the item rows read, fees included, to compare with
  /// [expectedItemsPaise].
  final int? readItemsPaise;

  int get parsedPacksSum => lines.fold(0, (sum, l) => sum + l.packs);

  int get effectiveUnits => summaryUnits ?? parsedPacksSum;

  int get effectiveTotalPaise =>
      summaryTotalPaise ?? lines.fold(0, (sum, l) => sum + l.totalPaise);

  String? get selfCheckWarning {
    if (summaryUnits != null && parsedPacksSum != summaryUnits) {
      return 'Invoice $invoiceNumber: read $parsedPacksSum of $summaryUnits units. Add the rest manually.';
    }
    if (expectedItemsPaise != null &&
        (readItemsPaise ?? 0) != expectedItemsPaise) {
      return 'Invoice $invoiceNumber: read items worth '
          '${PantryUnits.formatPaise(readItemsPaise ?? 0)} of '
          '${PantryUnits.formatPaise(expectedItemsPaise!)}. Add the rest manually.';
    }
    return null;
  }
}

class ParsedInvoiceBundle {
  const ParsedInvoiceBundle({
    this.store = InvoiceStore.blinkit,
    required this.orderId,
    required this.invoiceDate,
    required this.invoices,
    this.hasMixedOrderIds = false,
  });

  final InvoiceStore store;
  final String orderId;
  final DateTime invoiceDate;
  final List<ParsedInvoice> invoices;
  final bool hasMixedOrderIds;

  List<ParsedInvoiceLine> get allLines =>
      invoices.expand((inv) => inv.lines).toList();

  int get totalUnits =>
      invoices.fold(0, (sum, inv) => sum + inv.effectiveUnits);

  int get totalAmountPaise =>
      invoices.fold(0, (sum, inv) => sum + inv.effectiveTotalPaise);

  List<String> get selfCheckWarnings =>
      invoices.map((inv) => inv.selfCheckWarning).whereType<String>().toList();
}

/// Pure-Dart parser for tax invoice PDF text from Blinkit, Swiggy Instamart
/// and Zepto.
class InvoiceParser {
  InvoiceParser._();

  static const notSupportedMessage =
      'Not a Blinkit, Instamart or Zepto invoice';

  static final RegExp _invoiceNumberRegex = RegExp(
    r'Invoice Number:\s*(\S+)',
    caseSensitive: false,
  );
  static final RegExp _orderIdRegex = RegExp(
    r'Order Id\s*:\s*(\d+)',
    caseSensitive: false,
  );
  static final RegExp _invoiceDateRegex = RegExp(
    r'Invoice Date\s*:\s*(\d{4}-\d{2}-\d{2})',
    caseSensitive: false,
  );
  static final RegExp _itemRowRegex = RegExp(
    r'(?<!\S)(\d{1,3}) (.+?) ?\(HSN-? ?(\d{8})\) ?(\d+\.\d{2}) (\d+\.\d{2}) (\d+) (\d+\.\d{2})(?: \d+\.\d{2}){6} (\d+\.\d{2})',
  );
  static final RegExp _descOnlyRegex = RegExp(
    r'(?<!\S)(?:(\d{1,3}) )?(\d{6,14}(?: \d{1,5})? [A-Za-z0-9](?:(?!\b\d{6,14}\b).)*?) ?\(HSN-? ?(\d{8})\)',
  );
  static final RegExp _numsOnlyRegex = RegExp(
    r'(?<!\S)(\d+\.\d{2}) (\d+\.\d{2}) (\d+) (\d+\.\d{2})(?: \d+\.\d{2}){6} (\d+\.\d{2})(?!\S)',
  );
  static final RegExp _summaryRegex = RegExp(
    r'Total (\d+) (\d+\.\d{2})(?: \d+\.\d{2})* (\d+\.\d{2})',
  );
  static final RegExp _packTypeSuffixRegex = RegExp(
    r'\s*\((?:Pack|Pouch|Tetra Pak|Packet|Bottle|Box|Jar|Can|Bag)\)\s*$',
    caseSensitive: false,
  );

  /// Works out which store [rawText] comes from and parses it.
  static ParsedInvoiceBundle parse(String rawText) {
    try {
      if (InstamartInvoiceParser.looksLike(rawText)) {
        return InstamartInvoiceParser.parse(rawText);
      }
      if (ZeptoInvoiceParser.looksLike(rawText)) {
        return ZeptoInvoiceParser.parse(rawText);
      }
      return _parseBlinkit(rawText);
    } on InvoiceParseException {
      throw const InvoiceParseException(notSupportedMessage);
    }
  }

  static ParsedInvoiceBundle _parseBlinkit(String rawText) {
    final collapsed = rawText
        // PDFium (pdfrx, used on the phone) marks a hyphen at a line wrap as
        // U+0002, e.g. "(HSN\u000207091000)"; pdftotext restores the "-".
        .replaceAll('\u0002', '-')
        .replaceAll(RegExp(r'[\u0000-\u0008\u000B\u000C\u000E-\u001F]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (collapsed.isEmpty) {
      throw const InvoiceParseException('Not a Blinkit invoice');
    }

    final blocks = collapsed
        .split(RegExp(r'(?=Tax Invoice\b)'))
        .where((b) => _orderIdRegex.hasMatch(b))
        .toList();

    if (blocks.isEmpty) {
      throw const InvoiceParseException('Not a Blinkit invoice');
    }

    String? primaryOrderId;
    var hasMixedOrderIds = false;
    final invoices = <ParsedInvoice>[];

    for (final block in blocks) {
      final orderId = _orderIdRegex.firstMatch(block)?.group(1);
      if (orderId == null) continue;

      if (primaryOrderId == null) {
        primaryOrderId = orderId;
      } else if (orderId != primaryOrderId) {
        hasMixedOrderIds = true;
        continue;
      }

      final invoiceNumber =
          _invoiceNumberRegex.firstMatch(block)?.group(1) ?? 'UNKNOWN';
      final dateMatch = _invoiceDateRegex.firstMatch(block);
      final dateStr = dateMatch?.group(1);
      final invoiceDate = dateStr != null
          ? DateTime.parse(dateStr)
          : DateTime.now();

      final bodyStart = dateMatch != null ? dateMatch.end : 0;
      final annexIdx = block.indexOf('Annexure', bodyStart);
      final termsIdx = block.indexOf('Terms & Conditions', bodyStart);
      var bodyEnd = block.length;
      if (annexIdx != -1 && annexIdx < bodyEnd) bodyEnd = annexIdx;
      if (termsIdx != -1 && termsIdx < bodyEnd) bodyEnd = termsIdx;
      final itemBody = block.substring(bodyStart, bodyEnd);

      final lines = _parseBlockLines(itemBody);

      int? summaryUnits;
      int? summaryTotalPaise;
      final summaryMatch = _summaryRegex.firstMatch(itemBody);
      if (summaryMatch != null) {
        summaryUnits = int.tryParse(summaryMatch.group(1)!);
        summaryTotalPaise = parsePaise(summaryMatch.group(3)!);
      } else {
        final splitUnitsMatch = RegExp(r'(?<!\S)(\d+) (\d+\.\d{2}) Total\b')
            .firstMatch(itemBody);
        if (splitUnitsMatch != null) {
          summaryUnits = int.tryParse(splitUnitsMatch.group(1)!);
        }
        final totalBeforeWords = RegExp(r'Total (\d+\.\d{2}) Amount in Words:')
            .firstMatch(itemBody);
        if (totalBeforeWords != null) {
          summaryTotalPaise = parsePaise(totalBeforeWords.group(1)!);
        } else {
          final afterWords = RegExp(
            r'Amount in Words:.*?(?:\d+\.\d{2} )*(\d+\.\d{2})(?= (?:Blink Commerce|Authorised Signatory|Whether the tax)|$)',
          ).firstMatch(itemBody);
          if (afterWords != null) {
            summaryTotalPaise = parsePaise(afterWords.group(1)!);
          }
        }
      }

      invoices.add(
        ParsedInvoice(
          invoiceNumber: invoiceNumber,
          orderId: orderId,
          invoiceDate: invoiceDate,
          lines: lines,
          summaryUnits: summaryUnits,
          summaryTotalPaise: summaryTotalPaise,
        ),
      );
    }

    if (invoices.isEmpty || primaryOrderId == null) {
      throw const InvoiceParseException('Not a Blinkit invoice');
    }

    return ParsedInvoiceBundle(
      orderId: primaryOrderId,
      invoiceDate: invoices.first.invoiceDate,
      invoices: invoices,
      hasMixedOrderIds: hasMixedOrderIds,
    );
  }

  static List<ParsedInvoiceLine> _parseBlockLines(String block) {
    final descMatches = <_ParsedDesc>[];
    var autoSr = 1;
    for (final m in _descOnlyRegex.allMatches(block)) {
      final srNo = m.group(1) != null ? int.parse(m.group(1)!) : autoSr;
      autoSr = srNo + 1;
      final middle = m.group(2)!.trim();
      final hsn = m.group(3)!;
      final split = _splitUpcAndDescription(middle);
      if (split == null) continue;
      if (split.description.toLowerCase().contains(
        'delivery and other charges',
      )) {
        continue;
      }
      final cleanedName = stripPackType(split.description);
      if (cleanedName.isEmpty) continue;
      descMatches.add(
        _ParsedDesc(srNo: srNo, upc: split.upc, name: cleanedName, hsn: hsn),
      );
    }

    final inlineLines = <ParsedInvoiceLine>[];
    for (final match in _itemRowRegex.allMatches(block)) {
      final srNo = int.parse(match.group(1)!);
      final middle = match.group(2)!.trim();
      final hsn = match.group(3)!;
      final split = _splitUpcAndDescription(middle);
      if (split == null) continue;
      if (split.description.toLowerCase().contains(
        'delivery and other charges',
      )) {
        continue;
      }
      final cleanedName = stripPackType(split.description);
      if (cleanedName.isEmpty) continue;
      inlineLines.add(
        ParsedInvoiceLine(
          srNo: srNo,
          upc: split.upc,
          name: cleanedName,
          hsn: hsn,
          mrpPaise: parsePaise(match.group(4)!),
          discountPaise: parsePaise(match.group(5)!),
          packs: int.parse(match.group(6)!),
          totalPaise: parsePaise(match.group(8)!),
        ),
      );
    }

    if (inlineLines.isNotEmpty && inlineLines.length == descMatches.length) {
      return inlineLines;
    }

    final numMatches = _numsOnlyRegex.allMatches(block).toList();
    final count = descMatches.length < numMatches.length
        ? descMatches.length
        : numMatches.length;
    final paired = <ParsedInvoiceLine>[];
    for (var i = 0; i < count; i++) {
      final d = descMatches[i];
      final n = numMatches[i];
      paired.add(
        ParsedInvoiceLine(
          srNo: d.srNo,
          upc: d.upc,
          name: d.name,
          hsn: d.hsn,
          mrpPaise: parsePaise(n.group(1)!),
          discountPaise: parsePaise(n.group(2)!),
          packs: int.parse(n.group(3)!),
          totalPaise: parsePaise(n.group(5)!),
        ),
      );
    }
    return paired;
  }

  /// Joins digit groups after `Sr. no` until at least 12 digits (max 14),
  /// stopping before swallowing a product name starting with digits (e.g. "24 Mantra Atta").
  static ({String upc, String description})? _splitUpcAndDescription(
    String middle,
  ) {
    final tokens = middle.split(' ');
    final upcBuf = StringBuffer();
    var idx = 0;

    while (idx < tokens.length) {
      final tok = tokens[idx];
      if (!RegExp(r'^\d+$').hasMatch(tok)) break;
      if (upcBuf.length >= 12) break;
      if (upcBuf.length + tok.length > 14 && upcBuf.isNotEmpty) break;
      upcBuf.write(tok);
      idx++;
    }

    final upc = upcBuf.toString();
    final description = tokens.sublist(idx).join(' ').trim();
    if (upc.length < 10 || description.isEmpty) {
      return null;
    }
    return (upc: upc, description: description);
  }

  static String stripPackType(String description) {
    return description.replaceFirst(_packTypeSuffixRegex, '').trim();
  }

  /// Parses `"830.57"` into `83057` paise without floating-point arithmetic.
  static int parsePaise(String decimalStr) {
    final parts = decimalStr.trim().split('.');
    final rupees = int.parse(parts[0]);
    final paise = parts.length > 1
        ? int.parse(parts[1].padRight(2, '0').substring(0, 2))
        : 0;
    return rupees * 100 + paise;
  }
}

class _ParsedDesc {
  const _ParsedDesc({
    required this.srNo,
    required this.upc,
    required this.name,
    required this.hsn,
  });

  final int srNo;
  final String upc;
  final String name;
  final String hsn;
}
