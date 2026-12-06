import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../../design_system/colors/app_colors.dart';
import '../../../../services/providers.dart';

class RegisteredPlayerCandidate {
  const RegisteredPlayerCandidate({
    required this.playerId,
    required this.name,
    this.username = '',
    this.email = '',
    this.phone = '',
    this.avatarUrl = '',
    this.sport = '',
    this.level = '',
  });

  final String playerId;
  final String name;
  final String username;
  final String email;
  final String phone;
  final String avatarUrl;
  final String sport;
  final String level;
}

class RegisteredPlayerEnrollDialog extends ConsumerStatefulWidget {
  const RegisteredPlayerEnrollDialog({
    super.key,
    required this.academyId,
    required this.batchId,
    required this.batchName,
    required this.sport,
    this.monthlyFee = 2500.0,
  });

  final String academyId;
  final String batchId;
  final String batchName;
  final String sport;
  final double monthlyFee;

  @override
  ConsumerState<RegisteredPlayerEnrollDialog> createState() =>
      _RegisteredPlayerEnrollDialogState();
}

class _RegisteredPlayerEnrollDialogState
    extends ConsumerState<RegisteredPlayerEnrollDialog> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  RegisteredPlayerCandidate? _selectedPlayer;
  late bool _isProRated;
  bool _isCashAtDesk = false;
  bool _isSubmitting = false;

  late final int _daysInMonth;
  late final int _remainingDays;
  late final double _proRatedFee;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    _remainingDays = (_daysInMonth - now.day + 1).clamp(1, _daysInMonth);
    _proRatedFee =
        ((widget.monthlyFee * _remainingDays) / _daysInMonth).roundToDouble();
    _isProRated = now.day > 5;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final candidate = _selectedPlayer;
    if (candidate == null || _isSubmitting) return;
    setState(() => _isSubmitting = true);
    final effectiveFee = _isProRated ? _proRatedFee : widget.monthlyFee;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(academyServiceProvider).enrollStudentInBatch(
            batchId: widget.batchId,
            academyId: widget.academyId,
            playerId: candidate.playerId,
            studentName: candidate.name,
            avatarUrl: candidate.avatarUrl,
            sport: candidate.sport.isNotEmpty ? candidate.sport : widget.sport,
            studentPhone: candidate.phone,
            studentEmail: candidate.email,
            paymentMode: _isCashAtDesk ? 'cash_at_desk' : 'online_app',
            admissionType: _isProRated ? 'pro_rated' : 'full_month',
            feePaid: effectiveFee,
            proRatedDays: _isProRated ? _remainingDays : null,
          );

      try {
        await ref.read(notificationServiceProvider).createNotification(
              userId: candidate.playerId,
              title: 'Enrolled in ${widget.batchName}',
              body:
                  'You have been enrolled into ${widget.batchName} (${widget.sport}).',
              type: 'batch',
              refId: widget.batchId,
            );
      } catch (_) {}

      if (mounted) Navigator.pop(context);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${candidate.name} enrolled! ${_isCashAtDesk ? "Cash ₹${effectiveFee.toInt()} reconciled at front desk." : "Billed ₹${effectiveFee.toInt()} via app."}',
          ),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _isSubmitting = false);
      messenger.showSnackBar(
        SnackBar(
          content: Text('Enrollment failed: $e'),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? Colors.white : Colors.black87;
    final textSecondary = isDark ? Colors.white60 : Colors.black54;
    final accentColor =
        isDark ? const Color(0xFF00E5FF) : AppColors.lightPrimary;
    final effectiveFee = _isProRated ? _proRatedFee : widget.monthlyFee;

    final allUsersSnap = ref.watch(allUsersProvider).asData?.value;
    final Map<String, Map<String, dynamic>> userMetaById = {};
    if (allUsersSnap != null) {
      for (final uDoc in allUsersSnap.docs) {
        final d = uDoc.data();
        userMetaById[uDoc.id] = d;
        final uid = d['uid'] as String? ?? '';
        if (uid.isNotEmpty) userMetaById[uid] = d;
      }
    }

    return AlertDialog(
      backgroundColor: isDark ? const Color(0xFF141926) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      titlePadding: const EdgeInsets.fromLTRB(20, 18, 12, 8),
      title: Row(
        children: [
          Icon(Icons.person_search_rounded, color: accentColor, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Enroll Registered Player',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16.5,
                    color: textPrimary,
                  ),
                ),
                Text(
                  widget.batchName,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: _isSubmitting ? null : () => Navigator.pop(context),
            icon: Icon(Icons.close_rounded, size: 20, color: textSecondary),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                style: TextStyle(color: textPrimary, fontSize: 13.5),
                decoration: InputDecoration(
                  hintText: 'Search portal players by name, @handle, email or sport...',
                  hintStyle: TextStyle(color: textSecondary, fontSize: 12),
                  prefixIcon: Icon(Icons.search_rounded, color: accentColor, size: 20),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 18),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor:
                      isDark ? const Color(0xFF0D111A) : Colors.grey.shade100,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
              ),
              const SizedBox(height: 10),
              if (_selectedPlayer != null) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: accentColor.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    children: [
                      UserAvatar(
                        userId: _selectedPlayer!.playerId,
                        name: _selectedPlayer!.name,
                        photoUrl: _selectedPlayer!.avatarUrl,
                        size: 38,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    _selectedPlayer!.name,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13.5,
                                      color: textPrimary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: AppColors.success.withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text(
                                    'SELECTED',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.success,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              [
                                if (_selectedPlayer!.username.isNotEmpty)
                                  '@${_selectedPlayer!.username}',
                                if (_selectedPlayer!.sport.isNotEmpty)
                                  _selectedPlayer!.sport,
                                if (_selectedPlayer!.level.isNotEmpty)
                                  _selectedPlayer!.level,
                              ].join(' • '),
                              style: TextStyle(fontSize: 11, color: textSecondary),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: _isSubmitting
                            ? null
                            : () => setState(() => _selectedPlayer = null),
                        child: const Text('Change'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ] else ...[
                StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: ref
                      .watch(academyServiceProvider)
                      .getBatchStudents(widget.batchId),
                  builder: (context, enrolledSnap) {
                    final enrolledIds = <String>{
                      for (final doc in enrolledSnap.data?.docs ?? const [])
                        (doc.data()['playerId'] as String?)?.isNotEmpty == true
                            ? doc.data()['playerId'] as String
                            : doc.id,
                    };

                    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      stream: FirebaseFirestore.instance
                          .collection('players')
                          .limit(100)
                          .snapshots(),
                      builder: (context, playersSnap) {
                        if (playersSnap.connectionState ==
                            ConnectionState.waiting) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 20),
                            child: Center(
                                child: CircularProgressIndicator(strokeWidth: 2)),
                          );
                        }

                        final Map<String, RegisteredPlayerCandidate> byId = {};
                        for (final doc in playersSnap.data?.docs ?? const []) {
                          final d = doc.data();
                          final pid =
                              (d['playerId'] as String?)?.isNotEmpty == true
                                  ? d['playerId'] as String
                                  : doc.id;
                          final meta = userMetaById[pid];
                          final name =
                              (d['name'] as String?)?.trim().isNotEmpty == true
                                  ? (d['name'] as String).trim()
                                  : (meta?['name'] as String? ?? 'Player')
                                      .trim();
                          final sportsList = d['sports'] is List
                              ? (d['sports'] as List)
                                  .map((e) => e.toString())
                                  .toList()
                              : const <String>[];
                          final sport = sportsList.isNotEmpty
                              ? sportsList.join(', ')
                              : (d['sport'] as String? ?? '');
                          final avatar =
                              (d['avatarUrl'] as String?)?.isNotEmpty == true
                                  ? d['avatarUrl'] as String
                                  : ((d['photoUrl'] as String?)?.isNotEmpty ==
                                          true
                                      ? d['photoUrl'] as String
                                      : (meta?['photoUrl'] as String? ?? ''));

                          byId[pid] = RegisteredPlayerCandidate(
                            playerId: pid,
                            name: name,
                            username: meta?['username'] as String? ?? '',
                            email: meta?['email'] as String? ??
                                (d['email'] as String? ?? ''),
                            phone: meta?['phone'] as String? ??
                                (d['phone'] as String? ?? ''),
                            avatarUrl: avatar,
                            sport: sport,
                            level: d['level'] as String? ?? '',
                          );
                        }

                        if (allUsersSnap != null) {
                          for (final uDoc in allUsersSnap.docs) {
                            final d = uDoc.data();
                            if ((d['role'] as String? ?? '').toLowerCase() !=
                                'player') {
                              continue;
                            }
                            final pid =
                                (d['uid'] as String?)?.isNotEmpty == true
                                    ? d['uid'] as String
                                    : uDoc.id;
                            if (byId.containsKey(pid)) continue;
                            byId[pid] = RegisteredPlayerCandidate(
                              playerId: pid,
                              name: (d['name'] as String? ?? 'Player').trim(),
                              username: d['username'] as String? ?? '',
                              email: d['email'] as String? ?? '',
                              phone: d['phone'] as String? ?? '',
                              avatarUrl: d['photoUrl'] as String? ?? '',
                              sport: d['sport'] as String? ?? '',
                            );
                          }
                        }

                        final matches = byId.values.where((c) {
                          if (_query.isEmpty) return true;
                          return c.name.toLowerCase().contains(_query) ||
                              c.username.toLowerCase().contains(_query) ||
                              c.email.toLowerCase().contains(_query) ||
                              c.phone.toLowerCase().contains(_query) ||
                              c.sport.toLowerCase().contains(_query);
                        }).toList()
                          ..sort((a, b) =>
                              a.name.toLowerCase().compareTo(b.name.toLowerCase()));

                        if (matches.isEmpty) {
                          return Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                                vertical: 20, horizontal: 12),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF0D111A)
                                  : Colors.grey.shade50,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              children: [
                                Icon(Icons.person_off_rounded,
                                    size: 28, color: textSecondary),
                                const SizedBox(height: 6),
                                Text(
                                  _query.isEmpty
                                      ? 'No registered players found on the portal.'
                                      : 'No registered portal player matches "$_query".',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      color: textSecondary, fontSize: 12),
                                ),
                              ],
                            ),
                          );
                        }

                        final displayList = matches.take(25).toList();
                        return ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 240),
                          child: ListView.separated(
                            shrinkWrap: true,
                            itemCount: displayList.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 6),
                            itemBuilder: (context, idx) {
                              final c = displayList[idx];
                              final isEnrolled = enrolledIds.contains(c.playerId);
                              return Material(
                                color: isDark
                                    ? const Color(0xFF0D111A)
                                    : Colors.grey.shade50,
                                borderRadius: BorderRadius.circular(12),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: isEnrolled
                                      ? null
                                      : () =>
                                          setState(() => _selectedPlayer = c),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 8),
                                    child: Row(
                                      children: [
                                        UserAvatar(
                                          userId: c.playerId,
                                          name: c.name,
                                          photoUrl: c.avatarUrl,
                                          size: 36,
                                          readOnly: true,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                c.name,
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 13,
                                                  color: isEnrolled
                                                      ? textSecondary
                                                      : textPrimary,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              Text(
                                                [
                                                  if (c.username.isNotEmpty)
                                                    '@${c.username}',
                                                  if (c.sport.isNotEmpty)
                                                    c.sport
                                                  else if (c.level.isNotEmpty)
                                                    c.level,
                                                  if (c.email.isNotEmpty) c.email,
                                                ].join(' • '),
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: textSecondary,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ],
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: 'View Portal Profile',
                                          icon: Icon(
                                            Icons.open_in_new_rounded,
                                            size: 16,
                                            color: textSecondary,
                                          ),
                                          visualDensity: VisualDensity.compact,
                                          onPressed: () => context
                                              .push('/profile/${c.playerId}'),
                                        ),
                                        if (isEnrolled)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 7, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: AppColors.success
                                                  .withValues(alpha: 0.14),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: const Text(
                                              'Enrolled',
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.success,
                                              ),
                                            ),
                                          )
                                        else
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: accentColor.withValues(
                                                  alpha: 0.14),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              'Select',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w800,
                                                color: accentColor,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        );
                      },
                    );
                  },
                ),
                const SizedBox(height: 14),
              ],
              Text(
                'ADMISSION & FEE CALCULATION',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: Text(
                        'Full (₹${widget.monthlyFee.toInt()})',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: !_isProRated
                              ? (isDark
                                  ? AppColors.heroDarkCtaText
                                  : AppColors.heroLightCtaText)
                              : textPrimary,
                        ),
                      ),
                      selected: !_isProRated,
                      selectedColor: isDark
                          ? AppColors.heroDarkCta
                          : AppColors.heroLightCta,
                      onSelected: (val) {
                        if (val) setState(() => _isProRated = false);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      label: Text(
                        'Pro-Rated (${_remainingDays}d: ₹${_proRatedFee.toInt()})',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: _isProRated
                              ? (isDark
                                  ? AppColors.heroDarkCtaText
                                  : AppColors.heroLightCtaText)
                              : textPrimary,
                        ),
                      ),
                      selected: _isProRated,
                      selectedColor: isDark
                          ? AppColors.heroDarkCta
                          : AppColors.heroLightCta,
                      onSelected: (val) {
                        if (val) setState(() => _isProRated = true);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0D111A) : Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _isCashAtDesk
                        ? AppColors.success.withValues(alpha: 0.6)
                        : (isDark ? Colors.white12 : Colors.black12),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      _isCashAtDesk
                          ? Icons.check_circle_rounded
                          : Icons.point_of_sale_rounded,
                      color: _isCashAtDesk ? AppColors.success : accentColor,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Paid Offline Cash at Front Desk',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: textPrimary,
                            ),
                          ),
                          Text(
                            _isCashAtDesk
                                ? 'Reconciled & logged in academy ledger'
                                : 'Parent will be billed via parent app notification',
                            style: TextStyle(
                              fontSize: 10,
                              color: _isCashAtDesk
                                  ? AppColors.success
                                  : textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch.adaptive(
                      value: _isCashAtDesk,
                      activeTrackColor: AppColors.success,
                      onChanged: (val) => setState(() => _isCashAtDesk = val),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton.icon(
          icon: _isSubmitting
              ? SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: isDark
                        ? AppColors.heroDarkCtaText
                        : AppColors.heroLightCtaText,
                  ),
                )
              : const Icon(Icons.person_add_alt_1_rounded, size: 16),
          style: ElevatedButton.styleFrom(
            backgroundColor:
                isDark ? AppColors.heroDarkCta : AppColors.heroLightCta,
            foregroundColor:
                isDark ? AppColors.heroDarkCtaText : AppColors.heroLightCtaText,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: (_selectedPlayer == null || _isSubmitting) ? null : _submit,
          label: Text(
            _isSubmitting
                ? 'Enrolling...'
                : (_selectedPlayer == null
                    ? 'Select a Player Above'
                    : 'Enroll Athlete (₹${effectiveFee.toInt()})'),
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}

