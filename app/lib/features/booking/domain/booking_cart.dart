import 'package:ticklo/features/booking/domain/booking_event.dart';
import 'package:ticklo/features/booking/domain/booking_ticket_type.dart';
import 'package:ticklo/features/booking/domain/form_field_def.dart';
import 'package:ticklo/features/booking/domain/ticket_form.dart';

/// One ticket in the cart that may need its holder's details.
class TicketSlot {
  const TicketSlot({required this.key, required this.type, required this.number});

  /// `<ticket type id>:<index>`
  final String key;
  final BookingTicketType type;

  /// 1-based position in the whole order (Ticket 1, Ticket 2…).
  final int number;
}

/// What the student picked: quantities and the details for each ticket.
/// Immutable; every change returns a new cart. Prices shown here are a
/// preview: Postgres computes the real total (discounts included).
class BookingCart {
  const BookingCart({required this.event, this.quantities = const {}, this.holders = const {}});

  final BookingEvent event;
  final Map<String, int> quantities;

  /// Answers per slot key: built-in details and the organizer's questions together.
  final Map<String, Answers> holders;

  int get totalQuantity => quantities.values.fold(0, (a, b) => a + b);

  int quantityOf(String typeId) => quantities[typeId] ?? 0;

  /// Raises or lowers one ticket type, within what is left and the per-order limit.
  BookingCart change(BookingTicketType t, int delta) {
    final current = quantityOf(t.id);
    final othersTotal = totalQuantity - current;
    final max = [t.remaining, event.maxPerOrder - othersTotal].reduce((a, b) => a < b ? a : b);
    final next = (current + delta).clamp(0, max < 0 ? 0 : max);
    return BookingCart(event: event, quantities: {...quantities, t.id: next}, holders: holders);
  }

  BookingCart setAnswer(String slotKey, String fieldId, Object? value) {
    final answers = <String, Object>{...holders[slotKey] ?? const {}};
    if (value == null) {
      answers.remove(fieldId);
    } else {
      answers[fieldId] = value;
    }
    return BookingCart(event: event, quantities: quantities, holders: {...holders, slotKey: answers});
  }

  int totalPaisa(DateTime now) => event.ticketTypes.fold(0, (sum, t) => sum + quantityOf(t.id) * t.priceNow(now));

  bool get needsStudentCard => event.ticketTypes.any((t) => t.requiresStudentCard && quantityOf(t.id) > 0);

  List<FormFieldDef> get builtinFields => builtinFieldsOf(event.fields);
  List<FormFieldDef> get customFields => customFieldsOf(event.fields);

  /// Whether each ticket asks for details at all.
  bool get asksDetails => builtinFields.isNotEmpty || customFields.isNotEmpty;

  List<TicketSlot> get slots {
    final out = <TicketSlot>[];
    for (final t in event.ticketTypes) {
      for (var i = 0; i < quantityOf(t.id); i++) {
        out.add(TicketSlot(key: '${t.id}:$i', type: t, number: out.length + 1));
      }
    }
    return out;
  }

  /// Field errors keyed `<slot key>:<field id>`. Empty when everything is fine.
  Map<String, String> validate() {
    if (!asksDetails) return const {};
    final errs = <String, String>{};
    for (final s in slots) {
      final answers = holders[s.key] ?? const {};
      for (final e in checkAnswers([...builtinFields, ...customFields], answers).entries) {
        errs['${s.key}:${e.key}'] = e.value;
      }
    }
    return errs;
  }

  /// `items` for create_order.
  List<Map<String, Object>> get items => [
    for (final t in event.ticketTypes)
      if (quantityOf(t.id) > 0) {'ticket_type_id': t.id, 'quantity': quantityOf(t.id)},
  ];

  /// `attendees` for create_order (D-064 / D-069), or null when the form asks nothing.
  /// Built-in details go on the ticket, the organizer's questions under "event".
  List<Map<String, Object>>? get attendees {
    if (!asksDetails) return null;
    final customs = customFields;
    return [
      for (final s in slots)
        {
          'ticket_type_id': s.type.id,
          ...answersPayload(builtinFields, holders[s.key] ?? const {}),
          'answers': customs.isEmpty
              ? <String, Object>{}
              : {'event': answersPayload(customs, holders[s.key] ?? const {})},
        },
    ];
  }
}
