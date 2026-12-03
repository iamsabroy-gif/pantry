import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

/// A refused family call. [code] is the server's error, or 'offline',
/// 'signed_out' or 'not_configured'.
class FamilyFailure implements Exception {
  const FamilyFailure(this.code);

  final String code;

  String get message => switch (code) {
    'offline' => "Couldn't reach the server. Check your connection.",
    'signed_out' => 'Sign in again to use family sharing.',
    'not_configured' =>
      'Set the server address in Settings → Sign-in & family sharing.',
    'invalid_code' => "That code didn't work. It may be used or expired.",
    'already_in_family' => "You're already in a family. Leave it first.",
    'family_full' => 'That family is full.',
    'rate_limited' => 'Too many tries. Wait an hour and try again.',
    'not_in_family' => "You're no longer in this family.",
    'resync_needed' =>
      'This phone was offline too long. Ask a family member for a new invite.',
    'snapshot_too_large' => 'The pantry is too large to send in an invite.',
    'not_owner' => 'Only the family owner can do that.',
    _ => 'Something went wrong. Try again.',
  };

  @override
  String toString() => 'FamilyFailure($code)';
}

/// The server's family endpoints (server/netlify/functions/family.mjs).
abstract class FamilyApi {
  Future<Map<String, dynamic>> call(String action, Map<String, Object?> body);
}

class HttpFamilyApi implements FamilyApi {
  HttpFamilyApi({
    required this.baseUrl,
    required this.token,
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String baseUrl;
  final Future<String?> Function() token;
  final http.Client _client;

  @override
  Future<Map<String, dynamic>> call(
    String action,
    Map<String, Object?> body,
  ) async {
    if (baseUrl.isEmpty) throw const FamilyFailure('not_configured');
    final t = await token();
    if (t == null) throw const FamilyFailure('signed_out');
    final base = baseUrl.endsWith('/') ? baseUrl : '$baseUrl/';

    final http.Response res;
    try {
      res = await _client
          .post(
            Uri.parse('${base}family/$action'),
            headers: {
              'content-type': 'application/json',
              'authorization': 'Bearer $t',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 30));
    } on SocketException {
      throw const FamilyFailure('offline');
    } on http.ClientException {
      throw const FamilyFailure('offline');
    } on TimeoutException {
      throw const FamilyFailure('offline');
    }

    Map<String, dynamic> decoded;
    try {
      final j = jsonDecode(res.body);
      decoded = j is Map<String, dynamic> ? j : const {};
    } on FormatException {
      decoded = const {};
    }
    if (res.statusCode == 200) return decoded;
    throw FamilyFailure((decoded['error'] as String?) ?? 'server_error');
  }
}
