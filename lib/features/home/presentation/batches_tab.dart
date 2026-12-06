import '../../../models/batch_model.dart';
import '../../academy/presentation/batch_formation_screen.dart';
import '../../academy/presentation/widgets/registered_player_enroll_dialog.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/sports_registry.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../../design_system/colors/app_colors.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../../services/providers.dart';

class BatchesTab extends ConsumerStatefulWidget {
  final String academyId;
  const BatchesTab({super.key, required this.academyId});

  @override
  ConsumerState<BatchesTab> createState() => _BatchesTabState();
}

class _BatchesTabState extends ConsumerState<BatchesTab> {
  final _nameController = TextEditingController();
  final _capacityController = TextEditingController();
  final _scheduleController = TextEditingController();
  String _selectedSport = SportsRegistry.sports.first.name;
  bool _showForm = false;
  bool _isCreating = false;
  String? _editingBatchId;

  @override
  void dispose() {
    _nameController.dispose();
    _capacityController.dispose();
    _scheduleController.dispose();
    super.dispose();
  }

  void _resetForm() {
    _nameController.clear();
    _selectedSport = SportsRegistry.sports.first.name;
    _capacityController.clear();
    _scheduleController.clear();
    _editingBatchId = null;
    setState(() => _showForm = false);
  }

  Future<void> _createBatch() async {
    if (_nameController.text.isEmpty) return;
    setState(() => _isCreating = true);
    try {
      final service = ref.read(academyServiceProvider);
      if (_editingBatchId != null) {
        await service.updateBatch(_editingBatchId!, {
          'name': _nameController.text.trim(),
          'sport': _selectedSport,
          'capacity': int.tryParse(_capacityController.text) ?? 10,
          'schedule': _scheduleController.text.trim(),
        });
      } else {
        await service.createBatch(
          academyId: widget.academyId,
          name: _nameController.text.trim(),
          sport: _selectedSport,
          capacity: int.tryParse(_capacityController.text) ?? 10,
          schedule: _scheduleController.text.trim(),
        );
      }
      _resetForm();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: $e'), backgroundColor: AppColors.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _isCreating = false);
    }
  }

  void _editBatch(Map<String, dynamic> data) {
    final batch = BatchModel(
      id: data['batchId'] as String? ?? data['id'] as String? ?? '',
      academyId: widget.academyId,
      name: data['name'] as String? ?? '',
      sport: data['sport'] as String? ?? 'General',
      ageGroup: data['ageGroup'] as String? ?? 'All Ages',
      maxStudents: ((data['maxStudents'] ?? data['capacity']) as num?)?.toInt() ?? 15,
      currentStudents: ((data['currentStudents'] ?? data['enrolled']) as num?)?.toInt() ?? 0,
      coachId: data['coachId'] as String?,
      coachName: data['coachName'] as String?,
      playerIds: (data['playerIds'] as List<dynamic>?)?.cast<String>() ?? <String>[],
      schedule: data['schedule'] as String? ?? '',
      days: (data['days'] as List<dynamic>?)?.cast<String>() ?? <String>[],
      startTime: data['startTime'] as String?,
      endTime: data['endTime'] as String?,
      feeMonthly: (data['feeMonthly'] ?? data['monthlyFee'] as num?)?.toDouble() ?? 0.0,
      isActive: data['isActive'] as bool? ?? true,
    );
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BatchFormationScreen(
          academyId: widget.academyId,
          existingBatch: batch,
        ),
      ),
    );
  }

  void _showBatchRosterSheet(BuildContext context, Map<String, dynamic> data) {
    final batchId = (data['batchId'] as String?)?.isNotEmpty == true
        ? data['batchId'] as String
        : ((data['id'] as String?)?.isNotEmpty == true ? data['id'] as String : '');
    if (batchId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cannot open roster: Batch ID is missing')),
      );
      return;
    }
    final batchName = data['name'] as String? ?? 'Batch';
    final sport = data['sport'] as String? ?? 'General';
    final capacity = ((data['capacity'] ?? data['maxStudents']) as num?)?.toInt() ?? 10;
    final monthlyFee = (data['monthlyFee'] as num?)?.toDouble() ??
        (data['fee'] as num?)?.toDouble() ??
        2500.0;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _BatchRosterModal(
        academyId: widget.academyId,
        batchId: batchId,
        batchName: batchName,
        sport: sport,
        capacity: capacity,
        monthlyFee: monthlyFee,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final batchesAsync = ref.watch(academyBatchesProvider(widget.academyId));
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? Colors.white : Colors.black87;
    final textSecondary = isDark ? Colors.white60 : Colors.black54;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF090B10) : AppColors.lightBackground,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: _BatchesHeroHeader(
              batchesAsync: batchesAsync,
              showForm: false,
              onToggleForm: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => BatchFormationScreen(academyId: widget.academyId),
                ),
              ),
            ),
          ),
          if (_showForm)
            SliverToBoxAdapter(
              child: Container(
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF141926) : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF00E5FF).withValues(alpha: 0.4), width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF00E5FF).withValues(alpha: 0.1),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          _editingBatchId != null ? 'Edit Training Batch' : 'Register New Training Batch',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: textPrimary,
                            fontSize: 16,
                          ),
                        ),
                        const Spacer(),
                        if (_editingBatchId != null)
                          TextButton(
                            onPressed: _resetForm,
                            child: Text('Cancel Edit', style: TextStyle(color: textSecondary, fontSize: 12)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _nameController,
                      style: TextStyle(color: textPrimary),
                      decoration: InputDecoration(
                        labelText: 'Batch Name (e.g. Under-17 Elite Squad)',
                        labelStyle: TextStyle(color: textSecondary),
                        prefixIcon: const Icon(Icons.group_rounded, color: Color(0xFF00E5FF)),
                        filled: true,
                        fillColor: isDark ? const Color(0xFF090B10) : Colors.grey.shade100,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: SportsRegistry.sports.any((s) => s.name == _selectedSport)
                          ? _selectedSport
                          : SportsRegistry.sports.first.name,
                      dropdownColor: isDark ? const Color(0xFF141926) : Colors.white,
                      style: TextStyle(color: textPrimary, fontSize: 14),
                      decoration: InputDecoration(
                        labelText: 'Sport / Discipline (30 Catalog Sports)',
                        labelStyle: TextStyle(color: textSecondary),
                        prefixIcon: const Icon(Icons.sports_rounded, color: Color(0xFF00E5FF)),
                        filled: true,
                        fillColor: isDark ? const Color(0xFF090B10) : Colors.grey.shade100,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      items: SportsRegistry.sports.map((sport) {
                        return DropdownMenuItem<String>(
                          value: sport.name,
                          child: Text('${sport.name} (${sport.category})'),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedSport = val);
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _capacityController,
                            keyboardType: TextInputType.number,
                            style: TextStyle(color: textPrimary),
                            decoration: InputDecoration(
                              labelText: 'Max Capacity',
                              labelStyle: TextStyle(color: textSecondary),
                              prefixIcon: const Icon(Icons.people_rounded, color: Color(0xFF00E5FF)),
                              filled: true,
                              fillColor: isDark ? const Color(0xFF090B10) : Colors.grey.shade100,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _scheduleController,
                            style: TextStyle(color: textPrimary),
                            decoration: InputDecoration(
                              labelText: 'Schedule (e.g. Mon, Wed 4 PM)',
                              labelStyle: TextStyle(color: textSecondary),
                              prefixIcon: const Icon(Icons.schedule_rounded, color: Color(0xFF00E5FF)),
                              filled: true,
                              fillColor: isDark ? const Color(0xFF090B10) : Colors.grey.shade100,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    GradientButton(
                      onPressed: _isCreating ? null : _createBatch,
                      isLoading: _isCreating,
                      child: Text(
                        _editingBatchId != null ? 'Update Batch' : 'Create Squad Batch',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ).animate().fadeIn().slideY(begin: -0.05, end: 0),
            ),
          batchesAsync.when(
            data: (snap) {
              final docs = snap.docs.toList()
                ..sort((a, b) {
                  final aTime = (a.data()['createdAt'] as Timestamp?)?.toDate() ?? DateTime.fromMillisecondsSinceEpoch(0);
                  final bTime = (b.data()['createdAt'] as Timestamp?)?.toDate() ?? DateTime.fromMillisecondsSinceEpoch(0);
                  return bTime.compareTo(aTime);
                });
              if (docs.isEmpty && !_showForm) {
                return SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.group_outlined,
                          size: 64,
                          color: isDark ? const Color(0xFF00E5FF) : AppColors.cyanDark,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No Squad Batches Active',
                          style: TextStyle(color: textPrimary, fontSize: 18, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Create your first training batch to start enrolling athletes',
                          style: TextStyle(color: textSecondary, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                );
              }
              return SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final data = Map<String, dynamic>.from(docs[index].data());
                    data['id'] = docs[index].id;
                    data['batchId'] = (data['batchId'] as String?)?.isNotEmpty == true ? data['batchId'] : docs[index].id;
                    final name = data['name'] as String? ?? 'Unnamed Batch';
                    final sport = data['sport'] as String? ?? 'General';
                    final capacity = ((data['capacity'] ?? data['maxStudents']) as num?)?.toInt() ?? 0;
                    final enrolled = ((data['enrolled'] ?? data['currentStudents']) as num?)?.toInt() ?? 0;
                    final schedule = data['schedule'] as String? ?? 'Flexible';
                    final fillPercent = capacity > 0 ? enrolled / capacity : 0.0;
                    final isFull = fillPercent >= 1.0;

                    return Container(
                      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF121622) : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.08),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: (isDark ? const Color(0xFF00E5FF) : AppColors.cyanDark)
                                      .withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: (isDark ? const Color(0xFF00E5FF) : AppColors.cyanDark)
                                        .withValues(alpha: 0.25),
                                  ),
                                ),
                                child: Icon(
                                  Icons.group_rounded,
                                  color: isDark ? const Color(0xFF00E5FF) : AppColors.cyanDark,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            name,
                                            style: TextStyle(
                                              color: isDark ? Colors.white : Colors.black87,
                                              fontSize: 16,
                                              fontWeight: FontWeight.w800,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: isFull
                                                ? AppColors.danger.withValues(alpha: 0.12)
                                                : (isDark ? const Color(0xFFCCFF00) : AppColors.lightPrimary)
                                                    .withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(
                                              color: isFull
                                                  ? AppColors.danger
                                                  : (isDark ? const Color(0xFFCCFF00) : AppColors.lightPrimary),
                                            ),
                                          ),
                                          child: Text(
                                            '$enrolled / $capacity Athletes',
                                            style: TextStyle(
                                              color: isFull
                                                  ? AppColors.danger
                                                  : (isDark ? const Color(0xFFCCFF00) : AppColors.lightPrimary),
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '$sport \u2022 $schedule',
                                      style: TextStyle(
                                        color: isDark ? Colors.white60 : Colors.black54,
                                        fontSize: 12,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: fillPercent.clamp(0.0, 1.0),
                              minHeight: 6,
                              backgroundColor: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.08),
                              valueColor: AlwaysStoppedAnimation<Color>(
                                isFull
                                    ? AppColors.danger
                                    : (isDark ? const Color(0xFFCCFF00) : AppColors.lightPrimary),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Builder(builder: (context) {
                            final actionAccent = isDark ? const Color(0xFF00E5FF) : AppColors.lightPrimary;
                            final waitlistAccent = isDark ? Colors.amber : AppColors.warning;
                            return Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                Text(
                                  '${(fillPercent * 100).toInt()}% Occupancy',
                                  style: TextStyle(
                                    color: isDark ? Colors.white54 : Colors.black54,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Wrap(
                                  spacing: 4,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    if (isFull)
                                      ElevatedButton.icon(
                                        icon: const Icon(Icons.how_to_reg_rounded, size: 14),
                                        label: const Text('Waitlist', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: waitlistAccent.withValues(alpha: 0.14),
                                          foregroundColor: waitlistAccent,
                                          elevation: 0,
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(8),
                                            side: BorderSide(color: waitlistAccent.withValues(alpha: 0.4)),
                                          ),
                                        ),
                                        onPressed: () => _showWaitlistDialog(context, data),
                                      ),
                                    ElevatedButton.icon(
                                      icon: const Icon(Icons.people_alt_rounded, size: 14),
                                      label: const Text('Roster & Attendance', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: actionAccent.withValues(alpha: 0.14),
                                        foregroundColor: actionAccent,
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(8),
                                          side: BorderSide(color: actionAccent.withValues(alpha: 0.4)),
                                        ),
                                      ),
                                      onPressed: () => _showBatchRosterSheet(context, data),
                                    ),
                                    IconButton(
                                      icon: Icon(Icons.edit_rounded, size: 18, color: actionAccent),
                                      onPressed: () => _editBatch(data),
                                      visualDensity: VisualDensity.compact,
                                      tooltip: 'Edit Batch',
                                    ),
                                    IconButton(
                                      icon: Icon(Icons.archive_rounded, size: 18, color: waitlistAccent),
                                      onPressed: () => _confirmDeleteBatch(context, data['batchId'] as String? ?? ''),
                                      visualDensity: VisualDensity.compact,
                                      tooltip: 'Archive Batch',
                                    ),
                                  ],
                                ),
                              ],
                            );
                          }),
                        ],
                      ),
                    ).animate().fadeIn(delay: (index * 45).ms).slideY(begin: 0.05, end: 0);
                  },
                  childCount: docs.length,
                ),
              );
            },
            loading: () => const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator(color: Color(0xFF00E5FF))),
            ),
            error: (e, _) => SliverFillRemaining(
              child: Center(child: Text('Failed to load batches: $e', style: const TextStyle(color: AppColors.danger))),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 32)),
        ],
      ),
    );
  }

  void _confirmDeleteBatch(BuildContext context, String batchId) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF141926) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Archive Batch', style: TextStyle(fontWeight: FontWeight.w800, color: isDark ? Colors.white : Colors.black87)),
        content: Text('This will archive the batch. Students will no longer be able to join. Continue?',
            style: TextStyle(color: isDark ? Colors.white70 : Colors.black54)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger, foregroundColor: Colors.white),
            onPressed: () {
              ref.read(academyServiceProvider).deleteBatch(batchId);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Batch archived'), backgroundColor: AppColors.success),
              );
            },
            child: const Text('Archive'),
          ),
        ],
      ),
    );
  }

  void _showWaitlistDialog(BuildContext context, Map<String, dynamic> data) {
    final batchId = data['batchId'] as String? ?? '';
    final batchName = data['name'] as String? ?? 'Batch';
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF141926) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Join Waitlist - $batchName',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: isDark ? Colors.white : Colors.black87),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'This squad batch is currently at full capacity. Register on the waitlist to receive priority notification when a spot opens up.',
                style: TextStyle(fontSize: 12, color: isDark ? Colors.white70 : Colors.black54),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: nameCtrl,
                style: TextStyle(color: isDark ? Colors.white : Colors.black87),
                decoration: const InputDecoration(
                  labelText: 'Athlete / Parent Name *',
                  prefixIcon: Icon(Icons.person_rounded),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                style: TextStyle(color: isDark ? Colors.white : Colors.black87),
                decoration: const InputDecoration(
                  labelText: 'Contact Phone Number *',
                  prefixIcon: Icon(Icons.phone_rounded),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notesCtrl,
                style: TextStyle(color: isDark ? Colors.white : Colors.black87),
                decoration: const InputDecoration(
                  labelText: 'Notes / Target Days (Optional)',
                  prefixIcon: Icon(Icons.notes_rounded),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.warning,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty || phoneCtrl.text.trim().isEmpty) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Please enter both athlete/parent name and phone number.'),
                      backgroundColor: AppColors.danger,
                    ),
                  );
                }
                return;
              }
              try {
                await FirebaseFirestore.instance
                    .collection('academies')
                    .doc(widget.academyId)
                    .collection('batches')
                    .doc(batchId)
                    .collection('waitlist')
                    .add({
                  'name': nameCtrl.text.trim(),
                  'phone': phoneCtrl.text.trim(),
                  'notes': notesCtrl.text.trim(),
                  'createdAt': FieldValue.serverTimestamp(),
                  'status': 'waiting',
                });
                if (ctx.mounted) Navigator.pop(ctx);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Registered on squad waitlist! You will be notified when a slot opens.'),
                      backgroundColor: AppColors.success,
                    ),
                  );
                }
              } catch (e) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(content: Text('Failed: $e'), backgroundColor: AppColors.danger),
                  );
                }
              }
            },
            child: const Text('Join Waitlist', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }
}

class _BatchesHeroHeader extends StatelessWidget {
  final AsyncValue<dynamic> batchesAsync;
  final bool showForm;
  final VoidCallback onToggleForm;

  const _BatchesHeroHeader({
    required this.batchesAsync,
    required this.showForm,
    required this.onToggleForm,
  });

  @override
  Widget build(BuildContext context) {
    final totalBatches = batchesAsync.asData?.value?.docs?.length ?? 0;

    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 180),
      decoration: BoxDecoration(
        color: const Color(0xFF090B10),
        image: const DecorationImage(
          image: AssetImage('assets/backgrounds/stadium_floodlights.jpg'),
          fit: BoxFit.cover,
          alignment: Alignment.center,
        ),
        border: Border(
          bottom: BorderSide(
            color: const Color(0xFF00E5FF).withValues(alpha: 0.25),
            width: 1,
          ),
        ),
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 48, 20, 20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.black.withValues(alpha: 0.5),
              const Color(0xFF090B10).withValues(alpha: 0.88),
              const Color(0xFF090B10),
            ],
            stops: const [0.0, 0.65, 1.0],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF00E5FF).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFF00E5FF).withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: Color(0xFF00E5FF),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        'ACADEMY CADRE & SQUADS',
                        style: TextStyle(
                          color: Color(0xFF00E5FF),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                        ),
                      ),
                    ],
                  ),
                ),
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: onToggleForm,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: showForm
                              ? [Colors.grey.shade700, Colors.grey.shade800]
                              : [const Color(0xFFCCFF00), const Color(0xFF88FF00)],
                        ),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          if (!showForm)
                            BoxShadow(
                              color: const Color(0xFFCCFF00).withValues(alpha: 0.25),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(showForm ? Icons.close_rounded : Icons.add_rounded,
                              size: 16, color: showForm ? Colors.white : Colors.black),
                          const SizedBox(width: 5),
                          Text(
                            showForm ? 'Close Form' : 'New Batch',
                            style: TextStyle(
                              color: showForm ? Colors.white : Colors.black,
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'Training Batches',
              style: TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Organize age groups, sports disciplines, schedules, and capacity limits',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.72),
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF00E5FF).withValues(alpha: 0.3)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$totalBatches',
                    style: const TextStyle(color: Color(0xFF00E5FF), fontSize: 14, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'ACTIVE SQUAD BATCHES',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.75),
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BatchRosterModal extends ConsumerStatefulWidget {
  final String academyId;
  final String batchId;
  final String batchName;
  final String sport;
  final int capacity;
  final double monthlyFee;

  const _BatchRosterModal({
    required this.academyId,
    required this.batchId,
    required this.batchName,
    required this.sport,
    required this.capacity,
    this.monthlyFee = 2500.0,
  });

  @override
  ConsumerState<_BatchRosterModal> createState() => _BatchRosterModalState();
}

class _BatchRosterModalState extends ConsumerState<_BatchRosterModal> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  DateTime _attendanceDate = DateTime.now();
  final Map<String, bool> _attendanceState = {};
  final Map<String, bool> _lateState = {};
  bool _isSavingAttendance = false;
  bool _isEditingAttendance = false;
  String? _syncedDateKey;
  bool? _syncedHasDoc;
  int? _syncedTimestampMs;
  String _syncedStudentSig = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  String get _dateKey => DateFormat('yyyy-MM-dd').format(_attendanceDate);

  void _selectAttendanceDate(DateTime date) {
    setState(() {
      _attendanceDate = DateTime(date.year, date.month, date.day);
      _isEditingAttendance = false;
      _syncedDateKey = null;
    });
  }

  Future<void> _pickAttendanceDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _attendanceDate.isAfter(now) ? now : _attendanceDate,
      firstDate: DateTime(2024, 1, 1),
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (picked != null && mounted) {
      _selectAttendanceDate(picked);
    }
  }

  void _showAttendanceHistorySheet(
    BuildContext context,
    List<QueryDocumentSnapshot<Map<String, dynamic>>> historyDocs,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? Colors.white : Colors.black87;
    final textSecondary = isDark ? Colors.white60 : Colors.black54;
    final accentColor = isDark ? const Color(0xFF00E5FF) : AppColors.lightPrimary;
    final surfaceBg = isDark ? const Color(0xFF141A26) : Colors.white;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: surfaceBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(sheetCtx).size.height * 0.72),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Icon(Icons.history_rounded, color: accentColor, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Attendance History',
                          style: TextStyle(
                            color: textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Select any recorded date to view or update its attendance',
                          style: TextStyle(color: textSecondary, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: textSecondary),
                    onPressed: () => Navigator.pop(sheetCtx),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (historyDocs.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child: Text(
                      'No attendance records saved yet for this batch.',
                      style: TextStyle(color: textSecondary, fontSize: 13),
                    ),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: historyDocs.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, idx) {
                      final hDoc = historyDocs[idx];
                      final hData = hDoc.data();
                      final dateStr = hData['date'] as String? ?? hDoc.id;
                      final parsedDate = DateTime.tryParse(dateStr);
                      final isSelected = dateStr == _dateKey;
                      final recordsMap = (hData['records'] as Map<String, dynamic>?) ?? const {};
                      final lateMap = (hData['lateRecords'] as Map<String, dynamic>?) ?? const {};
                      final presentCount = (hData['totalPresent'] as num?)?.toInt() ??
                          recordsMap.values.where((v) => v == true).length;
                      final totalCount = (hData['totalStudents'] as num?)?.toInt() ?? recordsMap.length;
                      final lateCount = (hData['totalLate'] as num?)?.toInt() ??
                          lateMap.values.where((v) => v == true).length;
                      final absentCount = (totalCount - presentCount).clamp(0, totalCount);

                      return InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: parsedDate == null
                            ? null
                            : () {
                                Navigator.pop(sheetCtx);
                                _selectAttendanceDate(parsedDate);
                              },
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? accentColor.withValues(alpha: 0.12)
                                : (isDark ? const Color(0xFF0F141E) : Colors.grey.shade100),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSelected
                                  ? accentColor
                                  : (isDark ? Colors.white12 : Colors.black12),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: accentColor.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  parsedDate != null
                                      ? DateFormat('dd MMM yyyy').format(parsedDate)
                                      : dateStr,
                                  style: TextStyle(
                                    color: accentColor,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: [
                                    Text(
                                      '$presentCount/$totalCount Present',
                                      style: const TextStyle(
                                        color: AppColors.success,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                      ),
                                    ),
                                    if (absentCount > 0)
                                      Text(
                                        '$absentCount Absent',
                                        style: const TextStyle(
                                          color: AppColors.danger,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    if (lateCount > 0)
                                      Text(
                                        '$lateCount Late',
                                        style: TextStyle(
                                          color: isDark ? Colors.amber : AppColors.warning,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Icon(
                                isSelected ? Icons.check_circle_rounded : Icons.chevron_right_rounded,
                                size: 18,
                                color: isSelected ? accentColor : textSecondary,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showEnrollStudentDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => RegisteredPlayerEnrollDialog(
        academyId: widget.academyId,
        batchId: widget.batchId,
        batchName: widget.batchName,
        sport: widget.sport,
        monthlyFee: widget.monthlyFee,
      ),
    );
  }

  void _removeStudent(String studentId, String name) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remove $name?'),
        content: const Text('This will remove the athlete from this batch squad.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger, foregroundColor: Colors.white),
            onPressed: () async {
              await ref.read(academyServiceProvider).removeStudentFromBatch(
                batchId: widget.batchId,
                studentId: studentId,
              );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Remove'),
          ),
        ],
      ),
    );
  }

  Future<void> _saveAttendance() async {
    setState(() => _isSavingAttendance = true);
    final messenger = ScaffoldMessenger.of(context);
    final wasEditing = _isEditingAttendance;
    try {
      await ref.read(academyServiceProvider).saveBatchAttendance(
        batchId: widget.batchId,
        dateKey: _dateKey,
        attendance: _attendanceState,
        lateRecords: _lateState,
      );
      if (mounted) {
        setState(() {
          _isEditingAttendance = false;
          _syncedDateKey = null;
        });
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              wasEditing
                  ? 'Attendance updated for $_dateKey!'
                  : 'Attendance saved & locked for $_dateKey!',
            ),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text('Failed: $e'), backgroundColor: AppColors.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _isSavingAttendance = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? Colors.white : Colors.black87;
    final textSecondary = isDark ? Colors.white60 : Colors.black54;
    final accentColor = isDark ? const Color(0xFF00E5FF) : AppColors.lightPrimary;

    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F141E) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(color: Colors.grey.withValues(alpha: 0.4), borderRadius: BorderRadius.circular(2)),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.batchName, style: TextStyle(color: textPrimary, fontSize: 18, fontWeight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text('${widget.sport} \u2022 Max Capacity: ${widget.capacity}', style: TextStyle(color: textSecondary, fontSize: 12)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  icon: const Icon(Icons.person_add_rounded, size: 16),
                  label: const Text('Enroll Athlete', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDark ? AppColors.heroDarkCta : AppColors.heroLightCta,
                    foregroundColor: isDark ? AppColors.heroDarkCtaText : AppColors.heroLightCtaText,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => _showEnrollStudentDialog(context),
                ),
              ],
            ),
          ),
          TabBar(
            controller: _tabController,
            labelColor: accentColor,
            unselectedLabelColor: textSecondary,
            indicatorColor: accentColor,
            tabs: const [
              Tab(icon: Icon(Icons.people_outline_rounded), text: 'Athletes Roster'),
              Tab(icon: Icon(Icons.checklist_rounded), text: 'Daily Attendance'),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildRosterTab(isDark, textPrimary, textSecondary),
                _buildAttendanceTab(isDark, textPrimary, textSecondary),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRosterTab(bool isDark, Color textPrimary, Color textSecondary) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: ref.watch(academyServiceProvider).getBatchStudents(widget.batchId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: Color(0xFF00E5FF)));
        }
        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.person_off_rounded, size: 48, color: textSecondary),
                const SizedBox(height: 12),
                Text('No Athletes Enrolled Yet', style: TextStyle(color: textPrimary, fontWeight: FontWeight.w700, fontSize: 16)),
                const SizedBox(height: 4),
                Text('Tap "Enroll Athlete" above to add squad members.', style: TextStyle(color: textSecondary, fontSize: 12)),
              ],
            ),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final data = docs[index].data();
            final studentPlayerId = (data['playerId'] as String?)?.isNotEmpty == true
                ? data['playerId'] as String
                : docs[index].id;
            final avatarUrl = data['avatarUrl'] as String? ?? data['photoUrl'] as String?;
            final name = data['name'] as String? ?? 'Athlete';
            final phone = data['phone'] as String? ?? '';
            final email = data['email'] as String? ?? '';
            final contact = data['emergencyContact'] as String? ?? '';
            final admissionType = data['admissionType'] as String? ?? 'full_month';
            final feePaid = (data['feePaid'] as num?)?.toDouble() ?? 0.0;
            final isReconciled = data['isReconciled'] as bool? ?? false;

            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF141A26) : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.06)),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => context.push('/profile/$studentPlayerId'),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      UserAvatar(
                        userId: studentPlayerId,
                        name: name,
                        photoUrl: avatarUrl,
                        size: 40,
                      ),
                      const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, style: TextStyle(color: textPrimary, fontWeight: FontWeight.w700, fontSize: 14)),
                        if (phone.isNotEmpty || email.isNotEmpty)
                          Text([if (phone.isNotEmpty) phone, if (email.isNotEmpty) email].join(' \u2022 '),
                              style: TextStyle(color: textSecondary, fontSize: 11)),
                        if (contact.isNotEmpty)
                          Text('Contact: $contact', style: TextStyle(color: textSecondary, fontSize: 11)),
                        if (feePaid > 0 || isReconciled)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: isReconciled
                                    ? AppColors.success.withValues(alpha: 0.15)
                                    : const Color(0xFF00E5FF).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: isReconciled
                                      ? AppColors.success.withValues(alpha: 0.4)
                                      : const Color(0xFF00E5FF).withValues(alpha: 0.4),
                                ),
                              ),
                              child: Text(
                                isReconciled
                                    ? 'Cash Paid: ₹${feePaid.toInt()} (Reconciled)'
                                    : (admissionType == 'pro_rated'
                                        ? 'Pro-Rated Billed: ₹${feePaid.toInt()}'
                                        : 'App Billed: ₹${feePaid.toInt()}'),
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: isReconciled
                                      ? AppColors.success
                                      : (isDark ? const Color(0xFF00E5FF) : AppColors.lightPrimary),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline_rounded, color: AppColors.danger, size: 20),
                    onPressed: () => _removeStudent(docs[index].id, name),
                    tooltip: 'Remove Athlete',
                  ),
                ],
              ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildAttendanceTab(bool isDark, Color textPrimary, Color textSecondary) {
    final accentColor = isDark ? const Color(0xFF00E5FF) : AppColors.lightPrimary;
    final lateAccent = isDark ? Colors.amber : AppColors.warning;
    final todayKey = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final academyService = ref.watch(academyServiceProvider);

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: academyService.getBatchStudents(widget.batchId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(child: CircularProgressIndicator(color: accentColor));
        }
        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return Center(
            child: Text('Enroll registered athletes first to take attendance.', style: TextStyle(color: textSecondary)),
          );
        }

        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: academyService.getBatchAttendance(widget.batchId, _dateKey),
          builder: (context, attSnap) {
            final attExists = attSnap.hasData && attSnap.data!.exists;
            final attData = attSnap.data?.data();
            final tsMs = (attData?['recordedAt'] as Timestamp?)?.millisecondsSinceEpoch ?? -1;
            final studentSig = docs.map((d) => d.id).join(',');

            if (!_isEditingAttendance &&
                (_syncedDateKey != _dateKey ||
                    _syncedHasDoc != attExists ||
                    _syncedTimestampMs != tsMs ||
                    _syncedStudentSig != studentSig)) {
              _syncedDateKey = _dateKey;
              _syncedHasDoc = attExists;
              _syncedTimestampMs = tsMs;
              _syncedStudentSig = studentSig;
              _attendanceState.clear();
              _lateState.clear();

              final recordsMap = (attData?['records'] as Map<String, dynamic>?) ?? const <String, dynamic>{};
              final lateMap = (attData?['lateRecords'] as Map<String, dynamic>?) ?? const <String, dynamic>{};

              for (final doc in docs) {
                if (attExists) {
                  final present = recordsMap[doc.id] as bool? ?? false;
                  _attendanceState[doc.id] = present;
                  _lateState[doc.id] = present && (lateMap[doc.id] == true);
                } else {
                  _attendanceState[doc.id] = true;
                  _lateState[doc.id] = false;
                }
              }
            }

            final bool isLocked = attExists && !_isEditingAttendance;
            final bool canEdit = !isLocked;
            final recordedRecords = (attData?['records'] as Map<String, dynamic>?) ?? const <String, dynamic>{};

            return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: academyService.getBatchAttendanceHistory(widget.batchId),
              builder: (context, historySnap) {
                final historyDocs = historySnap.data?.docs ?? const [];

                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              InkWell(
                                onTap: _pickAttendanceDate,
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: accentColor.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: accentColor.withValues(alpha: 0.35)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.calendar_month_rounded, size: 15, color: accentColor),
                                      const SizedBox(width: 6),
                                      Text(
                                        _dateKey == todayKey
                                            ? 'Today • $_dateKey'
                                            : DateFormat('dd MMM yyyy').format(_attendanceDate),
                                        style: TextStyle(color: textPrimary, fontWeight: FontWeight.w800, fontSize: 12),
                                      ),
                                      const SizedBox(width: 2),
                                      Icon(Icons.arrow_drop_down_rounded, size: 16, color: accentColor),
                                    ],
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: (attExists
                                          ? (_isEditingAttendance ? lateAccent : AppColors.success)
                                          : textSecondary)
                                      .withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      attExists
                                          ? (_isEditingAttendance ? Icons.edit_rounded : Icons.lock_rounded)
                                          : Icons.pending_actions_rounded,
                                      size: 12,
                                      color: attExists
                                          ? (_isEditingAttendance ? lateAccent : AppColors.success)
                                          : textSecondary,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      attExists
                                          ? (_isEditingAttendance ? 'EDITING' : 'SAVED')
                                          : 'UNMARKED',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: attExists
                                            ? (_isEditingAttendance ? lateAccent : AppColors.success)
                                            : textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () => _showAttendanceHistorySheet(context, historyDocs),
                                icon: const Icon(Icons.history_rounded, size: 14),
                                label: Text(
                                  'History (${historyDocs.length})',
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: accentColor,
                                  side: BorderSide(color: accentColor.withValues(alpha: 0.5)),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  minimumSize: Size.zero,
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                              ),
                              if (isLocked)
                                OutlinedButton.icon(
                                  onPressed: () => setState(() => _isEditingAttendance = true),
                                  icon: const Icon(Icons.edit_rounded, size: 14),
                                  label: const Text('Modify', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: lateAccent,
                                    side: BorderSide(color: lateAccent.withValues(alpha: 0.6)),
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    minimumSize: Size.zero,
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  ),
                                ),
                              Text(
                                '${_attendanceState.values.where((v) => v).length}/${docs.length} Present',
                                style: TextStyle(color: accentColor, fontWeight: FontWeight.w700, fontSize: 12),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (historyDocs.isNotEmpty)
                      SizedBox(
                        height: 36,
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          scrollDirection: Axis.horizontal,
                          itemCount: historyDocs.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 6),
                          itemBuilder: (_, idx) {
                            final hDoc = historyDocs[idx];
                            final hData = hDoc.data();
                            final dateStr = hData['date'] as String? ?? hDoc.id;
                            final parsedDate = DateTime.tryParse(dateStr);
                            final isSelected = dateStr == _dateKey;
                            final records = (hData['records'] as Map<String, dynamic>?) ?? const {};
                            final presentCount = (hData['totalPresent'] as num?)?.toInt() ??
                                records.values.where((v) => v == true).length;
                            final totalCount = (hData['totalStudents'] as num?)?.toInt() ?? records.length;

                            return ChoiceChip(
                              selected: isSelected,
                              onSelected: parsedDate == null
                                  ? null
                                  : (_) => _selectAttendanceDate(parsedDate),
                              selectedColor: isDark ? AppColors.heroDarkCta : AppColors.heroLightCta,
                              backgroundColor: isDark ? const Color(0xFF141A26) : Colors.grey.shade100,
                              side: BorderSide(
                                color: isSelected
                                    ? (isDark ? AppColors.heroDarkCta : AppColors.heroLightCta)
                                    : (isDark ? Colors.white12 : Colors.black12),
                              ),
                              visualDensity: VisualDensity.compact,
                              label: Text(
                                '${parsedDate != null ? DateFormat('dd MMM').format(parsedDate) : dateStr} ($presentCount/$totalCount)',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                  color: isSelected
                                      ? (isDark ? AppColors.heroDarkCtaText : AppColors.heroLightCtaText)
                                      : textSecondary,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            icon: const Icon(Icons.done_all_rounded, size: 14),
                            label: const Text('Mark All Present', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: accentColor,
                              side: BorderSide(color: canEdit ? accentColor : accentColor.withValues(alpha: 0.25)),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            onPressed: canEdit
                                ? () {
                                    setState(() {
                                      for (final doc in docs) {
                                        _attendanceState[doc.id] = true;
                                      }
                                    });
                                  }
                                : null,
                          ),
                          OutlinedButton.icon(
                            icon: const Icon(Icons.clear_rounded, size: 14),
                            label: const Text('Clear All', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: isDark ? Colors.white70 : Colors.black54,
                              side: BorderSide(
                                color: canEdit
                                    ? (isDark ? Colors.white24 : Colors.black26)
                                    : (isDark ? Colors.white10 : Colors.black12),
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            onPressed: canEdit
                                ? () {
                                    setState(() {
                                      for (final doc in docs) {
                                        _attendanceState[doc.id] = false;
                                        _lateState[doc.id] = false;
                                      }
                                    });
                                  }
                                : null,
                          ),
                          if (isLocked)
                            Text(
                              'Locked • Tap Modify to update',
                              style: TextStyle(fontSize: 11, color: textSecondary, fontWeight: FontWeight.w600),
                            ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: docs.length,
                        itemBuilder: (context, index) {
                          final data = docs[index].data();
                          final studentId = docs[index].id;
                          final name = data['name'] as String? ?? 'Athlete';
                          final isPresent = _attendanceState[studentId] ?? (attExists ? false : true);
                          final isLate = _lateState[studentId] ?? false;
                          final unmarkedOnSavedDate = attExists && !recordedRecords.containsKey(studentId);

                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF141A26) : Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(12),
                              border: isLate ? Border.all(color: lateAccent.withValues(alpha: 0.5)) : null,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: CheckboxListTile(
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                                    value: isPresent,
                                    activeColor: accentColor,
                                    checkColor: isDark ? Colors.black : Colors.white,
                                    title: Text(name, style: TextStyle(color: textPrimary, fontWeight: FontWeight.w600, fontSize: 13.5)),
                                    subtitle: Text(
                                      isLate
                                          ? 'Late Arrival'
                                          : (isPresent
                                              ? 'Present'
                                              : (unmarkedOnSavedDate ? 'Not Recorded on $_dateKey' : 'Absent')),
                                      style: TextStyle(
                                        color: isLate
                                            ? lateAccent
                                            : (isPresent
                                                ? AppColors.success
                                                : (unmarkedOnSavedDate ? textSecondary : AppColors.danger)),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    onChanged: canEdit
                                        ? (val) {
                                            setState(() {
                                              _attendanceState[studentId] = val ?? false;
                                              if (val == false) _lateState[studentId] = false;
                                            });
                                          }
                                        : null,
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(right: 12),
                                  child: Opacity(
                                    opacity: canEdit ? 1.0 : 0.55,
                                    child: InkWell(
                                      onTap: canEdit
                                          ? () {
                                              setState(() {
                                                final nowLate = !isLate;
                                                _lateState[studentId] = nowLate;
                                                if (nowLate) _attendanceState[studentId] = true;
                                              });
                                            }
                                          : null,
                                      borderRadius: BorderRadius.circular(8),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                        decoration: BoxDecoration(
                                          color: isLate
                                              ? lateAccent.withValues(alpha: 0.16)
                                              : (isDark ? Colors.white10 : Colors.black12),
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(
                                            color: isLate ? lateAccent : Colors.transparent,
                                            width: 1,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.schedule_rounded, size: 12, color: isLate ? lateAccent : textSecondary),
                                            const SizedBox(width: 4),
                                            Text(
                                              'Late',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: isLate ? lateAccent : textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          if (attExists && _isEditingAttendance) ...[
                            OutlinedButton(
                              onPressed: _isSavingAttendance
                                  ? null
                                  : () {
                                      setState(() {
                                        _isEditingAttendance = false;
                                        _syncedDateKey = null;
                                      });
                                    },
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.w700)),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            child: ElevatedButton.icon(
                              icon: _isSavingAttendance
                                  ? SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: isDark ? AppColors.heroDarkCtaText : AppColors.heroLightCtaText,
                                      ),
                                    )
                                  : Icon(
                                      isLocked
                                          ? Icons.lock_rounded
                                          : (_isEditingAttendance
                                              ? Icons.save_rounded
                                              : Icons.check_circle_rounded),
                                      size: 18,
                                    ),
                              label: Text(
                                _isSavingAttendance
                                    ? 'Saving...'
                                    : (isLocked
                                        ? 'Attendance Saved ($_dateKey)'
                                        : (_isEditingAttendance
                                            ? 'Update Attendance'
                                            : 'Save Attendance Record')),
                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: isDark ? AppColors.heroDarkCta : AppColors.heroLightCta,
                                foregroundColor: isDark ? AppColors.heroDarkCtaText : AppColors.heroLightCtaText,
                                disabledBackgroundColor: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.12),
                                disabledForegroundColor: textSecondary,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              onPressed: (!canEdit || _isSavingAttendance) ? null : _saveAttendance,
                            ),
                          ),
                          if (isLocked) ...[
                            const SizedBox(width: 10),
                            OutlinedButton.icon(
                              onPressed: () => setState(() => _isEditingAttendance = true),
                              icon: const Icon(Icons.edit_rounded, size: 17),
                              label: const Text('Edit', style: TextStyle(fontWeight: FontWeight.w800)),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: lateAccent,
                                side: BorderSide(color: lateAccent),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }
}
