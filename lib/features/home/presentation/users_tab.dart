import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../design_system/colors/app_colors.dart';
import '../../../design_system/typography/text_styles.dart';
import '../../../design_system/widgets/page_headers/page_hero.dart';
import '../../../design_system/radius/radius.dart';
import '../../../design_system/spacing/spacing_scale.dart';
import '../../../models/user_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../services/providers.dart';

class UsersTab extends ConsumerStatefulWidget {
  const UsersTab({super.key});

  @override
  ConsumerState<UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends ConsumerState<UsersTab> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _roleFilter = 'all';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? AppColors.card : AppColors.lightCard;
    final surfaceColor = isDark ? AppColors.surface : AppColors.lightSurface;
    final borderColor = isDark ? AppColors.border : AppColors.lightBorder;
    final textPrimary = isDark ? AppColors.textPrimary : AppColors.lightTextPrimary;
    final textSecondary = isDark ? AppColors.textSecondary : AppColors.lightTextSecondary;
    final textTertiary = isDark ? AppColors.textTertiary : AppColors.lightTextTertiary;
    final usersAsync = ref.watch(allUsersProvider);

    return Scaffold(
      backgroundColor: isDark ? AppColors.background : AppColors.lightBackground,
      body: Container(
        decoration: isDark
            ? const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [AppColors.background, AppColors.surface],
                ),
              )
            : const BoxDecoration(color: AppColors.lightBackground),
        child: CustomScrollView(
          slivers: [
            const PageHero(
              title: 'User Management',
              subtitle: 'Search accounts, manage roles & access',
              gradientColors: [AppColors.heroLightCta, Color(0xFF3A4435)],
              expandedHeight: 150,
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _searchCtrl,
                      onChanged: (v) => setState(() => _searchQuery = v.trim().toLowerCase()),
                      style: AppTextStyles.body.copyWith(color: textPrimary),
                      decoration: InputDecoration(
                        hintText: 'Search by name, email or phone...',
                        hintStyle: AppTextStyles.bodySm.copyWith(color: textTertiary),
                        prefixIcon: Icon(Icons.search_rounded, color: textSecondary),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: Icon(Icons.close_rounded, color: textSecondary),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                        isDense: true,
                        filled: true,
                        fillColor: surfaceColor,
                        border: OutlineInputBorder(
                          borderRadius: AppRadius.brXl,
                          borderSide: BorderSide(color: borderColor),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: AppRadius.brXl,
                          borderSide: BorderSide(color: borderColor),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: ['all', 'player', 'parent', 'coach', 'academy', 'admin'].map((r) {
                          final selected = _roleFilter == r;
                          final label = r == 'all'
                              ? 'All'
                              : '${r[0].toUpperCase()}${r.substring(1)}';
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(label),
                              selected: selected,
                              onSelected: (_) => setState(() => _roleFilter = r),
                              selectedColor: isDark ? AppColors.heroDarkCta : AppColors.heroLightCta,
                              backgroundColor: isDark ? AppColors.surface : AppColors.lightSurfaceSecondary,
                              labelStyle: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: selected
                                    ? (isDark ? AppColors.heroDarkCtaText : AppColors.heroLightCtaText)
                                    : textSecondary,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            usersAsync.when(
              data: (snap) {
                final docs = snap.docs.where((doc) {
                  final d = doc.data();
                  final role = (d['role'] as String? ?? 'unknown').toLowerCase();
                  if (_roleFilter != 'all' && role != _roleFilter) return false;
                  if (_searchQuery.isEmpty) return true;
                  final name = (d['name'] as String? ?? '').toLowerCase();
                  final email = (d['email'] as String? ?? '').toLowerCase();
                  final phone = (d['phone'] as String? ?? '').toLowerCase();
                  return name.contains(_searchQuery) ||
                      email.contains(_searchQuery) ||
                      phone.contains(_searchQuery);
                }).toList();
                if (docs.isEmpty) {
                  return SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.people_outline_rounded, size: 64, color: textTertiary),
                          const SizedBox(height: 16),
                          Text('No users found', style: TextStyle(color: textSecondary, fontSize: 16)),
                        ],
                      ),
                    ),
                  );
                }
                return SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final data = docs[index].data();
                      final name = data['name'] as String? ?? 'Unknown';
                      final email = data['email'] as String? ?? '';
                      final role = data['role'] as String? ?? 'unknown';
                      final phone = data['phone'] as String? ?? '';
                      final isActive = data['isActive'] as bool? ?? true;
                      final createdAt = (data['createdAt'] as Timestamp?)?.toDate();

                      final roleColors = {
                        'parent': isDark ? AppColors.primary : AppColors.lightPrimary,
                        'player': AppColors.success,
                        'coach': AppColors.purple,
                        'academy': AppColors.orange,
                        'admin': AppColors.gold,
                      };
                      final roleLabel = role.isNotEmpty
                          ? '${role[0].toUpperCase()}${role.substring(1)}'
                          : 'Unknown';
                      final color = roleColors[role] ?? textSecondary;

                      return Container(
                        margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: borderColor.withValues(alpha: isDark ? 0.35 : 0.9)),
                          ),
                          child: Row(
                            children: [
                              GestureDetector(
                                onTap: () => context.push('/profile/${docs[index].id}'),
                                child: Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(colors: [color, color.withValues(alpha: 0.75)]),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Center(
                                    child: Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
                                        style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    GestureDetector(
                                      onTap: () => context.push('/profile/${docs[index].id}'),
                                      child: Text(
                                        name,
                                        style: AppTextStyles.title3.copyWith(fontWeight: FontWeight.w600, color: textPrimary),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(height: 1),
                                    Text(
                                      email,
                                      style: AppTextStyles.caption.copyWith(color: textSecondary),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    if (phone.isNotEmpty)
                                      Text(
                                        phone,
                                        style: AppTextStyles.caption.copyWith(color: textTertiary, fontSize: 11),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Wrap(
                                    spacing: 4,
                                    runSpacing: 4,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: color.withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text(roleLabel,
                                            style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w600)),
                                      ),
                                      if (!isActive)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: AppColors.danger.withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text('BANNED',
                                              style: TextStyle(color: AppColors.danger, fontSize: 10, fontWeight: FontWeight.w600)),
                                        ),
                                    ],
                                  ),
                                  if (createdAt != null) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      '${createdAt.day}/${createdAt.month}/${createdAt.year}',
                                      style: AppTextStyles.caption.copyWith(color: textTertiary, fontSize: 9),
                                    ),
                                  ],
                                ],
                              ),
                              PopupMenuButton<String>(
                                color: surfaceColor,
                                shape: RoundedRectangleBorder(borderRadius: AppRadius.brLg),
                                icon: Icon(Icons.more_vert_rounded, size: 20, color: textSecondary),
                                onSelected: (value) => _handleAction(context, ref, docs[index].id, data, value),
                                itemBuilder: (menuContext) => [
                                  if (isActive)
                                    const PopupMenuItem(
                                      value: 'ban',
                                      child: Row(
                                        children: [
                                          Icon(Icons.block_rounded, size: 18, color: AppColors.danger),
                                          SizedBox(width: SpacingScale.s10),
                                          Text('Ban user', style: TextStyle(color: AppColors.danger)),
                                        ],
                                      ),
                                    )
                                  else
                                    const PopupMenuItem(
                                      value: 'unban',
                                      child: Row(
                                        children: [
                                          Icon(Icons.check_circle_rounded, size: 18, color: AppColors.success),
                                          SizedBox(width: SpacingScale.s10),
                                          Text('Unban user', style: TextStyle(color: AppColors.success)),
                                        ],
                                      ),
                                    ),
                                  PopupMenuItem(
                                    value: 'role',
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.swap_horiz_rounded,
                                          size: 18,
                                          color: isDark ? AppColors.primary : AppColors.lightPrimary,
                                        ),
                                        const SizedBox(width: SpacingScale.s10),
                                        Text('Change role', style: TextStyle(color: textPrimary)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ).animate().fadeIn(delay: (index.clamp(0, 12) * 30).ms).slideY(begin: 0.06, end: 0);
                    },
                    childCount: docs.length,
                  ),
                );
              },
              loading: () => const SliverFillRemaining(child: Center(child: CircularProgressIndicator())),
              error: (e, _) => SliverFillRemaining(
                child: Center(child: Text('Failed to load users', style: TextStyle(color: AppColors.danger))),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
    );
  }

  void _handleAction(BuildContext context, WidgetRef ref, String uid, Map<String, dynamic> data, String action) {
    switch (action) {
      case 'ban':
        _confirmBan(context, ref, uid, data['name'] as String? ?? 'this user', true);
      case 'unban':
        _confirmBan(context, ref, uid, data['name'] as String? ?? 'this user', false);
      case 'role':
        _showRolePicker(context, ref, uid, data['role'] as String? ?? 'parent');
    }
  }

  Future<void> _confirmBan(BuildContext context, WidgetRef ref, String uid, String name, bool ban) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(ban ? 'Ban user?' : 'Unban user?'),
        content: Text(ban
            ? '$name will no longer be able to access the app.'
            : '$name will be able to access the app again.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              ban ? 'Ban' : 'Unban',
              style: TextStyle(color: ban ? AppColors.danger : AppColors.success, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(authServiceProvider).toggleUserActive(uid, !ban);
      if (!context.mounted) return;
      _showSnack(context, ban ? '$name banned' : '$name unbanned', AppColors.success);
    } catch (e) {
      if (!context.mounted) return;
      _showSnack(context, 'Failed: $e', AppColors.danger);
    }
  }

  Future<void> _showRolePicker(BuildContext context, WidgetRef ref, String uid, String currentRole) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppColors.surface : AppColors.lightSurface;
    final textPrimary = isDark ? AppColors.textPrimary : AppColors.lightTextPrimary;
    final accentColor = isDark ? AppColors.primary : AppColors.lightPrimary;
    final current = UserRole.values.firstWhere(
      (r) => r.name == currentRole,
      orElse: () => UserRole.parent,
    );

    final selected = await showDialog<UserRole>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        backgroundColor: surfaceColor,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.brLg),
        title: Text('Change user role', style: TextStyle(color: textPrimary)),
        children: UserRole.values.map((role) {
          return SimpleDialogOption(
            onPressed: () => Navigator.pop(dialogContext, role),
            child: Row(
              children: [
                Icon(
                  _roleIcon(role),
                  size: 20,
                  color: _roleColor(role, isDark),
                ),
                const SizedBox(width: SpacingScale.s12),
                Text(
                  role.name[0].toUpperCase() + role.name.substring(1),
                  style: TextStyle(
                    color: role == current ? accentColor : textPrimary,
                    fontWeight: role == current ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
                if (role == current)
                  Padding(
                    padding: const EdgeInsets.only(left: SpacingScale.s8),
                    child: Icon(Icons.check_rounded, size: 16, color: accentColor),
                  ),
              ],
            ),
          );
        }).toList(),
      ),
    );

    if (selected == null || selected == current || !context.mounted) return;

    try {
      await ref.read(authServiceProvider).setUserRole(uid, selected);
      if (!context.mounted) return;
      _showSnack(context, 'Role updated to ${selected.name}', AppColors.success);
    } catch (e) {
      if (!context.mounted) return;
      _showSnack(context, 'Failed: $e', AppColors.danger);
    }
  }

  IconData _roleIcon(UserRole role) {
    switch (role) {
      case UserRole.parent:
        return Icons.family_restroom_rounded;
      case UserRole.player:
        return Icons.sports_rounded;
      case UserRole.coach:
        return Icons.school_rounded;
      case UserRole.academy:
        return Icons.account_balance_rounded;
      case UserRole.admin:
        return Icons.admin_panel_settings_rounded;
    }
  }

  Color _roleColor(UserRole role, bool isDark) {
    switch (role) {
      case UserRole.parent:
        return isDark ? AppColors.primary : AppColors.lightPrimary;
      case UserRole.player:
        return AppColors.success;
      case UserRole.coach:
        return AppColors.purple;
      case UserRole.academy:
        return AppColors.orange;
      case UserRole.admin:
        return AppColors.gold;
    }
  }

  void _showSnack(BuildContext context, String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: color,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.brLg),
    ));
  }
}
