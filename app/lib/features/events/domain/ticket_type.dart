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
