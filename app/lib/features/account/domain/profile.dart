import 'package:ticklo/features/events/domain/university.dart';

/// The logged-in person's profile (AUTH-04).
class Profile {
  Profile({
    required this.id,
    required this.email,
    required this.fullName,
    required this.phone,
    required this.university,
    required this.avatarUrl,
    required this.deletionRequestedAt,
    this.isAdmin = false,
  });

  final String id;
  final String? email;
  final String? fullName;
  final String? phone;
  final University? university;
  final String? avatarUrl;
  final DateTime? deletionRequestedAt;

  /// D-133: TickLO team member (opens the admin screens; every admin action is checked on the server).
  final bool isAdmin;

  String get displayName => fullName?.trim().isNotEmpty == true ? fullName!.trim() : (email ?? 'TickLO user');
  String get firstName => displayName.split(' ').first;

  /// Booking and gate volunteers need a phone and a university.
  bool get isComplete => (fullName?.trim().isNotEmpty ?? false) && (phone?.isNotEmpty ?? false);

  factory Profile.fromJson(Map<String, dynamic> json) {
    final uni = json['universities'];
    final deletion = json['deletion_requested_at'];
    return Profile(
      id: json['id'] as String,
      email: json['email'] as String?,
      fullName: json['full_name'] as String?,
      phone: json['phone'] as String?,
      university: uni is Map<String, dynamic> ? University.fromJson(uni) : null,
      avatarUrl: json['avatar_url'] as String?,
      deletionRequestedAt: deletion is String ? DateTime.parse(deletion) : null,
      isAdmin: json['is_admin'] == true,
    );
  }
}
