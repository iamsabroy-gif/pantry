import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:testapp/data/database.dart';
import 'package:testapp/features/providers.dart';
import 'package:testapp/features/settings/app_theme_options.dart';
import 'package:testapp/features/settings/settings_screen.dart';
import 'package:testapp/services/reminder_service.dart';

class _FakeReminders extends ReminderService {
  _FakeReminders(super.repository);
  @override
  Future<void> rescheduleAll() async {}
  @override
  Future<bool> notificationsAllowed() async => true;
}

void main() {
  test('unknown stored values fall back to defaults', () {
    expect(AppColor.fromName(null), AppColor.green);
    expect(AppColor.fromName('nope'), AppColor.green);
    expect(AppColor.fromName('blue'), AppColor.blue);
    expect(themeModeFromName('dark'), ThemeMode.dark);
    expect(themeModeFromName(null), ThemeMode.system);
  });

  testWidgets('picking a colour and dark mode saves them', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      reminderServiceProvider.overrideWith(
        (ref) => _FakeReminders(ref.watch(repositoryProvider)),
      ),
    ]);
    addTearDown(() async {
      container.dispose();
      await db.close();
    });
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: SettingsScreen()),
    ));
    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await settle();
    expect(container.read(appColorProvider), AppColor.green);
    expect(container.read(appThemeModeProvider), ThemeMode.system);

    await tester.tap(find.bySemanticsLabel('Blue colour'));
    await settle();
    await tester.tap(find.text('Dark'));
    await settle();

    expect(container.read(appColorProvider), AppColor.blue);
    expect(container.read(appThemeModeProvider), ThemeMode.dark);
    final saved = await tester.runAsync(() => db.select(db.appSettings).getSingle());
    expect(saved!.themeColor, 'blue');
    expect(saved.themeMode, 'dark');
  });
}
