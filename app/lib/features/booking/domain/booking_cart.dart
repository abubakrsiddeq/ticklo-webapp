import 'package:ticklo/features/booking/domain/booking_event.dart';
import 'package:ticklo/features/booking/domain/booking_session.dart';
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

/// The organizer's own questions one ticket answers for one form: "event"
/// (single events) or a festival session's id.
class SlotForm {
  const SlotForm({required this.key, required this.name, required this.fields});
  final String key;
  final String name;
  final List<FormFieldDef> fields;
}

/// What the student picked: quantities and the details for each ticket.
/// Immutable; every change returns a new cart. Prices shown here are a
/// preview: Postgres computes the real total (discounts included).
class BookingCart {
  const BookingCart({
    required this.event,
    this.quantities = const {},
    this.holders = const {},
    this.formAnswers = const {},
  });

  final BookingEvent event;
  final Map<String, int> quantities;

  /// Per slot key: built-in details, and for single events the organizer's questions.
  final Map<String, Answers> holders;

  /// Festival session questions per `<slot key>|<session id>`.
  final Map<String, Answers> formAnswers;

  int get totalQuantity => quantities.values.fold(0, (a, b) => a + b);

  int quantityOf(String typeId) => quantities[typeId] ?? 0;

  BookingCart _copy({Map<String, int>? quantities, Map<String, Answers>? holders, Map<String, Answers>? formAnswers}) =>
      BookingCart(
        event: event,
        quantities: quantities ?? this.quantities,
        holders: holders ?? this.holders,
        formAnswers: formAnswers ?? this.formAnswers,
      );

  /// Raises or lowers one ticket type, within what is left and the per-order limit.
  BookingCart change(BookingTicketType t, int delta) {
    final current = quantityOf(t.id);
    final othersTotal = totalQuantity - current;
    final max = [t.remaining, event.maxPerOrder - othersTotal].reduce((a, b) => a < b ? a : b);
    final next = (current + delta).clamp(0, max < 0 ? 0 : max);
    return _copy(quantities: {...quantities, t.id: next});
  }

  static Answers _set(Answers? base, String fieldId, Object? value) {
    final answers = <String, Object>{...base ?? const {}};
    if (value == null) {
      answers.remove(fieldId);
    } else {
      answers[fieldId] = value;
    }
    return answers;
  }

  /// Built-in details (and single-event questions) of one ticket.
  BookingCart setAnswer(String slotKey, String fieldId, Object? value) =>
      _copy(holders: {...holders, slotKey: _set(holders[slotKey], fieldId, value)});

  /// An answer for one form of one ticket.
  BookingCart setFormAnswer(String slotKey, String formKey, String fieldId, Object? value) {
    if (formKey == 'event') return setAnswer(slotKey, fieldId, value);
    final key = '$slotKey|$formKey';
    return _copy(formAnswers: {...formAnswers, key: _set(formAnswers[key], fieldId, value)});
  }

  Answers answersFor(String slotKey, String formKey) =>
      formKey == 'event' ? (holders[slotKey] ?? const {}) : (formAnswers['$slotKey|$formKey'] ?? const {});

  int totalPaisa(DateTime now) => event.ticketTypes.fold(0, (sum, t) => sum + quantityOf(t.id) * t.priceNow(now));

  bool get needsStudentCard => event.ticketTypes.any((t) => t.requiresStudentCard && quantityOf(t.id) > 0);

  /// Built-in details each ticket of this type asks (strictest across its sessions).
  List<FormFieldDef> builtinsFor(BookingTicketType t) {
    if (event.sessions.isEmpty) return builtinFieldsOf(event.fields);
    return mergeBuiltins([for (final s in event.sessionsOf(t)) s.fields]);
  }

  /// The organizer's own questions each ticket of this type answers (passes: none).
  List<SlotForm> formsFor(BookingTicketType t) {
    if (event.sessions.isEmpty) {
      final customs = customFieldsOf(event.fields);
      return customs.isEmpty ? const [] : [SlotForm(key: 'event', name: 'Ticket', fields: customs)];
    }
    if (t.allSessions) return const [];
    return [
      for (final s in event.sessionsOf(t))
        if (customFieldsOf(s.fields).isNotEmpty) SlotForm(key: s.id, name: s.name, fields: customFieldsOf(s.fields)),
    ];
  }

  bool _asks(BookingTicketType t) => builtinsFor(t).isNotEmpty || formsFor(t).isNotEmpty;

  /// Whether the tickets picked ask for any details at all.
  bool get asksDetails => event.ticketTypes.any((t) => quantityOf(t.id) > 0 && _asks(t));

  // Kept for screens that show single-event forms.
  List<FormFieldDef> get builtinFields => builtinFieldsOf(event.fields);
  List<FormFieldDef> get customFields => customFieldsOf(event.fields);

  List<TicketSlot> get slots {
    final out = <TicketSlot>[];
    for (final t in event.ticketTypes) {
      for (var i = 0; i < quantityOf(t.id); i++) {
        out.add(TicketSlot(key: '${t.id}:$i', type: t, number: out.length + 1));
      }
    }
    return out;
  }

  /// FES-04: sessions picked by name (not passes) that run at the same time.
  List<(BookingSession, BookingSession)> get clashes {
    final chosen = <String, BookingSession>{};
    for (final t in event.ticketTypes) {
      if (quantityOf(t.id) == 0 || t.allSessions) continue;
      for (final s in event.sessionsOf(t)) {
        chosen[s.id] = s;
      }
    }
    final list = chosen.values.toList()..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    return [
      for (var i = 0; i < list.length; i++)
        for (var j = i + 1; j < list.length; j++)
          if (list[i].overlaps(list[j])) (list[i], list[j]),
    ];
  }

  /// Field errors keyed `<slot key>:<field id>` (built-ins and single-event
  /// questions) or `<slot key>:<session id>:<field id>`. Empty when fine.
  Map<String, String> validate() {
    if (!asksDetails) return const {};
    final errs = <String, String>{};
    for (final s in slots) {
      for (final e in checkAnswers(builtinsFor(s.type), holders[s.key] ?? const {}).entries) {
        errs['${s.key}:${e.key}'] = e.value;
      }
      for (final f in formsFor(s.type)) {
        for (final e in checkAnswers(f.fields, answersFor(s.key, f.key)).entries) {
          errs[f.key == 'event' ? '${s.key}:${e.key}' : '${s.key}:${f.key}:${e.key}'] = e.value;
        }
      }
    }
    return errs;
  }

  /// `items` for create_order.
  List<Map<String, Object>> get items => [
    for (final t in event.ticketTypes)
      if (quantityOf(t.id) > 0) {'ticket_type_id': t.id, 'quantity': quantityOf(t.id)},
  ];

  /// `attendees` for create_order (D-064 / D-069), or null when nothing is asked.
  /// Built-in details go on the ticket, questions under "event" or the session id.
  List<Map<String, Object>>? get attendees {
    if (!asksDetails) return null;
    return [
      for (final s in slots)
        {
          'ticket_type_id': s.type.id,
          ...answersPayload(builtinsFor(s.type), holders[s.key] ?? const {}),
          'answers': {for (final f in formsFor(s.type)) f.key: answersPayload(f.fields, answersFor(s.key, f.key))},
        },
    ];
  }
}
