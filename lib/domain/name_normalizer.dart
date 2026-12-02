import 'units.dart';

/// Result of normalizing a product name and extracting any embedded pack size.
class NormalizedName {
  const NormalizedName({
    required this.displayName,
    required this.matchKey,
    this.extractedQty,
    this.extractedUnit,
  });

  final String displayName;
  final String matchKey;
  final double? extractedQty;
  final String? extractedUnit;
}

/// Normalizes product names and extracts embedded quantities/units.
class NameNormalizer {
  NameNormalizer._();

  static final RegExp _sizeRegex = RegExp(
    r'(\d+(?:\.\d+)?)\s*(kg|g|gm|ml|l|ltr|litre|pc|pcs|pieces?)\b',
    caseSensitive: false,
  );

  static final RegExp _whitespaceRegex = RegExp(r'\s+');
  static final RegExp _punctRegex = RegExp(r'[^\w\s]');

  /// Collapses whitespace for display, extracts the first size token if present,
  /// and produces a punctuation-stripped lowercase [matchKey] for deduplication.
  static NormalizedName normalize(String rawName) {
    final displayName = rawName.trim().replaceAll(_whitespaceRegex, ' ');

    double? qty;
    String? unit;
    var withoutSize = displayName;

    final match = _sizeRegex.firstMatch(displayName);
    if (match != null) {
      qty = double.tryParse(match.group(1)!);
      unit = PantryUnits.normalize(match.group(2)!);
      withoutSize = displayName.replaceFirst(_sizeRegex, ' ');
    }

    final matchKey = withoutSize
        .toLowerCase()
        .replaceAll(_punctRegex, ' ')
        .replaceAll(_whitespaceRegex, ' ')
        .trim();

    return NormalizedName(
      displayName: displayName,
      matchKey: matchKey.isEmpty ? displayName.toLowerCase() : matchKey,
      extractedQty: qty,
      extractedUnit: unit,
    );
  }
}
