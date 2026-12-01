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

  static const login = '/login';
  static const signup = '/signup';
}
