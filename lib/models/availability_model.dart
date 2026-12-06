import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/utils/date_parser.dart';

class AvailabilityModel {
  const AvailabilityModel({
    required this.availabilityId,
    required this.coachId,
    required this.date,
    required this.timeSlots,
    this.isRecurring = false,
    this.recurringDays,
    this.createdAt,
  });

  final String availabilityId;
  final String coachId;
  final DateTime date;
  final List<String> timeSlots;
  final bool isRecurring;
  final List<int>? recurringDays;
  final DateTime? createdAt;

  factory AvailabilityModel.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    return AvailabilityModel(
      availabilityId: doc.id,
      coachId: data['coachId'] as String? ?? '',
      date: parseTimestamp(data['date']) ?? DateTime.now(),
      timeSlots: (data['timeSlots'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      isRecurring: data['isRecurring'] as bool? ?? false,
      recurringDays: (data['recurringDays'] as List<dynamic>?)?.map((e) => (e as num).toInt()).toList(),
      createdAt: parseTimestamp(data['createdAt']),
    );
  }

  Map<String, dynamic> toMap() => {
    'coachId': coachId,
    'date': Timestamp.fromDate(date),
    'timeSlots': timeSlots,
    'isRecurring': isRecurring,
    'recurringDays': recurringDays,
    'createdAt': FieldValue.serverTimestamp(),
  };
}
