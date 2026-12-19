import 'package:flutter/material.dart';

import '../../core/session_storage.dart';
import '../../main.dart';
import '../admin/admin_tab_screen.dart';
import '../announcements/announcements_screen.dart';
import '../articles/articles_screen.dart';
import '../events/events_screen.dart';
import '../profile/profile_screen.dart';
import '../sparrow/sparrow_screen.dart';

/// Role-aware navigation shell with a floating pill bottom bar.
///
/// Uses [IndexedStack] so switching tabs preserves scroll position, search text,
/// and loaded lists. Uses [PopScope] so Android back returns to tab 0 first.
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
        label: 'News',
        appBarTitle: 'Announcements',
        icon: Icons.campaign_outlined,
        selectedIcon: Icons.campaign_rounded,
        page: AnnouncementsScreen(session: widget.session),
      ),
      _NavTab(
        label: 'Events',
        appBarTitle: 'Events',
        icon: Icons.event_outlined,
        selectedIcon: Icons.event_rounded,
        page: EventsScreen(session: widget.session),
      ),
      _NavTab(
        label: 'Articles',
        appBarTitle: 'Articles',
        icon: Icons.auto_stories_outlined,
        selectedIcon: Icons.auto_stories_rounded,
        page: ArticlesScreen(session: widget.session),
      ),
      if (!isAdmin)
        _NavTab(
          label: 'Sparrow',
          appBarTitle: 'Sparrow',
          icon: Icons.volunteer_activism_outlined,
          selectedIcon: Icons.volunteer_activism_rounded,
          page: SparrowScreen(session: widget.session),
        ),
      _NavTab(
        label: 'Profile',
        appBarTitle: 'Profile',
        icon: Icons.person_outline_rounded,
        selectedIcon: Icons.person_rounded,
        page: ProfileScreen(session: widget.session),
      ),
      if (isAdmin)
        _NavTab(
          label: 'Admin',
          appBarTitle: 'Admin Console',
          icon: Icons.admin_panel_settings_outlined,
          selectedIcon: Icons.admin_panel_settings_rounded,
          page: AdminTabScreen(session: widget.session),
        ),
    ];

    final safeIndex = _selectedIndex.clamp(0, tabs.length - 1);

    return PopScope(
      canPop: safeIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && safeIndex != 0) {
          setState(() => _selectedIndex = 0);
        }
      },
      child: Scaffold(
        extendBody: false,
        appBar: AppBar(
          titleSpacing: 16,
          title: Row(
            children: [
              const Text(
                'NOVA',
                style: TextStyle(
                  color: NovaColors.gold,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.6,
                ),
              ),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 10),
                width: 1,
                height: 16,
                color: Colors.white.withValues(alpha: 0.25),
              ),
              Expanded(
                child: Text(
                  tabs[safeIndex].appBarTitle,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
        body: IndexedStack(
          index: safeIndex,
          children: tabs.map((t) => t.page).toList(),
        ),
        bottomNavigationBar: _FloatingPillNavBar(
          tabs: tabs,
          selectedIndex: safeIndex,
          onSelect: (index) => setState(() => _selectedIndex = index),
        ),
      ),
    );
  }
}

/// Floating pill-shaped navigation bar with vertical dividers and a warm
/// gold-tinted active tab highlight matching the user's design reference.
class _FloatingPillNavBar extends StatelessWidget {
  final List<_NavTab> tabs;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  const _FloatingPillNavBar({
    required this.tabs,
    required this.selectedIndex,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
        child: Container(
          height: 68,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(34),
            border: Border.all(color: NovaColors.border),
            boxShadow: [
              BoxShadow(
                color: NovaColors.slate.withValues(alpha: 0.08),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              for (var i = 0; i < tabs.length; i++) ...[
                if (i > 0)
                  Container(
                    width: 1,
                    height: 30,
                    color: NovaColors.border,
                  ),
                Expanded(
                  child: _PillNavItem(
                    tab: tabs[i],
                    selected: i == selectedIndex,
                    onTap: () => onSelect(i),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PillNavItem extends StatelessWidget {
  final _NavTab tab;
  final bool selected;
  final VoidCallback onTap;

  const _PillNavItem({
    required this.tab,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = selected
        ? NovaColors.slate
        : NovaColors.slate.withValues(alpha: 0.72);

    return Material(
      color: selected
          ? NovaColors.gold.withValues(alpha: 0.22)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                selected ? tab.selectedIcon : tab.icon,
                size: 22,
                color: fg,
              ),
              const SizedBox(height: 3),
              Text(
                tab.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: fg,
                  height: 1.0,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavTab {
  final String label;
  final String appBarTitle;
  final IconData icon;
  final IconData selectedIcon;
  final Widget page;

  const _NavTab({
    required this.label,
    required this.appBarTitle,
    required this.icon,
    required this.selectedIcon,
    required this.page,
  });
}
