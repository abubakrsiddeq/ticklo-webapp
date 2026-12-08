import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/domain/org.dart';
import 'package:ticklo/features/organize/presentation/widgets/org_widgets.dart';

/// ORG-02 review states and the suspended state (D-133): waiting for TickLO,
/// sent back (fix and send again), suspended (what still works).
class OrgStatusCard extends ConsumerStatefulWidget {
  const OrgStatusCard({super.key, required this.org, required this.onChanged});
  final Org org;
  final Future<void> Function() onChanged;

  @override
  ConsumerState<OrgStatusCard> createState() => _OrgStatusCardState();
}

class _OrgStatusCardState extends ConsumerState<OrgStatusCard> {
  bool _busy = false;

  Future<void> _resubmit() async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(orgActionsProvider).run('org.resubmit', [widget.org.slug]);
      messenger.showSnackBar(const SnackBar(content: Text('Sent to TickLO again. We will email you.')));
      await widget.onChanged();
    } on Object catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(actionError(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final org = widget.org;
    final t = context.tokens;
    if (org.isPending) {
      return Column(
        children: [
          TCard(
            color: t.warningContainer,
            borderColor: t.warning.withValues(alpha: 0.25),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.hourglass_top_rounded, color: t.warning),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Waiting for TickLO review', style: context.text.titleMedium?.copyWith(color: t.warning)),
                      const SizedBox(height: 2),
                      Text(
                        'We check every new society by hand, usually within 24 hours. You can prepare events now and send them once approved.',
                        style: context.text.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          TCard(
            child: Column(
              children: [
                _Step(n: 1, label: 'Application sent', done: true),
                const SizedBox(height: 10),
                _Step(n: 2, label: 'TickLO checks LinkedIn and proof', current: true),
                const SizedBox(height: 10),
                _Step(n: 3, label: 'Ready to publish events'),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () => HelpCard.open(org.name),
              child: const Text('Need urgent approval? WhatsApp us'),
            ),
          ),
        ],
      );
    }
    if (org.isRejected) {
      return TCard(
        color: t.dangerContainer,
        borderColor: t.danger.withValues(alpha: 0.3),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.undo_rounded, color: t.danger),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'TickLO sent your society back',
                    style: context.text.titleMedium?.copyWith(color: t.danger),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Reason: ${org.reviewNote?.trim().isNotEmpty == true ? org.reviewNote!.trim() : 'not given'}',
              style: context.text.bodyMedium?.copyWith(color: t.danger),
            ),
            const SizedBox(height: 4),
            Text('Fix the details, then send it again.', style: context.text.bodySmall),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => context.push(AppRoutes.orgPage(org.slug, 'profile')),
                    child: const Text('Fix details'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: _busy ? null : _resubmit,
                    child: Text(_busy ? 'Sending…' : 'Send again'),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }
    if (org.isSuspended) {
      return Column(
        children: [
          TCard(
            color: t.dangerContainer,
            borderColor: t.danger.withValues(alpha: 0.3),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.gpp_bad_outlined, color: t.danger),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'This society is suspended',
                        style: context.text.titleMedium?.copyWith(color: t.danger),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'You cannot create events, sell tickets or change society settings right now.',
                  style: context.text.bodyMedium?.copyWith(color: t.danger),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                  child: Row(
                    children: [
                      Icon(Icons.qr_code_2_rounded, color: t.success),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Tickets already sold keep working at the gate, and attendees can still open their passes.',
                        ),
                      ),
                    ],
                  ),
                ),
                if (org.suspendedReason?.trim().isNotEmpty == true) ...[
                  const SizedBox(height: 10),
                  Text('Reason from TickLO', style: context.text.labelMedium?.copyWith(color: t.danger)),
                  Text(org.suspendedReason!.trim(), style: context.text.bodySmall),
                ],
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: t.danger, foregroundColor: Colors.white),
                    onPressed: () => HelpCard.open(org.name),
                    icon: const Icon(Icons.support_agent),
                    label: const Text('Contact TickLO support'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          TCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('What you can still do', style: context.text.titleMedium),
                const SizedBox(height: 4),
                _CanDo(
                  icon: Icons.qr_code_scanner,
                  title: 'Open gate scanner',
                  body: 'Check in people who already have tickets',
                  action: 'Open',
                  onTap: () => context.push(AppRoutes.eventDay),
                ),
                const Divider(height: 1),
                _CanDo(
                  icon: Icons.history,
                  title: 'View reports & history',
                  body: 'Read-only access to past sales and decisions',
                  action: 'View',
                  onTap: () => context.push(AppRoutes.orgPage(org.slug, 'history')),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          TCard(
            color: t.surfaceLow,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Locked while suspended',
                  style: context.text.labelLarge?.copyWith(color: context.colors.onSurfaceVariant),
                ),
                const SizedBox(height: 8),
                for (final label in const ['Create event', 'Edit payment accounts & team', 'Change society details'])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Icon(Icons.lock_outline, size: 18, color: context.colors.onSurfaceVariant),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            label,
                            style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
    }
    return const SizedBox.shrink();
  }
}

/// A row of "What you can still do" (design 113).
class _CanDo extends StatelessWidget {
  const _CanDo({required this.icon, required this.title, required this.body, required this.action, required this.onTap});
  final IconData icon;
  final String title;
  final String body;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      children: [
        Icon(icon, color: context.tokens.success),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: context.text.titleSmall),
              Text(body, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton(
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 38)),
          onPressed: onTap,
          child: Text(action),
        ),
      ],
    ),
  );
}

class _Step extends StatelessWidget {
  const _Step({required this.n, required this.label, this.done = false, this.current = false});
  final int n;
  final String label;
  final bool done;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final bg = done ? t.success : (current ? t.warning : t.surfaceLow);
    return Row(
      children: [
        CircleAvatar(
          radius: 12,
          backgroundColor: bg,
          child: Text(
            '$n',
            style: context.text.labelSmall?.copyWith(
              color: done || current ? Colors.white : context.colors.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: context.text.bodyMedium?.copyWith(
              fontWeight: current ? FontWeight.w700 : null,
              color: done || current ? null : context.colors.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
