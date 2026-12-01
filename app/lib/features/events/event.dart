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
  final List<int> prices;

  bool get isCancelled => status == 'cancelled';

  /// Path of the event page on the website: `/e/<society>/<event>`
  String get webPath => '/e/${society.slug}/$slug';

  factory EventSummary.fromJson(Map<String, dynamic> json) {
    final types = (json['ticket_types'] as List? ?? const []).cast<Map<String, dynamic>>();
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
      prices: types.map((t) => (t['price_paisa'] as num).toInt()).toList(),
    );
  }
}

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
        university: json['universities'] == null
            ? null
            : University.fromJson(json['universities'] as Map<String, dynamic>),
      );
}

class University {
  University({required this.id, required this.name, this.shortName, this.city});

  final String id;
  final String name;
  final String? shortName;
  final String? city;

  String get label => shortName?.isNotEmpty == true ? shortName! : name;

  factory University.fromJson(Map<String, dynamic> json) => University(
        id: json['id'] as String,
        name: json['name'] as String,
        shortName: json['short_name'] as String?,
        city: json['city'] as String?,
      );
}

/// A ticket type on the event page, with how many are left.
class TicketType {
  TicketType({
    required this.id,
    required this.name,
    required this.description,
    required this.pricePaisa,
    required this.remaining,
  });

  final String id;
  final String name;
  final String? description;
  final int pricePaisa;
  final int remaining;

  bool get soldOut => remaining <= 0;
}

class EventDetails {
  EventDetails({required this.event, required this.description, required this.ticketTypes});

  final EventSummary event;
  final String? description;
  final List<TicketType> ticketTypes;
}
