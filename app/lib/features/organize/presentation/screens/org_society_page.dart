import 'package:flutter/material.dart';

import 'package:ticklo/core/utils/open_site.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/features/organize/presentation/screens/org_history_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/org_home_view.dart';
import 'package:ticklo/features/organize/presentation/screens/payment_accounts_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/society_profile_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/team_screen.dart';

/// The society pages at `/org/<society>/<page>`, the same paths as the
/// website: team, payment-accounts, settings (the profile) and history.
class OrgSocietyPage extends StatelessWidget {
  const OrgSocietyPage({super.key, required this.society, required this.page});
  final String society;
  final String page;

  /// Pages with an app screen (web links to them open the app).
  static const pages = {'team', 'payment-accounts', 'settings', 'profile', 'history', 'events'};

  @override
  Widget build(BuildContext context) => switch (page) {
    'team' => TeamScreen(society: society),
    'payment-accounts' => PaymentAccountsScreen(society: society),
    'settings' || 'profile' => SocietyProfileScreen(society: society),
    'history' => OrgHistoryScreen(society: society),
    'events' => OrgHomeView(slug: society),
    _ => Scaffold(
      appBar: const TAppBar(title: 'Society', center: true),
      body: MessageView(
        icon: Icons.open_in_browser,
        title: 'Open this on the website',
        body: 'This page is not in the app yet.',
        action: FilledButton(onPressed: () => openSite('/org/$society/$page'), child: const Text('Open website')),
      ),
    ),
  };
}
