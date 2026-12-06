import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/gamification/krico_xp_system.dart';
import '../../../design_system/colors/app_colors.dart';
import '../../../design_system/radius/radius.dart';
import '../../../design_system/typography/text_styles.dart';
import '../../../providers/auth_provider.dart';

class GlobalLeaderboardScreen extends ConsumerStatefulWidget {
  const GlobalLeaderboardScreen({super.key});

  @override
  ConsumerState<GlobalLeaderboardScreen> createState() => _GlobalLeaderboardScreenState();
}

class _GlobalLeaderboardScreenState extends ConsumerState<GlobalLeaderboardScreen> {
  String _selectedSport = 'All';
  static const List<String> _sportFilters = [
    'All',
    'Cricket',
    'Football',
    'Badminton',
    'Tennis',
    'Basketball',
    'Swimming',
    'Athletics',
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.background : AppColors.lightBackground;
    final cardBg = isDark ? AppColors.card : AppColors.lightCard;
    final textPrimary = isDark ? AppColors.textPrimary : AppColors.lightTextPrimary;
    final textSecondary = isDark ? AppColors.textSecondary : AppColors.lightTextSecondary;
    final borderColor = isDark ? AppColors.border : AppColors.lightBorder;
    final accentColor = isDark ? AppColors.primary : AppColors.lightPrimary;
    final currentUserId = ref.watch(authStateProvider).value?.uid;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: isDark ? AppColors.surface : AppColors.lightSurface,
        elevation: 0,
        title: Text(
          'Global Leaderboard',
          style: AppTextStyles.title2.copyWith(fontWeight: FontWeight.w700, color: textPrimary),
        ),
        actions: [
          IconButton(
            tooltip: 'XP System Info',
            icon: Icon(Icons.info_outline_rounded, color: accentColor),
            onPressed: () => _showXpInfoModal(context, isDark),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('players')
            .orderBy('points', descending: true)
            .limit(50)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(child: CircularProgressIndicator(color: accentColor));
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline_rounded, size: 48, color: AppColors.danger),
                    const SizedBox(height: 12),
                    Text('Could not load leaderboard', style: AppTextStyles.title3.copyWith(color: textPrimary)),
                    const SizedBox(height: 6),
                    Text('${snapshot.error}', textAlign: TextAlign.center, style: AppTextStyles.caption.copyWith(color: textSecondary)),
                  ],
                ),
              ),
            );
          }

          final allDocs = snapshot.data?.docs ?? [];
          final filteredDocs = _selectedSport == 'All'
              ? allDocs
              : allDocs.where((doc) {
                  final d = doc.data();
                  final primary = (d['primarySport'] as String? ?? d['sport'] as String? ?? '').toLowerCase();
                  final sports = (d['sports'] as List<dynamic>? ?? const []).map((s) => s.toString().toLowerCase()).toList();
                  final target = _selectedSport.toLowerCase();
                  return primary == target || sports.contains(target);
                }).toList();

          final players = <KricoLeaderboardPlayer>[];
          for (int i = 0; i < filteredDocs.length && i < 20; i++) {
            players.add(KricoLeaderboardPlayer.fromMap(i + 1, filteredDocs[i].id, filteredDocs[i].data()));
          }

          final topThree = players.take(3).toList();
          final remaining = players.skip(3).toList();

          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: isDark
                                ? [const Color(0xFF1E1B4B), const Color(0xFF0F172A)]
                                : [const Color(0xFFEEF2FF), Colors.white],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: AppRadius.brXl2,
                          border: Border.all(color: accentColor.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: accentColor.withValues(alpha: 0.15),
                                shape: BoxShape.circle,
                              ),
                              child: const Text('🏆', style: TextStyle(fontSize: 24)),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'CENTRALIZED KRICO PROGRESSION',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1.2,
                                      color: accentColor,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Single global leaderboard across all sports & academies.',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Fair 25-45 XP per session limit based on athlete level.',
                                    style: TextStyle(fontSize: 11, color: textSecondary),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: _sportFilters.map((sport) {
                            final isSel = _selectedSport == sport;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(sport),
                                selected: isSel,
                                onSelected: (_) => setState(() => _selectedSport = sport),
                                selectedColor: isDark ? AppColors.heroDarkCta : AppColors.heroLightCta,
                                labelStyle: TextStyle(
                                  fontSize: 12,
                                  fontWeight: isSel ? FontWeight.w800 : FontWeight.w500,
                                  color: isSel
                                      ? (isDark ? AppColors.heroDarkCtaText : AppColors.heroLightCtaText)
                                      : textSecondary,
                                ),
                                backgroundColor: cardBg,
                                side: BorderSide(color: borderColor, width: 0.6),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 16),

                      if (players.isEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: AppRadius.brXl2,
                            border: Border.all(color: borderColor, width: 0.6),
                          ),
                          child: Column(
                            children: [
                              Icon(Icons.leaderboard_rounded, size: 40, color: textSecondary),
                              const SizedBox(height: 10),
                              Text(
                                _selectedSport == 'All'
                                    ? 'No ranked athletes yet'
                                    : 'No ranked athletes in $_selectedSport yet',
                                style: AppTextStyles.title3.copyWith(color: textPrimary, fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Complete coaching sessions or routines to climb the leaderboard.',
                                textAlign: TextAlign.center,
                                style: AppTextStyles.caption.copyWith(color: textSecondary),
                              ),
                            ],
                          ),
                        )
                      else ...[
                        if (topThree.isNotEmpty)
                          _buildTopPodium(context, topThree, isDark, textPrimary, textSecondary),

                        const SizedBox(height: 24),
                        Text(
                          _selectedSport == 'All' ? 'Global Rankings' : '$_selectedSport Rankings',
                          style: AppTextStyles.title3.copyWith(fontWeight: FontWeight.w700, color: textPrimary),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ],
                  ),
                ),
              ),

              if (remaining.isNotEmpty)
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final p = remaining[index];
                        final isCurrentUser = currentUserId == p.playerId;
                        return _buildPlayerRow(context, p, isCurrentUser, isDark, cardBg, borderColor, textPrimary, textSecondary);
                      },
                      childCount: remaining.length,
                    ),
                  ),
                ),

              const SliverToBoxAdapter(
                child: SizedBox(height: 40),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildTopPodium(
    BuildContext context,
    List<KricoLeaderboardPlayer> topThree,
    bool isDark,
    Color textPrimary,
    Color textSecondary,
  ) {
    final rank1 = topThree.isNotEmpty ? topThree[0] : null;
    final rank2 = topThree.length > 1 ? topThree[1] : null;
    final rank3 = topThree.length > 2 ? topThree[2] : null;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF101422) : const Color(0xFFF8FAFC),
        borderRadius: AppRadius.brXl3,
        border: Border.all(color: isDark ? AppColors.border : AppColors.lightBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          if (rank2 != null)
            _buildPodiumAthlete(
              context: context,
              player: rank2,
              rank: 2,
              height: 110,
              badgeColor: const Color(0xFFC0C0C0),
              isDark: isDark,
              textPrimary: textPrimary,
              textSecondary: textSecondary,
            )
          else
            const SizedBox(width: 80),

          if (rank1 != null)
            _buildPodiumAthlete(
              context: context,
              player: rank1,
              rank: 1,
              height: 145,
              badgeColor: const Color(0xFFFFD700),
              isDark: isDark,
              textPrimary: textPrimary,
              textSecondary: textSecondary,
              isCrown: true,
            ),

          if (rank3 != null)
            _buildPodiumAthlete(
              context: context,
              player: rank3,
              rank: 3,
              height: 95,
              badgeColor: const Color(0xFFCD7F32),
              isDark: isDark,
              textPrimary: textPrimary,
              textSecondary: textSecondary,
            )
          else
            const SizedBox(width: 80),
        ],
      ),
    );
  }

  Widget _buildPodiumAthlete({
    required BuildContext context,
    required KricoLeaderboardPlayer player,
    required int rank,
    required double height,
    required Color badgeColor,
    required bool isDark,
    required Color textPrimary,
    required Color textSecondary,
    bool isCrown = false,
  }) {
    final xpColor = isDark ? AppColors.primary : AppColors.lightPrimary;
    return GestureDetector(
      onTap: player.playerId.isNotEmpty
          ? () => context.push('/profile/${player.playerId}')
          : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
        if (isCrown)
          const Text('👑', style: TextStyle(fontSize: 22))
        else
          const SizedBox(height: 10),
        const SizedBox(height: 4),
        Stack(
          alignment: Alignment.bottomRight,
          children: [
            CircleAvatar(
              radius: isCrown ? 30 : 25,
              backgroundColor: badgeColor.withValues(alpha: 0.25),
              child: Text(
                player.name.isNotEmpty ? player.name[0].toUpperCase() : 'A',
                style: TextStyle(
                  fontSize: isCrown ? 20 : 16,
                  fontWeight: FontWeight.w900,
                  color: badgeColor,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: badgeColor,
                borderRadius: AppRadius.brFull,
              ),
              child: Text(
                '#$rank',
                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.black),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: 90,
          child: Text(
            player.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textPrimary),
          ),
        ),
        Text(
          '${player.totalXp} XP',
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: xpColor),
        ),
        Text(
          'Lvl ${player.level} • ${player.league}',
          style: TextStyle(fontSize: 9, color: textSecondary),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 8),
        Container(
          width: 85,
          height: height,
          decoration: BoxDecoration(
            color: badgeColor.withValues(alpha: isDark ? 0.15 : 0.2),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            border: Border.all(color: badgeColor.withValues(alpha: 0.4)),
          ),
          child: Center(
            child: Text(
              '#$rank',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: badgeColor,
              ),
            ),
          ),
        ),
      ],
    ),
    );
  }

  Widget _buildPlayerRow(
    BuildContext context,
    KricoLeaderboardPlayer p,
    bool isCurrentUser,
    bool isDark,
    Color cardBg,
    Color borderColor,
    Color textPrimary,
    Color textSecondary,
  ) {
    final xpColor = isDark ? AppColors.primary : AppColors.lightPrimary;
    return GestureDetector(
      onTap: p.playerId.isNotEmpty ? () => context.push('/profile/${p.playerId}') : null,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isCurrentUser
              ? (isDark ? AppColors.primary.withValues(alpha: 0.1) : AppColors.lightVoltBadge.withValues(alpha: 0.25))
              : cardBg,
          borderRadius: AppRadius.brXl,
          border: Border.all(
            color: isCurrentUser ? xpColor : borderColor,
            width: isCurrentUser ? 1.5 : 0.8,
          ),
        boxShadow: [
          if (!isDark)
            const BoxShadow(
              color: AppColors.lightShadow,
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            alignment: Alignment.center,
            child: Text(
              '#${p.rank}',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          CircleAvatar(
            radius: 18,
            backgroundColor: xpColor.withValues(alpha: 0.15),
            child: Text(
              p.name.isNotEmpty ? p.name[0].toUpperCase() : 'A',
              style: TextStyle(fontWeight: FontWeight.w800, color: xpColor),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        p.name,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isCurrentUser) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.primary : AppColors.heroLightCta,
                          borderRadius: AppRadius.brSm,
                        ),
                        child: Text('YOU', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: isDark ? AppColors.midnightObsidian : AppColors.heroLightCtaText)),
                      ),
                    ],
                  ],
                ),
                Text(
                  '${p.sport} • ${p.league}',
                  style: TextStyle(fontSize: 11, color: textSecondary),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${p.totalXp} XP',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: xpColor,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
                  borderRadius: AppRadius.brSm,
                ),
                child: Text(
                  'LVL ${p.level}',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
      ),
    );
  }

  void _showXpInfoModal(BuildContext context, bool isDark) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final dark = Theme.of(ctx).brightness == Brightness.dark;
        return Container(
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF161F2E) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: (dark ? AppColors.primary : AppColors.lightPrimary).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.stars_rounded, color: dark ? AppColors.primary : AppColors.lightPrimary, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Global KRICO XP Progression',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: dark ? Colors.white : const Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'KRICO uses a single, centralized XP and progression system across all academies, coaches, and sports.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: dark ? const Color(0xFF94A3B8) : const Color(0xFF475569),
                ),
              ),
              const SizedBox(height: 16),
              _buildInfoRow(
                icon: Icons.speed_rounded,
                title: 'Session XP Cap Scaling',
                desc: 'Level 1 athletes earn up to 25 XP per session. Each level adds +2 XP up to Level 11+ which caps at 45 XP.',
                isDark: dark,
              ),
              const SizedBox(height: 12),
              _buildInfoRow(
                icon: Icons.pie_chart_rounded,
                title: 'Fair Percentage Allocation',
                desc: 'Coaches divide each session routine into 100% total weight. XP is earned based on verified completed sub-routines.',
                isDark: dark,
              ),
              const SizedBox(height: 12),
              _buildInfoRow(
                icon: Icons.military_tech_rounded,
                title: 'Universal Leagues',
                desc: 'Progress through Rookie, Bronze, Silver, Gold, Platinum, Diamond, Master, Grandmaster, and Legend!',
                isDark: dark,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: dark ? AppColors.heroDarkCta : AppColors.heroLightCta,
                    foregroundColor: dark ? AppColors.heroDarkCtaText : AppColors.heroLightCtaText,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text('Got It', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildInfoRow({
    required IconData icon,
    required String title,
    required String desc,
    required bool isDark,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: isDark ? AppColors.primary : AppColors.lightPrimary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                desc,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
