import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/cache_storage.dart';
import '../../core/session_storage.dart';
import '../../core/ui_widgets.dart';
import '../../main.dart';
import '../auth/auth_service.dart';
import '../auth/login_screen.dart';
import '../bookmarks/bookmarks_screen.dart';
import 'change_password_screen.dart';
import 'edit_profile_screen.dart';

/// Screen 9: Displays user profile (cache-then-network), role chip, settings list, and logout.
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

  /// Cache-then-network for user profile (`cache_<userId>_profile`).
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
    final initial = _fullName.isNotEmpty ? _fullName[0].toUpperCase() : '?';

    return Column(
      children: [
        if (_isOffline) const NovaOfflineBanner(),
        Expanded(
          child: RefreshIndicator(
            color: NovaColors.gold,
            backgroundColor: NovaColors.slate,
            onRefresh: _loadCacheThenNetwork,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Branded dark-slate profile header card
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: NovaColors.slate,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: NovaColors.gold.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: NovaColors.gold, width: 2),
                        ),
                        child: CircleAvatar(
                          radius: 26,
                          backgroundColor: NovaColors.gold.withValues(alpha: 0.2),
                          child: Text(
                            initial,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: NovaColors.gold,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _fullName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _email,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.72),
                                fontSize: 13,
                              ),
                            ),
                            if (_city.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Icon(
                                    Icons.location_on_outlined,
                                    size: 13,
                                    color: NovaColors.gold.withValues(alpha: 0.9),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    _city,
                                    style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.8),
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      NovaBadge(label: _role.toUpperCase(), goldTint: true),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Grouped account actions menu
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      _ProfileMenuTile(
                        icon: Icons.edit_outlined,
                        title: 'Edit Profile',
                        subtitle: 'Update your name and city',
                        onTap: () async {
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
                      ),
                      const Divider(height: 1, color: NovaColors.border),
                      _ProfileMenuTile(
                        icon: Icons.lock_outline_rounded,
                        title: 'Change Password',
                        subtitle: 'Keep your account secure',
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ChangePasswordScreen(
                                session: widget.session,
                              ),
                            ),
                          );
                        },
                      ),
                      const Divider(height: 1, color: NovaColors.border),
                      _ProfileMenuTile(
                        icon: Icons.bookmark_outline_rounded,
                        title: 'My Bookmarks',
                        subtitle: 'Saved articles and events (available offline)',
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => BookmarksScreen(
                                session: widget.session,
                              ),
                            ),
                          );
                        },
                      ),
                      const Divider(height: 1, color: NovaColors.border),
                      _ProfileMenuTile(
                        icon: Icons.logout_rounded,
                        title: 'Logout',
                        subtitle: 'Clear session and offline cache',
                        onTap: () => _logout(context),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Server-enforced permissions overview
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'SERVER PERMISSIONS',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.2,
                            color: NovaColors.gold,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: _permissions
                              .map((p) => NovaBadge(label: p))
                              .toList(),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ProfileMenuTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ProfileMenuTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: NovaColors.paper,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: NovaColors.border),
        ),
        child: Icon(icon, size: 20, color: NovaColors.slate),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
          color: NovaColors.slate,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontSize: 12,
          color: NovaColors.slate.withValues(alpha: 0.6),
        ),
      ),
      trailing: Icon(
        Icons.chevron_right_rounded,
        color: NovaColors.slate.withValues(alpha: 0.4),
      ),
      onTap: onTap,
    );
  }
}
