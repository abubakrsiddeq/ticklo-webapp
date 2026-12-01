/// A booking step that did not work, with a message for the student and,
/// when the server pointed at fields, an error per field.
class BookingFailure implements Exception {
  const BookingFailure(this.message, {this.fieldErrors = const {}, this.websiteOutdated = false});

  final String message;
  final Map<String, String> fieldErrors;

  /// The website does not have the app routes yet (D-105): book there instead.
  final bool websiteOutdated;

  @override
  String toString() => message;
}
