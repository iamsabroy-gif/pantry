import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../domain/auth_rules.dart';

class AuthSession {
  const AuthSession({required this.email, required this.expiresAt});

  final String email;
  final DateTime expiresAt;
}

/// Talks to the sign-in server (server/netlify/functions) and keeps the token
/// in Android Keystore-backed storage.
class AuthService {
  AuthService({
    required this.baseUrl,
    http.Client? client,
    FlutterSecureStorage? storage,
  }) : _client = client ?? http.Client(),
       _storage = storage ?? const FlutterSecureStorage();

  static const _tokenKey = 'auth_token';
  static const _emailKey = 'auth_email';

  final String baseUrl;
  final http.Client _client;
  final FlutterSecureStorage _storage;

  /// Sends a code to [email]. Returns the seconds to wait before a resend.
  Future<int> requestCode(String email) async {
    final body = await _post('otp/request', {'email': normalizeEmail(email)});
    return (body['resendAfter'] as num?)?.toInt() ?? 60;
  }

  Future<AuthSession> verify(String email, String code) async {
    final body = await _post('otp/verify', {
      'email': normalizeEmail(email),
      'code': code,
    });
    final token = body['token'];
    final expiry = token is String ? tokenExpiry(token) : null;
    if (expiry == null) throw const AuthFailure('server_error');

    final signedInEmail = (body['email'] as String?) ?? normalizeEmail(email);
    await _storage.write(key: _tokenKey, value: token as String);
    await _storage.write(key: _emailKey, value: signedInEmail);
    return AuthSession(email: signedInEmail, expiresAt: expiry);
  }

  /// The stored session, if its token hasn't expired. Works offline.
  Future<AuthSession?> currentSession({DateTime? now}) async {
    final token = await _storage.read(key: _tokenKey);
    final email = await _storage.read(key: _emailKey);
    if (token == null || email == null) return null;
    final expiry = tokenExpiry(token);
    if (expiry == null || !expiry.isAfter(now ?? DateTime.now())) {
      await signOut();
      return null;
    }
    return AuthSession(email: email, expiresAt: expiry);
  }

  /// Whether the server answers its health check (Settings → Test connection).
  Future<void> checkServer() async {
    if (baseUrl.isEmpty) throw const AuthFailure('not_configured');
    final base = baseUrl.endsWith('/') ? baseUrl : '$baseUrl/';
    final http.Response res;
    try {
      res = await _client
          .get(Uri.parse('${base}health'))
          .timeout(const Duration(seconds: 20));
    } on SocketException {
      throw const AuthFailure('offline');
    } on http.ClientException {
      throw const AuthFailure('offline');
    } on TimeoutException {
      throw const AuthFailure('offline');
    } on FormatException {
      throw const AuthFailure('not_configured');
    }
    if (res.statusCode != 200) throw const AuthFailure('server_error');
  }

  /// The stored sign-in token, for calls that need the signed-in user.
  Future<String?> token() async =>
      (await currentSession()) == null ? null : _storage.read(key: _tokenKey);

  Future<void> signOut() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _emailKey);
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, String> payload,
  ) async {
    if (baseUrl.isEmpty) throw const AuthFailure('not_configured');
    final base = baseUrl.endsWith('/') ? baseUrl : '$baseUrl/';

    final http.Response res;
    try {
      res = await _client
          .post(
            Uri.parse('$base$path'),
            headers: {'content-type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 20));
    } on SocketException {
      throw const AuthFailure('offline');
    } on http.ClientException {
      throw const AuthFailure('offline');
    } on TimeoutException {
      throw const AuthFailure('offline');
    }

    Map<String, dynamic> body;
    try {
      final decoded = jsonDecode(res.body);
      body = decoded is Map<String, dynamic> ? decoded : const {};
    } on FormatException {
      body = const {};
    }

    if (res.statusCode == 200) return body;
    throw AuthFailure(
      (body['error'] as String?) ?? 'server_error',
      retryAfter: (body['retryAfter'] as num?)?.toInt(),
      attemptsLeft: (body['attemptsLeft'] as num?)?.toInt(),
    );
  }
}
