import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:testapp/domain/invoice_parser.dart';
import 'package:testapp/services/pdf_text_extractor.dart';

/// Runs the app's real extractor (pdfrx) on the real invoice, then the parser.
/// The PDF holds personal data and is git-ignored, so this skips without it.
void main() {
  final pdf = File('test/fixtures/private/blinkit_invoice_4147929743.pdf');

  test(
    'pdfrx text of the real invoice parses to 15 lines / 16 units / ₹925',
    () async {
      final text = await PdfrxTextExtractor(useFlutterInit: false)
          .extractText(await pdf.readAsBytes());
      if (Platform.environment['DUMP_PDF_TEXT'] == '1') {
        File('build/pdfrx_invoice.txt').writeAsStringSync(text);
      }

      final bundle = InvoiceParser.parse(text);
      expect(bundle.selfCheckWarnings, isEmpty);
      expect(bundle.allLines, hasLength(15));
      expect(bundle.allLines.fold<int>(0, (s, l) => s + l.packs), 16);
      expect(bundle.totalAmountPaise, 92500);
    },
    skip: pdf.existsSync() ? false : 'private invoice PDF not present',
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
