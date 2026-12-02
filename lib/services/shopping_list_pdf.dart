// feature: shop-on-store
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// A plain PDF with one item name per line, for a store's "find items"
/// upload (Blinkit reads each line as a search).
///
/// Deliberately bare: no title, dates or quantities, which a store could
/// mistake for products.
class ShoppingListPdf {
  ShoppingListPdf._();

  static Future<Uint8List> build(List<String> itemNames) {
    final doc = pw.Document(compress: false, title: 'Shopping list');
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(48),
        build: (_) => [
          for (final name in itemNames)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 14),
              child: pw.Text(name, style: const pw.TextStyle(fontSize: 16)),
            ),
        ],
      ),
    );
    return doc.save();
  }
}
