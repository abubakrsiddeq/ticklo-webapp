/// Every screen's path in one place. Screens navigate with these, never
/// with a typed string, so a path changes in one spot only.
abstract final class AppRoutes {
  // Bottom tabs
  static const events = '/';
  static const tickets = '/tickets';
  static const societiesTab = '/societies';
  static const account = '/account';

  // Full screen pages (shown above the tabs)
  static const eventDetailsPattern = '/events/:id';
  static String eventDetails(String eventId) => '/events/$eventId';

  // Festival session page (D-070)
  static const sessionPattern = '/events/:id/session/:sessionId';
  static String session(String eventId, String sessionId) => '/events/$eventId/session/$sessionId';

  // Explore (D-111)
  static const search = '/search';
  static const societyPattern = '/society/:id';
  static String society(String idOrSlug) => '/society/$idOrSlug';

  static const ticketPattern = '/ticket/:id';
  static String ticket(String ticketId) => '/ticket/$ticketId';

  // Booking (D-105)
  static const bookPattern = '/book/:eventId';
  static String book(String eventId, {String? ticketTypeId}) =>
      '/book/$eventId${ticketTypeId == null ? '' : '?ticket=$ticketTypeId'}';

  // Festivals and competitions (D-111)
  static const schedulePattern = '/events/:id/schedule';
  static String schedule(String eventId) => '/events/$eventId/schedule';
  static const competitionPattern = '/events/:id/competition/:sessionId';
  static String competition(String eventId, String sessionId) => '/events/$eventId/competition/$sessionId';
  static const changeTeamPattern = '/team/:id/edit';
  static String changeTeam(String registrationId) => '/team/$registrationId/edit';
  static const registerTeamPattern = '/events/:id/register/:sessionId';
  static String registerTeam(String eventId, String sessionId) => '/events/$eventId/register/$sessionId';
  static const orderPattern = '/order/:orderId';
  static String order(String orderId, {bool existing = false}) => '/order/$orderId${existing ? '?existing=1' : ''}';
  static const uploadProofPattern = '/order/:orderId/upload';
  static String uploadProof(String orderId) => '/order/$orderId/upload';
  static const orderDecisionsPattern = '/order/:orderId/decisions';
  static String orderDecisions(String orderId) => '/order/$orderId/decisions';
  static const reportProblemPattern = '/order/:orderId/report';
  static String reportProblem(String orderId) => '/order/$orderId/report';

  // Event day: gate scanner (D-104)
  static const eventDay = '/event-day';
  static const scanDoorsPattern = '/event-day/:eventId';
  static String scanDoors(String eventId, {bool pick = false}) => '/event-day/$eventId${pick ? '?pick=1' : ''}';
  static const scannerPattern = '/scan/:eventId';

  /// First-time guide for a job ('gate' or 'desk').
  static const jobGuidePattern = '/event-day/guide/:job/:eventId';
  static String jobGuide(String job, String eventId) => '/event-day/guide/$job/$eventId';

  // Desk: sell paper tickets (D-111)
  static const deskPattern = '/desk/:eventId';
  static String desk(String eventId) => '/desk/$eventId';
  static const mySalesPattern = '/desk/:eventId/sales';
  static String mySales(String eventId) => '/desk/$eventId/sales';

  // Session managers (D-111)
  static const mySessions = '/manage';
  static const manageSessionPattern = '/manage/:sessionId';
  static String manageSession(String sessionId) => '/manage/$sessionId';

  /// [sessionId] null = main gate.
  static String scanner(String eventId, {String? sessionId}) =>
      '/scan/$eventId${sessionId == null ? '' : '?session=$sessionId'}';

  // Account (D-111)
  static const editProfile = '/account/profile';
  static const myHistory = '/account/history';
  static const societyTeams = '/account/teams';
  static const settings = '/account/settings';
  static const accountAccess = '/account/access';

  // Ambassador (D-111)
  static const myAmbassador = '/ambassador';
  static const promotePattern = '/ambassador/:eventId';
  static String promote(String eventId) => '/ambassador/$eventId';
  static const leaderboardPattern = '/ambassador/:eventId/leaderboard';
  static String leaderboard(String eventId) => '/ambassador/$eventId/leaderboard';
  static const shareKitPattern = '/ambassador/:eventId/share';
  static String shareKit(String eventId) => '/ambassador/$eventId/share';

  // Organize: society organizers (D-133). Paths follow the website's /org/... so
  // the page an action sends the website to can be opened in the app too.
  static const organize = '/organize';
  static const registerSociety = '/org/new';
  static const invitations = '/org/invitations';

  /// A team invite link from the email, the website's path (D-143).
  static const invitePattern = '/invite/:token';
  static String invite(String token) => '/invite/$token';
  static const orgHomePattern = '/org/:society';
  static String orgHome(String society) => '/org/$society';

  /// Society pages: team, accounts, profile, history (the website's paths).
  static const orgPagePattern = '/org/:society/:page';
  static const societyPages = {'team', 'payment-accounts', 'settings', 'history'};
  static String orgPage(String society, String page) => '/org/$society/$page';
  static const newEventPattern = '/org/:society/events/new';
  static String newEvent(String society) => '/org/$society/events/new';
  static const orgEventPattern = '/org/:society/events/:event';

  /// An event's page; [page] e.g. `payments`, `attendees/<ticket id>`.
  static String orgEvent(String society, String event, [String? page]) =>
      '/org/$society/events/$event${page == null ? '' : '/$page'}';
  static const orgEventPagePattern = '/org/:society/events/:event/:page';
  static const orgEventItemPattern = '/org/:society/events/:event/:page/:item';
  static const orgEventSubPattern = '/org/:society/events/:event/:page/:item/:sub';

  /// The app page for a website path an action redirected to, or a link (D-133).
  /// The website's `edit` page holds the tickets; `guide` is the overview.
  static String? fromWebPath(String? webPath) {
    if (webPath == null) return null;
    final uri = Uri.tryParse(webPath);
    if (uri == null || !uri.path.startsWith('/org/')) return null;
    final parts = uri.pathSegments.where((x) => x.isNotEmpty).toList();
    if (parts.length >= 4 && parts[2] == 'events') {
      final page = switch (parts.length > 4 ? parts[4] : null) {
        null || 'guide' => null,
        'edit' => 'tickets',
        final p => p,
      };
      final item = page != null && parts.length > 5 ? '/${parts[5]}' : '';
      return orgEvent(parts[1], parts[3], page == null ? null : '$page$item');
    }
    if (parts.length >= 3 && societyPages.contains(parts[2])) return orgPage(parts[1], parts[2]);
    if (parts.length >= 2) return orgHome(parts[1]);
    return organize;
  }

  // Notifications inbox (D-142)
  static const notifications = '/notifications';

  // TickLO admin (D-133)
  static const admin = '/admin';
  static const adminPagePattern = '/admin/:page';
  static String adminPage(String page) => '/admin/$page';
  static const adminItemPattern = '/admin/:page/:id';
  static String adminItem(String page, String id) => '/admin/$page/$id';

  static const login = '/login';
  static const signup = '/signup';

  /// Log in, then return to [next] (a path inside the app).
  static String loginNext(String? next) => next == null ? login : '$login?next=${Uri.encodeQueryComponent(next)}';
  static String signupNext(String? next) => next == null ? signup : '$signup?next=${Uri.encodeQueryComponent(next)}';

  // Auth (D-111)
  static const intro = '/intro';
  static const forgotPassword = '/forgot-password';
  static const checkEmailPattern = '/check-email';
  static String checkEmail(String email) => '/check-email?email=${Uri.encodeQueryComponent(email)}';
  static const completeProfilePattern = '/complete-profile';
  static String completeProfile(String? next) =>
      next == null ? completeProfilePattern : '$completeProfilePattern?next=${Uri.encodeQueryComponent(next)}';

  /// Only paths inside the app are followed after login (no open redirects).
  static String? safeNext(String? next) => next != null && next.startsWith('/') && !next.startsWith('//') ? next : null;
}
