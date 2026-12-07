// FES-15, D-081, D-087: festival sessions and competitions as the organizer
// sets them up (web/lib/sessions.ts). The website checks everything again.

/// Kinds of session (SESSION_KINDS).
const sessionKinds = <(String, String)>[
  ('workshop', 'Workshop'),
  ('competition', 'Competition'),
  ('concert', 'Concert / night'),
  ('talk', 'Talk / panel'),
  ('other', 'Other'),
];

String sessionKindLabel(String kind) =>
    sessionKinds.firstWhere((k) => k.$1 == kind, orElse: () => (kind, 'Session')).$2;

/// "What kind of night?" (NIGHT_STYLES).
const nightStyles = <(String, String)>[
  ('qawwali', 'Qawwali / Sufi night'),
  ('mushaira', 'Mushaira / Poetry'),
  ('concert', 'Concert / live music'),
  ('dj-night', 'DJ night / party'),
  ('gala', 'Gala / Dinner'),
  ('theatre', 'Theatre / Comedy'),
  ('graduation', 'Convocation / Farewell'),
];

/// "What kind of event?" (OTHER_STYLES).
const otherStyles = <(String, String)>[
  ('sports', 'Sports / match'),
  ('exhibition', 'Exhibition / Expo'),
  ('trip', 'Trip / Tour'),
  ('auto-show', 'Auto show'),
  ('festival', 'Mela / Fun fair'),
  ('theatre', 'Theatre / Comedy'),
  ('gala', 'Gala / Dinner'),
  ('general', 'Something else'),
];

/// The style choices of a session kind (none for workshops, competitions and talks).
List<(String, String)> stylesForKind(String kind) => switch (kind) {
  'concert' => nightStyles,
  'other' => otherStyles,
  _ => const [],
};

const teamSizeLimit = 20;

/// Team size problems (parseTeamSize), or none.
Map<String, String> teamSizeErrors({required bool team, required String min, required String max}) {
  if (!team) return const {};
  final e = <String, String>{};
  final lo = RegExp(r'^\d{1,2}$').hasMatch(min.trim()) ? int.parse(min.trim()) : null;
  final hi = RegExp(r'^\d{1,2}$').hasMatch(max.trim()) ? int.parse(max.trim()) : null;
  if (lo == null || lo < 1 || lo > teamSizeLimit) e['team_min'] = 'A number from 1 to $teamSizeLimit';
  if (hi == null || hi < 2 || hi > teamSizeLimit) e['team_max'] = 'A number from 2 to $teamSizeLimit';
  if (e.isEmpty && lo! > hi!) e['team_max'] = 'Must be at least the minimum';
  return e;
}

/// A new session's pass access by kind: nights, talks and other sessions are in passes.
bool defaultPassAccess(String kind) => kind == 'concert' || kind == 'talk' || kind == 'other';

/// D-070: listed on the Events page by default.
bool defaultListed(String kind) => const ['competition', 'workshop', 'concert'].contains(kind);
