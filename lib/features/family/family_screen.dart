import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../services/family_api.dart';
import '../../services/store_launcher.dart';
import '../auth/sign_in_screen.dart';
import '../providers.dart';
import '../reorder/shop_on_store.dart' show storeLauncherProvider;
import 'family_controller.dart';

const _whatsAppPackages = ['com.whatsapp', 'com.whatsapp.w4b'];

/// The WhatsApp message for an invite.
String inviteMessage(String code) {
  final shown = '${code.substring(0, 4)}-${code.substring(4)}';
  return 'Join our family pantry on Pantry.\n'
      '1. Open Pantry and go to Settings → Family sharing.\n'
      '2. Sign in with your email, tap "Join with a code" and enter: $shown\n'
      'The code works once and expires in 7 days.';
}

/// Share the pantry with family: sign in, start or join a family, invite
/// people on WhatsApp, see members, leave.
class FamilyScreen extends ConsumerStatefulWidget {
  const FamilyScreen({super.key});

  @override
  ConsumerState<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends ConsumerState<FamilyScreen> {
  bool _busy = false;

  FamilyController get _controller => ref.read(familyProvider.notifier);

  Future<void> _run(Future<void> Function() task) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await task();
    } on FamilyFailure catch (e) {
      _snack(e.message);
    } on FormatException {
      _snack("Couldn't read the family's pantry. Try a new invite.");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<bool> _confirm(
    String title,
    String body,
    String action, {
    bool destructive = false,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: Theme.of(ctx).colorScheme.error,
                  )
                : null,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _create() => _run(() async {
    await _controller.create();
    _snack('Family started. Invite people below.');
  });

  Future<void> _join() async {
    final code = await showDialog<String>(
      context: context,
      builder: (_) => const _JoinDialog(),
    );
    if (code == null || code.isEmpty || !mounted) return;

    if (await _controller.hasLocalData()) {
      final ok = await _confirm(
        'Replace this phone\'s pantry?',
        'Joining replaces the pantry on this phone with the family\'s. '
            'Items and orders only on this phone will be removed.',
        'Join and replace',
        destructive: true,
      );
      if (!ok) return;
    }
    await _run(() async {
      await _controller.join(code);
      _snack('Joined. Your pantry is now shared.');
    });
  }

  Future<void> _invite() => _run(() async {
    final invite = await _controller.invite();
    final text = inviteMessage(invite.code);
    final opened = await ref
        .read(storeLauncherProvider)
        .openInApp(
          _whatsAppPackages,
          Uri.https('wa.me', '/', {'text': text}).toString(),
        );
    if (opened != StoreOpenResult.search) {
      // No WhatsApp (or it opened without the text): use the share sheet.
      await SharePlus.instance.share(
        ShareParams(text: text, subject: 'Pantry family invite'),
      );
    }
    if (mounted) await _showCode(invite.code);
  });

  Future<void> _showCode(String code) => showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Invite code'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText(
            '${code.substring(0, 4)}-${code.substring(4)}',
            style: Theme.of(ctx).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          const Text(
            'For one phone. It works once and expires in 7 days. '
            'Make a new code for each person or phone.',
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () =>
              Clipboard.setData(ClipboardData(text: inviteMessage(code))),
          child: const Text('Copy message'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Done'),
        ),
      ],
    ),
  );

  Future<void> _leave() async {
    final ok = await _confirm(
      'Leave the family?',
      'This phone stops sharing. Its pantry stays as it is now.',
      'Leave',
      destructive: true,
    );
    if (ok) {
      await _run(() async {
        await _controller.leave();
        _snack('You left the family.');
      });
    }
  }

  Future<void> _remove(String email) async {
    final ok = await _confirm(
      'Remove $email?',
      'Their phones stop sharing. They keep the pantry they have now.',
      'Remove',
      destructive: true,
    );
    if (ok) await _run(() => _controller.removeMember(email));
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authProvider);
    final status = ref.watch(familyProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Family sharing')),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (ref.watch(familyServerUrlProvider).isEmpty)
                const _Note(
                  icon: Icons.cloud_off_outlined,
                  text:
                      'Family sharing needs a server address. Set it in '
                      'Settings → Sign-in & family sharing → Server address.',
                )
              else
                ...switch ((session, status)) {
                  (AsyncData(value: null), _) => _signedOut(),
                  (AsyncData(value: final s?), AsyncData(value: final st)) =>
                    st.inFamily
                        ? _inFamily(st, s.email)
                        : _noFamily(s.email, st),
                  (AsyncError(), _) || (_, AsyncError()) => _signedOut(),
                  _ => [const Center(child: CircularProgressIndicator())],
                },
            ],
          ),
          if (_busy) const LinearProgressIndicator(),
        ],
      ),
    );
  }

  List<Widget> _signedOut() => [
    const _Note(
      icon: Icons.family_restroom_outlined,
      text:
          'Share one pantry with your family. Everyone sees the same stock, '
          'and what one person uses or buys shows up on every phone.\n\n'
          'Sign in with your email to start or join a family.',
    ),
    const SizedBox(height: 16),
    FilledButton.icon(
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const SignInScreen(popOnSuccess: true),
        ),
      ),
      icon: const Icon(Icons.mail_outline),
      label: const Text('Sign in with email'),
    ),
  ];

  List<Widget> _noFamily(String email, FamilyStatus st) => [
    Text('Signed in as $email', style: Theme.of(context).textTheme.bodySmall),
    const SizedBox(height: 12),
    const _Note(
      icon: Icons.family_restroom_outlined,
      text:
          'Start a family to share this phone\'s pantry, then invite people '
          'on WhatsApp. Or join a family with the code someone sent you.\n\n'
          'Your pantry stays on your phones. The server only passes '
          'changes along and deletes them once every phone has them.',
    ),
    if (st.error != null) ...[
      const SizedBox(height: 12),
      _Note(icon: Icons.info_outline, text: st.error!),
    ],
    const SizedBox(height: 16),
    FilledButton.icon(
      onPressed: _busy ? null : _create,
      icon: const Icon(Icons.group_add_outlined),
      label: const Text('Start a family'),
    ),
    const SizedBox(height: 8),
    OutlinedButton.icon(
      onPressed: _busy ? null : _join,
      icon: const Icon(Icons.vpn_key_outlined),
      label: const Text('Join with a code'),
    ),
  ];

  List<Widget> _inFamily(FamilyStatus st, String me) {
    final family = st.family!;
    final theme = Theme.of(context);
    return [
      Card(
        margin: EdgeInsets.zero,
        child: Column(
          children: [
            for (final m in family.members)
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(m),
                subtitle: Text(
                  [
                    if (m == family.owner) 'Owner',
                    if (m == me) 'You',
                  ].join(' · '),
                ),
                trailing: family.isOwner && m != me
                    ? IconButton(
                        tooltip: 'Remove',
                        icon: const Icon(Icons.person_remove_outlined),
                        onPressed: _busy ? null : () => _remove(m),
                      )
                    : null,
              ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Text(_syncLine(st), style: theme.textTheme.bodySmall),
      if (st.error != null) ...[
        const SizedBox(height: 8),
        _Note(icon: Icons.info_outline, text: st.error!),
      ],
      const SizedBox(height: 16),
      FilledButton.icon(
        onPressed: _busy ? null : _invite,
        icon: const Icon(Icons.send_outlined),
        label: const Text('Invite on WhatsApp'),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: _busy || st.syncing
            ? null
            : () => _run(() => _controller.syncNow()),
        icon: const Icon(Icons.sync),
        label: Text(st.syncing ? 'Syncing…' : 'Sync now'),
      ),
      const SizedBox(height: 24),
      TextButton(
        style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
        onPressed: _busy ? null : _leave,
        child: const Text('Leave family'),
      ),
    ];
  }

  String _syncLine(FamilyStatus st) {
    final last = st.lastSyncAt;
    final when = last == null
        ? 'Not synced yet'
        : 'Last synced ${_ago(DateTime.now().difference(last))}';
    return st.pending > 0 ? '$when · ${st.pending} changes to send' : when;
  }

  static String _ago(Duration d) {
    if (d.inMinutes < 1) return 'just now';
    if (d.inHours < 1) return '${d.inMinutes} min ago';
    if (d.inDays < 1) return '${d.inHours} h ago';
    return '${d.inDays} d ago';
  }
}

class _JoinDialog extends StatefulWidget {
  const _JoinDialog();

  @override
  State<_JoinDialog> createState() => _JoinDialogState();
}

class _JoinDialogState extends State<_JoinDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Join a family'),
    content: TextField(
      controller: _ctrl,
      autofocus: true,
      textCapitalization: TextCapitalization.characters,
      decoration: const InputDecoration(
        labelText: 'Invite code',
        hintText: 'ABCD-2345',
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _ctrl.text.trim()),
        child: const Text('Join'),
      ),
    ],
  );
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: scheme.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
