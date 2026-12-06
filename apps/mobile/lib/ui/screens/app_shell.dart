import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../widgets/glass.dart';
import 'analytics_screen.dart';
import 'explore_screen.dart';
import 'home_screen.dart';
import 'profile_screen.dart';
import 'watchlist_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selectedIndex = 0;

  void _select(int index) => setState(() => _selectedIndex = index);

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(onExplore: () => _select(1)),
      const ExploreScreen(),
      const AnalyticsScreen(),
      const WatchlistScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      extendBody: true,
      body: IndexedStack(index: _selectedIndex, children: pages),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        child: GlassPanel(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 8),
          radius: 24,
          blur: 22,
          color: const Color(0xCC111522),
          child: Row(
            children: [
              _NavItem(
                  icon: Icons.home_rounded,
                  label: 'Home',
                  selected: _selectedIndex == 0,
                  onTap: () => _select(0)),
              _NavItem(
                  icon: Icons.explore_rounded,
                  label: 'Explore',
                  selected: _selectedIndex == 1,
                  onTap: () => _select(1)),
              _NavItem(
                  icon: Icons.insights_rounded,
                  label: 'Pulse',
                  selected: _selectedIndex == 2,
                  onTap: () => _select(2)),
              _NavItem(
                  icon: Icons.bookmark_rounded,
                  label: 'Lists',
                  selected: _selectedIndex == 3,
                  onTap: () => _select(3)),
              _NavItem(
                  icon: Icons.person_rounded,
                  label: 'You',
                  selected: _selectedIndex == 4,
                  onTap: () => _select(4)),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem(
      {required this.icon,
      required this.label,
      required this.selected,
      required this.onTap});
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: BoxDecoration(
              color: selected
                  ? FlickColors.lavender.withValues(alpha: 0.17)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(17),
              border: Border.all(
                  color: selected
                      ? FlickColors.lavender.withValues(alpha: 0.24)
                      : Colors.transparent),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon,
                  size: 20,
                  color: selected
                      ? FlickColors.lavenderBright
                      : FlickColors.muted),
              const SizedBox(height: 4),
              Text(label,
                  style: TextStyle(
                      fontSize: 9,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: selected ? FlickColors.text : FlickColors.muted)),
            ]),
          ),
        ),
      );
}
