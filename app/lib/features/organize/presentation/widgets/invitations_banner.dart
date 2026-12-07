import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/widgets/info_banner.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/features/organize/data/organize_repository.dart';

/// "You have an invitation" when a society invited me or wants to hand over to me.
class InvitationsBanner extends ConsumerWidget {
  const InvitationsBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final invites = ref.watch(myInvitesProvider).value ?? const [];
    final transfers = ref.watch(myTransfersProvider).value ?? const [];
    final n = invites.length + transfers.length;
    if (n == 0) return const SizedBox.shrink();
    final title = transfers.isNotEmpty
        ? '${transfers.first.orgName} wants to make you the Owner'
        : n == 1
        ? 'You are invited to ${invites.first.orgName}'
        : 'You have $n invitations';
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: InfoBanner(
        tone: transfers.isNotEmpty ? PillTone.warning : PillTone.success,
        icon: Icons.mark_email_unread_outlined,
        title: title,
        body: 'Open to accept or decline.',
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push(AppRoutes.invitations),
      ),
    );
  }
}
