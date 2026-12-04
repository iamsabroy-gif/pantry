import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app_version.dart';
import '../home/common.dart' show SectionLabel;
import 'online_settings.dart';
import 'skipped_items_screen.dart';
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

          Widget group(List<Widget> children) => Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: Column(children: children),
          );

          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
            children: [
              const SectionLabel('Reminders'),
              group([
                SwitchListTile(
                  title: const Text('Daily use-soon reminders'),
                  subtitle: const Text(
                    'Notify once a day when items are expiring soon',
                  ),
                  value: settings.notificationsEnabled,
                  onChanged: (enabled) async {
                    if (enabled) {
                      await ref
                          .read(reminderServiceProvider)
                          .requestPermission();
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
              ]),
              // feature: shop-on-store
              const SectionLabel('Shopping'),
              group([
                SwitchListTile(
                  title: const Text('Shop on Blinkit or BigBasket'),
                  subtitle: const Text(
                    'Store buttons and "Find all" on the Shop tab',
                  ),
                  value: settings.shopEnabled,
                  onChanged: (enabled) => ref
                      .read(repositoryProvider)
                      .updateSettings(shopEnabled: enabled),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.block),
                  title: const Text('Skipped on import'),
                  subtitle: Text(switch (ref
                          .watch(skippedItemsProvider)
                          .value
                          ?.length ??
                      0) {
                    0 => 'Items you choose to always skip appear here',
                    1 => '1 item',
                    final n => '$n items',
                  }),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const SkippedItemsScreen(),
                    ),
                  ),
                ),
              ]),
              const SectionLabel('Account & family'),
              group([OnlineSettingsSection(settings: settings)]),
              const SectionLabel('About'),
              group([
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
                        text: '${AppVersion.label} ${AppVersion.details}'
                            .trim(),
                      ),
                    );
                    messenger.showSnackBar(
                      const SnackBar(content: Text('Version copied.')),
                    );
                  },
                ),
              ]),
            ],
          );
        },
      ),
    );
  }
}
