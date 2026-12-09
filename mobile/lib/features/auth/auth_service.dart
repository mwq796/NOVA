import '../../core/api_client.dart';
import '../../core/session_storage.dart';

/// Handles registration, login, session refresh, and logout.
class AuthService {
  static Future<void> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    await ApiClient.post(
      '/auth/register',
      body: {
        'full_name': fullName.trim(),
        'email': email.trim(),
        'password': password,
      },
    );
  }

  static Future<UserSession> login({
    required String email,
    required String password,
  }) async {
    final data = await ApiClient.post(
      '/auth/login',
      body: {
        'email': email.trim(),
        'password': password,
      },
    ) as Map<String, dynamic>;

    final user = data['user'] as Map<String, dynamic>;
    final session = UserSession(
      userId: user['id'] as int,
      fullName: user['full_name'] as String,
      email: user['email'] as String,
      role: data['role'] as String,
      permissions: List<String>.from(data['permissions'] as List),
      token: data['access_token'] as String,
    );

    await SessionStorage.save(session);
    return session;
  }

  /// Refreshes the user's role and permissions from /auth/me when online.
  static Future<UserSession> refreshMe(UserSession current) async {
    final data = await ApiClient.get('/auth/me', token: current.token)
        as Map<String, dynamic>;
    final user = data['user'] as Map<String, dynamic>;
    final updated = UserSession(
      userId: user['id'] as int,
      fullName: user['full_name'] as String,
      email: user['email'] as String,
      role: user['role'] as String,
      permissions: List<String>.from(data['permissions'] as List),
      token: current.token,
    );
    await SessionStorage.save(updated);
    return updated;
  }

  static Future<void> logout() => SessionStorage.clear();
}
