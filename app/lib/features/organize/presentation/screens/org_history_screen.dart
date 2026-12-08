import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/chip_tabs.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/segmented_tabs.dart';
import 'package:ticklo/core/widgets/skeleton.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/data/organize_repository.dart';
import 'package:ticklo/features/organize/data/society_repository.dart';
import 'package:ticklo/features/organize/domain/org_decision.dart';

/// D-077 History (design 109): every approval and rejection of the society,
/// or of one event, with who decided, when and why. Read only.
class OrgHistoryScreen extends ConsumerStatefulWidget {
  const OrgHistoryScreen({super.key, required this.society, this.event});
  final String society;

  /// An event slug: only that event's history.
  final String? event;

  @override
  ConsumerState<OrgHistoryScreen> createState() => _OrgHistoryScreenState();
}

class _OrgHistoryScreenState extends ConsumerState<OrgHistoryScreen> {
  late HistoryQuery _q = HistoryQuery(society: widget.society, event: widget.event);
  final _search = TextEditingController();

  /// The last page shown, kept while a new filter loads.
  HistoryPage? _last;

  static const _chips = ['All', 'TickLO reviews', 'Payments', 'Teams & apps'];

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _set(HistoryQuery q) => setState(() => _q = q);

  bool _canOpen(OrgDecision d, HistoryPage page) =>
      page.eventSlugs.containsKey(d.eventId) && ((d.kind == 'payments' && d.orderId != null) || widget.event == null);

  void _open(OrgDecision d, HistoryPage page) {
    final slug = d.eventId == null ? null : page.eventSlugs[d.eventId];
    if (slug == null) return;
    if (d.kind == 'payments' && d.orderId != null) {
      context.push(AppRoutes.orgEvent(widget.society, slug, 'payments/${d.orderId}'));
    } else if (widget.event == null) {
      context.push(AppRoutes.orgEvent(widget.society, slug));
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(orgHistoryProvider(_q));
    if (async.value != null) _last = async.value;
    final page = _last;
    final forEvent = widget.event != null;

    if (page == null && async.hasError) {
      return Scaffold(
        appBar: const TAppBar(title: 'History', center: true),
        body: MessageView(
          icon: async.error is OrgNotAllowed ? Icons.lock_outline : Icons.error_outline,
          title: async.error is OrgNotAllowed ? 'Not allowed' : 'History could not be loaded',
          body: async.error is OrgNotAllowed
              ? 'Only the society Owner and Members can open this.'
              : actionError(async.error!),
          action: FilledButton(onPressed: () => ref.invalidate(orgHistoryProvider(_q)), child: const Text('Try again')),
        ),
      );
    }

    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    return Scaffold(
      appBar: TAppBar(title: 'History', subtitle: page?.org.name, center: true),
      body: Column(
        children: [
          const SizedBox(height: 12),
          ChipTabs(
            tabs: [for (final c in _chips) ChipTab(c)],
            selected: _q.filter.index,
            onChanged: (i) => _set(_q.copyWith(filter: HistoryFilter.values[i])),
          ),
          if (async.isLoading && page != null)
            const LinearProgressIndicator(minHeight: 2)
          else
            const SizedBox(height: 2),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(orgHistoryProvider(_q));
                await ref.read(orgHistoryProvider(_q).future);
              },
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
                children: [
                  SegmentedTabs(
                    labels: const ['Everything', 'Approved', 'Rejected'],
                    selected: _q.result.index,
                    onChanged: (i) => _set(_q.copyWith(result: HistoryResult.values[i])),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _search,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: forEvent
                          ? 'TL- reference, buyer, team or person'
                          : 'Event, TL- reference, buyer or person',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _q.q.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close),
                              onPressed: () {
                                _search.clear();
                                _set(_q.copyWith(q: ''));
                              },
                            ),
                    ),
                    onSubmitted: (v) => _set(_q.copyWith(q: v.trim())),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${forEvent ? 'Every approval and rejection for this event' : 'Every approval and rejection for your society'}, '
                    'with who decided, when and why. This record cannot be edited.',
                    style: muted,
                  ),
                  const SizedBox(height: 14),
                  if (page == null)
                    const SkeletonList(tall: true)
                  else if (page.rows.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32),
                      child: Column(
                        children: [
                          Icon(Icons.history, size: 36, color: context.colors.onSurfaceVariant),
                          const SizedBox(height: 8),
                          Text('Nothing here yet', style: context.text.titleMedium),
                          const SizedBox(height: 4),
                          Text(
                            _q.q.isNotEmpty
                                ? 'Try another search or clear it.'
                                : 'Approvals and rejections will show up here.',
                            style: muted,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                  else ...[
                    Text('${page.total} ${page.total == 1 ? 'entry' : 'entries'}', style: muted),
                    const SizedBox(height: 10),
                    for (final (i, d) in page.rows.indexed)
                      HistoryTile(
                        decision: d,
                        forEvent: forEvent,
                        last: i == page.rows.length - 1,
                        onTap: _canOpen(d, page) ? () => _open(d, page) : null,
                      ),
                    if (page.rows.length < page.total) ...[
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: async.isLoading ? null : () => _set(_q.copyWith(limit: _q.limit + historyPageSize)),
                        child: const Text('Show older'),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One entry on the history timeline.
class HistoryTile extends StatelessWidget {
  const HistoryTile({super.key, required this.decision, required this.forEvent, this.last = false, this.onTap});
  final OrgDecision decision;
  final bool forEvent;
  final bool last;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final d = decision;
    final t = context.tokens;
    final (bg, fg) = switch (d.outcome) {
      DecisionOutcome.approved => (t.successContainer, t.success),
      DecisionOutcome.rejected => (t.dangerContainer, t.danger),
      DecisionOutcome.step => (t.infoContainer, t.info),
    };
    final icon = switch ((d.kind, d.outcome)) {
      ('ambassadors', _) => Icons.campaign_outlined,
      ('teams', _) => Icons.groups_2_outlined,
      ('events' || 'societies', DecisionOutcome.approved) => Icons.verified_outlined,
      ('events' || 'societies', DecisionOutcome.rejected) => Icons.report_outlined,
      (_, DecisionOutcome.approved) => Icons.check,
      (_, DecisionOutcome.rejected) => Icons.close,
      _ => Icons.info_outline,
    };
    final detail = d.detail(forEvent: forEvent);
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
                child: Icon(icon, size: 18, color: fg),
              ),
              if (!last) Expanded(child: Container(width: 2, color: context.colors.outlineVariant)),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 12),
              child: TCard(
                padding: const EdgeInsets.all(12),
                onTap: onTap,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: Text(d.heading, style: context.text.titleSmall)),
                        const SizedBox(width: 8),
                        Text(formatShortDateTime(d.createdAt), style: context.text.labelSmall?.copyWith(color: fg)),
                      ],
                    ),
                    if (detail.isNotEmpty) ...[const SizedBox(height: 2), Text(detail, style: context.text.bodySmall)],
                    if (d.reason?.isNotEmpty == true) ...[
                      const SizedBox(height: 6),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: t.surfaceLow, borderRadius: BorderRadius.circular(10)),
                        child: Text('${d.reasonLabel}: ${d.reason}', style: context.text.bodySmall),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Text(d.by, style: muted),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
