import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/auth_rules.dart';
import '../providers.dart';

/// Two steps on one screen (email, then code), so a successful sign-in
/// never leaves a stray route on top of the home screen.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key, this.popOnSuccess = false});

  /// Opened from a screen (e.g. Family sharing): close after signing in.
  final bool popOnSuccess;

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _emailController = TextEditingController();
  final _codeController = TextEditingController();

  String? _sentTo; // null = email step
  String? _error;
  bool _busy = false;
  int _resendIn = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _emailController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  void _startCountdown(int seconds) {
    _timer?.cancel();
    setState(() => _resendIn = seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _resendIn--);
      if (_resendIn <= 0) t.cancel();
    });
  }

  Future<void> _sendCode() async {
    final email = normalizeEmail(_sentTo ?? _emailController.text);
    if (!isValidEmail(email)) {
      setState(() => _error = const AuthFailure('invalid_email').message);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final resendAfter = await ref
          .read(authServiceProvider)
          .requestCode(email);
      if (!mounted) return;
      _codeController.clear();
      setState(() => _sentTo = email);
      _startCountdown(resendAfter);
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    final code = _codeController.text;
    if (_busy || code.length != 6 || _sentTo == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // On success the app root swaps this screen for the home screen.
      await ref.read(authProvider.notifier).verify(_sentTo!, code);
      if (widget.popOnSuccess && mounted) Navigator.of(context).pop();
    } on AuthFailure catch (e) {
      if (!mounted) return;
      _codeController.clear();
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _changeEmail() {
    _timer?.cancel();
    setState(() {
      _sentTo = null;
      _error = null;
      _resendIn = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: widget.popOnSuccess ? AppBar() : null,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.kitchen,
                    size: 56,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Pantry',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 32),
                  if (_sentTo == null)
                    ..._emailStep(theme)
                  else
                    ..._codeStep(theme),
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _emailStep(ThemeData theme) => [
    Text(
      'Sign in with your email. We\'ll send you a 6-digit code.',
      textAlign: TextAlign.center,
      style: theme.textTheme.bodyMedium,
    ),
    const SizedBox(height: 16),
    TextField(
      controller: _emailController,
      keyboardType: TextInputType.emailAddress,
      autofillHints: const [AutofillHints.email],
      autocorrect: false,
      textInputAction: TextInputAction.send,
      enabled: !_busy,
      decoration: const InputDecoration(labelText: 'Email'),
      onSubmitted: (_) => _sendCode(),
    ),
    const SizedBox(height: 16),
    FilledButton(
      onPressed: _busy ? null : _sendCode,
      child: _busy ? const _Spinner() : const Text('Send code'),
    ),
  ];

  List<Widget> _codeStep(ThemeData theme) => [
    Text(
      'Code sent to ${maskEmail(_sentTo!)}.\n'
      'Check Spam if it isn\'t there in a minute.',
      textAlign: TextAlign.center,
      style: theme.textTheme.bodyMedium,
    ),
    const SizedBox(height: 16),
    TextField(
      controller: _codeController,
      keyboardType: TextInputType.number,
      autofillHints: const [AutofillHints.oneTimeCode],
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(6),
      ],
      enabled: !_busy,
      autofocus: true,
      textAlign: TextAlign.center,
      style: theme.textTheme.headlineSmall?.copyWith(letterSpacing: 8),
      decoration: const InputDecoration(labelText: '6-digit code'),
      onChanged: (value) {
        if (value.length == 6) _verify();
      },
    ),
    const SizedBox(height: 16),
    if (_busy) const Center(child: _Spinner()),
    // Wrap, not Row: the two buttons stack on narrow screens or large text.
    Wrap(
      alignment: WrapAlignment.spaceBetween,
      children: [
        TextButton(
          onPressed: _busy ? null : _changeEmail,
          child: const Text('Change email'),
        ),
        TextButton(
          onPressed: _busy || _resendIn > 0 ? null : _sendCode,
          child: Text(
            _resendIn > 0 ? 'Resend code in $_resendIn s' : 'Resend code',
          ),
        ),
      ],
    ),
  ];
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) => const SizedBox.square(
    dimension: 20,
    child: CircularProgressIndicator(strokeWidth: 2),
  );
}
