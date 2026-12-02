import 'dart:typed_data';

import 'package:pdfrx/pdfrx.dart';

class PdfExtractionException implements Exception {
  const PdfExtractionException(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract class PdfTextExtractor {
  Future<String> extractText(Uint8List pdfBytes);
}

class PdfrxTextExtractor implements PdfTextExtractor {
  PdfrxTextExtractor({this.useFlutterInit = true});

  final bool useFlutterInit;

  @override
  Future<String> extractText(Uint8List pdfBytes) async {
    if (pdfBytes.isEmpty) {
      throw const PdfExtractionException('The selected file is empty.');
    }

    if (useFlutterInit) {
      await pdfrxFlutterInitialize();
    } else {
      pdfrxInitialize();
    }

    final PdfDocument doc;
    try {
      doc = await PdfDocument.openData(pdfBytes);
    } catch (e) {
      final msg = e.toString().toLowerCase();
      if (msg.contains('password') || msg.contains('encrypt')) {
        throw const PdfExtractionException(
          'This PDF is password-protected and cannot be read.',
        );
      }
      throw const PdfExtractionException("Couldn't read this PDF.");
    }

    try {
      if (doc.pages.isEmpty) {
        throw const PdfExtractionException('The PDF has no pages.');
      }

      final buffer = StringBuffer();
      for (final page in doc.pages) {
        final rawText = await page.loadText();
        final text = rawText?.fullText ?? '';
        if (text.trim().isNotEmpty) {
          if (buffer.isNotEmpty) buffer.writeln();
          buffer.write(text);
        }
      }

      final result = buffer.toString().trim();
      if (result.isEmpty) {
        throw const PdfExtractionException(
          'No text found in this PDF (it may be scanned or image-only).',
        );
      }
      return result;
    } finally {
      await doc.dispose();
    }
  }
}
