import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/features/events/domain/event_ticket_type.dart';

// D-091 share box and D-086 event day messages, the same as web/lib/share.ts
// and web/lib/event-day.ts.

/// What a shared page offers right now (ShareOffer).
enum OfferKind { paid, free, soldOut, register, soon, info }

class ShareOffer {
  const ShareOffer(this.kind, {this.fromPaisa = 0, this.single = false});
  final OfferKind kind;
  final int fromPaisa;

  /// One price only ("Tickets Rs 500" rather than "Tickets from Rs 500").
  final bool single;

  /// The chip shown above the message.
  String get label => switch (kind) {
    OfferKind.paid => single ? formatPkr(fromPaisa) : 'From ${formatPkr(fromPaisa)}',
    OfferKind.free => 'Free',
    OfferKind.soldOut => 'Sold out',
    OfferKind.register => 'Registration open',
    OfferKind.soon => 'Not started',
    OfferKind.info => 'Details',
  };
}

typedef OfferTicket = ({int pricePaisa, int remaining, TicketSale sale});

/// The offer of a set of tickets (shareOffer).
ShareOffer shareOffer(List<OfferTicket> types) {
  final onSale = types.where((t) => t.sale == TicketSale.on && t.remaining > 0).toList();
  if (onSale.isNotEmpty) {
    final prices = onSale.map((t) => t.pricePaisa).toList();
    final from = prices.reduce((a, b) => a < b ? a : b);
    if (from == 0 && prices.every((p) => p == 0)) return const ShareOffer(OfferKind.free);
    if (from == 0) {
      final paid = prices.where((p) => p > 0).reduce((a, b) => a < b ? a : b);
      return ShareOffer(OfferKind.paid, fromPaisa: paid);
    }
    return ShareOffer(OfferKind.paid, fromPaisa: from, single: prices.every((p) => p == from));
  }
  final selling = types.where((t) => t.sale != TicketSale.ended).toList();
  if (selling.isNotEmpty && selling.every((t) => t.remaining <= 0)) return const ShareOffer(OfferKind.soldOut);
  if (types.any((t) => t.sale == TicketSale.notStarted && t.remaining > 0)) return const ShareOffer(OfferKind.soon);
  return const ShareOffer(OfferKind.info);
}

/// "Fri, 12 Dec 2026 · 6:30 PM", or "Fri, 12 Dec 2026 to Sun, 14 Dec 2026" (shareWhen).
String shareWhen(DateTime start, DateTime end) {
  final a = formatDate(start);
  final b = formatDate(end);
  return a == b ? '$a · ${formatTime(start)}' : '$a to $b';
}

/// The message that goes with the link (shareText). `bold` wraps the title in
/// stars, which WhatsApp shows in bold.
String shareText({
  required String title,
  required String byline,
  required String when,
  required String? venue,
  required String url,
  required ShareOffer offer,
  bool bold = false,
}) {
  final (detail, call) = switch (offer.kind) {
    OfferKind.paid => (
      '💳 ${offer.single ? 'Tickets' : 'Tickets from'} ${formatPkr(offer.fromPaisa)}',
      "Tickets are live on TickLO. Grab yours before they're gone 👇",
    ),
    OfferKind.free => ('🆓 Free entry, ticket required', 'Register on TickLO to save your spot 👇'),
    OfferKind.soldOut => (null, 'Tickets are sold out. Join the waitlist on TickLO 👇'),
    OfferKind.register => ('🏆 Registration is open', 'Sign up on TickLO before the spots fill up 👇'),
    OfferKind.soon => (null, 'Tickets go on sale soon. See the details on TickLO 👇'),
    OfferKind.info => (null, 'See all the details on TickLO 👇'),
  };
  return [
    '🎟️ ${bold ? '*$title*' : title}',
    byline,
    '',
    '📅 $when',
    if (venue != null && venue.isNotEmpty) '📍 $venue',
    ?detail,
    '',
    call,
    url,
  ].join('\n');
}

String facebookShareUrl(String url) => 'https://www.facebook.com/sharer/sharer.php?u=${Uri.encodeComponent(url)}';
String linkedinShareUrl(String url) =>
    'https://www.linkedin.com/sharing/share-offsite/?url=${Uri.encodeComponent(url)}';

/// The ready Roman Urdu message for a gate volunteer or a desk seller (eventDayWhatsAppLink).
String eventDayMessage({required bool gate, required String eventName, required String url}) => gate
    ? 'Assalam o Alaikum! $eventName par aap GATE par hain (logon ko andar bhejna). Ye link kholein aur TickLO par login karein: $url\n\n'
          '1. "Start entry scanning" dabayein\n2. Ticket ka QR camera ke samne rakhein\n3. Hara = andar jane dein, Laal = rok dein aur wajah parhein'
    : 'Assalam o Alaikum! $eventName par aap DESK par hain (paper tickets bechna). Ye link kholein aur TickLO par login karein: $url\n\n'
          '1. Payment chunein: Cash / JazzCash / EasyPaisa\n2. Paper ticket ka QR scan karein, "Sold" dabayein\n3. Ticket de dein, banda gate se andar jayega';
