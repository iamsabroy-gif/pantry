import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../data/pantry_repository.dart';
import '../domain/notification_schedule_builder.dart';

class ReminderService {
  ReminderService(this._repository);

  final PantryRepository _repository;
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  static const String _channelId = 'pantry_daily_reminders';
  static const String _channelName = 'Daily Use-Soon Reminders';

  Future<void> initialize() async {
    if (_initialized || kIsWeb) return;

    tz.initializeTimeZones();
    try {
      const channel = MethodChannel('pantry/timezone');
      final tzName = await channel.invokeMethod<String>('getLocalTimezone');
      if (tzName != null && tzName.isNotEmpty) {
        tz.setLocalLocation(tz.getLocation(tzName));
      }
    } catch (_) {
      // Fallback to UTC if timezone lookup fails
    }

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);
    await _plugin.initialize(settings: initSettings);

    _initialized = true;
  }

  Future<bool> requestPermission() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    await initialize();
    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final granted = await androidImpl?.requestNotificationsPermission();
    return granted ?? true;
  }

  /// Cancels all scheduled reminders and schedules up to 7 one-shot daily
  /// notifications based on the current active inventory.
  Future<void> rescheduleAll() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    await initialize();

    await _plugin.cancelAll();

    final settings = await _repository.getSettings();
    if (!settings.notificationsEnabled) return;

    final activeBatches = await _repository.getActiveBatchesForReminders();
    final scheduled = NotificationScheduleBuilder.build(
      activeBatches: activeBatches,
      now: DateTime.now(),
      reminderHour: settings.reminderHour,
      reminderMinute: settings.reminderMinute,
    );

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: 'Reminds you of pantry items to use today',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
    );

    for (final item in scheduled) {
      final tzTime = tz.TZDateTime.from(item.scheduledAt, tz.local);
      await _plugin.zonedSchedule(
        id: item.id,
        title: item.title,
        body: item.body,
        scheduledDate: tzTime,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}
