import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/coach_model.dart';

class CoachService {
  CoachService(this._firestore);

  final FirebaseFirestore _firestore;

  Stream<List<CoachModel>> getCoaches() {
    return _firestore
        .collection('coaches')
        .snapshots()
        .map((snap) => snap.docs.map((doc) => CoachModel.fromDoc(doc)).toList());
  }

  Stream<CoachModel> getCoach(String coachId) {
    return _firestore
        .collection('coaches')
        .doc(coachId)
        .snapshots()
        .map((doc) => CoachModel.fromDoc(doc));
  }

  Future<void> updateCoach(String coachId, Map<String, dynamic> data) async {
    data['updatedAt'] = FieldValue.serverTimestamp();
    await _firestore.collection('coaches').doc(coachId).update(data);
  }

  Future<List<CoachModel>> searchCoaches(String query) async {
    final snap = await _firestore.collection('coaches').get();
    final coaches = snap.docs.map((doc) => CoachModel.fromDoc(doc)).toList();
    if (query.isEmpty) return coaches;
    final lower = query.toLowerCase();
    return coaches.where((c) =>
      c.name.toLowerCase().contains(lower) ||
      (c.specialization?.toLowerCase().contains(lower) ?? false) ||
      (c.city?.toLowerCase().contains(lower) ?? false)
    ).toList();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> getAcademyCoaches(String academyId) {
    return _firestore
        .collection('coaches')
        .where('academyId', isEqualTo: academyId)
        .snapshots();
  }

  Future<void> bookSession(String coachId, String playerId, DateTime dateTime, String sport) async {
    final sessionId = _firestore.collection('sessions').doc().id;
    await _firestore.collection('sessions').doc(sessionId).set({
      'sessionId': sessionId,
      'coachId': coachId,
      'playerId': playerId,
      'sport': sport,
      'dateTime': Timestamp.fromDate(dateTime),
      'status': 'booked',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> createSession({
    required String coachId,
    required String title,
    required String sport,
    String? description,
    required DateTime dateTime,
    required int capacity,
    required String venue,
    required double price,
    required bool isOnline,
    String? playerId,
  }) async {
    final sessionId = _firestore.collection('sessions').doc().id;
    await _firestore.collection('sessions').doc(sessionId).set({
      'sessionId': sessionId,
      'coachId': coachId,
      'playerId': playerId ?? '',
      'title': title,
      'sport': sport,
      'description': description ?? '',
      'dateTime': Timestamp.fromDate(dateTime),
      'durationMinutes': 60,
      'capacity': capacity,
      'venue': venue,
      'price': price,
      'amount': price,
      'isOnline': isOnline,
      'status': 'scheduled',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> getCoachSessions(String coachId) {
    return _firestore
        .collection('sessions')
        .where('coachId', isEqualTo: coachId)
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> getPlayerSessions(String playerId) {
    return _firestore
        .collection('sessions')
        .where('playerId', isEqualTo: playerId)
        .snapshots();
  }

  static const Set<String> _cancelledStatuses = {
    'cancelled',
    'cancelled_by_coach',
    'cancelled_by_player',
    'rejected',
  };

  Future<Map<String, dynamic>> getCoachStats(String coachId) async {
    final sessionsSnap = await _firestore
        .collection('sessions')
        .where('coachId', isEqualTo: coachId)
        .get();
    final activeDocs = sessionsSnap.docs.where((d) {
      final status = (d.data()['status'] as String? ?? '').toLowerCase();
      return !_cancelledStatuses.contains(status);
    }).toList();

    final totalSessions = activeDocs.length;

    final completedSessions = activeDocs
        .where((d) => (d.data()['status'] as String?) == 'completed')
        .length;

    final uniqueStudents = activeDocs
        .map((d) => d.data()['playerId'] as String?)
        .where((id) => id != null && id.isNotEmpty && id != coachId)
        .toSet()
        .length;

    double totalEarnings = 0;
    for (final doc in activeDocs) {
      final d = doc.data();
      totalEarnings += ((d['amount'] ?? d['price']) as num?)?.toDouble() ?? 0;
    }

    return {
      'totalSessions': totalSessions,
      'completedSessions': completedSessions,
      'totalStudents': uniqueStudents,
      'totalEarnings': totalEarnings,
    };
  }

  Future<List<Map<String, dynamic>>> getCoachMilestones(String coachId) async {
    final snap = await _firestore
        .collection('coachMilestones')
        .where('coachId', isEqualTo: coachId)
        .get();
    final milestones = snap.docs.map((doc) {
      final d = doc.data();
      return {
        'id': doc.id,
        'label': d['label'] as String? ?? '',
        'done': d['done'] as bool? ?? false,
        'createdAt': (d['createdAt'] as Timestamp?)?.toDate(),
      };
    }).toList();
    milestones.sort((a, b) {
      final aTime = a['createdAt'] as DateTime? ?? DateTime(0);
      final bTime = b['createdAt'] as DateTime? ?? DateTime(0);
      return aTime.compareTo(bTime);
    });
    return milestones;
  }

  Future<void> addMilestone(String coachId, String label) async {
    await _firestore.collection('coachMilestones').add({
      'coachId': coachId,
      'label': label,
      'done': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> completeMilestone(String milestoneId) async {
    await _firestore.collection('coachMilestones').doc(milestoneId).update({
      'done': true,
      'completedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteMilestone(String milestoneId) async {
    await _firestore.collection('coachMilestones').doc(milestoneId).delete();
  }

  Future<Map<String, int>> getCoachMonthlyEarnings(String coachId) async {
    final now = DateTime.now();
    final startOfMonth = DateTime(now.year, now.month, 1);
    final snap = await _firestore
        .collection('sessions')
        .where('coachId', isEqualTo: coachId)
        .get();

    double monthlyEarnings = 0;
    int monthlySessions = 0;
    for (final doc in snap.docs) {
      final d = doc.data();
      final status = (d['status'] as String? ?? '').toLowerCase();
      if (_cancelledStatuses.contains(status)) continue;
      final dateTime = (d['dateTime'] as Timestamp?)?.toDate();
      if (dateTime != null && (dateTime.isAfter(startOfMonth) || dateTime.isAtSameMomentAs(startOfMonth))) {
        monthlyEarnings += ((d['amount'] ?? d['price']) as num?)?.toDouble() ?? 0;
        monthlySessions++;
      }
    }

    return {
      'monthlyEarnings': monthlyEarnings.toInt(),
      'monthlySessions': monthlySessions,
    };
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> getCoachMilestonesStream(String coachId) {
    return _firestore
        .collection('coachMilestones')
        .where('coachId', isEqualTo: coachId)
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> getPendingBookings(String coachId) {
    return _firestore
        .collection('sessions')
        .where('coachId', isEqualTo: coachId)
        .where('status', isEqualTo: 'booked')
        .snapshots();
  }

  Future<void> respondToBooking(String sessionId, String newStatus) async {
    final sessionDoc = await _firestore.collection('sessions').doc(sessionId).get();
    final updates = <String, dynamic>{
      'status': newStatus,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (newStatus == 'rejected') {
      updates['escrowStatus'] = 'refunded_to_player';
    }
    await _firestore.collection('sessions').doc(sessionId).update(updates);

    if (!sessionDoc.exists) return;
    final data = sessionDoc.data()!;
    final playerId = data['playerId'] as String?;
    final bookedBy = data['bookedBy'] as String?;
    final coachId = data['coachId'] as String?;
    final dateTime = (data['dateTime'] as Timestamp?)?.toDate();
    final recipientId = (bookedBy != null && bookedBy.isNotEmpty) ? bookedBy : playerId;

    if (newStatus == 'confirmed' && playerId != null && playerId.isNotEmpty && coachId != null) {
      try {
        await _firestore.collection('players').doc(playerId).set({
          'coachId': coachId,
          'coachIds': FieldValue.arrayUnion([coachId]),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } catch (_) {}
    }

    if (newStatus == 'rejected' && coachId != null && dateTime != null) {
      final y = dateTime.year.toString().padLeft(4, '0');
      final m = dateTime.month.toString().padLeft(2, '0');
      final d = dateTime.day.toString().padLeft(2, '0');
      final hh = dateTime.hour.toString().padLeft(2, '0');
      final mm = dateTime.minute.toString().padLeft(2, '0');
      final lockId = '${coachId}_$y$m${d}_$hh$mm';
      try {
        await _firestore.collection('session_slot_locks').doc(lockId).set({
          'isActive': false,
          'releasedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } catch (_) {}
    }

    if (recipientId != null && recipientId.isNotEmpty) {
      try {
        await _firestore.collection('notifications').add({
          'userId': recipientId,
          'title': newStatus == 'confirmed' ? 'Booking Confirmed!' : 'Booking Request Declined',
          'body': newStatus == 'confirmed'
              ? 'Your coach accepted the session request. Gate Pass & OTP are ready.'
              : 'Your session request was declined. Any held amount is refunded.',
          'type': 'booking',
          'refId': sessionId,
          'isRead': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } catch (_) {}
    }
  }

  Future<void> checkInSession(String sessionId) async {
    await _firestore.collection('sessions').doc(sessionId).update({
      'status': 'checked_in',
      'checkedInAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> checkOutSession(String sessionId) async {
    await _firestore.collection('sessions').doc(sessionId).update({
      'status': 'completed',
      'checkedOutAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> rescheduleSession(String sessionId, DateTime newDateTime) async {
    await _firestore.collection('sessions').doc(sessionId).update({
      'dateTime': Timestamp.fromDate(newDateTime),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<Map<String, dynamic>?> getSessionById(String sessionId) async {
    final doc = await _firestore.collection('sessions').doc(sessionId).get();
    if (!doc.exists) return null;
    return {...doc.data()!, 'sessionId': doc.id};
  }

  Future<void> assignCoachToAcademy(String coachId, String academyId) async {
    await _firestore.collection('coaches').doc(coachId).update({
      'academyId': academyId,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> removeCoachFromAcademy(String coachId) async {
    await _firestore.collection('coaches').doc(coachId).update({
      'academyId': FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
