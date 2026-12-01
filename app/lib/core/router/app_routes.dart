/// Every screen's path in one place. Screens navigate with these, never
/// with a typed string, so a path changes in one spot only.
abstract final class AppRoutes {
  // Bottom tabs
  static const events = '/';
  static const tickets = '/tickets';
  static const account = '/account';

  // Full screen pages (shown above the tabs)
  static const eventDetailsPattern = '/events/:id';
  static String eventDetails(String eventId) => '/events/$eventId';

  static const ticketPattern = '/ticket/:id';
  static String ticket(String ticketId) => '/ticket/$ticketId';

  // Booking (D-105)
  static const bookPattern = '/book/:eventId';
  static String book(String eventId) => '/book/$eventId';
  static const orderPattern = '/order/:orderId';
  static String order(String orderId, {bool existing = false}) => '/order/$orderId${existing ? '?existing=1' : ''}';

  // Event day: gate scanner (D-104)
  static const eventDay = '/event-day';
  static const scanDoorsPattern = '/event-day/:eventId';
  static String scanDoors(String eventId, {bool pick = false}) => '/event-day/$eventId${pick ? '?pick=1' : ''}';
  static const scannerPattern = '/scan/:eventId';

  /// [sessionId] null = main gate.
  static String scanner(String eventId, {String? sessionId}) =>
      '/scan/$eventId${sessionId == null ? '' : '?session=$sessionId'}';

  static const login = '/login';
  static const signup = '/signup';
}
