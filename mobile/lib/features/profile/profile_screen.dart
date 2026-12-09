import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/cache_storage.dart';
import '../../core/session_storage.dart';
import '../auth/auth_service.dart';
import '../auth/login_screen.dart';
import '../bookmarks/bookmarks_screen.dart';
import 'change_password_screen.dart';
import 'edit_profile_screen.dart';

/// Screen 9: Displays user profile (cache-then-network), role chip, permissions, and logout.
class ProfileScreen extends StatefulWidget {
  final UserSession session;

  const ProfileScreen({super.key, required this.session});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late String _fullName;
  late String _email;
  late String _role;
  late List<String> _permissions;
  String _city = '';
  bool _isOffline = false;

  @override
  void initState() {
    super.initState();
    _fullName = widget.session.fullName;
    _email = widget.session.email;
    _role = widget.session.role;
    _permissions = widget.session.permissions;
    _loadCacheThenNetwork();
  }

  /// Cache-then-network for user profile (`cache_<userId>_profile`):
  /// 1. Read cached profile JSON if available and render immediately.
  /// 2. Refresh from `/auth/me`, update UI, and overwrite `cache_<userId>_profile`.
  /// 3. Show offline banner if the network request fails.
  Future<void> _loadCacheThenNetwork() async {
    final cached = await CacheStorage.readProfile(widget.session.userId);
    if (cached != null && mounted) {
      setState(() {
        _fullName = cached['full_name'] as String? ?? _fullName;
        _email = cached['email'] as String? ?? _email;
        _role = cached['role'] as String? ?? _role;
        _city = cached['city'] as String? ?? '';
        if (cached['permissions'] is List) {
          _permissions = List<String>.from(cached['permissions'] as List);
        }
      });
    }

    try {
      final data = await ApiClient.get('/auth/me', token: widget.session.token)
          as Map<String, dynamic>;
      final user = data['user'] as Map<String, dynamic>;
      final perms = List<String>.from(data['permissions'] as List);

      await CacheStorage.saveProfile(widget.session.userId, {
        'id': user['id'],
        'full_name': user['full_name'],
        'email': user['email'],
        'role': user['role'],
        'city': user['city'],
        'permissions': perms,
      });

      if (!mounted) return;
      setState(() {
        _fullName = user['full_name'] as String;
        _email = user['email'] as String;
        _role = user['role'] as String;
        _city = user['city'] as String? ?? '';
        _permissions = perms;
        _isOffline = false;
      });
    } on ApiException {
      if (!mounted) return;
      setState(() => _isOffline = true);
    }
  }

  Future<void> _logout(BuildContext context) async {
    await AuthService.logout();
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (_isOffline)
          Container(
            width: double.infinity,
            color: Theme.of(context).colorScheme.secondaryContainer,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Icon(
                  Icons.wifi_off,
                  size: 18,
                  color: Theme.of(context).colorScheme.onSecondaryContainer,
                ),
                const SizedBox(width: 8),
                Text(
                  'Offline - showing saved data',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSecondaryContainer,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadCacheThenNetwork,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 26,
                              child: Text(
                                _fullName.isNotEmpty
                                    ? _fullName[0].toUpperCase()
                                    : '?',
                                style: const TextStyle(fontSize: 22),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _fullName,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.bold),
                                  ),
                                  Text(
                                    _email,
                                    style:
                                        Theme.of(context).textTheme.bodyMedium,
                                  ),
                                  if (_city.isNotEmpty)
                                    Text(
                                      _city,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                ],
                              ),
                            ),
                            Chip(
                              label: Text(_role.toUpperCase()),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Server Permissions',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: _permissions
                              .map((p) => Chip(
                                    label: Text(
                                      p,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                    visualDensity: VisualDensity.compact,
                                  ))
                              .toList(),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton.tonalIcon(
                  onPressed: () async {
                    final changed = await Navigator.of(context).push<bool>(
                      MaterialPageRoute(
                        builder: (_) => EditProfileScreen(
                          session: widget.session,
                          currentName: _fullName,
                          currentCity: _city,
                        ),
                      ),
                    );
                    if (changed == true) _loadCacheThenNetwork();
                  },
                  icon: const Icon(Icons.edit),
                  label: const Text('Edit Profile'),
                ),
                const SizedBox(height: 10),
                FilledButton.tonalIcon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            ChangePasswordScreen(session: widget.session),
                      ),
                    );
                  },
                  icon: const Icon(Icons.lock_outline),
                  label: const Text('Change Password'),
                ),
                const SizedBox(height: 10),
                FilledButton.tonalIcon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            BookmarksScreen(session: widget.session),
                      ),
                    );
                  },
                  icon: const Icon(Icons.bookmark_border),
                  label: const Text('My Bookmarks'),
                ),
                const SizedBox(height: 10),
                FilledButton.tonalIcon(
                  onPressed: () => _logout(context),
                  icon: const Icon(Icons.logout),
                  label: const Text('Logout'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
