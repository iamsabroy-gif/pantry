import 'dart:math' as math;

enum ExpiryStatus {
  expired,
  useSoon,
  fresh,
}

/// Pure functions for computing days remaining and expiry status.
class StatusRules {
  StatusRules._();

  /// Returns local midnight for [dt].
  static DateTime localMidnight(DateTime dt) {
    final local = dt.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  /// Computes `purchasedAt + shelfLifeDays` as local midnight.
  static DateTime computeExpiresAt(DateTime purchasedAt, int shelfLifeDays) {
    final base = localMidnight(purchasedAt);
    return DateTime(base.year, base.month, base.day + shelfLifeDays);
  }

  /// Whole local days from today (or [now]) to [expiresAt].
  static int daysLeft(DateTime expiresAt, {DateTime? now}) {
    final today = localMidnight(now ?? DateTime.now());
    final expiry = localMidnight(expiresAt);
    return expiry.difference(today).inDays;
  }

  /// Status based on days left and product shelf life.
  ///
  /// - `expired`: daysLeft < 0
  /// - `useSoon`: daysLeft <= max(1, (shelfLifeDays * 0.25).floor())
  /// - `fresh`: otherwise
  static ExpiryStatus computeStatus(
    DateTime expiresAt,
    int shelfLifeDays, {
    DateTime? now,
  }) {
    final remainingDays = daysLeft(expiresAt, now: now);
    if (remainingDays < 0) return ExpiryStatus.expired;
    final threshold = math.max(1, (shelfLifeDays * 0.25).floor());
    if (remainingDays <= threshold) return ExpiryStatus.useSoon;
    return ExpiryStatus.fresh;
  }
}
