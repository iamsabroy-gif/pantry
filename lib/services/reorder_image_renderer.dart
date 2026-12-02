import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Renders a page of re-order lines as clean black text on a white background
/// (font >= 28 px, generous line spacing) so list-scan/OCR reads it reliably.
class ReorderImageRenderer {
  ReorderImageRenderer._();

  static Future<Uint8List> renderPagePng(List<String> lines) async {
    const double width = 1080;
    const double horizontalPadding = 64;
    const double verticalPadding = 64;
    const double fontSize = 30;
    const double lineSpacing = 22;

    final painters = <TextPainter>[];
    var totalHeight = verticalPadding * 2;

    for (var i = 0; i < lines.length; i++) {
      final isHeader = i == 0 && lines[i].startsWith('Pantry re-order');
      final painter = TextPainter(
        text: TextSpan(
          text: lines[i],
          style: TextStyle(
            color: Colors.black,
            fontSize: isHeader ? 34 : fontSize,
            fontWeight: isHeader ? FontWeight.bold : FontWeight.normal,
            height: 1.3,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: width - horizontalPadding * 2);

      painters.add(painter);
      totalHeight += painter.height;
      if (i < lines.length - 1) {
        totalHeight += lineSpacing;
      }
    }

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    canvas.drawRect(
      Rect.fromLTWH(0, 0, width, totalHeight),
      Paint()..color = Colors.white,
    );

    var y = verticalPadding;
    for (var i = 0; i < painters.length; i++) {
      painters[i].paint(canvas, Offset(horizontalPadding, y));
      y += painters[i].height + lineSpacing;
    }

    final picture = recorder.endRecording();
    final image = await picture.toImage(width.ceil(), totalHeight.ceil());
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData!.buffer.asUint8List();
  }
}
