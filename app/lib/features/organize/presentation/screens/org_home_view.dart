import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/appear.dart';
import 'package:ticklo/core/widgets/avatar.dart';
import 'package:ticklo/core/widgets/circle_icon_button.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/segmented_tabs.dart';
import 'package:ticklo/core/widgets/skeleton.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/account/data/profile_repository.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/data/organize_repository.dart';
import 'package:ticklo/features/organize/domain/org.dart';
import 'package:ticklo/features/organize/domain/org_logic.dart';
import 'package:ticklo/features/organize/presentation/widgets/event_widgets.dart';
import 'package:ticklo/features/organize/presentation/widgets/invitations_banner.dart';
import 'package:ticklo/features/organize/presentation/widgets/org_status_card.dart';
import 'package:ticklo/features/organize/presentation/widgets/org_widgets.dart';
import 'package:ticklo/features/organize/presentation/widgets/society_switcher_sheet.dart';

/// Organize home (ORG-01, D-096, D-133): greeting, at a glance, to-do list and
/// the society's events. In the Organize tab, or full screen at `/org/<society>`.
class OrgHomeView extends ConsumerStatefulWidget {
  const OrgHomeView({super.key, required this.slug, this.inTab = false});
  final String slug;
  final bool inTab;

  @override
  ConsumerState<OrgHomeView> createState() => _OrgHomeViewState();
}

class _OrgHomeViewState extends ConsumerState<OrgHomeView> {
  int _list = 0;

  Future<void> _refresh() async {
    ref
      ..invalidate(myOrgsProvider)
      ..invalidate(orgHomeProvider(widget.slug))
      ..invalidate(myInvitesProvider)
      ..invalidate(myTransfersProvider);
    await ref
        .read(orgHomeProvider(widget.slug).future)
        .catchError(
          (Object _) => const OrgHome(
            org: Org(id: '', slug: '', name: '', status: '', role: ''),
            events: [],
            glance: Glance(),
          ),
        );
  }

  void _openTask(DashboardTask t) {
    final s = widget.slug, e = t.event.slug;
    final page = switch (t.kind) {
      TaskKind.payments => 'payments',
      TaskKind.eventDay => 'event-day',
      TaskKind.report => 'report',
      TaskKind.fix => null,
      TaskKind.draft => switch (t.place) {
        SetupPlace.schedule => 'schedule',
        SetupPlace.tickets => 'tickets',
        SetupPlace.accounts => 'tickets',
        null => null,
      },
    };
    context.push(AppRoutes.orgEvent(s, e, page));
  }

  @override
  Widget build(BuildContext context) {
    final home = ref.watch(orgHomeProvider(widget.slug));
    final data = home.value;
    final profile = ref.watch(profileProvider).value;

    Widget body;
    if (data == null) {
      body = home.hasError
          ? MessageView(
              icon: home.error is OrgNotAllowed ? Icons.lock_outline : Icons.wifi_off_rounded,
              title: home.error is OrgNotAllowed ? 'Not allowed' : 'Could not load this society',
              body: home.error is OrgNotAllowed
                  ? 'Only the society Owner and Members can open this.'
                  : actionError(home.error!, fallback: 'Check your connection and try again.'),
              action: FilledButton(onPressed: _refresh, child: const Text('Try again')),
            )
          : const SkeletonList();
    } else {
      body = _content(context, data, profile?.firstName);
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _TopBar(
              slug: widget.slug,
              org: data?.org,
              inTab: widget.inTab,
              canCreate: data != null && !data.org.isSuspended && !data.org.isRejected,
            ),
            Expanded(
              child: RefreshIndicator(onRefresh: _refresh, child: body),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(BuildContext context, OrgHome h, String? firstName) {
    final now = DateTime.now();
    final org = h.org;
    final tasks = org.isSuspended ? const <DashboardTask>[] : dashboardTasks(h.events, now, canSubmit: org.isApproved);
    final split = splitEvents(h.events, now);
    final lists = [split.upcoming, split.drafts, split.past];
    final shown = lists[_list];
    final g = h.glance;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      children: [
        Text('${greeting(now)}${firstName == null ? '' : ', $firstName'}', style: context.text.headlineMedium),
        const SizedBox(height: 16),
        const InvitationsBanner(),
        if (!org.isApproved) ...[OrgStatusCard(org: org, onChanged: _refresh), const SizedBox(height: 18)],
        if (h.everLive && !org.isSuspended) ...[
          Text('At a glance', style: context.text.labelLarge?.copyWith(color: context.colors.onSurfaceVariant)),
          const SizedBox(height: 10),
          Appear(
            child: MoneyCard(
              label: 'Collected (live and last 7 days)',
              paisa: g.collectedPaisa,
              icon: Icons.account_balance_wallet_outlined,
              sub: g.paperCashPaisa > 0
                  ? '${formatPkr(g.onlinePaisa, freeLabel: 'Rs 0')} online + ${formatPkr(g.paperCashPaisa)} paper cash'
                  : 'Approved online payments',
            ),
          ),
          const SizedBox(height: 10),
          TileRow(
            left: StatTile(label: 'Tickets sold', value: '${g.sold}'),
            right: StatTile(
              label: 'Payments to check',
              value: '${g.pending}',
              tone: g.pending > 0 ? PillTone.danger : null,
              onTap: g.pending > 0 ? () => _openFirstPending(h) : null,
            ),
          ),
          const SizedBox(height: 10),
          TileRow(
            left: StatTile(label: 'Live events', value: '${g.live}'),
            right: StatTile(label: 'Drafts', value: '${g.drafts}'),
          ),
          const SizedBox(height: 22),
        ] else if (org.isApproved) ...[
          _HowItWorks(home: h),
          const SizedBox(height: 22),
        ],
        if (tasks.isNotEmpty) ...[
          Text('To-do list', style: context.text.titleLarge),
          const SizedBox(height: 10),
          for (final (i, t) in tasks.indexed) ...[
            Appear(
              index: i,
              child: TaskCard(task: t, onTap: () => _openTask(t)),
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 12),
        ] else if (h.events.isNotEmpty && !org.isSuspended) ...[
          TCard(
            color: context.tokens.successContainer,
            borderColor: context.tokens.success.withValues(alpha: 0.2),
            child: Row(
              children: [
                Icon(Icons.check_circle, color: context.tokens.success),
                const SizedBox(width: 10),
                const Expanded(child: Text('All caught up. Nothing needs your attention right now.')),
              ],
            ),
          ),
          const SizedBox(height: 22),
        ],
        Text('Your events', style: context.text.titleLarge),
        const SizedBox(height: 10),
        if (h.events.isEmpty)
          TCard(
            child: Column(
              children: [
                const SizedBox(height: 6),
                Icon(Icons.event_outlined, size: 36, color: context.colors.onSurfaceVariant),
                const SizedBox(height: 8),
                Text('No events yet', style: context.text.titleMedium),
                const SizedBox(height: 4),
                Text(
                  org.isSuspended
                      ? 'This society cannot create events right now.'
                      : 'Create your first event in about 5 minutes.',
                  textAlign: TextAlign.center,
                  style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                ),
                if (!org.isSuspended && !org.isRejected) ...[
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => context.push(AppRoutes.newEvent(org.slug)),
                    child: const Text('Create an event'),
                  ),
                ],
              ],
            ),
          )
        else ...[
          SegmentedTabs(
            labels: ['Live & upcoming', 'Drafts (${split.drafts.length})', 'Past (${split.past.length})'],
            selected: _list,
            onChanged: (i) {
              HapticFeedback.selectionClick();
              setState(() => _list = i);
            },
          ),
          const SizedBox(height: 12),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Text(
                ['No live or upcoming events.', 'No drafts.', 'No past events yet.'][_list],
                textAlign: TextAlign.center,
                style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
              ),
            ),
          for (final e in shown) ...[
            OrgEventRow(event: e, onTap: () => context.push(AppRoutes.orgEvent(org.slug, e.slug))),
            const SizedBox(height: 10),
          ],
        ],
        const SizedBox(height: 14),
        MenuGroup(
          title: 'Society',
          rows: [
            MenuRow('Team', icon: Icons.groups_outlined, onTap: () => _page(org, 'team')),
            if (org.isOwner)
              MenuRow(
                'Payment accounts',
                icon: Icons.account_balance_outlined,
                onTap: () => _page(org, 'payment-accounts'),
              ),
            MenuRow('Society profile', icon: Icons.badge_outlined, onTap: () => _page(org, 'settings')),
            MenuRow('History & decisions', icon: Icons.history, onTap: () => _page(org, 'history')),
          ],
        ),
        HelpCard(societyName: org.name),
      ],
    );
  }

  void _page(Org org, String page) => context.push(AppRoutes.orgPage(org.slug, page));

  void _openFirstPending(OrgHome h) {
    final e = h.events.firstWhere((x) => x.pending > 0);
    context.push(AppRoutes.orgEvent(widget.slug, e.slug, 'payments'));
  }
}

/// Society chip (opens the switcher) and "New event".
class _TopBar extends ConsumerWidget {
  const _TopBar({required this.slug, required this.org, required this.inTab, required this.canCreate});
  final String slug;
  final Org? org;
  final bool inTab;
  final bool canCreate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = org?.name ?? 'Your society';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Row(
        children: [
          if (!inTab) ...[
            CircleIconButton(icon: Icons.arrow_back, tooltip: 'Back', onPressed: () => context.pop()),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: Material(
                color: context.tokens.surfaceLow,
                shape: StadiumBorder(side: BorderSide(color: context.colors.outlineVariant)),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: () => showSocietySwitcher(context, current: slug),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Avatar(name: name, url: org?.logoUrl, size: 28, square: true),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.titleSmall,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          if (canCreate)
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 42),
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              onPressed: () => context.push(AppRoutes.newEvent(slug)),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('New event'),
            ),
        ],
      ),
    );
  }
}

/// Before the first live event: the three steps with the current one marked.
class _HowItWorks extends StatelessWidget {
  const _HowItWorks({required this.home});
  final OrgHome home;

  @override
  Widget build(BuildContext context) {
    final submitted = home.events.any((e) => e.status == 'pending_review');
    final current = home.events.isEmpty ? 1 : 2;
    final steps = [
      ('Society verified', '${home.org.name} is ready to host events.'),
      (
        submitted ? 'TickLO is checking your event' : 'Create an event and add accounts',
        submitted
            ? 'Usually within 24 hours. We email you when it is live.'
            : 'Add your bank, JazzCash or Easypaisa so students pay your society directly.',
      ),
      ('Approve proofs and scan at the gate', 'Check payment screenshots in one tap and scan QR codes at the door.'),
    ];
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('How TickLO works', style: context.text.titleLarge),
        const SizedBox(height: 10),
        for (var i = 0; i < 3; i++) ...[
          TCard(
            color: i == current ? t.successContainer.withValues(alpha: 0.5) : null,
            borderColor: i == current ? context.colors.primary : null,
            borderWidth: i == current ? 1.5 : 1,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 15,
                  backgroundColor: i < current
                      ? t.successContainer
                      : (i == current ? context.colors.primary : t.surfaceLow),
                  child: i < current
                      ? Icon(Icons.check, size: 16, color: t.success)
                      : Text(
                          '${i + 1}',
                          style: context.text.labelLarge?.copyWith(
                            color: i == current ? Colors.white : context.colors.onSurfaceVariant,
                          ),
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (i == current) const Pill('Current step', tone: PillTone.brand, dense: true),
                      if (i < current)
                        Text('Step ${i + 1} · Done', style: context.text.labelSmall?.copyWith(color: t.success)),
                      if (i > current) Text('Step ${i + 1}', style: context.text.labelSmall),
                      const SizedBox(height: 4),
                      Text(steps[i].$1, style: context.text.titleSmall),
                      Text(
                        steps[i].$2,
                        style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                      ),
                      if (i == current && home.events.isEmpty) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: () => context.push(AppRoutes.newEvent(home.org.slug)),
                            child: const Text('Create your first event'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}
