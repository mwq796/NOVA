import 'package:flutter/material.dart';

import '../../core/session_storage.dart';
import '../../main.dart';
import '../admin/admin_tab_screen.dart';
import '../announcements/announcements_screen.dart';
import '../articles/articles_screen.dart';
import '../events/events_screen.dart';
import '../profile/profile_screen.dart';
import '../sparrow/sparrow_screen.dart';

/// Role-aware bottom navigation shell.
///
/// Members and sparrows see: Announcements, Events, Articles, Sparrow, Profile.
/// Admins see: Announcements, Events, Articles, Profile, Admin.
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
        selectedIcon: Icons.campaign_rounded,
        page: AnnouncementsScreen(session: widget.session),
      ),
      _NavTab(
        label: 'Events',
        icon: Icons.event_outlined,
        selectedIcon: Icons.event_rounded,
        page: EventsScreen(session: widget.session),
      ),
      _NavTab(
        label: 'Articles',
        icon: Icons.auto_stories_outlined,
        selectedIcon: Icons.auto_stories_rounded,
        page: ArticlesScreen(session: widget.session),
      ),
      if (!isAdmin)
        _NavTab(
          label: 'Sparrow',
          icon: Icons.volunteer_activism_outlined,
          selectedIcon: Icons.volunteer_activism_rounded,
          page: SparrowScreen(session: widget.session),
        ),
      _NavTab(
        label: 'Profile',
        icon: Icons.person_outline_rounded,
        selectedIcon: Icons.person_rounded,
        page: ProfileScreen(session: widget.session),
      ),
      if (isAdmin)
        _NavTab(
          label: 'Admin',
          icon: Icons.admin_panel_settings_outlined,
          selectedIcon: Icons.admin_panel_settings_rounded,
          page: AdminTabScreen(session: widget.session),
        ),
    ];

    final safeIndex = _selectedIndex.clamp(0, tabs.length - 1);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Image.asset(
                'assets/images/nova-logo.jpg',
                height: 30,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                tabs[safeIndex].label,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: NovaColors.gold.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: NovaColors.gold.withValues(alpha: 0.5),
                ),
              ),
              child: Text(
                widget.session.role.toUpperCase(),
                style: const TextStyle(
                  color: NovaColors.gold,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.9,
                ),
              ),
            ),
          ],
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(2),
          child: ColoredBox(
            color: NovaColors.gold,
            child: SizedBox(width: double.infinity, height: 2),
          ),
        ),
      ),
      body: tabs[safeIndex].page,
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: NovaColors.border)),
        ),
        child: NavigationBar(
          height: 68,
          elevation: 0,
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
