import 'package:intl/intl.dart';

class ReorderItemInput {
  const ReorderItemInput({
    required this.name,
    required this.packs,
    this.isTicked = false,
  });

  final String name;
  final int packs;
  final bool isTicked;
}

/// Formats and paginates the re-order list for plain text and clean PNG export.
class ReorderExporter {
  ReorderExporter._();

  static final RegExp _packTypeSuffixRegex = RegExp(
    r'\s*\((?:Pack|Pouch|Tetra Pak|Packet|Bottle|Box|Jar|Can|Bag)\)\s*$',
    caseSensitive: false,
  );

  static String cleanName(String raw) {
    return raw.trim().replaceFirst(_packTypeSuffixRegex, '').trim();
  }

  /// Produces the export lines:
  /// - Header: `Pantry re-order, yyyy-MM-dd`
  /// - One item per line for unticked items: `<name> × <packs>`
  static List<String> toLines(
    List<ReorderItemInput> items, {
    DateTime? date,
  }) {
    final unticked = items.where((i) => !i.isTicked).toList();
    if (unticked.isEmpty) return const [];

    final dateStr = DateFormat('yyyy-MM-dd').format(date ?? DateTime.now());
    return [
      'Pantry re-order, $dateStr',
      for (final item in unticked)
        '${cleanName(item.name)} × ${item.packs > 0 ? item.packs : 1}',
    ];
  }

  /// Splits [lines] into pages of up to [maxLinesPerPage] lines each (default 15).
  static List<List<String>> paginateForImages(
    List<String> lines, {
    int maxLinesPerPage = 15,
  }) {
    if (lines.isEmpty) return const [];
    final pages = <List<String>>[];
    for (var i = 0; i < lines.length; i += maxLinesPerPage) {
      final end = (i + maxLinesPerPage < lines.length)
          ? i + maxLinesPerPage
          : lines.length;
      pages.add(lines.sublist(i, end));
    }
    return pages;
  }
}
