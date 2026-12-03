import 'invoice_parser.dart';

/// Parsers for Swiggy Instamart and Zepto tax invoice PDFs.
///
/// Both read the text PDFium (pdfrx) produces on the phone. In that text each
/// item's HSN code and numbers sit on one line, but a long name wraps: its
/// first part is on (or just above) the numbers line and the rest comes on the
/// line(s) after it, e.g.
///
/// ```
/// 4 Cauliflower 1 pc (Approx. 250g - 07041000 1 64.0 25.0% 48.0 ... 48.0
/// 400g)
/// 5 Mango Himsagar 3 piece 08045029 1 97.0 24.74% 73.0 ... 73.0
/// ```
///
/// So each row is anchored on its numbers, and the lines between two rows are
/// split into the tail of the previous name and the head of the next one.

const _num = r'\d+(?:\.\d+)?';

/// Prepares extracted text: drops PDFium control characters and carriage
/// returns, and collapses runs of spaces, but keeps line breaks.
String _tidy(String raw) => raw
    .replaceAll('\u0002', '-')
    .replaceAll('\r', '')
    .replaceAll(RegExp(r'[\u0000-\u0008\u000B\u000C\u000E-\u001F]'), ' ')
    .replaceAll(RegExp(r'[ \t ]+'), ' ');

/// A service line (delivery fee, membership, ...) rather than goods.
/// Service codes (SAC) all start with 99.
bool _isServiceCode(String hsn) => hsn.startsWith('99');

class _Row {
  _Row(this.srNo, this.head, this.tail);

  final int srNo;
  final String head;
  final RegExpMatch tail;
  final List<String> continuation = [];

  String get name => cleanStoreItemName([head, ...continuation].join(' '));
}

/// Strips weight-range notes and stray punctuation from an Instamart/Zepto
/// item name: "Cauliflower 1 pc (Approx. 250g - 400g)" → "Cauliflower 1 pc".
/// The size ("1 pc", "500 g") stays: the review screen reads the pack size
/// from it.
String cleanStoreItemName(String raw) {
  var name = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
  name = name.replaceFirst(
    RegExp(r'\s*\(\s*Approx\b[^)]*\)?\s*$', caseSensitive: false),
    '',
  );
  return name.replaceFirst(RegExp(r'[\s\-–,/]+$'), '').trim();
}

final _rowStart = RegExp(r'^(\d{1,3})\.?(?:\s|$)');

/// Words that mark a line as not part of an item name (totals, headers,
/// page furniture).
final _stopLine = RegExp(
  r':|\b(?:Total|Invoice|Subtotal|GSTIN|FSSAI|Handling|Annexure|ANNEXURE|'
  r'Page|Limited|LTD|Description|Amount|Taxes|Whether|Bill To|Ship To)\b',
  caseSensitive: false,
);
final _numbersOnly = RegExp(r'^[\d.,%\s\-]+$');

/// Up to two leading lines of [lines] that continue an item name.
List<String> _continuationLines(Iterable<String> lines) {
  final out = <String>[];
  for (final raw in lines) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    if (_stopLine.hasMatch(line) || _numbersOnly.hasMatch(line)) break;
    out.add(line);
    if (out.length == 2) break;
  }
  return out;
}

/// Finds every row in [body] by its numbers ([tailRegex]) and works out the
/// serial number and full name of each.
List<_Row> _readRows(String body, RegExp tailRegex) {
  final rows = <_Row>[];
  var cursor = 0;
  for (final tail in tailRegex.allMatches(body)) {
    final lines = body.substring(cursor, tail.start).split('\n');
    final expectedSr = rows.isEmpty ? 1 : rows.last.srNo + 1;

    // The row starts at the last line opening with the expected serial
    // number; failing that, the last line opening with any number.
    var startLine = -1;
    int? srNo;
    for (var i = lines.length - 1; i >= 0; i--) {
      final m = _rowStart.firstMatch(lines[i].trim());
      if (m == null) continue;
      final value = int.parse(m.group(1)!);
      if (value == expectedSr) {
        startLine = i;
        srNo = value;
        break;
      }
      if (startLine == -1) {
        startLine = i;
        srNo = value;
      }
    }

    String head;
    if (startLine == -1) {
      // No line breaks to go by: the whole gap is this row's name.
      head = lines.join(' ');
      srNo = expectedSr;
    } else {
      if (rows.isNotEmpty) {
        rows.last.continuation.addAll(
          _continuationLines(lines.sublist(0, startLine)),
        );
      }
      head = lines
          .sublist(startLine)
          .join(' ')
          .trim()
          .replaceFirst(_rowStart, '');
    }

    rows.add(_Row(srNo!, head.trim(), tail));
    cursor = tail.end;
  }
  if (rows.isNotEmpty) {
    rows.last.continuation.addAll(
      _continuationLines(body.substring(cursor).split('\n')),
    );
  }
  return rows;
}

int? _paiseOf(RegExpMatch? m, [int group = 1]) =>
    m == null ? null : InvoiceParser.parsePaise(m.group(group)!);

DateTime? _dmy(RegExpMatch? m) => m == null
    ? null
    : DateTime(
        int.parse(m.group(3)!),
        int.parse(m.group(2)!),
        int.parse(m.group(1)!),
      );

/// Text of each invoice in [text], cut at every [invoiceNumber] match.
List<({String number, String text})> _invoiceBlocks(
  String text,
  RegExp invoiceNumber,
) {
  final starts = invoiceNumber.allMatches(text).toList();
  return [
    for (var i = 0; i < starts.length; i++)
      (
        number: starts[i].group(1)!,
        text: text.substring(
          starts[i].start,
          i + 1 < starts.length ? starts[i + 1].start : text.length,
        ),
      ),
  ];
}

/// Swiggy Instamart.
///
/// One PDF holds the goods invoice from the seller (e.g. "PJTJ Technologies")
/// and a second invoice from Swiggy Instamart for the small-cart and delivery
/// fees. The goods table reads:
/// `Sr | Description | Quantity | UQC | HSN | Taxable value | Discount |
/// Net taxable | CGST% | CGST | SGST% | SGST | Cess% | Cess | Add. cess | Total`,
/// with whole-rupee amounts ("72").
class InstamartInvoiceParser {
  InstamartInvoiceParser._();

  static bool looksLike(String text) =>
      text.contains('Date of Invoice') &&
      (text.contains('Description of Goods') ||
          text.toLowerCase().contains('instamart'));

  static final _invoiceNo = RegExp(r'Invoice No\s*:\s*(\S+)');
  static final _orderId = RegExp(r'Order ID\s*:\s*(\d+)');
  static final _feeOrderId = RegExp(r'for Order (\d+)');
  static final _date = RegExp(r'Date of Invoice\s*:\s*(\d{2})-(\d{2})-(\d{4})');
  static final _row = RegExp(
    '(?<!\\S)(\\d{1,4}) ([A-Z]{2,5}) (\\d{6,8})((?: $_num%?){10}) ($_num)(?!\\S)',
  );
  static final _invoiceValue = RegExp('Invoice Value ($_num)');
  static final _handlingFee = RegExp('Handling Fee \\([^)]*\\) ($_num)');
  static final _feeInvoiceTotal = RegExp('Invoice Total ($_num)');

  static ParsedInvoiceBundle parse(String rawText) {
    final text = _tidy(rawText);
    final blocks = _invoiceBlocks(text, _invoiceNo);
    if (blocks.isEmpty) {
      throw const InvoiceParseException('Not an Instamart invoice');
    }
    final primaryOrderId =
        _orderId.firstMatch(text)?.group(1) ??
        _feeOrderId.firstMatch(text)?.group(1);
    if (primaryOrderId == null) {
      throw const InvoiceParseException('Not an Instamart invoice');
    }
    final fallbackDate = _dmy(_date.firstMatch(text)) ?? DateTime.now();

    // PDFium places the fee invoice's tax summary (with its "Invoice Total")
    // before that invoice's header, so fee totals are matched across the
    // whole text, in order.
    final feeTotals = _feeInvoiceTotal
        .allMatches(text)
        .map((m) => _paiseOf(m)!)
        .toList();
    var feeIndex = 0;

    final invoices = <ParsedInvoice>[];
    var mixed = false;
    for (final block in blocks) {
      final orderId =
          _orderId.firstMatch(block.text)?.group(1) ??
          _feeOrderId.firstMatch(block.text)?.group(1) ??
          primaryOrderId;
      if (orderId != primaryOrderId) {
        mixed = true;
        continue;
      }
      final date = _dmy(_date.firstMatch(block.text)) ?? fallbackDate;

      final valueMatch = _invoiceValue.firstMatch(block.text);
      final body = valueMatch == null
          ? block.text
          : block.text.substring(0, valueMatch.start);
      final rows = _readRows(body, _row);

      if (rows.isEmpty && valueMatch == null) {
        // Fees-only invoice (small cart, delivery): no items, but paid.
        invoices.add(
          ParsedInvoice(
            invoiceNumber: block.number,
            orderId: orderId,
            invoiceDate: date,
            lines: const [],
            summaryTotalPaise: feeIndex < feeTotals.length
                ? feeTotals[feeIndex++]
                : null,
          ),
        );
        continue;
      }

      final lines = <ParsedInvoiceLine>[];
      var readPaise = 0;
      for (final row in rows) {
        final t = row.tail;
        final total = InvoiceParser.parsePaise(t.group(5)!);
        readPaise += total;
        final hsn = t.group(3)!;
        if (_isServiceCode(hsn) || row.name.isEmpty) continue;
        final packs = int.parse(t.group(1)!);
        final nums = t.group(4)!.trim().split(' ');
        final taxable = InvoiceParser.parsePaise(nums[0].replaceAll('%', ''));
        lines.add(
          ParsedInvoiceLine(
            srNo: row.srNo,
            upc: null,
            name: row.name,
            hsn: hsn,
            mrpPaise: packs > 0 ? (taxable / packs).round() : taxable,
            discountPaise: InvoiceParser.parsePaise(
              nums[1].replaceAll('%', ''),
            ),
            packs: packs,
            totalPaise: total,
          ),
        );
      }

      final itemsValue = _paiseOf(valueMatch);
      final handling = _paiseOf(_handlingFee.firstMatch(block.text)) ?? 0;
      invoices.add(
        ParsedInvoice(
          invoiceNumber: block.number,
          orderId: orderId,
          invoiceDate: date,
          lines: lines,
          summaryTotalPaise: itemsValue == null ? null : itemsValue + handling,
          expectedItemsPaise: itemsValue,
          readItemsPaise: readPaise,
        ),
      );
    }

    if (invoices.isEmpty) {
      throw const InvoiceParseException('Not an Instamart invoice');
    }
    final goods = invoices.where((i) => i.expectedItemsPaise != null);
    return ParsedInvoiceBundle(
      store: InvoiceStore.instamart,
      orderId: primaryOrderId,
      invoiceDate:
          (goods.isNotEmpty ? goods.first : invoices.first).invoiceDate,
      invoices: invoices,
      hasMixedOrderIds: mixed,
    );
  }
}

/// Zepto.
///
/// One PDF can hold the goods invoice from the dark store's company (e.g.
/// "Commodum Groceries"), its handling-charge annexure, and separate invoices
/// for services such as the Zepto Pass membership. The table reads:
/// `SR | Item & Description | HSN | Qty | Rate | Disc.% | Taxable | CGST% |
/// SGST% | CGST | SGST | Cess | Cess amt | Total`.
class ZeptoInvoiceParser {
  ZeptoInvoiceParser._();

  static bool looksLike(String text) =>
      RegExp(r'Order No\s*:').hasMatch(text) &&
      (text.contains('Item & Description') ||
          text.toLowerCase().contains('zepto'));

  static final _invoiceNo = RegExp(r'Invoice No\.?\s*:\s*(\S+)');
  static final _orderNo = RegExp(r'Order No\s*:\s*([A-Za-z0-9]+)');
  static final _date = RegExp(r'\bDate\s*:\s*(\d{2})-(\d{2})-(\d{4})');
  static final _row = RegExp(
    '(?<!\\S)(\\d{6,8}) (\\d{1,3}) ($_num) ($_num)% ($_num) ($_num)% '
    '($_num)%(?: $_num%?){2,4} ($_num)(?!\\S)',
  );
  static final _itemTotal = RegExp('Item Total ($_num)');
  static final _invoiceValue = RegExp('Invoice Value ($_num)');

  static ParsedInvoiceBundle parse(String rawText) {
    final text = _tidy(rawText);
    final blocks = _invoiceBlocks(text, _invoiceNo);
    final primaryOrderId = _orderNo.firstMatch(text)?.group(1);
    if (blocks.isEmpty || primaryOrderId == null) {
      throw const InvoiceParseException('Not a Zepto invoice');
    }
    final fallbackDate = _dmy(_date.firstMatch(text)) ?? DateTime.now();

    final invoices = <ParsedInvoice>[];
    var mixed = false;
    for (final block in blocks) {
      final orderId =
          _orderNo.firstMatch(block.text)?.group(1) ?? primaryOrderId;
      if (orderId != primaryOrderId) {
        mixed = true;
        continue;
      }
      final date = _dmy(_date.firstMatch(block.text)) ?? fallbackDate;

      final totalMatch = _itemTotal.firstMatch(block.text);
      final body = totalMatch == null
          ? block.text
          : block.text.substring(0, totalMatch.start);
      final rows = _readRows(body, _row);

      final lines = <ParsedInvoiceLine>[];
      var readPaise = 0;
      for (final row in rows) {
        final t = row.tail;
        final total = InvoiceParser.parsePaise(t.group(8)!);
        readPaise += total;
        final hsn = t.group(1)!;
        // Zepto Pass and other services are paid for but aren't groceries.
        if (_isServiceCode(hsn) || row.name.isEmpty) continue;
        final packs = int.parse(t.group(2)!);
        final rate = InvoiceParser.parsePaise(t.group(3)!);
        final taxable = InvoiceParser.parsePaise(t.group(5)!);
        final discount = rate * packs - taxable;
        lines.add(
          ParsedInvoiceLine(
            srNo: row.srNo,
            upc: null,
            name: row.name,
            hsn: hsn,
            mrpPaise: rate,
            discountPaise: discount > 0 ? discount : 0,
            packs: packs,
            totalPaise: total,
          ),
        );
      }

      invoices.add(
        ParsedInvoice(
          invoiceNumber: block.number,
          orderId: orderId,
          invoiceDate: date,
          lines: lines,
          summaryTotalPaise: _paiseOf(_invoiceValue.firstMatch(block.text)),
          expectedItemsPaise: _paiseOf(totalMatch),
          readItemsPaise: rows.isEmpty ? null : readPaise,
        ),
      );
    }

    if (invoices.isEmpty) {
      throw const InvoiceParseException('Not a Zepto invoice');
    }
    final goods = invoices.where((i) => i.lines.isNotEmpty);
    return ParsedInvoiceBundle(
      store: InvoiceStore.zepto,
      orderId: primaryOrderId,
      invoiceDate:
          (goods.isNotEmpty ? goods.first : invoices.first).invoiceDate,
      invoices: invoices,
      hasMixedOrderIds: mixed,
    );
  }
}
