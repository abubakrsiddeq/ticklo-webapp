import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/copy_chip.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/ambassador/data/ambassador_repository.dart';
import 'package:ticklo/features/ambassador/domain/ambassador_stats.dart';
import 'package:ticklo/features/ambassador/presentation/share_helpers.dart';
import 'package:ticklo/features/ambassador/presentation/widgets/cheer_sheet.dart';

/// AMB-05 Promote one event: code, link, share, rank, tickets, rewards and the
/// next milestone. Refreshes every 30 seconds and cheers on a new ticket.
class PromoteScreen extends ConsumerStatefulWidget {
  const PromoteScreen({super.key, required this.eventId});
  final String eventId;

  @override
  ConsumerState<PromoteScreen> createState() => _PromoteScreenState();
}

class _PromoteScreenState extends ConsumerState<PromoteScreen> {
  Timer? _timer;
  AmbassadorStats? _last;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => ref.invalidate(ambassadorStatsProvider(widget.eventId)),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(ambassadorStatsProvider(widget.eventId), (_, next) {
      final now = next.value;
      final before = _last;
      if (now != null && before != null && now.creditedTickets > before.creditedTickets) {
        unawaited(HapticFeedback.mediumImpact());
        showCheerSheet(context, before: before, now: now);
      }
      if (now != null) _last = now;
    });
    final stats = ref.watch(ambassadorStatsProvider(widget.eventId));
    final s = stats.value;
    return Scaffold(
      appBar: TAppBar(
        title: s?.eventName ?? 'Promote',
        subtitle: s == null
            ? null
            : (s.creditOn == 'scanned' ? 'Counts: gate scans only' : 'Counts: approved payments'),
        actions: [if (s?.rank != null) Pill('Rank #${s!.rank}', tone: PillTone.warning, dense: true)],
      ),
      body: stats.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => MessageView(
          icon: Icons.wifi_off_rounded,
          title: 'Could not load your numbers',
          action: FilledButton(
            onPressed: () => ref.invalidate(ambassadorStatsProvider(widget.eventId)),
            child: const Text('Try again'),
          ),
        ),
        data: (s) => s == null
            ? const MessageView(icon: Icons.block, title: 'You are not an ambassador for this event')
            : RefreshIndicator(
                onRefresh: () async => ref.invalidate(ambassadorStatsProvider(widget.eventId)),
                child: _body(context, s),
              ),
      ),
    );
  }

  Widget _body(BuildContext context, AmbassadorStats s) {
    final link = ambassadorLink(s);
    final m = s.milestoneProgress;
    final conversion = s.clicks == 0 ? null : (s.onlineTickets / s.clicks * 100);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        TCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.discountLabel == null ? 'Your code' : 'Your code (${s.discountLabel})',
                          style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                        ),
                        Text(
                          s.code,
                          style: monoStyle(size: 24, weight: FontWeight.w700, color: context.colors.primary),
                        ),
                      ],
                    ),
                  ),
                  CopyChip(value: s.code, label: 'Copy code'),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
                decoration: BoxDecoration(color: context.tokens.surfaceLow, borderRadius: BorderRadius.circular(12)),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(link, maxLines: 1, overflow: TextOverflow.ellipsis, style: monoStyle(size: 12)),
                    ),
                    CopyChip(value: link),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => shareOnWhatsApp(ambassadorMessage(s)),
                icon: const Icon(Icons.chat_rounded),
                label: const Text('Share on WhatsApp'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(onPressed: () => shareMoreApps(s), child: const Text('More apps')),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => context.push(AppRoutes.shareKit(s.eventId)),
                      child: const Text('Share kit'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _Tile(
                label: 'Tickets brought',
                value: '${s.creditedTickets}',
                sub:
                    '${s.onlineTickets} online · ${s.paperSold} paper${s.pendingTickets > 0 ? ' · ${s.pendingTickets} pending' : ''}',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Tile(
                label: 'Link opens',
                value: '${s.clicks}',
                sub: conversion == null ? 'Share your link' : '${conversion.toStringAsFixed(1)}% booked',
                green: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Rewards', style: context.text.titleMedium),
              const SizedBox(height: 10),
              Row(
                children: [
                  _Money('Earned', formatPkr(s.rewardPaisa, freeLabel: 'Rs 0'), context.tokens.surfaceLow),
                  const SizedBox(width: 8),
                  _Money('Given', formatPkr(s.paidPaisa, freeLabel: 'Rs 0'), context.tokens.successContainer),
                  const SizedBox(width: 8),
                  _Money('Due', formatPkr(s.duePaisa, freeLabel: 'Rs 0'), context.tokens.warningContainer),
                ],
              ),
            ],
          ),
        ),
        if (s.milestones.isNotEmpty) ...[
          const SizedBox(height: 12),
          TCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        m.next == null ? 'All milestones reached' : 'Next milestone',
                        style: context.text.titleMedium,
                      ),
                    ),
                    if (m.next != null)
                      Text(
                        '${s.creditedTickets} / ${m.next!.tickets} tickets',
                        style: context.text.labelMedium?.copyWith(color: context.colors.primary),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(value: m.progress, minHeight: 8),
                ),
                const SizedBox(height: 8),
                Text(
                  m.next == null
                      ? 'You unlocked: ${m.reached.map((x) => x.reward).join(', ')}'
                      : '${m.left} more ticket${m.left == 1 ? '' : 's'} to unlock ${m.next!.reward}',
                  style: context.text.bodySmall,
                ),
              ],
            ),
          ),
        ],
        if (s.leaderboardOn && s.board.isNotEmpty) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => context.push(AppRoutes.leaderboard(s.eventId)),
            icon: const Icon(Icons.leaderboard_outlined),
            label: const Text('View leaderboard'),
          ),
        ],
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.label, required this.value, required this.sub, this.green = false});
  final String label;
  final String value;
  final String sub;
  final bool green;

  @override
  Widget build(BuildContext context) => TCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
        Text(value, style: context.text.displaySmall),
        Text(
          sub,
          style: context.text.bodySmall?.copyWith(
            color: green ? context.colors.primary : context.colors.onSurfaceVariant,
          ),
        ),
      ],
    ),
  );
}

class _Money extends StatelessWidget {
  const _Money(this.label, this.value, this.bg);
  final String label;
  final String value;
  final Color bg;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Column(
        children: [
          FittedBox(child: Text(value, style: context.text.titleSmall)),
          Text(label, style: context.text.bodySmall),
        ],
      ),
    ),
  );
}
