import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

class CatalogRule {
  const CatalogRule({
    required this.keywords,
    required this.category,
    required this.days,
    required this.storage,
    required this.isStaple,
    required this.qty,
    required this.unit,
  });

  factory CatalogRule.fromJson(Map<String, dynamic> json) {
    return CatalogRule(
      keywords: (json['keywords'] as List<dynamic>)
          .map((e) => e.toString().toLowerCase())
          .toList(),
      category: json['category'] as String? ?? 'other',
      days: (json['days'] as num?)?.toInt() ?? 7,
      storage: json['storage'] as String? ?? 'counter',
      isStaple: json['staple'] as bool? ?? false,
      qty: (json['qty'] as num?)?.toDouble() ?? 1.0,
      unit: json['unit'] as String? ?? 'pc',
    );
  }

  final List<String> keywords;
  final String category;
  final int days;
  final String storage;
  final bool isStaple;
  final double qty;
  final String unit;
}

class CatalogMatch {
  const CatalogMatch({
    required this.category,
    required this.shelfLifeDays,
    required this.storage,
    required this.isStaple,
    required this.defaultQty,
    required this.defaultUnit,
  });

  static const CatalogMatch fallback = CatalogMatch(
    category: 'other',
    shelfLifeDays: 7,
    storage: 'counter',
    isStaple: false,
    defaultQty: 1,
    defaultUnit: 'pack',
  );

  final String category;
  final int shelfLifeDays;
  final String storage;
  final bool isStaple;
  final double defaultQty;
  final String defaultUnit;
}

/// Bundled shelf-life & default-pack catalog matched first-hit-wins
/// using whole-word / whole-phrase boundaries on the normalized match key.
class PantryCatalog {
  PantryCatalog(List<CatalogRule> rules)
      : _compiled = rules
            .map(
              (rule) => (
                rule: rule,
                patterns: rule.keywords
                    .map(
                      (kw) => RegExp(
                        r'\b' + RegExp.escape(kw.trim()) + r'\b',
                        caseSensitive: false,
                      ),
                    )
                    .toList(),
              ),
            )
            .toList();

  factory PantryCatalog.fromJsonString(String jsonStr) {
    final raw = json.decode(jsonStr) as List<dynamic>;
    final rules = raw
        .map((e) => CatalogRule.fromJson(e as Map<String, dynamic>))
        .toList();
    return PantryCatalog(rules);
  }

  static Future<PantryCatalog> loadAsset([
    String assetPath = 'assets/catalog.json',
  ]) async {
    final jsonStr = await rootBundle.loadString(assetPath);
    return PantryCatalog.fromJsonString(jsonStr);
  }

  final List<({CatalogRule rule, List<RegExp> patterns})> _compiled;

  /// Looks up [matchKey] and returns the first matching rule, or [CatalogMatch.fallback].
  CatalogMatch lookup(String matchKey) {
    final normalized = matchKey.toLowerCase().trim();
    for (final entry in _compiled) {
      for (final pattern in entry.patterns) {
        if (pattern.hasMatch(normalized)) {
          return CatalogMatch(
            category: entry.rule.category,
            shelfLifeDays: entry.rule.days,
            storage: entry.rule.storage,
            isStaple: entry.rule.isStaple,
            defaultQty: entry.rule.qty,
            defaultUnit: entry.rule.unit,
          );
        }
      }
    }
    return CatalogMatch.fallback;
  }
}
