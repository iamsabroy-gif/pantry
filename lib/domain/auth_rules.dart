import 'dart:convert';

final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

String normalizeEmail(String raw) => raw.trim().toLowerCase();

bool isValidEmail(String email) =>
    email.length <= 254 && _emailPattern.hasMatch(email);

/// "iamsabroy@gmail.com" → "i•••••••y@gmail.com"
String maskEmail(String email) {
  final at = email.indexOf('@');
  if (at < 1) return '•••';
  final user = email.substring(0, at);
  final domain = email.substring(at + 1);
  if (user.length <= 2) return '${user[0]}•@$domain';
  return '${user[0]}${'•' * (user.length - 2)}${user[user.length - 1]}@$domain';
}

/// Reads `exp` from a JWT payload. No signature check: the app only gates a
/// local pantry, and the token is issued over HTTPS by our own server.
DateTime? tokenExpiry(String token) {
  final parts = token.split('.');
  if (parts.length != 3) return null;
  try {
    final payload = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
    );
    final exp = payload is Map ? payload['exp'] : null;
    return exp is int
        ? DateTime.fromMillisecondsSinceEpoch(exp * 1000, isUtc: true)
        : null;
  } on FormatException {
    return null;
  }
}

class AuthFailure implements Exception {
  const AuthFailure(this.code, {this.retryAfter, this.attemptsLeft});

  /// Server error code (`wrong_code`, `expired`, …) or a client one
  /// (`offline`, `not_configured`, `server_error`).
  final String code;
  final int? retryAfter;
  final int? attemptsLeft;

  String get message {
    switch (code) {
      case 'invalid_email':
        return 'Enter a valid email address.';
      case 'wrong_code':
        return attemptsLeft == null
            ? "That code isn't right."
            : "That code isn't right ($attemptsLeft ${attemptsLeft == 1 ? 'try' : 'tries'} left).";
      case 'expired':
        return 'That code has expired. Send a new one.';
      case 'too_many_attempts':
        return 'Too many wrong tries. Send a new code.';
      case 'rate_limited':
        final wait = retryAfter ?? 60;
        return wait <= 90
            ? 'Too many tries. Wait $wait s and try again.'
            : 'Too many tries. Try again in ${(wait / 60).ceil()} min.';
      case 'busy':
        return 'Sign-in is busy. Try again tomorrow.';
      case 'send_failed':
        return "Couldn't send the email. Try again.";
      case 'offline':
        return "You're offline. Check your connection.";
      case 'not_configured':
        return 'Set the server address in Settings → Sign-in & family sharing.';
      default:
        return 'Something went wrong. Try again.';
    }
  }

  @override
  String toString() => 'AuthFailure($code)';
}
