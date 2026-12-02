/// Supported inventory units and conversion helpers.
class PantryUnits {
  PantryUnits._();

  static const List<String> all = ['pc', 'g', 'kg', 'ml', 'l', 'pack'];

  static const Map<String, String> _aliases = {
    'pc': 'pc',
    'pcs': 'pc',
    'piece': 'pc',
    'pieces': 'pc',
    'g': 'g',
    'gm': 'g',
    'gms': 'g',
    'gram': 'g',
    'grams': 'g',
    'kg': 'kg',
    'kgs': 'kg',
    'ml': 'ml',
    'l': 'l',
    'ltr': 'l',
    'ltrs': 'l',
    'litre': 'l',
    'litres': 'l',
    'liter': 'l',
    'liters': 'l',
    'pack': 'pack',
    'packs': 'pack',
  };

  /// Normalizes a raw unit string (e.g. `gm`, `L`, `pcs`) to a canonical unit.
  static String normalize(String raw) {
    final lower = raw.trim().toLowerCase();
    return _aliases[lower] ?? (all.contains(lower) ? lower : 'pc');
  }

  /// Display label for a canonical unit.
  static String display(String unit) {
    switch (unit) {
      case 'ml':
        return 'mL';
      case 'l':
        return 'L';
      default:
        return unit;
    }
  }

  /// Whether [from] can be converted to [to].
  static bool canConvert(String from, String to) {
    final a = normalize(from);
    final b = normalize(to);
    if (a == b) return true;
    if ((a == 'g' || a == 'kg') && (b == 'g' || b == 'kg')) return true;
    if ((a == 'ml' || a == 'l') && (b == 'ml' || b == 'l')) return true;
    return false;
  }

  /// Converts [amount] from [from] to [to], or returns null if incompatible.
  static double? convert(double amount, String from, String to) {
    final a = normalize(from);
    final b = normalize(to);
    if (a == b) return amount;
    if (a == 'g' && b == 'kg') return amount / 1000.0;
    if (a == 'kg' && b == 'g') return amount * 1000.0;
    if (a == 'ml' && b == 'l') return amount / 1000.0;
    if (a == 'l' && b == 'ml') return amount * 1000.0;
    return null;
  }

  /// Formats a numeric quantity cleanly without unnecessary trailing zeros.
  static String formatNumber(double value) {
    if ((value - value.roundToDouble()).abs() < 1e-6) {
      return value.round().toString();
    }
    var s = value.toStringAsFixed(2);
    s = s.replaceAll(RegExp(r'0+$'), '');
    s = s.replaceAll(RegExp(r'\.$'), '');
    return s;
  }

  /// Formats a quantity with its display unit (e.g. `500 mL`, `1.5 kg`).
  static String formatQuantity(double amount, String unit) {
    return '${formatNumber(amount)} ${display(unit)}';
  }

  /// Formats an integer paise amount as Indian Rupees (e.g. `₹925`).
  static String formatPaise(int paise) {
    if (paise % 100 == 0) {
      return '₹${paise ~/ 100}';
    }
    return '₹${(paise / 100.0).toStringAsFixed(2)}';
  }
}
