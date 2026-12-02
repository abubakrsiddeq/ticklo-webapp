import 'package:ticklo/features/events/domain/society.dart';

/// An event as the public lists show it (same columns as EVENT_CARD_SELECT
/// in web/lib/queries/public.ts).
class EventSummary {
  EventSummary({
    required this.id,
    required this.slug,
    required this.name,
    required this.posterUrl,
    required this.venue,
    required this.startsAt,
    required this.endsAt,
    required this.status,
    required this.format,
    required this.society,
    required this.prices,
    this.hasEarlyBird = false,
  });

  final String id;
  final String slug;
  final String name;
  final String? posterUrl;
  final String? venue;
  final DateTime startsAt;
  final DateTime endsAt;
  final String status;
  final String? format;
  final Society society;

  /// Price of each ticket type right now (early-bird price while it runs).
  final List<int> prices;

  /// A ticket type is selling at its early-bird price right now.
  final bool hasEarlyBird;

  bool get isFestival => format == 'festival';
  bool get isCompetition => format == 'competition';

  bool get isCancelled => status == 'cancelled';

  /// Path of the event page on the website: `/e/<society>/<event>`
  String get webPath => '/e/${society.slug}/$slug';

  factory EventSummary.fromJson(Map<String, dynamic> json, {DateTime? now}) {
    final types = (json['ticket_types'] as List? ?? const []).cast<Map<String, dynamic>>();
    final at = now ?? DateTime.now().toUtc();
    bool early(Map<String, dynamic> t) {
      final until = t['early_until'];
      return t['early_price_paisa'] != null && until is String && DateTime.parse(until).isAfter(at);
    }

    return EventSummary(
      id: json['id'] as String,
      slug: json['slug'] as String,
      name: json['name'] as String,
      posterUrl: json['poster_url'] as String?,
      venue: json['venue'] as String?,
      startsAt: DateTime.parse(json['starts_at'] as String),
      endsAt: DateTime.parse(json['ends_at'] as String),
      status: json['status'] as String,
      format: json['format'] as String?,
      society: Society.fromJson(json['organizations'] as Map<String, dynamic>),
      prices: types.map((t) => ((early(t) ? t['early_price_paisa'] : t['price_paisa']) as num).toInt()).toList(),
      hasEarlyBird: types.any(early),
    );
  }
}
