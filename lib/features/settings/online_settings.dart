import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../domain/auth_rules.dart' show AuthFailure;
import '../family/family_controller.dart';
import '../family/family_screen.dart';
import '../providers.dart';

/// Settings → Online: one switch for everything that uses the server
/// (sign-in and family sharing), the server address, a connection test and
/// the sign-in requirement. Off by default; off means no server calls.
class OnlineSettingsSection extends ConsumerWidget {
  const OnlineSettingsSection({super.key, required this.settings});

  final AppSetting settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final online = settings.onlineEnabled;
    final repo = ref.read(repositoryProvider);
    final serverUrl = ref.watch(serverUrlProvider);
    final session = online ? ref.watch(authProvider).value : null;
    final family = online ? ref.watch(familyProvider).value?.family : null;

    void snack(String text) => ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));

    Future<void> setOnline(bool on) async {
      if (!on && ref.read(familyProvider).value?.inFamily == true) {
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Pause family sharing?'),
            content: const Text(
              'This phone stops syncing but stays in the family. Changes made '
              'meanwhile are sent when you turn this back on. After 30 days '
              'off, it will need a new invite.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Turn off'),
              ),
            ],
          ),
        );
        if (ok != true) return;
      }
      await repo.updateSettings(onlineEnabled: on);
    }

    Future<void> editServer() async {
      final value = await showDialog<String>(
        context: context,
        builder: (_) => _ServerDialog(
          current: settings.serverUrl ?? '',
          buildDefault: authBaseUrl,
        ),
      );
      if (value == null) return;
      if (value.isEmpty) {
        await repo.updateSettings(clearServerUrl: true);
      } else {
        await repo.updateSettings(serverUrl: value);
      }
    }

    Future<void> testServer() async {
      snack('Checking $serverUrl …');
      try {
        await ref.read(authServiceProvider).checkServer();
        snack('Server is reachable.');
      } on AuthFailure catch (e) {
        snack(
          e.code == 'not_configured'
              ? 'Set a valid server address first.'
              : "Couldn't reach the server: ${e.message}",
        );
      }
    }

    Future<void> setRequireSignIn(bool on) async {
      if (on && session == null) {
        snack('Sign in first (Family sharing → Sign in with email).');
        return;
      }
      await repo.updateSettings(requireSignIn: on);
    }

    return Column(
      children: [
        SwitchListTile(
          secondary: const Icon(Icons.cloud_outlined),
          title: const Text('Sign-in & family sharing'),
          subtitle: Text(
            online
                ? 'On: uses the server below'
                : 'Off: everything stays on this phone, no server is used',
          ),
          value: online,
          onChanged: setOnline,
        ),
        if (online) ...[
          ListTile(
            leading: const Icon(Icons.dns_outlined),
            title: const Text('Server address'),
            subtitle: Text(
              serverUrl.isEmpty
                  ? 'Not set'
                  : settings.serverUrl?.trim().isNotEmpty == true
                  ? serverUrl
                  : '$serverUrl (from the build)',
            ),
            onTap: editServer,
          ),
          ListTile(
            leading: const Icon(Icons.network_check),
            title: const Text('Test connection'),
            enabled: serverUrl.isNotEmpty,
            onTap: testServer,
          ),
          ListTile(
            leading: const Icon(Icons.family_restroom_outlined),
            title: const Text('Family sharing'),
            subtitle: Text(
              family == null
                  ? 'Share your pantry with family'
                  : 'Sharing with ${family.members.length - 1} '
                        '${family.members.length == 2 ? 'person' : 'people'}',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const FamilyScreen())),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.lock_outline),
            title: const Text('Require sign-in to open the app'),
            subtitle: Text(
              authEnabled
                  ? 'Always on in this build (AUTH_ENABLED)'
                  : 'Asks for sign-in again when the 30-day sign-in expires',
            ),
            value: authEnabled || settings.requireSignIn,
            onChanged: authEnabled ? null : setRequireSignIn,
          ),
          if (session != null) ...[
            ListTile(
              leading: const Icon(Icons.account_circle_outlined),
              title: const Text('Signed in as'),
              subtitle: Text(session.email),
            ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Sign out'),
              subtitle: const Text('Your pantry data stays on this phone'),
              onTap: () => ref.read(authProvider.notifier).signOut(),
            ),
          ],
        ],
      ],
    );
  }
}

class _ServerDialog extends StatefulWidget {
  const _ServerDialog({required this.current, required this.buildDefault});

  final String current;
  final String buildDefault;

  @override
  State<_ServerDialog> createState() => _ServerDialogState();
}

class _ServerDialogState extends State<_ServerDialog> {
  late final _ctrl = TextEditingController(text: widget.current);
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _save() {
    final value = _ctrl.text.trim();
    final uri = Uri.tryParse(value);
    if (value.isNotEmpty &&
        (uri == null || uri.scheme != 'https' || uri.host.isEmpty)) {
      setState(() => _error = 'Use an https:// address, ending in /api');
      return;
    }
    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Server address'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _ctrl,
          autofocus: true,
          keyboardType: TextInputType.url,
          decoration: InputDecoration(
            hintText: 'https://your-site.netlify.app/api',
            errorText: _error,
          ),
          onSubmitted: (_) => _save(),
        ),
        const SizedBox(height: 8),
        Text(
          widget.buildDefault.isEmpty
              ? 'Leave empty if unsure: this build has no default.'
              : 'Leave empty to use the build default: ${widget.buildDefault}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _save, child: const Text('Save')),
    ],
  );
}
