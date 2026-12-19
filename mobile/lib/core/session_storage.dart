import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Holds the currently logged-in user's session data.
class UserSession {
  final int userId;
  final String fullName;
  final String email;
  final String role;
  final List<String> permissions;
  final String token;

  const UserSession({
    required this.userId,
    required this.fullName,
    required this.email,
    required this.role,
    required this.permissions,
    required this.token,
  });

  bool hasPermission(String code) => permissions.contains(code);
}

/// Persists JWT token, user profile, and permissions in [SharedPreferences].
class SessionStorage {
  static const _keyToken = 'auth_token';
  static const _keyUserId = 'user_id';
  static const _keyFullName = 'user_full_name';
  static const _keyEmail = 'user_email';
  static const _keyRole = 'user_role';
  static const _keyPermissions = 'user_permissions';

  static Future<void> save(UserSession session) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyToken, session.token);
    await prefs.setInt(_keyUserId, session.userId);
    await prefs.setString(_keyFullName, session.fullName);
    await prefs.setString(_keyEmail, session.email);
    await prefs.setString(_keyRole, session.role);
    await prefs.setString(_keyPermissions, jsonEncode(session.permissions));
  }

  static Future<UserSession?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_keyToken);
    final userId = prefs.getInt(_keyUserId);
    final fullName = prefs.getString(_keyFullName);
    final email = prefs.getString(_keyEmail);
    final role = prefs.getString(_keyRole);
    final permsRaw = prefs.getString(_keyPermissions);

    if (token == null ||
        userId == null ||
        fullName == null ||
        email == null ||
        role == null) {
      return null;
    }

    final permissions = permsRaw != null
        ? List<String>.from(jsonDecode(permsRaw) as List)
        : <String>[];

    return UserSession(
      userId: userId,
      fullName: fullName,
      email: email,
      role: role,
      permissions: permissions,
      token: token,
    );
  }

  /// Clears auth session and any per-user offline cache keys on logout.
  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getInt(_keyUserId);

    await prefs.remove(_keyToken);
    await prefs.remove(_keyUserId);
    await prefs.remove(_keyFullName);
    await prefs.remove(_keyEmail);
    await prefs.remove(_keyRole);
    await prefs.remove(_keyPermissions);

    if (userId != null) {
      await prefs.remove('cache_${userId}_announcements');
      await prefs.remove('cache_${userId}_events');
      await prefs.remove('cache_${userId}_articles');
      await prefs.remove('cache_${userId}_bookmarks');
      await prefs.remove('cache_${userId}_profile');
      final ticketPrefix = 'cache_${userId}_ticket_';
      final ticketKeys =
          prefs.getKeys().where((k) => k.startsWith(ticketPrefix)).toList();
      for (final key in ticketKeys) {
        await prefs.remove(key);
      }
    }
  }
}
