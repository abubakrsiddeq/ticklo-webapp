/// A university, shown on event cards by its short name (e.g. "NUST").
class University {
  University({required this.id, required this.name, this.shortName, this.city});

  final String id;
  final String name;
  final String? shortName;
  final String? city;

  String get label => shortName?.isNotEmpty == true ? shortName! : name;

  /// "LUMS (Lahore)": short name (or name) with the city, as the design shows it.
  String get labelWithCity => city?.isNotEmpty == true ? '$label ($city)' : label;

  factory University.fromJson(Map<String, dynamic> json) => University(
    id: json['id'] as String,
    name: json['name'] as String,
    shortName: json['short_name'] as String?,
    city: json['city'] as String?,
  );
}
