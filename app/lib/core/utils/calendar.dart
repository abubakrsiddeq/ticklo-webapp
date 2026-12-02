/// EVT-08 "Add to calendar": a Google Calendar link (same as web/lib/calendar.ts).
Uri googleCalendarUrl({
  required String name,
  required DateTime startsAt,
  required DateTime endsAt,
  required String venue,
  required String url,
  String? details,
}) {
  String d(DateTime t) => '${t.toUtc().toIso8601String().replaceAll(RegExp(r'[-:]'), '').split('.').first}Z';
  final about = details == null || details.isEmpty
      ? ''
      : '${details.length > 500 ? details.substring(0, 500) : details}\n\n';
  return Uri.https('calendar.google.com', '/calendar/render', {
    'action': 'TEMPLATE',
    'text': name,
    'dates': '${d(startsAt)}/${d(endsAt)}',
    'location': venue,
    'details': '${about}Tickets: $url',
    'ctz': 'Asia/Karachi',
  });
}
