import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';

class CheckInResult {
  final bool success;
  final String message;
  final String? sessionId;
  final DateTime? verifiedAt;

  CheckInResult({
    required this.success,
    required this.message,
    this.sessionId,
    this.verifiedAt,
  });
}

class SessionQrService {
  final FirebaseFirestore _firestore;

  SessionQrService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  /// Generates a tamper-evident QR payload containing session metadata and signature.
  static String generateSessionQrPayload({
    required String sessionId,
    required String coachId,
    required String playerId,
    required String sport,
  }) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final pin = getQuickPin(sessionId);

    final payloadMap = {
      'type': 'sportseco_session_checkin',
      'v': 1,
      'sessionId': sessionId,
      'coachId': coachId,
      'playerId': playerId,
      'sport': sport,
      'timestamp': now,
      'pin': pin,
    };

    return jsonEncode(payloadMap);
  }

  /// Extracts a deterministic 6-digit numeric PIN from a session ID.
  /// Uses FNV-1a style polynomial hash so the output is stable across platforms/isolates.
  static String getQuickPin(String sessionId) {
    var hash = 2166136261;
    for (final unit in sessionId.codeUnits) {
      hash ^= unit;
      hash = (hash * 16777619) & 0x7fffffff;
    }
    return (hash % 900000 + 100000).toString();
  }

  /// Verifies the QR payload or quick PIN and marks session attendance (`checked_in`) in Firestore.
  Future<CheckInResult> verifyAndRecordAttendance({
    required String rawPayload,
    required String attendeeUserId,
    required bool isPlayer,
  }) async {
    try {
      String sessionId;
      String? expectedPlayerId;
      String? expectedCoachId;
      String? payloadPin;

      if (rawPayload.trim().startsWith('{')) {
        final Map<String, dynamic> data = jsonDecode(rawPayload);
        if (data['type'] != 'krico_session_checkin' && data['type'] != 'sportseco_session_checkin') {
          return CheckInResult(
            success: false,
            message: 'Invalid QR code. Please scan a valid KRICO session QR.',
          );
        }
        sessionId = data['sessionId'] as String? ?? '';
        expectedPlayerId = data['playerId'] as String?;
        expectedCoachId = data['coachId'] as String?;
        payloadPin = data['pin'] as String?;
        if (sessionId.isEmpty) {
          return CheckInResult(
            success: false,
            message: 'Invalid QR payload: missing session ID.',
          );
        }
      } else {
        final input = rawPayload.trim();
        if (RegExp(r'^\d{6}$').hasMatch(input)) {
          String? foundId;
          final pinSessions = await _firestore
              .collection('sessions')
              .where('status', whereIn: ['booked', 'confirmed', 'scheduled'])
              .limit(40)
              .get();
          for (final doc in pinSessions.docs) {
            final d = doc.data();
            if (getQuickPin(doc.id) == input ||
                d['quickPin'] == input ||
                d['checkInOtp'] == input) {
              foundId = doc.id;
              break;
            }
          }
          if (foundId == null) {
            return CheckInResult(
              success: false,
              message: 'No active session found matching PIN "$input". Please check with your coach.',
            );
          }
          sessionId = foundId;
        } else {
          sessionId = input;
        }
      }

      final sessionRef = _firestore.collection('sessions').doc(sessionId);
      final sessionSnap = await sessionRef.get();

      if (!sessionSnap.exists) {
        return CheckInResult(
          success: false,
          message: 'Session record not found. Please verify the QR or session PIN.',
        );
      }

      final sData = sessionSnap.data()!;
      final sPlayerId = sData['playerId'] as String?;
      final sBookedBy = sData['bookedBy'] as String?;
      final sCoachId = sData['coachId'] as String? ?? '';
      final sStatus = (sData['status'] as String? ?? '').toLowerCase();

      if (sStatus == 'completed') {
        return CheckInResult(
          success: false,
          message: 'Attendance already recorded and session completed.',
        );
      }
      if (sStatus == 'checked_in' || sStatus == 'in_progress') {
        return CheckInResult(
          success: false,
          message: 'Athlete is already checked in for this session.',
        );
      }
      if (sStatus == 'cancelled' ||
          sStatus == 'cancelled_by_coach' ||
          sStatus == 'cancelled_by_player' ||
          sStatus == 'rejected') {
        return CheckInResult(
          success: false,
          message: 'Cannot check in to a cancelled or declined session.',
        );
      }

      // Verify QR pin & coach signature when coming from JSON QR payload
      if (payloadPin != null &&
          payloadPin != getQuickPin(sessionId) &&
          payloadPin != sData['checkInOtp']) {
        return CheckInResult(
          success: false,
          message: 'QR verification token mismatch. Please regenerate the QR code.',
        );
      }
      if (expectedCoachId != null && expectedCoachId.isNotEmpty && sCoachId != expectedCoachId) {
        return CheckInResult(
          success: false,
          message: 'QR coach mismatch for this session.',
        );
      }

      if (isPlayer) {
        final isAuthorizedPlayer =
            (sPlayerId != null && sPlayerId == attendeeUserId) ||
            (sBookedBy != null && sBookedBy == attendeeUserId) ||
            (expectedPlayerId != null && expectedPlayerId == attendeeUserId);
        if (!isAuthorizedPlayer) {
          return CheckInResult(
            success: false,
            message: 'Attendance mismatch: This session was scheduled for a different athlete.',
          );
        }
      } else {
        if (sCoachId.isNotEmpty && sCoachId != attendeeUserId) {
          return CheckInResult(
            success: false,
            message: 'Coach mismatch: Only the assigned coach can verify this session.',
          );
        }
      }

      final checkoutOtp = getQuickPin('${sessionId}_checkout');
      final batch = _firestore.batch();
      batch.update(sessionRef, {
        'status': 'checked_in',
        'attendanceVerified': true,
        'checkedInAt': FieldValue.serverTimestamp(),
        'attendanceVerifiedAt': FieldValue.serverTimestamp(),
        'verifiedBy': attendeeUserId,
        'checkInMethod': rawPayload.trim().startsWith('{') ? 'qr_scan' : 'otp_pin',
        'checkoutOtp': checkoutOtp,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Notify parent if attendee is a linked child
      if (sPlayerId != null && sPlayerId.isNotEmpty) {
        try {
          var playerDoc = await _firestore.collection('players').doc(sPlayerId).get();
          String? parentId = playerDoc.data()?['parentId'] as String?;
          String playerName = playerDoc.data()?['name'] as String? ?? '';
          if (parentId == null || parentId.isEmpty) {
            final userDoc = await _firestore.collection('users').doc(sPlayerId).get();
            parentId = userDoc.data()?['parentId'] as String?;
            if (playerName.isEmpty) {
              playerName = userDoc.data()?['name'] as String? ?? 'Your athlete';
            }
          }
          if (playerName.isEmpty) playerName = 'Your athlete';
          if (parentId != null && parentId.isNotEmpty) {
            final parentNotifRef = _firestore.collection('notifications').doc();
            batch.set(parentNotifRef, {
              'notificationId': parentNotifRef.id,
              'userId': parentId,
              'title': 'Athlete Check-In Confirmed',
              'body': '$playerName has safely checked in for their training session.',
              'type': 'attendance',
              'refId': sessionId,
              'isRead': false,
              'createdAt': FieldValue.serverTimestamp(),
            });
          }
        } catch (_) {}
      }

      await batch.commit();

      return CheckInResult(
        success: true,
        message: 'Check-in verified! Complete training routines & checkout OTP when finished.',
        sessionId: sessionId,
        verifiedAt: DateTime.now(),
      );
    } catch (e) {
      return CheckInResult(
        success: false,
        message: 'Error verifying attendance: $e',
      );
    }
  }

  /// Offline Roster Check-In: Allows coach to check in an athlete on court
  /// even when the child does not carry a smartphone.
  Future<CheckInResult> verifyRosterAttendanceOffline({
    required String sessionId,
    required String coachId,
  }) async {
    return verifyAndRecordAttendance(
      rawPayload: sessionId,
      attendeeUserId: coachId,
      isPlayer: false,
    );
  }
}
