import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/config/env.dart';
import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/utils/pk_formats.dart';
import 'package:ticklo/core/widgets/copy_chip.dart';
import 'package:ticklo/core/widgets/info_banner.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/skeleton.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/organize/data/ambassadors_repository.dart';
import 'package:ticklo/features/organize/data/event_hub_repository.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/domain/ambassador_logic.dart';
import 'package:ticklo/features/organize/presentation/widgets/ambassador_sheets.dart';
import 'package:ticklo/features/organize/presentation/widgets/org_widgets.dart';
import 'package:url_launcher/url_launcher.dart';

/// Loads the ambassador data of an event and shows [builder], with the
/// loading and error states every ambassador screen shares.
class AmbassadorScaffold extends ConsumerWidget {
  const AmbassadorScaffold({
    super.key,
    required this.society,
    required this.event,
    required this.title,
    required this.builder,
    this.actions,
    this.fab,
  });
  final String society;
  final String event;
  final String title;
  final Widget Function(BuildContext context, AmbassadorData data, EventKey key) builder;
  final List<Widget> Function(BuildContext context, AmbassadorData data, EventKey key)? actions;
  final Widget? Function(BuildContext context, AmbassadorData data, EventKey key)? fab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (society: society, event: event);
    final async = ref.watch(ambassadorDataProvider(key));
    final data = async.value;
    if (data == null) {
      return Scaffold(
        appBar: TAppBar(title: title, center: true),
        body: async.hasError
            ? MessageView(icon: Icons.error_outline, title: 'Could not load', body: actionError(async.error!))
            : const SingleChildScrollView(
                padding: EdgeInsets.all(20),
                physics: NeverScrollableScrollPhysics(),
                child: SkeletonList(tall: true),
              ),
      );
    }
    return Scaffold(
      appBar: TAppBar(
        title: title,
        subtitle: data.event.name,
        center: true,
        actions: actions?.call(context, data, key) ?? const [],
      ),
      floatingActionButton: fab?.call(context, data, key),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(ambassadorDataProvider(key));
          await ref.read(ambassadorDataProvider(key).future);
        },
        child: builder(context, data, key),
      ),
    );
  }
}

/// D-043 / AMB-01..12 Ambassadors (design 103): the four numbers, quick links
/// to applications, rewards and promo codes, and every ambassador ranked by
/// the tickets that count for them.
class AmbassadorsScreen extends StatelessWidget {
  const AmbassadorsScreen({super.key, required this.society, required this.event});
  final String society;
  final String event;

  @override
  Widget build(BuildContext context) {
    void open(String page) => context.push(AppRoutes.orgEvent(society, event, page));
    return AmbassadorScaffold(
      society: society,
      event: event,
      title: 'Ambassadors',
      actions: (context, data, key) => [
        IconButton(
          tooltip: 'Program settings',
          icon: const Icon(Icons.tune),
          onPressed: () => open('ambassadors/settings'),
        ),
      ],
      builder: (context, data, key) {
        final t = data.totals;
        final apps = data.pendingApps.length;
        final due = rewardDue(t.rewardPaisa, t.paidPaisa);
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Row(
              children: [
                Expanded(
                  child: _Quick(
                    icon: Icons.person_add_alt_1_outlined,
                    label: apps > 0 ? 'Add & apps ($apps)' : 'Add & apps',
                    badge: apps > 0,
                    onTap: () => open('ambassadors/add'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Quick(
                    icon: Icons.payments_outlined,
                    label: 'Rewards given',
                    onTap: () => open('ambassadors/rewards'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Quick(
                    icon: Icons.confirmation_number_outlined,
                    label: 'Promo codes',
                    onTap: () => open('promo'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TileRow(
              left: StatTile(
                label: 'Ambassadors',
                value: '${data.rows.length}',
                sub: apps > 0 ? '$apps pending ${apps == 1 ? 'app' : 'apps'}' : null,
                tone: apps > 0 ? PillTone.warning : null,
              ),
              right: StatTile(
                label: 'Tickets brought',
                value: '${t.tickets}',
                sub: '${t.onlineTickets} online · ${t.paperTickets} paper',
              ),
            ),
            const SizedBox(height: 10),
            TileRow(
              left: StatTile(label: 'Money brought', value: formatPkr(t.revenuePaisa, freeLabel: 'Rs 0')),
              right: StatTile(
                label: 'Rewards due',
                value: formatPkr(due, freeLabel: 'Rs 0'),
                sub: '${formatPkr(t.paidPaisa, freeLabel: 'Rs 0')} already given',
                tone: due > 0 ? PillTone.danger : null,
              ),
            ),
            const SizedBox(height: 14),
            if (!data.event.isLive && data.editable) ...[
              const InfoBanner(
                icon: Icons.hourglass_top_rounded,
                title: 'Links start working once TickLO approves the event.',
              ),
              const SizedBox(height: 14),
            ],
            if (data.rows.isEmpty)
              TCard(
                child: Column(
                  children: [
                    Icon(Icons.campaign_outlined, size: 40, color: context.colors.primary),
                    const SizedBox(height: 8),
                    Text(
                      'Add the people who promote your event: class reps, friends, team members. Each gets a personal '
                      'link and code, a leaderboard and, if you want, a reward. Or take applications in the settings.',
                      textAlign: TextAlign.center,
                      style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                    ),
                    if (data.editable) ...[
                      const SizedBox(height: 12),
                      FilledButton(onPressed: () => open('ambassadors/add'), child: const Text('Add an ambassador')),
                    ],
                  ],
                ),
              )
            else ...[
              Row(
                children: [
                  Expanded(child: Text('Ranked ambassadors', style: context.text.titleMedium)),
                  Text(
                    data.settings.creditOn == 'checked_in' ? 'By tickets scanned' : 'By tickets counted',
                    style: context.text.labelSmall?.copyWith(color: context.colors.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              for (final r in data.rows) ...[
                AmbassadorCard(row: r, data: data, eventKey: key),
                const SizedBox(height: 12),
              ],
            ],
          ],
        );
      },
    );
  }
}

class _Quick extends StatelessWidget {
  const _Quick({required this.icon, required this.label, required this.onTap, this.badge = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool badge;

  @override
  Widget build(BuildContext context) => TCard(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
    onTap: onTap,
    color: badge ? context.tokens.warningContainer : null,
    child: Column(
      children: [
        Icon(icon, color: badge ? context.tokens.warning : context.colors.primary),
        const SizedBox(height: 6),
        Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 2,
          style: context.text.labelMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}

/// One ambassador: rank, link and code, their numbers, milestones and actions.
class AmbassadorCard extends ConsumerWidget {
  const AmbassadorCard({super.key, required this.row, required this.data, required this.eventKey});
  final AmbassadorRow row;
  final AmbassadorData data;
  final EventKey eventKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = row;
    final s = data.settings;
    final org = data.org;
    final link = ambassadorUrl(org.slug, data.event.slug, r.refCode);
    final ms = milestoneProgress(s.milestones, r.creditedTickets);
    final showReward = s.rewardType != 'none' || r.paidPaisa > 0;
    final top = r.creditedTickets > 0 && r.rank <= 3;
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    final scanned = s.creditOn == 'checked_in';

    return TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: top && r.rank == 1 ? context.colors.primary : context.tokens.surfaceLow,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: top
                    ? Icon(
                        Icons.emoji_events_outlined,
                        size: 20,
                        color: r.rank == 1 ? Colors.white : context.colors.primary,
                      )
                    : Text('#${r.rank}', style: context.text.titleSmall),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text('${top ? '#${r.rank} ' : ''}${r.name}', style: context.text.titleSmall),
                        if (r.settled) const Pill('Closed', icon: Icons.lock_outline, dense: true),
                        if (r.joinedVia == 'application') const Pill('Applied', tone: PillTone.info, dense: true),
                      ],
                    ),
                    if (r.phone != null) Text(formatPhone(r.phone), style: muted),
                  ],
                ),
              ),
              if (data.editable)
                IconButton(
                  tooltip: 'Edit ${r.name}',
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  onPressed: () => showFormSheet<void>(
                    context,
                    SellerSheet(data: data, eventKey: eventKey, row: r),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(color: context.tokens.surfaceLow, borderRadius: BorderRadius.circular(10)),
                  child: Text(
                    link.replaceFirst(RegExp('^https?://'), ''),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: monoStyle(size: 12, color: context.colors.onSurfaceVariant),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              CopyChip(value: link),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text('Code ', style: muted),
              Text(r.refCode, style: monoStyle(size: 14, weight: FontWeight.w700, color: context.colors.primary)),
              if (data.editable)
                TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(0, 32), padding: const EdgeInsets.symmetric(horizontal: 8)),
                  onPressed: () => showFormSheet<void>(
                    context,
                    CodeSheet(eventKey: eventKey, slug: org.slug, row: r),
                  ),
                  child: const Text('Change'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: context.tokens.surfaceLow, borderRadius: BorderRadius.circular(14)),
            child: Column(
              children: [
                Row(
                  children: [
                    _Metric('Link opens', '${r.clicks}'),
                    _Metric(
                      'Online / Paper',
                      '${r.onlineTickets}${r.pendingTickets > 0 ? '+${r.pendingTickets}' : ''} / ${r.paperSold}',
                    ),
                    _Metric(scanned ? 'Scanned' : 'Counted', '${r.creditedTickets}', strong: true),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _Metric('Money', formatPkr(r.creditedRevenuePaisa, freeLabel: 'Rs 0')),
                    if (showReward) ...[
                      _Metric('Reward', formatPkr(r.rewardPaisa, freeLabel: 'Rs 0')),
                      _Metric(
                        'Due',
                        formatPkr(r.duePaisa, freeLabel: 'Rs 0'),
                        strong: true,
                        color: r.duePaisa > 0 ? context.tokens.danger : null,
                      ),
                    ] else ...[
                      const Expanded(child: SizedBox()),
                      const Expanded(child: SizedBox()),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (r.pendingTickets > 0) ...[
            const SizedBox(height: 6),
            Text('${r.pendingTickets} more tickets are waiting for payment approval.', style: muted),
          ],
          if (s.milestones.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              '${ms.reached.length} / ${s.milestones.length} milestones hit'
              '${ms.next != null ? ' · next: ${ms.next!.reward} at ${ms.next!.tickets} (${ms.left} to go)' : ''}',
              style: muted,
            ),
          ],
          if (r.flagged) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.warning_amber_rounded, size: 18, color: context.tokens.warning),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${r.maxOrdersSamePhone} orders came from the same phone number. Check they are real buyers.',
                    style: context.text.bodySmall?.copyWith(color: context.tokens.warning),
                  ),
                ),
              ],
            ),
          ],
          if (r.userId == null) ...[
            const SizedBox(height: 6),
            Text('No TickLO account: they share the link, you see their numbers here.', style: muted),
          ],
          if (data.editable) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (whatsappNumber(r.phone).isNotEmpty)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      foregroundColor: const Color(0xFF128C4B),
                      side: const BorderSide(color: Color(0xFF25D366)),
                    ),
                    onPressed: () => launchUrl(
                      ambassadorInviteWhatsApp(
                        name: r.name.split(' ').first,
                        phone: r.phone,
                        eventName: data.event.name,
                        link: link,
                        code: r.refCode,
                        dashboardUrl: r.userId != null ? Env.site('/sell/${data.event.id}/promote').toString() : null,
                      ),
                      mode: LaunchMode.externalApplication,
                    ),
                    icon: const Icon(Icons.chat_outlined, size: 18),
                    label: const Text('Send link on WhatsApp'),
                  ),
                if (showReward)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                    onPressed: () => showFormSheet<void>(
                      context,
                      PayoutSheet(data: data, eventKey: eventKey, sellerId: r.sellerId),
                    ),
                    child: const Text('Reward given'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value, {this.strong = false, this.color});
  final String label;
  final String value;
  final bool strong;
  final Color? color;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.text.labelSmall?.copyWith(color: context.colors.onSurfaceVariant)),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: context.text.titleSmall?.copyWith(fontWeight: strong ? FontWeight.w800 : null, color: color),
          ),
        ),
      ],
    ),
  );
}
