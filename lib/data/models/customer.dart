import 'package:equatable/equatable.dart';

import 'enums.dart';

class Customer extends Equatable {
  const Customer({
    required this.id,
    required this.fullName,
    this.phone,
    this.email,
    this.notes,
    this.reminderChannel = ReminderChannel.sms,
    this.language,
    this.createdAt,
  });

  final String id;
  final String fullName;
  final String? phone;
  final String? email;
  final String? notes;
  final ReminderChannel reminderChannel;

  /// Language for messages; null = the business default.
  final String? language;
  final DateTime? createdAt;

  factory Customer.fromJson(Map<String, dynamic> j) => Customer(
        id: j['id'] as String,
        fullName: j['full_name'] as String,
        phone: j['phone'] as String?,
        email: j['email'] as String?,
        notes: j['notes'] as String?,
        reminderChannel: enumFromDb(ReminderChannel.values, j['reminder_channel'] as String?, ReminderChannel.none),
        language: j['language'] as String?,
        createdAt: j['created_at'] == null ? null : DateTime.parse(j['created_at'] as String),
      );

  Map<String, dynamic> toJson() => {
        'full_name': fullName.trim(),
        'phone': phone,
        'email': (email?.trim().isEmpty ?? true) ? null : email!.trim().toLowerCase(),
        'notes': (notes?.trim().isEmpty ?? true) ? null : notes!.trim(),
        'reminder_channel': reminderChannel.db,
        'language': language,
      };

  @override
  List<Object?> get props => [id, fullName, phone, email, notes, reminderChannel, language];
}
