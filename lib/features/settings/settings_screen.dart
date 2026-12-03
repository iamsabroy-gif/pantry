import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app_version.dart';
import '../providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsAsync = ref.watch(settingsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: settingsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (settings) {
          final time = TimeOfDay(
            hour: settings.reminderHour,
            minute: settings.reminderMinute,
          );

          return ListView(
            children: [
              // feature: new-layout
              SwitchListTile(
                secondary: const Icon(Icons.auto_awesome_outlined),
                title: const Text('New layout'),
                subtitle: const Text(
                  'Today, Pantry and Shop tabs. Turn off for the classic layout.',
                ),
                value: settings.newLayout,
                onChanged: (enabled) => ref
                    .read(repositoryProvider)
                    .updateSettings(newLayout: enabled),
              ),
              const Divider(),
              SwitchListTile(
                title: const Text('Daily use-soon reminders'),
                subtitle: const Text(
                  'Notify once a day when items are expiring soon',
                ),
                value: settings.notificationsEnabled,
                onChanged: (enabled) async {
                  if (enabled) {
                    await ref.read(reminderServiceProvider).requestPermission();
                  }
                  await ref
                      .read(repositoryProvider)
                      .updateSettings(notificationsEnabled: enabled);
                  await ref.read(reminderServiceProvider).rescheduleAll();
                  ref.invalidate(notificationsAllowedProvider);
                },
              ),
              if (settings.notificationsEnabled &&
                  ref.watch(notificationsAllowedProvider).value == false)
                ListTile(
                  leading: Icon(
                    Icons.notifications_off_outlined,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  title: const Text('Notifications are blocked'),
                  subtitle: const Text(
                    'Android is hiding Pantry reminders. Tap to allow them.',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    final reminders = ref.read(reminderServiceProvider);
                    final granted = await reminders.requestPermission();
                    if (!granted || !await reminders.notificationsAllowed()) {
                      // Declined before: Android only allows it from settings.
                      await reminders.openSystemSettings();
                    }
                    ref.invalidate(notificationsAllowedProvider);
                  },
                ),
              ListTile(
                enabled: settings.notificationsEnabled,
                title: const Text('Reminder time'),
                subtitle: Text(time.format(context)),
                trailing: const Icon(Icons.access_time),
                onTap: () async {
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: time,
                  );
                  if (picked != null) {
                    await ref
                        .read(repositoryProvider)
                        .updateSettings(
                          reminderHour: picked.hour,
                          reminderMinute: picked.minute,
                        );
                    await ref.read(reminderServiceProvider).rescheduleAll();
                  }
                },
              ),
              ListTile(
                enabled: settings.notificationsEnabled,
                title: const Text('Send test reminder'),
                subtitle: const Text('Shows a reminder now'),
                trailing: const Icon(Icons.notifications_active_outlined),
                onTap: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  final reminders = ref.read(reminderServiceProvider);
                  if (!await reminders.notificationsAllowed()) {
                    await reminders.requestPermission();
                    ref.invalidate(notificationsAllowedProvider);
                  }
                  try {
                    await reminders.sendTest();
                  } catch (_) {
                    messenger.showSnackBar(
                      const SnackBar(
                        content: Text("Couldn't show a notification."),
                      ),
                    );
                  }
                },
              ),
              // feature: shop-on-store
              const Divider(),
              SwitchListTile(
                title: const Text('Shop from Re-order list'),
                subtitle: const Text(
                  'Search items on Blinkit or BigBasket from the Re-order list',
                ),
                value: settings.shopEnabled,
                onChanged: (enabled) => ref
                    .read(repositoryProvider)
                    .updateSettings(shopEnabled: enabled),
              ),
              if (authEnabled) ...[
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.account_circle_outlined),
                  title: const Text('Signed in as'),
                  subtitle: Text(ref.watch(authProvider).value?.email ?? ''),
                ),
                ListTile(
                  leading: const Icon(Icons.logout),
                  title: const Text('Sign out'),
                  subtitle: const Text('Your pantry data stays on this phone'),
                  onTap: () => ref.read(authProvider.notifier).signOut(),
                ),
              ],
              const Divider(),
              ListTile(
                leading: const Icon(Icons.info_outline),
                title: const Text('App version'),
                subtitle: Text(
                  [
                    AppVersion.label,
                    if (AppVersion.details.isNotEmpty) AppVersion.details,
                  ].join('\n'),
                ),
                isThreeLine: AppVersion.details.isNotEmpty,
                onLongPress: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  await Clipboard.setData(
                    ClipboardData(
                      text: '${AppVersion.label} ${AppVersion.details}'.trim(),
                    ),
                  );
                  messenger.showSnackBar(
                    const SnackBar(content: Text('Version copied.')),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}
