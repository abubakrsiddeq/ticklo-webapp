import 'package:flutter/material.dart';

import 'package:ticklo/core/utils/open_site.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/features/organize/presentation/screens/ambassador_add_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/ambassador_settings_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/ambassadors_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/attendee_detail_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/attendees_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/event_actions_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/event_day_setup_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/event_details_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/event_report_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/org_history_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/org_schedule_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/paper_batch_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/paper_sales_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/paper_tickets_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/payment_review_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/payments_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/promo_codes_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/rewards_given_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/share_event_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/tickets_screen.dart';

/// The page of an event at `/org/<society>/events/<event>/<page>[/<item>]`.
/// Pages without an app screen yet open the same page of the website in the
/// built-in browser (D-134).
class OrgEventPage extends StatelessWidget {
  const OrgEventPage({super.key, required this.society, required this.event, required this.page, this.item, this.add});
  final String society;
  final String event;
  final String page;
  final String? item;

  /// `?add=competition` on the schedule (a competition event was just created).
  final String? add;

  @override
  Widget build(BuildContext context) {
    final s = society, e = event, i = item;
    return switch (page) {
      'payments' when i != null => PaymentReviewScreen(society: s, event: e, orderId: i),
      'payments' => PaymentsScreen(society: s, event: e),
      'attendees' when i != null => AttendeeDetailScreen(society: s, event: e, ticketId: i),
      'attendees' => AttendeesScreen(society: s, event: e),
      'details' => EventDetailsScreen.edit(society: s, event: e),
      'tickets' => TicketsScreen(society: s, event: e),
      'schedule' => OrgScheduleScreen(society: s, event: e, add: add),
      'share' => ShareEventScreen(society: s, event: e),
      'event-day' => EventDaySetupScreen(society: s, event: e),
      'actions' => EventActionsScreen(society: s, event: e),
      'report' => EventReportScreen(society: s, event: e),
      'ambassadors' when i == 'settings' => AmbassadorSettingsScreen(society: s, event: e),
      'ambassadors' when i == 'add' => AmbassadorAddScreen(society: s, event: e),
      'ambassadors' when i == 'rewards' => RewardsGivenScreen(society: s, event: e),
      'ambassadors' when i == 'promo' => PromoCodesScreen(society: s, event: e),
      'ambassadors' => AmbassadorsScreen(society: s, event: e),
      'promo' => PromoCodesScreen(society: s, event: e),
      'history' => OrgHistoryScreen(society: s, event: e),
      'print' when i == 'sales' => PaperSalesScreen(society: s, event: e),
      'print' when i != null && _id.hasMatch(i) => PaperBatchScreen(society: s, event: e, batchId: i),
      'print' => PaperTicketsScreen(society: s, event: e),
      _ => _OnWebsite(society: s, event: e, page: page),
    };
  }
}

final _id = RegExp(r'^[0-9a-fA-F-]{36}$');

class _OnWebsite extends StatelessWidget {
  const _OnWebsite({required this.society, required this.event, required this.page});
  final String society;
  final String event;
  final String page;

  static const _titles = {
    'details': 'Details & poster',
    'schedule': 'Schedule',
    'tickets': 'Tickets',
    'ambassadors': 'Ambassadors',
    'promo': 'Promo codes',
    'event-day': 'Event day setup',
    'share': 'Share event',
    'report': 'Report',
    'history': 'History',
    'actions': 'Event actions',
  };

  /// The website page with the same job.
  static const _webPage = {'tickets': 'edit', 'promo': 'ambassadors', 'event-day': '', 'share': '', 'actions': ''};

  @override
  Widget build(BuildContext context) {
    final web = _webPage[page] ?? page;
    final path = '/org/$society/events/$event${web.isEmpty ? '' : '/$web'}';
    return Scaffold(
      appBar: TAppBar(title: _titles[page] ?? 'Event', center: true),
      body: MessageView(
        icon: Icons.open_in_browser,
        title: 'Open this on the website',
        body: 'This page is coming to the app. For now it opens the TickLO website inside the app.',
        action: FilledButton(onPressed: () => openSite(path), child: const Text('Open')),
      ),
    );
  }
}
