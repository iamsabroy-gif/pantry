import 'status_rules.dart';

class ReminderBatchInput {
  const ReminderBatchInput({
    required this.productName,
    required this.expiresAt,
    required this.shelfLifeDays,
  });

  final String productName;
  final DateTime expiresAt;
  final int shelfLifeDays;
}

class ScheduledDayNotification {
  const ScheduledDayNotification({
    required this.id,
    required this.scheduledAt,
    required this.title,
    required this.body,
  });

  final int id;
  final DateTime scheduledAt;
  final String title;
  final String body;
}

/// Builds up to 7 daily one-shot notifications from active batches.
class NotificationScheduleBuilder {
  NotificationScheduleBuilder._();

  static List<ScheduledDayNotification> build({
    required List<ReminderBatchInput> activeBatches,
    required DateTime now,
    required int reminderHour,
    required int reminderMinute,
  }) {
    final today = StatusRules.localMidnight(now);
    final todayReminder = DateTime(
      today.year,
      today.month,
      today.day,
      reminderHour,
      reminderMinute,
    );

    final startOffset = todayReminder.isAfter(now) ? 0 : 1;
    final notifications = <ScheduledDayNotification>[];

    for (var i = 0; i < 7; i++) {
      final day = DateTime(
        today.year,
        today.month,
        today.day + startOffset + i,
      );
      final scheduledAt = DateTime(
        day.year,
        day.month,
        day.day,
        reminderHour,
        reminderMinute,
      );

      final dueNames = <String>[];
      final seen = <String>{};

      for (final batch in activeBatches) {
        final status = StatusRules.computeStatus(
          batch.expiresAt,
          batch.shelfLifeDays,
          now: day,
        );
        if (status == ExpiryStatus.useSoon || status == ExpiryStatus.expired) {
          if (seen.add(batch.productName)) {
            dueNames.add(batch.productName);
          }
        }
      }

      if (dueNames.isEmpty) continue;

      final count = dueNames.length;
      final preview = dueNames.take(3).join(', ');
      final suffix = count > 3 ? ', …' : '';
      final noun = count == 1 ? 'item' : 'items';

      notifications.add(
        ScheduledDayNotification(
          id: 1000 + i,
          scheduledAt: scheduledAt,
          title: 'Pantry reminder',
          body: '$count $noun to use today: $preview$suffix',
        ),
      );
    }

    return notifications;
  }
}
