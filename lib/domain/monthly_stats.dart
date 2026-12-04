import 'units.dart';
import 'categories.dart';

/// How an item fared within a month.
enum ConsumptionStatus {
  /// Some of it was thrown away this month.
  wasted,

  /// Used this month and nothing is left now.
  finished,

  /// Used this month and some is still in stock.
  inUse,

  /// Bought this month but none of it used yet.
  unused,
}

/// Minimal product facts the stats need.
class StatsProduct {
  const StatsProduct({
    required this.id,
    required this.name,
    required this.category,
    required this.defaultUnit,
  });

  final String id;
  final String name;
  final String category;
  final String defaultUnit;
}

/// A stock batch as the stats need it.
class StatsBatch {
  const StatsBatch({
    required this.productId,
    required this.quantity,
    required this.remaining,
    required this.unit,
    required this.pricePaise,
    required this.purchasedAt,
    required this.isActive,
  });

  final String productId;
  final double quantity;
  final double remaining;
  final String unit;
  final int? pricePaise;
  final DateTime purchasedAt;
  final bool isActive;
}

/// An amount taken out of stock.
class StatsEvent {
  const StatsEvent({
    required this.productId,
    required this.kind,
    required this.amount,
    required this.unit,
    required this.valuePaise,
    required this.occurredAt,
  });

  final String productId;

  /// 'used' or 'wasted'.
  final String kind;
  final double amount;
  final String unit;
  final int? valuePaise;
  final DateTime occurredAt;
}

/// An order's paid total (includes delivery and other charges).
class StatsOrder {
  const StatsOrder({required this.orderedAt, required this.totalPaise});

  final DateTime orderedAt;
  final int? totalPaise;
}

class ItemMonthStats {
  ItemMonthStats({
    required this.productId,
    required this.name,
    required this.category,
    required this.unit,
  });

  final String productId;
  final String name;
  final String category;

  /// Quantities below are in this unit (the product's default unit).
  final String unit;

  double boughtQty = 0;
  int boughtPaise = 0;
  double usedQty = 0;
  int usedPaise = 0;
  double wastedQty = 0;
  int wastedPaise = 0;

  /// In stock today (not at month end).
  double remainingNow = 0;

  ConsumptionStatus get status {
    if (wastedQty > 1e-6 || wastedPaise > 0) return ConsumptionStatus.wasted;
    if (usedQty > 1e-6 || usedPaise > 0) {
      return remainingNow > 1e-6
          ? ConsumptionStatus.inUse
          : ConsumptionStatus.finished;
    }
    return ConsumptionStatus.unused;
  }

  /// Share of what was taken out that was used rather than thrown away.
  double? get usedShare {
    final out = usedQty + wastedQty;
    if (out <= 1e-6) return null;
    return (usedQty / out).clamp(0.0, 1.0);
  }
}

class CategorySpend {
  const CategorySpend(this.category, this.paise);

  final String category;
  final int paise;
}

class MonthlyReport {
  MonthlyReport({
    required this.month,
    required this.itemSpendPaise,
    required this.ordersPaidPaise,
    required this.orderCount,
    required this.usedPaise,
    required this.wastedPaise,
    required this.previousItemSpendPaise,
    required this.items,
    required this.categories,
  });

  /// First day of the month (local time).
  final DateTime month;

  /// Sum of item prices bought this month.
  final int itemSpendPaise;

  /// Sum of order totals this month, delivery and other charges included.
  final int ordersPaidPaise;
  final int orderCount;

  /// Value of stock used / thrown away this month.
  final int usedPaise;
  final int wastedPaise;

  final int previousItemSpendPaise;

  /// Sorted by amount spent, then by value consumed.
  final List<ItemMonthStats> items;

  /// Largest first.
  final List<CategorySpend> categories;

  bool get isEmpty => items.isEmpty && orderCount == 0;

  /// Share of consumed value that was wasted, or null if nothing consumed.
  double? get wasteRate {
    final total = usedPaise + wastedPaise;
    if (total <= 0) return null;
    return wastedPaise / total;
  }

  /// Change versus the previous month's item spend, or null without a base.
  double? get spendChange {
    if (previousItemSpendPaise <= 0) return null;
    return (itemSpendPaise - previousItemSpendPaise) / previousItemSpendPaise;
  }

  int countWithStatus(ConsumptionStatus s) =>
      items.where((i) => i.status == s).length;
}

class MonthlyStats {
  MonthlyStats._();

  static DateTime monthStart(DateTime d) => DateTime(d.year, d.month);

  static DateTime nextMonth(DateTime d) => DateTime(d.year, d.month + 1);

  static DateTime previousMonth(DateTime d) => DateTime(d.year, d.month - 1);

  static bool _inMonth(DateTime t, DateTime start) =>
      !t.isBefore(start) && t.isBefore(nextMonth(start));

  static MonthlyReport compute({
    required DateTime month,
    required List<StatsProduct> products,
    required List<StatsBatch> batches,
    required List<StatsEvent> events,
    required List<StatsOrder> orders,
  }) {
    final start = monthStart(month);
    final prevStart = previousMonth(start);
    final byId = {for (final p in products) p.id: p};
    final items = <String, ItemMonthStats>{};

    ItemMonthStats? itemFor(String productId) {
      final p = byId[productId];
      if (p == null) return null;
      return items.putIfAbsent(
        productId,
        () => ItemMonthStats(
          productId: p.id,
          name: p.name,
          category: p.category,
          unit: p.defaultUnit,
        ),
      );
    }

    double toDefault(double amount, String unit, ItemMonthStats item) =>
        PantryUnits.convert(amount, unit, item.unit) ?? 0;

    var itemSpend = 0;
    var prevSpend = 0;
    final categorySpend = <String, int>{};

    for (final b in batches) {
      if (_inMonth(b.purchasedAt, prevStart)) {
        prevSpend += b.pricePaise ?? 0;
      }
      if (!_inMonth(b.purchasedAt, start)) continue;
      final item = itemFor(b.productId);
      if (item == null) continue;
      final price = b.pricePaise ?? 0;
      item.boughtQty += toDefault(b.quantity, b.unit, item);
      item.boughtPaise += price;
      itemSpend += price;
      categorySpend[item.category] =
          (categorySpend[item.category] ?? 0) + price;
    }

    var used = 0;
    var wasted = 0;
    for (final e in events) {
      if (!_inMonth(e.occurredAt, start)) continue;
      final item = itemFor(e.productId);
      if (item == null) continue;
      final qty = toDefault(e.amount, e.unit, item);
      final value = e.valuePaise ?? 0;
      // Household goods are tracked per item but kept out of the food
      // used/wasted totals (and so out of the waste rate).
      final countsInTotals = !isNeverExpiring(item.category);
      if (e.kind == 'wasted') {
        item.wastedQty += qty;
        item.wastedPaise += value;
        if (countsInTotals) wasted += value;
      } else {
        item.usedQty += qty;
        item.usedPaise += value;
        if (countsInTotals) used += value;
      }
    }

    for (final b in batches) {
      if (!b.isActive) continue;
      final item = items[b.productId];
      if (item == null) continue;
      item.remainingNow += toDefault(b.remaining, b.unit, item);
    }

    var ordersPaid = 0;
    var orderCount = 0;
    for (final o in orders) {
      if (!_inMonth(o.orderedAt, start)) continue;
      orderCount++;
      ordersPaid += o.totalPaise ?? 0;
    }

    final sortedItems = items.values.toList()
      ..sort((a, b) {
        final bySpend = b.boughtPaise.compareTo(a.boughtPaise);
        if (bySpend != 0) return bySpend;
        final byConsumed = (b.usedPaise + b.wastedPaise).compareTo(
          a.usedPaise + a.wastedPaise,
        );
        if (byConsumed != 0) return byConsumed;
        return a.name.compareTo(b.name);
      });

    final categories =
        categorySpend.entries
            .where((e) => e.value > 0)
            .map((e) => CategorySpend(e.key, e.value))
            .toList()
          ..sort((a, b) => b.paise.compareTo(a.paise));

    return MonthlyReport(
      month: start,
      itemSpendPaise: itemSpend,
      ordersPaidPaise: ordersPaid,
      orderCount: orderCount,
      usedPaise: used,
      wastedPaise: wasted,
      previousItemSpendPaise: prevSpend,
      items: sortedItems,
      categories: categories,
    );
  }
}
