import 'package:cloud_firestore/cloud_firestore.dart';
import '../features/schedule/data/session_qr_service.dart';
import '../models/contract_model.dart';
import 'contract_service.dart';

class BookingResult {
  final String sessionId;
  final String? contractId;

  const BookingResult({required this.sessionId, this.contractId});
}

class BookingService {
  BookingService(this._firestore);

  final FirebaseFirestore _firestore;

  static const Set<String> _closedStatuses = {
    'completed',
    'cancelled',
    'cancelled_by_coach',
    'cancelled_by_player',
    'rejected',
  };

  static String slotLockId(String coachId, DateTime dateTime) {
    final y = dateTime.year.toString().padLeft(4, '0');
    final m = dateTime.month.toString().padLeft(2, '0');
    final d = dateTime.day.toString().padLeft(2, '0');
    final hh = dateTime.hour.toString().padLeft(2, '0');
    final mm = dateTime.minute.toString().padLeft(2, '0');
    return '${coachId}_$y$m${d}_$hh$mm';
  }

  Future<BookingResult> createBooking({
    required String coachId,
    required String playerId,
    required DateTime dateTime,
    required String sport,
    required double amount,
    String? bookedBy,
    String? notes,
    String? couponCode,
    double? discountAmount,
  }) async {
    if (coachId.isEmpty ||
        playerId.isEmpty ||
        sport.trim().isEmpty ||
        !dateTime.isAfter(DateTime.now()) ||
        !amount.isFinite ||
        amount < 0) {
      throw ArgumentError('A valid coach, player, sport, future time and price are required.');
    }

    // 1. Check for overlapping non-cancelled sessions on this coach's calendar
    final dayStart = DateTime(dateTime.year, dateTime.month, dateTime.day);
    final dayEnd = dayStart.add(const Duration(days: 1));
    final existingSnap = await _firestore
        .collection('sessions')
        .where('coachId', isEqualTo: coachId)
        .get();

    final requestedEnd = dateTime.add(const Duration(minutes: 60));
    for (final doc in existingSnap.docs) {
      final data = doc.data();
      final status = (data['status'] as String? ?? '').toLowerCase();
      if (_closedStatuses.contains(status)) continue;
      final existingStart = (data['dateTime'] as Timestamp?)?.toDate();
      if (existingStart == null) continue;
      if (existingStart.isBefore(dayStart) || !existingStart.isBefore(dayEnd)) continue;
      final durMins = (data['durationMinutes'] as num?)?.toInt() ?? 60;
      final existingEnd = existingStart.add(Duration(minutes: durMins));
      if (dateTime.isBefore(existingEnd) && requestedEnd.isAfter(existingStart)) {
        throw StateError('This time slot is already booked. Please choose another time.');
      }
    }

    final sessionId = _firestore.collection('sessions').doc().id;
    final sessionRef = _firestore.collection('sessions').doc(sessionId);
    final lockRef = _firestore.collection('session_slot_locks').doc(slotLockId(coachId, dateTime));
    final discount = (discountAmount != null && discountAmount > 0) ? discountAmount : 0.0;
    final platformFee = amount * 0.10;
    final totalPayable = (amount + platformFee - discount).clamp(0.0, double.infinity);
    final checkInOtp = SessionQrService.getQuickPin(sessionId);
    final effectiveBookedBy = bookedBy ?? playerId;

    // 2. Atomically claim the slot lock & create the session document
    await _firestore.runTransaction((tx) async {
      final lockSnap = await tx.get(lockRef);
      if (lockSnap.exists && (lockSnap.data()?['isActive'] as bool? ?? true)) {
        throw StateError('This time slot was just booked by another athlete. Please pick another slot.');
      }

      tx.set(lockRef, {
        'sessionId': sessionId,
        'coachId': coachId,
        'playerId': playerId,
        'bookedBy': effectiveBookedBy,
        'dateTime': Timestamp.fromDate(dateTime),
        'isActive': true,
        'createdAt': FieldValue.serverTimestamp(),
      });

      tx.set(sessionRef, {
        'sessionId': sessionId,
        'coachId': coachId,
        'playerId': playerId,
        'bookedBy': effectiveBookedBy,
        'sport': sport,
        'dateTime': Timestamp.fromDate(dateTime),
        'durationMinutes': 60,
        'amount': amount,
        'price': amount,
        'platformFee': platformFee,
        'totalPayable': totalPayable,
        'status': 'booked',
        'escrowStatus': 'held_in_escrow',
        'checkInOtp': checkInOtp,
        'notes': notes ?? '',
        'couponCode': ?couponCode,
        if (discount > 0) 'discountAmount': discount,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });

    // Notify coach of the new booking request
    try {
      await _firestore.collection('notifications').add({
        'userId': coachId,
        'title': 'New Session Request',
        'body': 'A new $sport session request was placed and awaits your confirmation.',
        'type': 'booking',
        'refId': sessionId,
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}

    String? contractId;
    try {
      final contract = ContractService.draftContract(
        partyAId: coachId,
        partyBId: effectiveBookedBy,
        partyARole: 'coach',
        partyBRole: bookedBy != null && bookedBy != playerId ? 'parent' : 'player',
        type: ContractType.coaching,
        amount: amount,
        discountAmount: discount,
        terms: 'Coaching session for $sport on ${dateTime.toIso8601String()}',
      );
      final contractService = ContractService(_firestore);
      await contractService.createContract(contract);
      await sessionRef.update({
        'contractId': contract.contractId,
      });
      contractId = contract.contractId;
    } catch (_) {}

    return BookingResult(sessionId: sessionId, contractId: contractId);
  }

  /// Cancels a session from the coach's side.
  /// Player is 100% refunded instantly from platform escrow.
  /// Unless it is bad weather or force majeure, the coach incurs a cancellation penalty
  /// added to their [penaltyBalance] to be deducted from their next session payout.
  Future<Map<String, dynamic>> cancelBookingByCoach({
    required String sessionId,
    required String coachId,
    required String reason,
    bool isWeatherOrForceMajeure = false,
  }) async {
    final sessionRef = _firestore.collection('sessions').doc(sessionId);
    final sessionSnap = await sessionRef.get();
    if (!sessionSnap.exists) {
      throw Exception('Session $sessionId not found');
    }
    final sessionData = sessionSnap.data()!;
    final currentStatus = (sessionData['status'] as String? ?? '').toLowerCase();
    if (_closedStatuses.contains(currentStatus)) {
      throw StateError('Cannot cancel a session that is already $currentStatus.');
    }

    final amount = ((sessionData['amount'] ?? sessionData['price']) as num?)?.toDouble() ?? 0.0;
    final playerId = sessionData['playerId'] as String? ?? '';
    final recipientId = (sessionData['bookedBy'] as String?)?.isNotEmpty == true
        ? sessionData['bookedBy'] as String
        : playerId;
    final sessionDate = (sessionData['dateTime'] as Timestamp?)?.toDate();

    // Penalty: 20% of session amount, min ₹150 when session amount >= ₹150, max ₹500
    final double penalty = (isWeatherOrForceMajeure || amount <= 0)
        ? 0.0
        : (amount < 150.0 ? amount * 0.20 : (amount * 0.20).clamp(150.0, 500.0));

    final batch = _firestore.batch();
    batch.update(sessionRef, {
      'status': 'cancelled_by_coach',
      'escrowStatus': 'refunded_to_player',
      'cancellationReason': reason,
      'isWeatherOrForceMajeure': isWeatherOrForceMajeure,
      'penaltyApplied': penalty,
      'refundedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    if (sessionDate != null && coachId.isNotEmpty) {
      final lockRef = _firestore.collection('session_slot_locks').doc(slotLockId(coachId, sessionDate));
      batch.set(lockRef, {'isActive': false, 'releasedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
    }

    if (penalty > 0 && coachId.isNotEmpty) {
      final coachRef = _firestore.collection('coaches').doc(coachId);
      batch.update(coachRef, {
        'penaltyBalance': FieldValue.increment(penalty),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    // Record notification for the booking owner
    if (recipientId.isNotEmpty) {
      final notifRef = _firestore.collection('notifications').doc();
      batch.set(notifRef, {
        'notificationId': notifRef.id,
        'userId': recipientId,
        'title': 'Session Cancelled • 100% Refund Issued',
        'body': isWeatherOrForceMajeure
            ? 'Your coach reported weather/unfit ground. 100% refund of ₹${amount.toInt()} has been processed to your payment method.'
            : 'Coach was unable to take your session. 100% refund of ₹${amount.toInt()} has been returned to your original payment method.',
        'type': 'refund',
        'refId': sessionId,
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }

    await batch.commit();

    return {
      'success': true,
      'refundAmount': amount,
      'penaltyChargedToCoach': penalty,
    };
  }

  /// Cancels a session from the player/parent's side with asymmetric fair windows:
  /// >= 6 hours before session: 100% refund to player
  /// 2-6 hours before session: 80% refund to player, 20% partial compensation to coach
  /// > 0 and <= 2 hours before session: 50% refund to player, 50% released to coach
  /// <= 0 hours (past start time): 0% refund (no-show / forfeited)
  Future<Map<String, dynamic>> cancelBookingByPlayer({
    required String sessionId,
    required String playerId,
    required String reason,
  }) async {
    final sessionRef = _firestore.collection('sessions').doc(sessionId);
    final sessionSnap = await sessionRef.get();
    if (!sessionSnap.exists) {
      throw Exception('Session $sessionId not found');
    }
    final sessionData = sessionSnap.data()!;
    final currentStatus = (sessionData['status'] as String? ?? '').toLowerCase();
    if (_closedStatuses.contains(currentStatus)) {
      throw StateError('Cannot cancel a session that is already $currentStatus.');
    }

    final sessionPlayerId = sessionData['playerId'] as String? ?? '';
    final sessionBookedBy = sessionData['bookedBy'] as String? ?? '';
    if (playerId != sessionPlayerId && playerId != sessionBookedBy) {
      throw StateError('Only the athlete or parent who booked can cancel this session.');
    }

    final coachId = sessionData['coachId'] as String? ?? '';
    final amount = ((sessionData['amount'] ?? sessionData['price']) as num?)?.toDouble() ?? 0.0;
    final dateTime = (sessionData['dateTime'] as Timestamp).toDate();
    final hoursRemaining = dateTime.difference(DateTime.now()).inMinutes / 60.0;

    double refundPercentage;
    if (hoursRemaining >= 6.0) {
      refundPercentage = 1.0; // 100%
    } else if (hoursRemaining > 2.0) {
      refundPercentage = 0.80; // 80%
    } else if (hoursRemaining > 0.0) {
      refundPercentage = 0.50; // 50%
    } else {
      refundPercentage = 0.0; // Past start time
    }

    final refundAmount = amount * refundPercentage;
    final coachShare = amount - refundAmount;

    final batch = _firestore.batch();
    batch.update(sessionRef, {
      'status': 'cancelled_by_player',
      'escrowStatus': coachShare > 0 ? 'partially_released' : 'refunded_to_player',
      'cancellationReason': reason,
      'refundAmount': refundAmount,
      'coachCompensation': coachShare,
      'refundedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    if (coachId.isNotEmpty) {
      final lockRef = _firestore.collection('session_slot_locks').doc(slotLockId(coachId, dateTime));
      batch.set(lockRef, {'isActive': false, 'releasedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));

      final notifRef = _firestore.collection('notifications').doc();
      batch.set(notifRef, {
        'notificationId': notifRef.id,
        'userId': coachId,
        'title': 'Session Cancelled by Athlete',
        'body': coachShare > 0
            ? 'Session cancelled within late window. ₹${coachShare.toInt()} compensation released.'
            : 'Session cancelled with advance notice.',
        'type': 'booking',
        'refId': sessionId,
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }

    await batch.commit();

    return {
      'success': true,
      'refundAmount': refundAmount,
      'coachCompensation': coachShare,
      'hoursBeforeSession': hoursRemaining,
    };
  }

  /// Freezes session escrow payout due to unplayable weather/rainout and grants a 14-day reschedule token.
  Future<void> reportWeatherInterruption({
    required String sessionId,
    required String reportedBy,
    required String details,
  }) async {
    final sessionRef = _firestore.collection('sessions').doc(sessionId);
    final snap = await sessionRef.get();
    if (!snap.exists) throw Exception('Session $sessionId not found');
    final status = (snap.data()?['status'] as String? ?? '').toLowerCase();
    if (_closedStatuses.contains(status)) {
      throw StateError('Cannot mark weather delay on a closed session.');
    }
    await sessionRef.update({
      'status': 'weather_delayed',
      'escrowStatus': 'frozen_pending_reschedule',
      'weatherReportedBy': reportedBy,
      'weatherDetails': details,
      'reschedulePassValidUntil': Timestamp.fromDate(DateTime.now().add(const Duration(days: 14))),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Requests a verified substitute coach when the primary coach has sudden emergency or illness.
  Future<void> requestSubstituteCoach({
    required String sessionId,
    required String currentCoachId,
    required String substituteCoachId,
    required String substituteCoachName,
    required String reason,
  }) async {
    final sessionRef = _firestore.collection('sessions').doc(sessionId);
    final snap = await sessionRef.get();
    if (!snap.exists) throw Exception('Session $sessionId not found');
    final status = (snap.data()?['status'] as String? ?? '').toLowerCase();
    if (_closedStatuses.contains(status)) {
      throw StateError('Cannot assign substitute to a closed session.');
    }
    await sessionRef.update({
      'status': 'substitute_requested',
      'originalCoachId': currentCoachId,
      'substituteCoachId': substituteCoachId,
      'substituteCoachName': substituteCoachName,
      'substituteReason': reason,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Player responds to substitute request: either accepts new coach or claims instant 100% refund.
  Future<void> respondToSubstitute({
    required String sessionId,
    required bool accept,
  }) async {
    final sessionRef = _firestore.collection('sessions').doc(sessionId);
    final sessionSnap = await sessionRef.get();
    if (!sessionSnap.exists) return;
    final sessionData = sessionSnap.data()!;

    if (accept) {
      final subId = sessionData['substituteCoachId'] as String?;
      await sessionRef.update({
        'coachId': subId ?? sessionData['coachId'],
        'status': 'confirmed',
        'isSubstituteAccepted': true,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } else {
      await cancelBookingByCoach(
        sessionId: sessionId,
        coachId: sessionData['coachId'] as String? ?? '',
        reason: 'Athlete declined substitute coach proposal',
        isWeatherOrForceMajeure: true,
      );
    }
  }

  /// Automated pro-rata refund for multi-session packages when coach relocates or abandons.
  Future<Map<String, dynamic>> claimPackageProRataRefund({
    required String packageId,
    required String playerId,
    required String reason,
  }) async {
    final pkgRef = _firestore.collection('coaching_packages').doc(packageId);
    final pkgSnap = await pkgRef.get();
    if (!pkgSnap.exists) {
      throw Exception('Package $packageId not found');
    }
    final data = pkgSnap.data()!;
    final currentState = data['escrowState'] as String? ?? '';
    if (currentState == 'refunded' || currentState == 'completed') {
      throw StateError('Package is already $currentState.');
    }
    final totalSessions = (data['totalSessions'] as num?)?.toInt() ?? 0;
    if (totalSessions <= 0) {
      throw StateError('Invalid package session count.');
    }
    final completedSessions = (data['completedSessions'] as num?)?.toInt() ?? 0;
    final totalAmount = (data['totalAmount'] as num?)?.toDouble() ?? 0.0;
    final platformFeeRate = (data['platformFeeRate'] as num?)?.toDouble() ?? 0.10;
    final netCoachAmount = totalAmount * (1.0 - platformFeeRate);

    final remainingSessions = (totalSessions - completedSessions).clamp(0, totalSessions);
    final coachEarned = (completedSessions / totalSessions) * netCoachAmount;
    final refundAmount = (remainingSessions / totalSessions) * netCoachAmount;

    await pkgRef.update({
      'escrowState': 'refunded',
      'refundAmount': refundAmount,
      'coachEarned': coachEarned,
      'refundReason': reason,
      'refundedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    return {
      'success': true,
      'totalSessions': totalSessions,
      'completedSessions': completedSessions,
      'refundAmount': refundAmount,
      'coachEarned': coachEarned,
    };
  }

  Future<Map<String, dynamic>> getBookingSummary({
    required String coachId,
    required String playerId,
    required DateTime dateTime,
    required String sport,
    required double amount,
  }) async {
    final platformFee = amount * 0.10;
    final totalAmount = amount + platformFee;

    return {
      'coachId': coachId,
      'playerId': playerId,
      'sport': sport,
      'dateTime': dateTime,
      'amount': amount,
      'platformFee': platformFee,
      'totalAmount': totalAmount,
    };
  }
}
