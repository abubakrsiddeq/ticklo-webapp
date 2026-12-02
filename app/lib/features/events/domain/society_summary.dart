import 'package:ticklo/features/events/domain/event_summary.dart';
import 'package:ticklo/features/events/domain/university.dart';

/// A society in the directory (D-046).
class SocietySummary {
  SocietySummary({
    required this.id,
    required this.slug,
    required this.name,
    required this.logoUrl,
    required this.about,
    required this.university,
    required this.upcomingCount,
  });

  final String id;
  final String slug;
  final String name;
  final String? logoUrl;
  final String? about;
  final University? university;
  final int upcomingCount;

  factory SocietySummary.fromJson(Map<String, dynamic> json) {
    final uni = json['universities'];
    final upcoming = json['upcoming'];
    return SocietySummary(
      id: json['id'] as String,
      slug: json['slug'] as String,
      name: json['name'] as String,
      logoUrl: json['logo_url'] as String?,
      about: json['about'] as String?,
      university: uni is Map<String, dynamic> ? University.fromJson(uni) : null,
      upcomingCount: upcoming is List ? upcoming.length : 0,
    );
  }
}

/// EVT-07 society page: profile, links, upcoming and past public events.
class SocietyPage {
  SocietyPage({required this.society, required this.links, required this.upcoming, required this.past});

  final SocietySummary society;

  /// Label and address, e.g. ("Instagram", "https://instagram.com/…").
  final List<(String, String)> links;
  final List<EventSummary> upcoming;
  final List<EventSummary> past;
}
