import '../../services/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../core/routing/app_router.dart';
import '../../core/theme/theme_provider.dart';
import '../colors/app_colors.dart';
import '../typography/text_styles.dart';
import '../radius/radius.dart';
import '../spacing/spacing_scale.dart';
import '../tokens/duration_tokens.dart';
import '../icons/app_icons.dart';
import '../responsive/responsive_helpers.dart';
import 'premium_nav_item.dart';
import 'premium_top_bar.dart';
import 'premium_sidebar.dart';
import 'premium_drawer.dart';
import 'bottom_nav.dart';
import 'lazy_tab_stack.dart';

class WorkspaceNavigation extends InheritedWidget {
  const WorkspaceNavigation({super.key, required this.select, required super.child});
  final ValueChanged<int> select;

  static WorkspaceNavigation? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WorkspaceNavigation>();

  static void go(BuildContext context, int index) =>
      context.dependOnInheritedWidgetOfExactType<WorkspaceNavigation>()?.select(index);

  @override
  bool updateShouldNotify(WorkspaceNavigation oldWidget) => select != oldWidget.select;
}

class PremiumShell extends ConsumerStatefulWidget {
  final List<PremiumNavItem> navItems;
  final List<Widget> screens;
  final UserModel userModel;
  final String roleLabel;
  final List<int> bottomNavIndices;
  final int initialIndex;

  const PremiumShell({
    super.key,
    required this.navItems,
    required this.screens,
    required this.userModel,
    required this.roleLabel,
    required this.bottomNavIndices,
    this.initialIndex = 0,
  });

  @override
  ConsumerState<PremiumShell> createState() => _PremiumShellState();
}

class _PremiumShellState extends ConsumerState<PremiumShell> {
  int _currentIndex = 0;
  final List<int> _tabHistory = [];
  bool _drawerOpen = false;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
  }

  void _onNavChanged(int index) {
    if (index == _currentIndex) return;
    setState(() {
      _tabHistory.add(_currentIndex);
      if (_tabHistory.length > 20) _tabHistory.removeAt(0);
      _currentIndex = index;
    });
  }

  void _goBackTab() {
    setState(() {
      _currentIndex = _tabHistory.isNotEmpty ? _tabHistory.removeLast() : 0;
    });
  }

  void _toggleDrawer() {
    setState(() => _drawerOpen = !_drawerOpen);
  }

  void _closeDrawer() {
    setState(() => _drawerOpen = false);
  }

  @override
  Widget build(BuildContext context) {
    return WorkspaceNavigation(select: _onNavChanged, child: _buildLayout(context));
  }

  Widget _buildLayout(BuildContext context) {
    if (context.isDesktop) {
      return _buildDesktopLayout();
    } else if (context.isTablet) {
      return _buildTabletLayout();
    } else {
      return _buildMobileLayout();
    }
  }

  Widget _buildDesktopLayout() {
    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _currentIndex = 0);
      },
      child: Scaffold(
        body: SafeArea(
          child: Row(
            children: [
              _buildDesktopSidebar(),
              Expanded(
                child: Column(
                  children: [
                    PremiumTopBar(onMenuTap: null),
                    Expanded(
                      child: LazyTabStack(
                        index: _currentIndex,
                        children: widget.screens,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabletLayout() {
    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _currentIndex = 0);
      },
      child: Scaffold(
        body: SafeArea(
          child: Row(
            children: [
              _buildCollapsedSidebar(),
              Expanded(
                child: Column(
                  children: [
                    PremiumTopBar(onMenuTap: null),
                    Expanded(
                      child: LazyTabStack(
                        index: _currentIndex,
                        children: widget.screens,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMobileLayout() {
    final bottomNavItems = widget.bottomNavIndices.map((i) {
      final item = widget.navItems[i];
      return BottomNavItem(
        icon: item.icon,
        label: item.label,
        selectedIcon: item.activeIcon,
        badge: item.badge,
      );
    }).toList();

    final isPrimaryTab = widget.bottomNavIndices.contains(_currentIndex);
    final userId = ref.watch(authStateProvider).value?.uid ?? widget.userModel.uid;
    final unreadNotificationsCount = userId.isNotEmpty
        ? ref.watch(unreadNotificationsProvider(userId))
        : 0;

    return PopScope(
      canPop: _currentIndex == 0 && !_drawerOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          if (_drawerOpen) {
            _closeDrawer();
          } else {
            _goBackTab();
          }
        }
      },
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 72,
          leading: !isPrimaryTab
              ? IconButton(
                  tooltip: 'Back to main',
                  icon: Icon(
                    Icons.arrow_back,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? AppColors.textPrimary
                        : AppColors.lightTextPrimary,
                  ),
                  onPressed: _goBackTab,
                  style: IconButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                )
              : IconButton(
                  tooltip: 'All tools and settings',
                  icon: Icon(
                    AppIcons.menu,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? AppColors.textPrimary
                        : AppColors.lightTextPrimary,
                  ),
                  onPressed: _toggleDrawer,
                  style: IconButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                ),
          titleSpacing: 8,
          title: _currentIndex == 0
              ? ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 190),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: Theme.of(context).brightness == Brightness.dark
                                  ? const [AppColors.primary, AppColors.emerald]
                                  : const [AppColors.heroLightCta, Color(0xFF2F372B)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: AppRadius.brMd,
                          ),
                          child: Text(
                            'KRICO',
                            style: TextStyle(
                              color: Theme.of(context).brightness == Brightness.dark
                                  ? AppColors.midnightObsidian
                                  : Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                        const SizedBox(width: SpacingScale.s6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: Theme.of(context).brightness == Brightness.dark
                                ? AppColors.surfaceSecondary
                                : AppColors.lightSurfaceSecondary,
                            borderRadius: AppRadius.brSm,
                            border: Border.all(
                              color: Theme.of(context).brightness == Brightness.dark
                                  ? AppColors.border
                                  : AppColors.lightBorder,
                              width: 0.5,
                            ),
                          ),
                          child: Text(
                            widget.roleLabel.replaceAll(' workspace', '').toUpperCase(),
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                              color: Theme.of(context).brightness == Brightness.dark
                                  ? AppColors.textSecondary
                                  : AppColors.lightTextSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : Text(
                  widget.navItems[_currentIndex].label,
                  style: AppTextStyles.title1.copyWith(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? AppColors.textPrimary
                        : AppColors.lightTextPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
          elevation: 0,
          scrolledUnderElevation: 0,
          backgroundColor: Theme.of(context).brightness == Brightness.dark
              ? AppColors.surface
              : AppColors.lightSurface,
          surfaceTintColor: Colors.transparent,
          shape: Border(
            bottom: BorderSide(
              color: Theme.of(context).brightness == Brightness.dark
                  ? AppColors.border
                  : AppColors.lightBorder,
              width: 0.5,
            ),
          ),
          actions: [
            Container(
              margin: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? AppColors.surfaceSecondary
                    : AppColors.lightSurfaceSecondary,
                borderRadius: AppRadius.brLg,
                border: Border.all(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? AppColors.border
                      : AppColors.lightBorder,
                  width: 0.5,
                ),
              ),
              child: IconButton(
                padding: const EdgeInsets.all(8),
                constraints: const BoxConstraints(),
                icon: Icon(
                  AppIcons.search,
                  size: 18,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? AppColors.textPrimary
                      : AppColors.lightTextPrimary,
                ),
                onPressed: () => context.push(AppRoutes.search),
              ),
            ),
            const SizedBox(width: SpacingScale.s8),
            Container(
              margin: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? AppColors.surfaceSecondary
                    : AppColors.lightSurfaceSecondary,
                borderRadius: AppRadius.brLg,
                border: Border.all(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? AppColors.border
                      : AppColors.lightBorder,
                  width: 0.5,
                ),
              ),
              child: IconButton(
                padding: const EdgeInsets.all(8),
                constraints: const BoxConstraints(),
                tooltip: 'Notifications',
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(
                      Icons.notifications_none_rounded,
                      size: 18,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? AppColors.textPrimary
                          : AppColors.lightTextPrimary,
                    ),
                    if (unreadNotificationsCount > 0)
                      Positioned(
                        top: -2,
                        right: -2,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: Theme.of(context).brightness == Brightness.dark
                                ? AppColors.volt
                                : AppColors.lightAccentOrange,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Theme.of(context).brightness == Brightness.dark
                                  ? AppColors.background
                                  : Colors.white,
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: (Theme.of(context).brightness == Brightness.dark
                                    ? AppColors.volt
                                    : AppColors.lightAccentOrange).withValues(alpha: 0.8),
                                blurRadius: 4,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                onPressed: () => context.push('/notifications'),
              ),
            ),
            const SizedBox(width: SpacingScale.s8),
            if (!isPrimaryTab)
              IconButton(
                tooltip: 'All tools and settings',
                icon: Icon(
                  AppIcons.menu,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? AppColors.textPrimary
                      : AppColors.lightTextPrimary,
                ),
                onPressed: _toggleDrawer,
              ),
            const SizedBox(width: SpacingScale.s8),
          ],
        ),
        body: Stack(
          children: [
            LazyTabStack(index: _currentIndex, children: widget.screens),
            if (_drawerOpen)
              GestureDetector(
                onTap: _closeDrawer,
                child: AnimatedContainer(
                  duration: DurationTokens.medium,
                  color: _drawerOpen
                      ? (Theme.of(context).brightness == Brightness.dark
                          ? AppColors.overlay
                          : AppColors.lightOverlay)
                      : Colors.transparent,
                ),
              ),
            AnimatedPositioned(
              duration: DurationTokens.medium,
              left: _drawerOpen ? 0 : -MediaQuery.of(context).size.width * 0.78,
              top: 0,
              bottom: 0,
              child: _buildMobileDrawer(),
            ),
          ],
        ),
        bottomNavigationBar: AppBottomNav(
          items: bottomNavItems,
          selectedIndex: widget.bottomNavIndices.indexOf(_currentIndex),
          onChanged: (i) => _onNavChanged(widget.bottomNavIndices[i]),
        ),
      ),
    );
  }

  Widget _buildDesktopSidebar() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return PremiumSidebar(
      width: 260,
      header: _buildSidebarHeader(isDark),
      footer: _buildSidebarFooter(isDark),
      children: [
        ...List.generate(widget.navItems.length, (i) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
          if (i == 0 || widget.navItems[i].section != widget.navItems[i - 1].section)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
              child: Text(widget.navItems[i].section.toUpperCase(),
                style: Theme.of(context).textTheme.labelSmall),
            ),
          PremiumSidebarTile(
          icon: widget.navItems[i].icon,
          label: widget.navItems[i].label,
          selected: _currentIndex == i,
          badge: widget.navItems[i].badge,
          onTap: () => _onNavChanged(i),
        ),
        ],
        )),
      ],
    );
  }

  Widget _buildCollapsedSidebar() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return PremiumCollapsedSidebar(
      width: 80,
      footer: _buildCollapsedFooter(isDark),
      children: [
        ...List.generate(widget.navItems.length, (i) => PremiumCollapsedSidebarTile(
          icon: widget.navItems[i].icon,
          selected: _currentIndex == i,
          badge: widget.navItems[i].badge,
          tooltip: widget.navItems[i].label,
          onTap: () => _onNavChanged(i),
        )),
      ],
    );
  }

  Widget _buildSidebarHeader(bool isDark) {
    final textColor = isDark ? AppColors.textPrimary : AppColors.lightTextPrimary;
    final subColor = isDark ? AppColors.textTertiary : AppColors.lightTextTertiary;

    return Column(
      children: [
        Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: isDark ? AppColors.primary : AppColors.lightAccentVolt,
                borderRadius: AppRadius.brLg,
              ),
              child: Icon(
                AppIcons.sports,
                size: 20,
                color: isDark ? Colors.black : Colors.white,
              ),
            ),
            const SizedBox(width: SpacingScale.s10),
            Text(
              'KRICO',
              style: AppTextStyles.title2.copyWith(color: textColor),
            ),
          ],
        ),
        const SizedBox(height: SpacingScale.s16),
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: isDark ? AppColors.surfaceSecondary : AppColors.lightSurfaceSecondary,
                borderRadius: AppRadius.brFull,
              ),
              child: widget.userModel.photoUrl != null
                  ? ClipRRect(
                      borderRadius: AppRadius.brFull,
                      child: Image.network(widget.userModel.photoUrl!, fit: BoxFit.cover),
                    )
                  : Icon(AppIcons.person, size: 20, color: subColor),
            ),
            const SizedBox(width: SpacingScale.s10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.userModel.name,
                    style: AppTextStyles.body.copyWith(
                      color: textColor,
                      fontWeight: FontWeight.w500,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    widget.roleLabel,
                    style: AppTextStyles.captionXs.copyWith(color: subColor),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSidebarFooter(bool isDark) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildFooterTile(
          icon: AppIcons.settings,
          label: 'Settings',
          onTap: () => context.push(AppRoutes.settings, extra: widget.userModel),
          isDark: isDark,
        ),
        const SizedBox(height: 2),
        _buildThemeToggleTile(isDark),
        const SizedBox(height: 2),
        _buildFooterTile(
          icon: AppIcons.logOut,
          label: 'Sign Out',
          onTap: () async {
            await ref.read(authServiceProvider).signOut();
            if (mounted) context.go('/login');
          },
          isDark: isDark,
          isDanger: true,
        ),
      ],
    );
  }

  Widget _buildCollapsedFooter(bool isDark) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PremiumCollapsedSidebarTile(
          icon: AppIcons.settings,
          tooltip: 'Settings',
          onTap: () => context.push(AppRoutes.settings, extra: widget.userModel),
        ),
        const SizedBox(height: 2),
        PremiumCollapsedSidebarTile(
          icon: AppIcons.light,
          tooltip: 'Toggle Theme',
          onTap: () => ref.read(themeModeProvider.notifier).toggle(),
        ),
        const SizedBox(height: 2),
        PremiumCollapsedSidebarTile(
          icon: AppIcons.logOut,
          tooltip: 'Sign Out',
          onTap: () async {
            await ref.read(authServiceProvider).signOut();
            if (mounted) context.go('/login');
          },
        ),
      ],
    );
  }

  Widget _buildFooterTile({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    required bool isDark,
    bool isDanger = false,
  }) {
    final fgColor = isDanger
        ? AppColors.danger
        : (isDark ? AppColors.textSecondary : AppColors.lightTextSecondary);
    final textColor = isDanger
        ? AppColors.danger
        : (isDark ? AppColors.textSecondary : AppColors.lightTextSecondary);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: SpacingScale.s8, vertical: 1),
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: SpacingScale.s12,
            vertical: SpacingScale.s10,
          ),
          child: Row(
            children: [
              Icon(icon, size: 20, color: fgColor),
              const SizedBox(width: SpacingScale.s12),
              Text(
                label,
                style: AppTextStyles.body.copyWith(
                  color: textColor,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildThemeToggleTile(bool isDark) {
    final themeMode = ref.watch(themeModeProvider);
    final isCurrentlyDark = themeMode == ThemeMode.dark;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: SpacingScale.s8, vertical: 1),
      child: GestureDetector(
        onTap: () => ref.read(themeModeProvider.notifier).toggle(),
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: SpacingScale.s12,
            vertical: SpacingScale.s10,
          ),
          child: Row(
            children: [
              Icon(
                isCurrentlyDark ? AppIcons.light : AppIcons.dark,
                size: 20,
                color: isDark ? AppColors.textSecondary : AppColors.lightTextSecondary,
              ),
              const SizedBox(width: SpacingScale.s12),
              Expanded(
                child: Text(
                  isCurrentlyDark ? 'Light Mode' : 'Dark Mode',
                  style: AppTextStyles.body.copyWith(
                    color: isDark ? AppColors.textSecondary : AppColors.lightTextSecondary,
                  ),
                ),
              ),
              Icon(
                isCurrentlyDark ? Icons.toggle_off_outlined : Icons.toggle_on_outlined,
                size: 20,
                color: isDark ? AppColors.textTertiary : AppColors.lightTextTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMobileDrawer() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? AppColors.textPrimary : AppColors.lightTextPrimary;
    final subColor = isDark ? AppColors.textTertiary : AppColors.lightTextTertiary;

    return SizedBox(
      width: MediaQuery.of(context).size.width * 0.78,
      child: PremiumDrawer(
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.primary : AppColors.lightAccentVolt,
                    borderRadius: AppRadius.brLg,
                  ),
                  child: Icon(AppIcons.sports, size: 20, color: isDark ? Colors.black : Colors.white),
                ),
                const SizedBox(width: SpacingScale.s10),
                Text(
                  'KRICO',
                  style: AppTextStyles.title2.copyWith(color: textColor),
                ),
              ],
            ),
            const SizedBox(height: SpacingScale.s16),
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.surfaceSecondary : AppColors.lightSurfaceSecondary,
                    borderRadius: AppRadius.brFull,
                  ),
                  child: widget.userModel.photoUrl != null
                      ? ClipRRect(
                          borderRadius: AppRadius.brFull,
                          child: Image.network(widget.userModel.photoUrl!, fit: BoxFit.cover),
                        )
                      : Icon(AppIcons.person, size: 22, color: subColor),
                ),
                const SizedBox(width: SpacingScale.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.userModel.name,
                        style: AppTextStyles.body.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w500,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        widget.roleLabel,
                        style: AppTextStyles.captionXs.copyWith(color: subColor),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
        sections: [
          for (final section in widget.navItems.map((item) => item.section).toSet())
          PremiumDrawerSection(
            title: section,
            items: List.generate(widget.navItems.length, (i) => i)
                .where((i) => widget.navItems[i].section == section).map((i) {
              return PremiumDrawerItem(
                icon: widget.navItems[i].icon,
                label: widget.navItems[i].label,
                selected: _currentIndex == i,
                badge: widget.navItems[i].badge,
                onTap: () {
                  _onNavChanged(i);
                  _closeDrawer();
                },
              );
            }).toList(),
          ),
          PremiumDrawerSection(
            title: 'Preferences',
            items: [
              PremiumDrawerItem(
                icon: AppIcons.settings,
                label: 'Settings',
                onTap: () {
                  _closeDrawer();
                  context.push(AppRoutes.settings, extra: widget.userModel);
                },
              ),
            ],
          ),
        ],
        footer: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildThemeToggleTile(isDark),
            const SizedBox(height: SpacingScale.s8),
            _buildFooterTile(
              icon: AppIcons.logOut,
              label: 'Sign Out',
              onTap: () async {
                await ref.read(authServiceProvider).signOut();
                if (mounted) context.go('/login');
              },
              isDark: isDark,
              isDanger: true,
            ),
          ],
        ),
      ),
    );
  }
}
