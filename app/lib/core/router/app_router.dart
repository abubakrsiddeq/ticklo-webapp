import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/router/app_shell.dart';
import 'package:ticklo/core/settings/app_prefs.dart';
import 'package:ticklo/features/account/presentation/screens/account_access_screen.dart';
import 'package:ticklo/features/account/presentation/screens/account_screen.dart';
import 'package:ticklo/features/account/presentation/screens/complete_profile_screen.dart';
import 'package:ticklo/features/account/presentation/screens/edit_profile_screen.dart';
import 'package:ticklo/features/account/presentation/screens/my_history_screen.dart';
import 'package:ticklo/features/account/presentation/screens/settings_screen.dart';
import 'package:ticklo/features/account/presentation/screens/society_teams_screen.dart';
import 'package:ticklo/features/admin/presentation/screens/admin_home_screen.dart';
import 'package:ticklo/features/admin/presentation/screens/admin_page.dart';
import 'package:ticklo/features/ambassador/presentation/screens/leaderboard_screen.dart';
import 'package:ticklo/features/ambassador/presentation/screens/my_ambassador_screen.dart';
import 'package:ticklo/features/ambassador/presentation/screens/promote_screen.dart';
import 'package:ticklo/features/ambassador/presentation/screens/share_kit_screen.dart';
import 'package:ticklo/features/auth/presentation/screens/check_email_screen.dart';
import 'package:ticklo/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:ticklo/features/auth/presentation/screens/intro_screen.dart';
import 'package:ticklo/features/auth/presentation/screens/login_screen.dart';
import 'package:ticklo/features/auth/presentation/screens/signup_screen.dart';
import 'package:ticklo/features/booking/presentation/screens/book_screen.dart';
import 'package:ticklo/features/booking/presentation/screens/change_team_screen.dart';
import 'package:ticklo/features/booking/presentation/screens/order_decisions_screen.dart';
import 'package:ticklo/features/booking/presentation/screens/order_screen.dart';
import 'package:ticklo/features/booking/presentation/screens/register_team_screen.dart';
import 'package:ticklo/features/booking/presentation/screens/report_problem_screen.dart';
import 'package:ticklo/features/booking/presentation/screens/upload_proof_screen.dart';
import 'package:ticklo/features/desk/presentation/screens/desk_screen.dart';
import 'package:ticklo/features/desk/presentation/screens/my_sales_screen.dart';
import 'package:ticklo/features/events/presentation/screens/competition_screen.dart';
import 'package:ticklo/features/events/presentation/screens/event_details_screen.dart';
import 'package:ticklo/features/events/presentation/screens/explore_screen.dart';
import 'package:ticklo/features/events/presentation/screens/schedule_screen.dart';
import 'package:ticklo/features/events/presentation/screens/search_screen.dart';
import 'package:ticklo/features/events/presentation/screens/session_screen.dart';
import 'package:ticklo/features/events/presentation/screens/societies_screen.dart';
import 'package:ticklo/features/events/presentation/screens/society_screen.dart';
import 'package:ticklo/features/manage/presentation/screens/manage_session_screen.dart';
import 'package:ticklo/features/manage/presentation/screens/my_sessions_screen.dart';
import 'package:ticklo/features/notifications/presentation/notifications_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/event_hub_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/invitations_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/invite_link_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/new_event_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/org_event_page.dart';
import 'package:ticklo/features/organize/presentation/screens/org_home_view.dart';
import 'package:ticklo/features/organize/presentation/screens/org_society_page.dart';
import 'package:ticklo/features/organize/presentation/screens/organize_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/register_society_screen.dart';
import 'package:ticklo/features/scanner/presentation/screens/door_picker_screen.dart';
import 'package:ticklo/features/scanner/presentation/screens/event_day_screen.dart';
import 'package:ticklo/features/scanner/presentation/screens/job_guide_screen.dart';
import 'package:ticklo/features/scanner/presentation/screens/scanner_screen.dart';
import 'package:ticklo/features/tickets/presentation/screens/my_tickets_screen.dart';
import 'package:ticklo/features/tickets/presentation/screens/ticket_screen.dart';

/// Debug builds only: open the app on this path (screenshots, design checks).
const _debugStart = String.fromEnvironment('TICKLO_START');

final routerProvider = Provider<GoRouter>((ref) {
  final prefs = ref.watch(appPrefsProvider);
  return GoRouter(
    initialLocation: kDebugMode && _debugStart.isNotEmpty ? _debugStart : AppRoutes.events,
    // First launch shows the intro once (links opened from outside skip it).
    redirect: (context, state) =>
        !prefs.introSeen && _debugStart.isEmpty && state.matchedLocation == AppRoutes.events ? AppRoutes.intro : null,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: AppRoutes.events, builder: (_, _) => const ExploreScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: AppRoutes.tickets, builder: (_, _) => const MyTicketsScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: AppRoutes.societiesTab, builder: (_, _) => const SocietiesScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: AppRoutes.organize, builder: (_, _) => const OrganizeScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: AppRoutes.account, builder: (_, _) => const AccountScreen())],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.eventDetailsPattern,
        builder: (_, state) => EventDetailsScreen(eventId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: AppRoutes.ticketPattern,
        builder: (_, state) => TicketScreen(ticketId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: AppRoutes.bookPattern,
        builder: (_, state) =>
            BookScreen(eventId: state.pathParameters['eventId']!, preselect: state.uri.queryParameters['ticket']),
      ),
      GoRoute(
        path: AppRoutes.orderPattern,
        builder: (_, state) => OrderScreen(
          orderId: state.pathParameters['orderId']!,
          existing: state.uri.queryParameters['existing'] == '1',
        ),
      ),
      GoRoute(
        path: AppRoutes.registerTeamPattern,
        builder: (_, state) =>
            RegisterTeamScreen(eventId: state.pathParameters['id']!, sessionId: state.pathParameters['sessionId']!),
      ),
      GoRoute(
        path: AppRoutes.changeTeamPattern,
        builder: (_, state) => ChangeTeamScreen(registrationId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: AppRoutes.uploadProofPattern,
        builder: (_, state) => UploadProofScreen(orderId: state.pathParameters['orderId']!),
      ),
      GoRoute(
        path: AppRoutes.orderDecisionsPattern,
        builder: (_, state) => OrderDecisionsScreen(orderId: state.pathParameters['orderId']!),
      ),
      GoRoute(
        path: AppRoutes.reportProblemPattern,
        builder: (_, state) => ReportProblemScreen(orderId: state.pathParameters['orderId']!),
      ),
      GoRoute(
        path: AppRoutes.jobGuidePattern,
        builder: (_, state) =>
            JobGuideScreen(job: state.pathParameters['job']!, eventId: state.pathParameters['eventId']!),
      ),
      GoRoute(
        path: AppRoutes.deskPattern,
        builder: (_, state) => DeskScreen(eventId: state.pathParameters['eventId']!),
      ),
      GoRoute(
        path: AppRoutes.mySalesPattern,
        builder: (_, state) => MySalesScreen(eventId: state.pathParameters['eventId']!),
      ),
      GoRoute(path: AppRoutes.mySessions, builder: (_, _) => const MySessionsScreen()),
      GoRoute(
        path: AppRoutes.manageSessionPattern,
        builder: (_, state) => ManageSessionScreen(sessionId: state.pathParameters['sessionId']!),
      ),
      GoRoute(path: AppRoutes.eventDay, builder: (_, _) => const EventDayScreen()),
      GoRoute(
        path: AppRoutes.scanDoorsPattern,
        builder: (_, state) => DoorPickerScreen(
          eventId: state.pathParameters['eventId']!,
          forcePick: state.uri.queryParameters['pick'] == '1',
        ),
      ),
      GoRoute(
        path: AppRoutes.scannerPattern,
        builder: (_, state) =>
            ScannerScreen(eventId: state.pathParameters['eventId']!, sessionId: state.uri.queryParameters['session']),
      ),
      GoRoute(path: AppRoutes.editProfile, builder: (_, _) => const EditProfileScreen()),
      GoRoute(path: AppRoutes.myHistory, builder: (_, _) => const MyHistoryScreen()),
      GoRoute(path: AppRoutes.societyTeams, builder: (_, _) => const SocietyTeamsScreen()),
      GoRoute(path: AppRoutes.settings, builder: (_, _) => const SettingsScreen()),
      GoRoute(
        path: AppRoutes.accountAccess,
        builder: (_, state) =>
            AccountAccessScreen(initialTab: int.tryParse(state.uri.queryParameters['tab'] ?? '') ?? 0),
      ),
      GoRoute(path: AppRoutes.myAmbassador, builder: (_, _) => const MyAmbassadorScreen()),
      GoRoute(
        path: AppRoutes.promotePattern,
        builder: (_, state) => PromoteScreen(eventId: state.pathParameters['eventId']!),
      ),
      GoRoute(
        path: AppRoutes.leaderboardPattern,
        builder: (_, state) => LeaderboardScreen(eventId: state.pathParameters['eventId']!),
      ),
      GoRoute(
        path: AppRoutes.shareKitPattern,
        builder: (_, state) => ShareKitScreen(eventId: state.pathParameters['eventId']!),
      ),
      GoRoute(path: AppRoutes.search, builder: (_, _) => const SearchScreen()),
      GoRoute(
        path: AppRoutes.schedulePattern,
        builder: (_, state) => ScheduleScreen(eventId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: AppRoutes.sessionPattern,
        builder: (_, state) =>
            SessionScreen(eventId: state.pathParameters['id']!, sessionId: state.pathParameters['sessionId']!),
      ),
      GoRoute(
        path: AppRoutes.competitionPattern,
        builder: (_, state) =>
            CompetitionScreen(eventId: state.pathParameters['id']!, sessionId: state.pathParameters['sessionId']!),
      ),
      GoRoute(
        path: AppRoutes.societyPattern,
        builder: (_, state) => SocietyScreen(idOrSlug: state.pathParameters['id']!),
      ),
      // Organize (D-133): fixed paths first, then the society pages.
      GoRoute(path: AppRoutes.registerSociety, builder: (_, _) => const RegisterSocietyScreen()),
      GoRoute(path: AppRoutes.invitations, builder: (_, _) => const InvitationsScreen()),
      GoRoute(
        path: AppRoutes.invitePattern,
        builder: (_, state) => InviteLinkScreen(token: state.pathParameters['token']!),
      ),
      GoRoute(
        path: AppRoutes.orgHomePattern,
        builder: (_, state) => OrgHomeView(slug: state.pathParameters['society']!),
      ),
      GoRoute(
        path: AppRoutes.newEventPattern,
        builder: (_, state) => NewEventScreen(society: state.pathParameters['society']!),
      ),
      GoRoute(
        path: AppRoutes.orgPagePattern,
        builder: (_, state) =>
            OrgSocietyPage(society: state.pathParameters['society']!, page: state.pathParameters['page']!),
      ),
      GoRoute(
        path: AppRoutes.orgEventPattern,
        builder: (_, state) =>
            EventHubScreen(society: state.pathParameters['society']!, event: state.pathParameters['event']!),
      ),
      GoRoute(
        path: AppRoutes.orgEventPagePattern,
        builder: (_, state) => OrgEventPage(
          society: state.pathParameters['society']!,
          event: state.pathParameters['event']!,
          page: state.pathParameters['page']!,
          add: state.uri.queryParameters['add'],
        ),
      ),
      GoRoute(
        path: AppRoutes.orgEventItemPattern,
        builder: (_, state) => OrgEventPage(
          society: state.pathParameters['society']!,
          event: state.pathParameters['event']!,
          page: state.pathParameters['page']!,
          item: state.pathParameters['item'],
        ),
      ),
      GoRoute(path: AppRoutes.notifications, builder: (_, _) => const NotificationsScreen()),
      // TickLO admin (D-141): the website's /admin pages; AdminGate hides them
      // from everyone but admins and every action checks is_admin again.
      GoRoute(path: AppRoutes.admin, builder: (_, _) => const AdminHomeScreen()),
      GoRoute(
        path: AppRoutes.adminPagePattern,
        builder: (_, state) =>
            AdminPage(page: state.pathParameters['page']!, query: state.uri.queryParameters),
      ),
      GoRoute(
        path: AppRoutes.adminItemPattern,
        builder: (_, state) => AdminPage(
          page: state.pathParameters['page']!,
          id: state.pathParameters['id'],
          query: state.uri.queryParameters,
        ),
      ),
      GoRoute(path: AppRoutes.intro, builder: (_, _) => const IntroScreen()),
      GoRoute(
        path: AppRoutes.login,
        builder: (_, state) => LoginScreen(next: state.uri.queryParameters['next']),
      ),
      GoRoute(
        path: AppRoutes.signup,
        builder: (_, state) => SignupScreen(next: state.uri.queryParameters['next']),
      ),
      GoRoute(path: AppRoutes.forgotPassword, builder: (_, _) => const ForgotPasswordScreen()),
      GoRoute(
        path: AppRoutes.checkEmailPattern,
        builder: (_, state) => CheckEmailScreen(email: state.uri.queryParameters['email'] ?? ''),
      ),
      GoRoute(
        path: AppRoutes.completeProfilePattern,
        builder: (_, state) => CompleteProfileScreen(next: state.uri.queryParameters['next']),
      ),
    ],
  );
});
