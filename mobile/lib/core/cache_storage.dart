import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Per-user offline cache backed by [SharedPreferences] using JSON strings.
///
/// Cache keys follow PRD Section 10:
/// - `cache_<userId>_announcements`
/// - `cache_<userId>_events`
/// - `cache_<userId>_articles`
/// - `cache_<userId>_bookmarks`
/// - `cache_<userId>_profile`
///
/// Prefixing every key with `<userId>` isolates cached data between users on the
/// same device, and [SessionStorage.clear] deletes every cache key on logout.
class CacheStorage {
  static String _announcementsKey(int userId) => 'cache_${userId}_announcements';
  static String _eventsKey(int userId) => 'cache_${userId}_events';
  static String _articlesKey(int userId) => 'cache_${userId}_articles';
  static String _bookmarksKey(int userId) => 'cache_${userId}_bookmarks';
  static String _profileKey(int userId) => 'cache_${userId}_profile';

  /// Saves a JSON list (announcements or events) for [userId].
  static Future<void> saveList(String key, List<dynamic> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, jsonEncode(items));
  }

  /// Reads a cached JSON list, returning `null` if no cache exists yet.
  static Future<List<Map<String, dynamic>>?> readList(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded.cast<Map<String, dynamic>>();
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveAnnouncements(int userId, List<dynamic> items) =>
      saveList(_announcementsKey(userId), items);

  static Future<List<Map<String, dynamic>>?> readAnnouncements(int userId) =>
      readList(_announcementsKey(userId));

  static Future<void> saveEvents(int userId, List<dynamic> items) =>
      saveList(_eventsKey(userId), items);

  static Future<List<Map<String, dynamic>>?> readEvents(int userId) =>
      readList(_eventsKey(userId));

  static Future<void> saveArticles(int userId, List<dynamic> items) =>
      saveList(_articlesKey(userId), items);

  static Future<List<Map<String, dynamic>>?> readArticles(int userId) =>
      readList(_articlesKey(userId));

  static Future<void> saveBookmarks(int userId, List<dynamic> items) =>
      saveList(_bookmarksKey(userId), items);

  static Future<List<Map<String, dynamic>>?> readBookmarks(int userId) =>
      readList(_bookmarksKey(userId));

  /// Saves the user profile JSON map for offline display.
  static Future<void> saveProfile(int userId, Map<String, dynamic> profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_profileKey(userId), jsonEncode(profile));
  }

  /// Reads the cached user profile JSON map, or `null` if not cached yet.
  static Future<Map<String, dynamic>?> readProfile(int userId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_profileKey(userId));
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  static String _ticketKey(int userId, int eventId) =>
      'cache_${userId}_ticket_$eventId';

  /// Caches an event QR ticket code locally so it works offline at the venue door.
  static Future<void> saveTicket(int userId, int eventId, String code) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_ticketKey(userId, eventId), code);
  }

  /// Reads a cached event QR ticket code, or `null` if not cached yet.
  static Future<String?> readTicket(int userId, int eventId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_ticketKey(userId, eventId));
  }
}
