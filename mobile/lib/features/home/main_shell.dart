import 'package:flutter/material.dart';

import '../../core/session_storage.dart';
import '../admin/admin_tab_screen.dart';
import '../announcements/announcements_screen.dart';
import '../articles/articles_screen.dart';
import '../events/events_screen.dart';
import '../profile/profile_screen.dart';
import '../sparrow/sparrow_screen.dart';

/// Role-aware bottom navigation shell.
///
/// Members and sparrows see: Announcements, Events, Sparrow, Profile.
/// Admins see: Announcements, Events, Profile, Admin.
class MainShell extends StatefulWidget {
  final UserSession session;

  const MainShell({super.key, required this.session});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final isAdmin = widget.session.role == 'admin';

    final tabs = <_NavTab>[
      _NavTab(
        label: 'Announcements',
        icon: Icons.campaign_outlined,
        selectedIcon: Icons.campaign,
        page: AnnouncementsScreen(session: widget.session),
      ),
      _NavTab(
        label: 'Events',
        icon: Icons.event_outlined,
        selectedIcon: Icons.event,
        page: EventsScreen(session: widget.session),
      ),
      _NavTab(
        label: 'Articles',
        icon: Icons.article_outlined,
        selectedIcon: Icons.article,
        page: ArticlesScreen(session: widget.session),
      ),
      if (!isAdmin)
        _NavTab(
          label: 'Sparrow',
          icon: Icons.volunteer_activism_outlined,
          selectedIcon: Icons.volunteer_activism,
          page: SparrowScreen(session: widget.session),
        ),
      _NavTab(
        label: 'Profile',
        icon: Icons.person_outline,
        selectedIcon: Icons.person,
        page: ProfileScreen(session: widget.session),
      ),
      if (isAdmin)
        _NavTab(
          label: 'Admin',
          icon: Icons.admin_panel_settings_outlined,
          selectedIcon: Icons.admin_panel_settings,
          page: AdminTabScreen(session: widget.session),
        ),
    ];

    final safeIndex = _selectedIndex.clamp(0, tabs.length - 1);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Image.asset(
              'assets/images/nova-logo.jpg',
              height: 28,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: 10),
            Text(tabs[safeIndex].label),
          ],
        ),
      ),
      body: tabs[safeIndex].page,
      bottomNavigationBar: NavigationBar(
        selectedIndex: safeIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
        },
        destinations: tabs
            .map(
              (t) => NavigationDestination(
                icon: Icon(t.icon),
                selectedIcon: Icon(t.selectedIcon),
                label: t.label,
              ),
            )
            .toList(),
      ),
    );
  }
}

class _NavTab {
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final Widget page;

  const _NavTab({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.page,
  });
}
