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
    final androidImpl = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final granted = await androidImpl?.requestNotificationsPermission();
    return granted ?? true;
  }

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: 'Reminds you of pantry items to use today',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    ),
  );

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Whether Android lets Pantry show notifications (Android 13+ asks).
  Future<bool> notificationsAllowed() async {
    if (!_isAndroid) return true;
    try {
      await initialize();
      return await _android?.areNotificationsEnabled() ?? true;
    } catch (_) {
      return true;
    }
  }

  /// At launch: if reminders are on but Android blocks them, ask once.
  /// (Android stops showing the prompt itself after the user declines twice.)
  Future<void> ensurePermission() async {
    if (!_isAndroid) return;
    try {
      final settings = await _repository.getSettings();
      if (!settings.notificationsEnabled) return;
      if (await notificationsAllowed()) return;
      await requestPermission();
    } catch (_) {
      // Plugin unavailable (tests): nothing to ask.
    }
  }

  /// Opens Pantry's notification settings in Android.
  Future<void> openSystemSettings() async {
    if (!_isAndroid) return;
    try {
      await _android?.openAppNotificationSettings();
    } catch (_) {}
  }

  /// Shows a reminder right now, listing what needs using soon.
  Future<void> sendTest() async {
    if (!_isAndroid) return;
    await initialize();
    final now = DateTime.now();
    final today = NotificationScheduleBuilder.build(
      activeBatches: await _repository.getActiveBatchesForReminders(),
      now: DateTime(now.year, now.month, now.day),
      reminderHour: 23,
      reminderMinute: 59,
      days: 1,
    );
    await _plugin.show(
      id: 999,
      title: 'Pantry reminder (test)',
      body: today.isNotEmpty
          ? today.first.body
          : 'Reminders are working. Nothing needs using soon right now.',
      notificationDetails: _details,
    );
  }

  /// Cancels all scheduled reminders and schedules a one-shot notification
  /// for each of the next 30 days that has items to use soon.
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

    for (final item in scheduled) {
      final tzTime = tz.TZDateTime.from(item.scheduledAt, tz.local);
      await _plugin.zonedSchedule(
        id: item.id,
        title: item.title,
        body: item.body,
        scheduledDate: tzTime,
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}
