import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/ambassador/data/ambassador_repository.dart';
import 'package:ticklo/features/ambassador/domain/ambassador_event.dart';

/// AMB-13 My ambassador page: every event I promote and my totals.
class MyAmbassadorScreen extends ConsumerWidget {
  const MyAmbassadorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(myAmbassadorEventsProvider);
    return Scaffold(
      appBar: TAppBar(
        title: 'My ambassador page',
        subtitle: list.value == null ? null : '${list.value!.length} event${list.value!.length == 1 ? '' : 's'}',
      ),
      body: list.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => MessageView(
          icon: Icons.wifi_off_rounded,
          title: 'Could not load',
          action: FilledButton(
            onPressed: () => ref.invalidate(myAmbassadorEventsProvider),
            child: const Text('Try again'),
          ),
        ),
        data: (events) {
          if (events.isEmpty) {
            return const MessageView(
              icon: Icons.campaign_outlined,
              title: 'You are not an ambassador yet',
              body: 'Open an event and tap "Become an ambassador" when the society takes applications.',
            );
          }
          final tickets = events.fold(0, (a, e) => a + e.creditedTickets);
          final earned = events.fold(0, (a, e) => a + e.rewardPaisa);
          final firsts = events.where((e) => e.rank == 1).length;
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(myAmbassadorEventsProvider),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: context.tokens.night, borderRadius: BorderRadius.circular(22)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Your total impact',
                              style: context.text.titleSmall?.copyWith(color: context.tokens.onNight),
                            ),
                          ),
                          if (firsts > 0)
                            Pill('#1 on $firsts event${firsts == 1 ? '' : 's'}', tone: PillTone.brand, dense: true),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _Stat(value: '$tickets', label: 'Tickets'),
                          const SizedBox(width: 8),
                          _Stat(value: '${events.length}', label: 'Events'),
                          const SizedBox(width: 8),
                          _Stat(
                            value: formatPkr(earned, freeLabel: 'Rs 0'),
                            label: 'Earned',
                            green: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Only tickets the society counts are included: approved payments, or gate scans when the event '
                        'counts scans only.',
                        style: context.text.bodySmall?.copyWith(color: context.tokens.onNight.withValues(alpha: 0.75)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Text('Events you promote', style: context.text.headlineSmall),
                const SizedBox(height: 10),
                for (final e in events) ...[_EventCard(event: e), const SizedBox(height: 12)],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, this.green = false});
  final String value;
  final String label;
  final bool green;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            child: Text(
              value,
              style: context.text.headlineSmall?.copyWith(
                color: green ? context.tokens.nightAccent : context.tokens.onNight,
              ),
            ),
          ),
          Text(label, style: context.text.bodySmall?.copyWith(color: context.tokens.onNight.withValues(alpha: 0.75))),
        ],
      ),
    ),
  );
}

class _EventCard extends StatelessWidget {
  const _EventCard({required this.event});
  final AmbassadorEvent event;

  @override
  Widget build(BuildContext context) {
    final e = event;
    final ended = e.endsAt.isBefore(DateTime.now());
    return TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (e.rank != null)
                Pill(
                  e.rank == 1 ? '#1' : 'Rank #${e.rank}',
                  tone: e.rank == 1 ? PillTone.warning : PillTone.info,
                  dense: true,
                ),
              const Spacer(),
              Text(
                e.code,
                style: monoStyle(size: 14, weight: FontWeight.w700, color: context.colors.primary),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(e.eventName, style: context.text.titleMedium),
          Text(
            '${e.orgName} · ${formatDay(e.startsAt)}',
            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
          ),
          const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Divider()),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _mini(context, '${e.creditedTickets}', 'Tickets'),
              _mini(context, '${e.pendingTickets}', 'Pending'),
              _mini(context, formatPkr(e.rewardPaisa, freeLabel: 'Rs 0'), 'Reward', green: true),
            ],
          ),
          const SizedBox(height: 12),
          ended
              ? OutlinedButton(
                  onPressed: () => context.push(AppRoutes.promote(e.eventId)),
                  child: const Text('See results'),
                )
              : FilledButton(
                  onPressed: () => context.push(AppRoutes.promote(e.eventId)),
                  child: Text('Promote ${e.eventName}'),
                ),
        ],
      ),
    );
  }

  Widget _mini(BuildContext context, String v, String l, {bool green = false}) => Column(
    children: [
      Text(v, style: context.text.titleMedium?.copyWith(color: green ? context.colors.primary : null)),
      Text(l, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
    ],
  );
}
