import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:sports_app/design_system/colors/app_colors.dart';
import 'package:sports_app/design_system/radius/radius.dart';
import 'package:sports_app/design_system/spacing/spacing_scale.dart';
import 'package:sports_app/design_system/typography/text_styles.dart';
import 'package:sports_app/features/schedule/data/session_qr_service.dart';

class LiveStadiumTicketHero extends StatelessWidget {
  const LiveStadiumTicketHero({
    super.key,
    this.sessionDoc,
    required this.userName,
  });

  final Map<String, dynamic>? sessionDoc;
  final String userName;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF0F172A) : AppColors.lightCard;
    final borderColor = isDark ? const Color(0xFF1E293B) : AppColors.lightBorder;
    final textColor = isDark ? AppColors.textPrimary : AppColors.lightTextPrimary;
    final subColor = isDark ? AppColors.textSecondary : AppColors.lightTextSecondary;

    final hasSession = sessionDoc != null;
    if (!hasSession) {
      return _buildNoUpcomingBookingCard(context, isDark, cardBg, borderColor, textColor, subColor);
    }

    final sessionId = sessionDoc?['sessionId'] as String? ??
        sessionDoc?['id'] as String? ??
        '';
    final coachId = sessionDoc?['coachId'] as String? ?? '';
    final playerId = sessionDoc?['playerId'] as String? ?? '';
    final checkInOtp = sessionDoc?['checkInOtp'] as String? ?? '';
    final sport = sessionDoc?['sport'] as String? ?? 'Training Session';
    final venue = sessionDoc?['venue'] as String? ?? 'Assigned Sports Complex';
    final coach = sessionDoc?['coachName'] as String? ?? 'Coach';
    final _ = coach;
    final dateTime = sessionDoc?['dateTime'] != null
        ? (sessionDoc!['dateTime'] as dynamic).toDate() as DateTime
        : DateTime.now();

    final diff = dateTime.difference(DateTime.now());
    final countdownStr = diff.inHours > 0
        ? 'STARTS IN ${diff.inHours}H ${diff.inMinutes % 60}M'
        : 'STARTS IN ${diff.inMinutes.clamp(1, 60)}M';
    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: AppRadius.brXl3,
        border: Border.all(color: borderColor, width: 0.8),
        boxShadow: [
          BoxShadow(
            color: (isDark ? AppColors.volt : Colors.black).withValues(alpha: isDark ? 0.08 : 0.05),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            top: -60,
            right: -40,
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.volt.withValues(alpha: isDark ? 0.22 : 0.12),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Athletic Top Accent Stripe
              Container(
                height: 3,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isDark
                        ? const [AppColors.volt, AppColors.cyan]
                        : const [AppColors.lightVoltBadge, AppColors.lightAccentOrange, AppColors.lightAccentVolt],
                  ),
                ),
              ),
              // Ticket Header Bar
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF131D31) : AppColors.lightSurfaceSecondary,
                  border: Border(bottom: BorderSide(color: borderColor, width: 0.5)),
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.volt : AppColors.lightVoltBadge,
                        borderRadius: AppRadius.brSm,
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.stadium_rounded, size: 12, color: AppColors.midnightObsidian),
                          SizedBox(width: 4),
                          Text(
                            'LIVE PASS',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              color: AppColors.midnightObsidian,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.emerald.withValues(alpha: 0.15),
                        borderRadius: AppRadius.brFull,
                      ),
                      child: Text(
                        countdownStr,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: AppColors.emerald,
                        ),
                      ),
                    ),
                    Text(
                      DateFormat('EEE, MMM d • hh:mm a').format(dateTime),
                      style: AppTextStyles.caption.copyWith(color: subColor),
                    ),
                  ],
                ),
              ),
              // Main Ticket Body
              Padding(
                padding: const EdgeInsets.all(SpacingScale.s20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                sport.toUpperCase(),
                                style: AppTextStyles.captionXs.copyWith(
                                  letterSpacing: 1.2,
                                  fontWeight: FontWeight.w800,
                                  color: isDark ? AppColors.volt : AppColors.lightAccentVolt,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                hasSession
                                    ? 'Training Session with $coach'
                                    : 'Next Match: Arena Court 3',
                                style: AppTextStyles.heading2.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: textColor,
                                  height: 1.15,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Icon(Icons.location_on_outlined, size: 14, color: subColor),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      venue,
                                      style: AppTextStyles.bodySm.copyWith(color: subColor),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            border: Border.all(color: (isDark ? AppColors.volt : AppColors.lightAccentVolt).withValues(alpha: 0.4), width: 1.5),
                            borderRadius: AppRadius.brLg,
                            color: (isDark ? AppColors.volt : AppColors.lightAccentVolt).withValues(alpha: 0.08),
                          ),
                          child: Column(
                            children: [
                              Icon(Icons.qr_code_2_rounded, size: 32, color: isDark ? AppColors.volt : AppColors.lightAccentVolt),
                              const SizedBox(height: 2),
                              Text(
                                'GATE PASS',
                                style: TextStyle(
                                  fontSize: 8,
                                  fontWeight: FontWeight.w900,
                                  color: isDark ? AppColors.volt : AppColors.lightAccentVolt,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: SpacingScale.s16),
                    Divider(color: borderColor, thickness: 1, height: 1),
                    const SizedBox(height: SpacingScale.s16),
                    Wrap(
                      spacing: 12,
                      runSpacing: 10,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () => _showGatePassModal(
                            context,
                            sessionId: sessionId,
                            coachId: coachId,
                            playerId: playerId,
                            sport: sport,
                            checkInOtp: checkInOtp,
                            time: dateTime,
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isDark ? AppColors.volt : AppColors.heroLightCta,
                            foregroundColor: isDark ? AppColors.midnightObsidian : AppColors.heroLightCtaText,
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: AppRadius.brLg),
                            elevation: 0,
                          ),
                          icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                          label: const Text(
                            'ACCESS GATE PASS',
                            style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 0.5),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => context.push('/venues'),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: borderColor),
                            foregroundColor: textColor,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: AppRadius.brLg),
                          ),
                          icon: const Icon(Icons.stadium_outlined, size: 18),
                          label: const Text('Venue Specs'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showGatePassModal(
    BuildContext context, {
    required String sessionId,
    required String coachId,
    required String playerId,
    required String sport,
    required String checkInOtp,
    required DateTime time,
  }) {
    final resolvedPin = checkInOtp.isNotEmpty
        ? checkInOtp
        : (sessionId.isNotEmpty ? SessionQrService.getQuickPin(sessionId) : '');
    final qrData = sessionId.isNotEmpty
        ? SessionQrService.generateSessionQrPayload(
            sessionId: sessionId,
            coachId: coachId,
            playerId: playerId,
            sport: sport,
          )
        : 'KRICO-PASS-$userName-${time.millisecondsSinceEpoch}';
    final displayPin = resolvedPin.length == 6
        ? '${resolvedPin.substring(0, 3)} - ${resolvedPin.substring(3)}'
        : (resolvedPin.isNotEmpty ? resolvedPin : 'N/A');
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0F172A) : AppColors.lightSurface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(color: (isDark ? AppColors.volt : AppColors.lightAccentVolt).withValues(alpha: 0.4)),
          ),
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.verified_rounded, color: isDark ? AppColors.volt : AppColors.lightAccentVolt, size: 22),
                  const SizedBox(width: 8),
                  Text(
                    'OFFICIAL GATE PASS',
                    style: AppTextStyles.title2.copyWith(fontWeight: FontWeight.w900),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Hold QR scanner 10cm from stadium gate sensor',
                style: AppTextStyles.caption.copyWith(color: Colors.grey),
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: (isDark ? AppColors.volt : AppColors.lightAccentVolt).withValues(alpha: isDark ? 0.3 : 0.12),
                      blurRadius: 20,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: QrImageView(
                  data: qrData,
                  version: QrVersions.auto,
                  size: 180,
                  backgroundColor: Colors.white,
                ),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('MANUAL ENTRY PIN: ', style: TextStyle(fontSize: 12, color: Colors.grey)),
                    Text(
                      displayPin,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: isDark ? AppColors.volt : AppColors.lightAccentVolt,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(context),
                  style: FilledButton.styleFrom(
                    backgroundColor: isDark ? const Color(0xFF1E293B) : const Color(0xFF0F172A),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text('DONE'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildNoUpcomingBookingCard(
    BuildContext context,
    bool isDark,
    Color cardBg,
    Color borderColor,
    Color textColor,
    Color subColor,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: AppRadius.brXl3,
        border: Border.all(color: borderColor, width: 0.8),
        boxShadow: [
          BoxShadow(
            color: (isDark ? AppColors.volt : Colors.black).withValues(alpha: isDark ? 0.05 : 0.03),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 3,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? const [AppColors.volt, AppColors.cyan]
                    : const [AppColors.lightVoltBadge, AppColors.lightAccentOrange, AppColors.lightAccentVolt],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(SpacingScale.s20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: (isDark ? AppColors.volt : AppColors.lightAccentVolt).withValues(alpha: 0.12),
                        borderRadius: AppRadius.brLg,
                        border: Border.all(
                          color: (isDark ? AppColors.volt : AppColors.lightAccentVolt).withValues(alpha: 0.3),
                        ),
                      ),
                      child: Icon(
                        Icons.confirmation_number_outlined,
                        color: isDark ? AppColors.volt : AppColors.lightAccentVolt,
                        size: 20,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : Colors.black.withValues(alpha: 0.06),
                        borderRadius: AppRadius.brSm,
                      ),
                      child: Text(
                        'TRAINING CALENDAR OPEN',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: subColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: SpacingScale.s12),
                Text(
                  'Ready to Train? Book Your Next Session',
                  style: AppTextStyles.title2.copyWith(
                    fontWeight: FontWeight.w800,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Connect with certified coaches in 30+ Olympic disciplines. Your official VIP Stadium Pass and QR Gate Check-in activate once your booking is confirmed.',
                  style: AppTextStyles.bodySm.copyWith(
                    color: subColor,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: SpacingScale.s16),
                ElevatedButton.icon(
                  onPressed: () => context.go('/coach-discovery'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDark ? AppColors.volt : AppColors.midnightObsidian,
                    foregroundColor: isDark ? Colors.black : Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: AppRadius.brLg),
                  ),
                  icon: const Icon(Icons.person_search_rounded, size: 16),
                  label: const Text(
                    'Find & Book Coaches',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
