import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/auth_service.dart';
import '../providers.dart';

/// Signed-in session, or null when signed out. The app root switches on it.
class AuthController extends AsyncNotifier<AuthSession?> {
  AuthService get _service => ref.read(authServiceProvider);

  @override
  Future<AuthSession?> build() =>
      ref.watch(authServiceProvider).currentSession();

  /// Throws [AuthFailure] on a wrong or expired code; the screen shows it.
  Future<void> verify(String email, String code) async {
    final session = await _service.verify(email, code);
    state = AsyncData(session);
  }

  Future<void> signOut() async {
    await _service.signOut();
    state = const AsyncData(null);
  }
}
