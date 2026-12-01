import 'package:ticklo/features/events/domain/university.dart';

/// The society (organization) that runs an event.
class Society {
  Society({required this.id, required this.slug, required this.name, this.logoUrl, this.university});

  final String id;
  final String slug;
  final String name;
  final String? logoUrl;
  final University? university;

  factory Society.fromJson(Map<String, dynamic> json) => Society(
    id: json['id'] as String,
    slug: json['slug'] as String,
    name: json['name'] as String,
    logoUrl: json['logo_url'] as String?,
    university: json['universities'] == null ? null : University.fromJson(json['universities'] as Map<String, dynamic>),
  );
}
