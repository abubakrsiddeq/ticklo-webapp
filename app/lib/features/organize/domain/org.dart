/// A society I run (owner or member), with what the organizer screens need.
class Org {
  const Org({
    required this.id,
    required this.slug,
    required this.name,
    required this.status,
    required this.role,
    this.logoUrl,
    this.about,
    this.reviewNote,
    this.suspendedReason,
    this.universityId,
    this.universityName,
    this.socialLinks = const {},
    this.createdAt,
  });

  final String id;
  final String slug;
  final String name;

  /// pending, approved, rejected or suspended (org_status).
  final String status;

  /// owner or member. TickLO admins act as owner (D-084).
  final String role;
  final String? logoUrl;
  final String? about;

  /// Why TickLO sent the registration back.
  final String? reviewNote;
  final String? suspendedReason;
  final String? universityId;
  final String? universityName;
  final Map<String, String> socialLinks;
  final DateTime? createdAt;

  bool get isOwner => role == 'owner';
  bool get isApproved => status == 'approved';
  bool get isPending => status == 'pending';
  bool get isRejected => status == 'rejected';
  bool get isSuspended => status == 'suspended';

  String get roleLabel => switch (role) {
    'owner' => 'Owner',
    'member' => 'Member',
    _ => 'Gate volunteer',
  };

  static const select =
      'id, slug, name, status, logo_url, about, review_note, suspended_reason, university_id, social_links, created_at, '
      'universities ( name, short_name, city )';

  factory Org.fromRow(Map<String, dynamic> row, {required String role}) {
    final uni = row['universities'];
    final links = row['social_links'];
    String? uniName;
    if (uni is Map<String, dynamic>) {
      final short = uni['short_name'] as String?;
      final city = uni['city'] as String?;
      final base = short?.isNotEmpty == true ? short! : uni['name'] as String;
      uniName = city?.isNotEmpty == true ? '$base ($city)' : base;
    }
    return Org(
      id: row['id'] as String,
      slug: row['slug'] as String,
      name: row['name'] as String,
      status: row['status'] as String,
      role: role,
      logoUrl: row['logo_url'] as String?,
      about: row['about'] as String?,
      reviewNote: row['review_note'] as String?,
      suspendedReason: row['suspended_reason'] as String?,
      universityId: row['university_id'] as String?,
      universityName: uniName,
      socialLinks: links is Map ? {for (final e in links.entries) '${e.key}': '${e.value}'} : const {},
      createdAt: row['created_at'] is String ? DateTime.parse(row['created_at'] as String) : null,
    );
  }
}
