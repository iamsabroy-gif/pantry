import 'dart:convert';

import 'package:testapp/services/family_api.dart';

/// In-memory stand-in for server/netlify/functions/_lib/family.mjs (same rules,
/// minus limits). Bodies go through JSON both ways, with whole doubles sent
/// as ints the way JavaScript does.
class FakeFamilyServer {
  final families = <String, Map<String, dynamic>>{};
  final devices =
      <String, Map<String, dynamic>>{}; // id -> {family, email, cursor}
  final invites = <String, Map<String, dynamic>>{};
  final changes = <Map<String, dynamic>>[]; // {family, seq, device, items}
  var _ids = 0;

  int get changeCount => changes.length;

  FakeFamilyClient client(String email) => FakeFamilyClient(this, email);

  Map<String, dynamic>? familyOf(String email) => families.values
      .where((f) => (f['members'] as List).contains(email))
      .firstOrNull;

  Map<String, dynamic> view(Map<String, dynamic> f, String email) => {
    'id': f['id'],
    'owner': f['owner'],
    'members': List.of(f['members'] as List),
    'isOwner': f['owner'] == email,
  };

  Map<String, dynamic> handle(
    String email,
    String action,
    Map<String, dynamic> b,
  ) {
    Never fail(String code) => throw FamilyFailure(code);
    Map<String, dynamic> member() {
      final f = familyOf(email);
      final d = devices[b['deviceId']];
      if (f == null ||
          d == null ||
          d['family'] != f['id'] ||
          d['email'] != email) {
        fail('not_in_family');
      }
      return f;
    }

    bool hasAfter(Map<String, dynamic> f, int seq) {
      if (seq >= (f['seq'] as int)) return true;
      final seqs = changes
          .where((c) => c['family'] == f['id'])
          .map((c) => c['seq'] as int);
      return seqs.isNotEmpty && seqs.reduce((a, b) => a < b ? a : b) <= seq + 1;
    }

    switch (action) {
      case 'create':
        if (familyOf(email) != null) fail('already_in_family');
        final f = {
          'id': 'f${++_ids}',
          'owner': email,
          'members': [email],
          'seq': 0,
        };
        families[f['id'] as String] = f;
        devices[b['deviceId'] as String] = {
          'family': f['id'],
          'email': email,
          'cursor': 0,
        };
        return {'family': view(f, email), 'cursor': 0};
      case 'invite':
        final f = member();
        if (!hasAfter(f, b['baseSeq'] as int)) fail('sync_first');
        final code = 'CODE${++_ids}';
        invites[code] = {
          'family': f['id'],
          'snapshot': b['snapshot'],
          'baseSeq': b['baseSeq'],
        };
        return {'code': code, 'expiresAt': '2026-12-10T00:00:00.000Z'};
      case 'join':
        final inv = invites.remove(b['code']) ?? fail('invalid_code');
        final f = families[inv['family']]!;
        final current = familyOf(email);
        if (current != null && current['id'] != f['id']) {
          fail('already_in_family');
        }
        if (current == null) (f['members'] as List).add(email);
        devices[b['deviceId'] as String] = {
          'family': f['id'],
          'email': email,
          'cursor': inv['baseSeq'],
        };
        return {
          'family': view(f, email),
          'snapshot': inv['snapshot'],
          'cursor': inv['baseSeq'],
        };
      case 'sync':
        final f = member();
        final cursor = b['cursor'] as int;
        if (!hasAfter(f, cursor)) fail('resync_needed');
        devices[b['deviceId']]!['cursor'] = cursor;
        final push = (b['push'] as List?) ?? const [];
        if (push.isNotEmpty) {
          f['seq'] = (f['seq'] as int) + 1;
          changes.add({
            'family': f['id'],
            'seq': f['seq'],
            'device': b['deviceId'],
            'items': push,
          });
        }
        final page = changes
            .where((c) => c['family'] == f['id'] && (c['seq'] as int) > cursor)
            .take(50)
            .toList();
        // Clean up what every phone (and open invite) has.
        final pins = [
          for (final d in devices.values)
            if (d['family'] == f['id']) d['cursor'] as int,
          for (final i in invites.values)
            if (i['family'] == f['id']) i['baseSeq'] as int,
        ];
        final low = pins.reduce((a, b) => a < b ? a : b);
        changes.removeWhere(
          (c) => c['family'] == f['id'] && (c['seq'] as int) <= low,
        );
        return {
          'family': view(f, email),
          'changes': [
            for (final c in page)
              if (c['device'] != b['deviceId'])
                {'seq': c['seq'], 'items': c['items']},
          ],
          'upTo': page.isEmpty ? cursor : page.last['seq'],
          'more': page.length == 50,
        };
      case 'leave':
        devices.remove(b['deviceId']);
        final f = familyOf(email);
        if (f != null && !devices.values.any((d) => d['email'] == email)) {
          (f['members'] as List).remove(email);
          if ((f['members'] as List).isEmpty) families.remove(f['id']);
        }
        return {'left': true};
      case 'remove':
        final f = familyOf(email) ?? fail('not_in_family');
        (f['members'] as List).remove(b['email']);
        devices.removeWhere((_, d) => d['email'] == b['email']);
        return {'family': view(f, email)};
    }
    fail('not_found');
  }
}

Object? _jsLike(Object? v) => switch (v) {
  double d when d == d.truncateToDouble() && d.isFinite => d.toInt(),
  Map m => {for (final e in m.entries) e.key: _jsLike(e.value)},
  List l => [for (final e in l) _jsLike(e)],
  _ => v,
};

class FakeFamilyClient implements FamilyApi {
  FakeFamilyClient(this.server, this.email);

  final FakeFamilyServer server;
  final String email;
  bool offline = false;

  @override
  Future<Map<String, dynamic>> call(
    String action,
    Map<String, Object?> body,
  ) async {
    if (offline) throw const FamilyFailure('offline');
    final sent = jsonDecode(jsonEncode(_jsLike(body))) as Map<String, dynamic>;
    final res = server.handle(email, action, sent);
    return jsonDecode(jsonEncode(_jsLike(res))) as Map<String, dynamic>;
  }
}
