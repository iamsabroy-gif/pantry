import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:testapp/data/database.dart';
import 'package:testapp/features/providers.dart';
import 'package:testapp/features/settings/settings_screen.dart';
import 'package:testapp/services/reminder_service.dart';

class _FakeReminders extends ReminderService {
  _FakeReminders(super.repository);

  bool allowed = false;
  int requests = 0;
  int openedSettings = 0;
  int tests = 0;

  @override
  Future<void> rescheduleAll() async {}
  @override
  Future<bool> notificationsAllowed() async => allowed;
  @override
  Future<bool> requestPermission() async {
    requests++;
    return false; // declined before: Android won't prompt again
  }

  @override
  Future<void> openSystemSettings() async => openedSettings++;
  @override
  Future<void> sendTest() async => tests++;
}

void main() {
  testWidgets('Settings warns when notifications are blocked', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    late _FakeReminders fake;
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        reminderServiceProvider.overrideWith(
          (ref) => fake = _FakeReminders(ref.watch(repositoryProvider)),
        ),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await db.close();
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await settle();
    expect(find.text('Notifications are blocked'), findsOneWidget);

    await tester.tap(find.text('Notifications are blocked'));
    await settle();
    expect(fake.requests, 1);
    expect(fake.openedSettings, 1);

    await tester.tap(find.text('Send test reminder'));
    await settle();
    expect(fake.tests, 1);

    fake.allowed = true;
    container.invalidate(notificationsAllowedProvider);
    await settle();
    expect(find.text('Notifications are blocked'), findsNothing);
  });
}
