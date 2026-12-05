import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';

/// Accent colours the user can pick in Settings > Appearance.
enum AppColor {
  green('Green', Color(0xFF1B7A5A)),
  teal('Teal', Color(0xFF00796B)),
  blue('Blue', Color(0xFF1E5AA8)),
  indigo('Indigo', Color(0xFF3F4FB5)),
  purple('Purple', Color(0xFF6A3FB0)),
  pink('Pink', Color(0xFFC2185B)),
  red('Red', Color(0xFFC0392B)),
  orange('Orange', Color(0xFFD35400));

  const AppColor(this.label, this.seed);

  final String label;
  final Color seed;

  static AppColor fromName(String? name) => AppColor.values.firstWhere(
    (c) => c.name == name,
    orElse: () => AppColor.green,
  );
}

ThemeMode themeModeFromName(String? name) => ThemeMode.values.firstWhere(
  (m) => m.name == name,
  orElse: () => ThemeMode.system,
);

final appColorProvider = Provider<AppColor>((ref) {
  return AppColor.fromName(ref.watch(settingsProvider).value?.themeColor);
});

final appThemeModeProvider = Provider<ThemeMode>((ref) {
  return themeModeFromName(ref.watch(settingsProvider).value?.themeMode);
});

/// Settings rows: colour swatches and Light / Dark / System.
class AppearanceSettings extends ConsumerWidget {
  const AppearanceSettings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(appColorProvider);
    final mode = ref.watch(appThemeModeProvider);
    final repo = ref.read(repositoryProvider);
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('App colour', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final c in AppColor.values)
                Tooltip(
                  message: c.label,
                  child: Semantics(
                    button: true,
                    selected: c == selected,
                    label: '${c.label} colour',
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => repo.updateSettings(themeColor: c.name),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: c.seed,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: c == selected
                                ? scheme.onSurface
                                : Colors.transparent,
                            width: 3,
                          ),
                        ),
                        child: c == selected
                            ? const Icon(Icons.check, color: Colors.white)
                            : null,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Text('Theme', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(
                  value: ThemeMode.system,
                  icon: Icon(Icons.brightness_auto_outlined),
                  label: Text('System'),
                ),
                ButtonSegment(
                  value: ThemeMode.light,
                  icon: Icon(Icons.light_mode_outlined),
                  label: Text('Light'),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  icon: Icon(Icons.dark_mode_outlined),
                  label: Text('Dark'),
                ),
              ],
              selected: {mode},
              showSelectedIcon: false,
              onSelectionChanged: (s) =>
                  repo.updateSettings(themeMode: s.first.name),
            ),
          ),
        ],
      ),
    );
  }
}
