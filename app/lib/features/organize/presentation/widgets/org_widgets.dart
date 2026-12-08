import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/edge_state.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/organize/domain/org_event.dart';
import 'package:ticklo/features/organize/domain/org_logic.dart';
import 'package:url_launcher/url_launcher.dart';

/// Big navy money card ("Collected this month").
class MoneyCard extends StatelessWidget {
  const MoneyCard({super.key, required this.label, required this.paisa, this.sub, this.badge, this.icon});
  final String label;
  final int paisa;
  final String? sub;
  final String? badge;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      decoration: BoxDecoration(color: t.night, borderRadius: BorderRadius.circular(24)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(label, style: context.text.labelMedium?.copyWith(color: t.onNight.withValues(alpha: 0.8))),
              ),
              if (badge != null) Pill(badge!, tone: PillTone.brand, dense: true),
              if (icon != null) Icon(icon, color: t.nightAccent, size: 22),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatPkr(paisa, freeLabel: 'Rs 0'),
              style: context.text.displaySmall?.copyWith(color: t.onNight, fontWeight: FontWeight.w800),
            ),
          ),
          if (sub != null) ...[
            const SizedBox(height: 4),
            Text(sub!, style: context.text.bodySmall?.copyWith(color: t.onNight.withValues(alpha: 0.8))),
          ],
        ],
      ),
    );
  }
}

/// Small number tile in a bento grid.
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, this.sub, this.tone, this.onTap});
  final String label;
  final String value;
  final String? sub;

  /// danger (payments to check), success or warning; null is a plain card.
  final PillTone? tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (bg, fg, border) = switch (tone) {
      PillTone.danger => (t.dangerContainer, t.danger, t.danger.withValues(alpha: 0.25)),
      PillTone.success => (t.successContainer, t.success, t.success.withValues(alpha: 0.2)),
      PillTone.warning => (t.warningContainer, t.warning, t.warning.withValues(alpha: 0.25)),
      _ => (t.card, context.colors.onSurface, t.cardBorder),
    };
    return TCard(
      color: bg,
      borderColor: border,
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.labelMedium?.copyWith(
              color: tone == null ? context.colors.onSurfaceVariant : fg,
              fontWeight: tone == null ? FontWeight.w500 : FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: context.text.headlineSmall?.copyWith(color: fg, fontWeight: FontWeight.w800),
          ),
          if (sub != null)
            Text(
              sub!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
            ),
        ],
      ),
    );
  }
}

/// Two tiles side by side.
class TileRow extends StatelessWidget {
  const TileRow({super.key, required this.left, required this.right});
  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: left),
        const SizedBox(width: 10),
        Expanded(child: right),
      ],
    ),
  );
}

/// Coloured dot and label for an event's status.
class StatusDot extends StatelessWidget {
  const StatusDot({super.key, required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final d = eventDot(status);
    final color = switch (d.tone) {
      DotTone.live => t.success,
      DotTone.waiting => t.warning,
      DotTone.back => t.danger,
      DotTone.off => t.danger,
      DotTone.draft => t.neutral,
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          d.label,
          style: context.text.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

/// An event on Organize home: status, name, when, sold, payments badge.
class OrgEventRow extends StatelessWidget {
  const OrgEventRow({super.key, required this.event, required this.onTap});
  final OrgEvent event;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final e = event;
    final t = context.tokens;
    final now = DateTime.now();
    final String sub;
    if (e.status == 'rejected') {
      sub = e.reviewNote?.trim().isNotEmpty == true ? e.reviewNote!.trim() : 'Fix it and send it again';
    } else if (e.status == 'pending_review') {
      sub = '${formatDay(e.startsAt)} · Sent to TickLO';
    } else if (e.isDraft) {
      final next = nextSetupStep(e.format, e.setup);
      sub = '${formatDay(e.startsAt)} · ${next == null ? 'Ready to send' : 'Next: ${next.label.toLowerCase()}'}';
    } else {
      final cap = e.capacity > 0 ? ' / ${e.capacity}' : '';
      sub = '${formatRelativeDay(e.startsAt, now)} · ${e.sold}$cap sold';
    }
    return TCard(
      onTap: onTap,
      borderColor: e.status == 'rejected' ? t.danger.withValues(alpha: 0.35) : null,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatusDot(status: e.status),
                    if (e.pending > 0) Pill('${e.pending} to check', tone: PillTone.danger, dense: true),
                    if (e.isFestival) const Pill('Festival', dense: true),
                    if (e.isCompetition) const Pill('Competition', dense: true),
                    if (e.visibility == 'link_only') const Pill('Hidden', dense: true),
                  ],
                ),
                const SizedBox(height: 6),
                Text(e.name, style: context.text.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(
                  sub,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall?.copyWith(
                    color: e.status == 'rejected' ? t.danger : context.colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}

/// "Need help? WhatsApp the TickLO team."
class HelpCard extends StatelessWidget {
  const HelpCard({super.key, required this.societyName, this.title = 'Need help?'});
  final String societyName;
  final String title;

  static Future<void> open(String societyName) => launchUrl(
    Uri.parse(
      'https://wa.me/923206068300?text=${Uri.encodeComponent('Hi TickLO, I need help with my TickLO organizer dashboard. My society is $societyName.')}',
    ),
    mode: LaunchMode.externalApplication,
  );

  @override
  Widget build(BuildContext context) => TCard(
    child: Row(
      children: [
        Icon(Icons.forum_outlined, color: context.colors.onSurfaceVariant),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: context.text.titleSmall),
              Text(
                'WhatsApp the TickLO team',
                style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
              ),
            ],
          ),
        ),
        FilledButton.tonal(
          style: FilledButton.styleFrom(minimumSize: const Size(80, 38)),
          onPressed: () => open(societyName),
          child: const Text('WhatsApp us'),
        ),
      ],
    ),
  );
}

/// A task card on the to-do list.
class TaskCard extends StatelessWidget {
  const TaskCard({super.key, required this.task, required this.onTap});
  final DashboardTask task;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final fix = task.kind == TaskKind.fix;
    final day = task.kind == TaskKind.eventDay;
    final (bg, border) = fix
        ? (t.dangerContainer, t.danger.withValues(alpha: 0.3))
        : day
        ? (t.successContainer, t.success.withValues(alpha: 0.25))
        : (t.card, t.cardBorder);
    final buttonStyle = switch (task.kind) {
      TaskKind.payments => FilledButton.styleFrom(
        backgroundColor: t.danger,
        foregroundColor: Colors.white,
        minimumSize: const Size(70, 40),
      ),
      TaskKind.eventDay => FilledButton.styleFrom(minimumSize: const Size(70, 40)),
      TaskKind.fix => FilledButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: t.danger,
        minimumSize: const Size(60, 40),
      ),
      _ => FilledButton.styleFrom(
        backgroundColor: t.surfaceLow,
        foregroundColor: context.colors.onSurface,
        minimumSize: const Size(70, 40),
      ),
    };
    return TCard(
      color: bg,
      borderColor: border,
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: Row(
        children: [
          if (task.kind == TaskKind.payments) ...[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: t.danger, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(task.title, style: context.text.titleSmall?.copyWith(color: fix ? t.danger : null)),
                const SizedBox(height: 2),
                Text(
                  task.detail,
                  style: context.text.bodySmall?.copyWith(color: fix ? t.danger : context.colors.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(style: buttonStyle, onPressed: onTap, child: Text(task.action)),
        ],
      ),
    );
  }
}

/// Not on this society's team (design 124, D-142).
class OrgNotAllowedView extends StatelessWidget {
  const OrgNotAllowedView({super.key});

  @override
  Widget build(BuildContext context) => EdgeState(
    icon: Icons.block_rounded,
    title: 'Not allowed',
    body: 'Only the society Owner and Members can open this; ask the society Owner to add you to the team.',
    actionLabel: 'Go to Organize',
    onAction: () => context.go(AppRoutes.organize),
    danger: true,
  );
}
