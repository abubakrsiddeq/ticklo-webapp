import 'package:flutter/material.dart';

import 'package:ticklo/core/config/env.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/ticket_frame.dart';
import 'package:ticklo/features/tickets/domain/ticket.dart';
import 'package:ticklo/features/tickets/presentation/widgets/ticket_qr_view.dart';

/// The whole digital ticket as one picture, for "Share ticket" and "Save
/// image" (D-118): TickLO logo, event, the QR, holder and code. Drawn off
/// screen by widgetPng, never shown in the app itself.
class TicketShareCard extends StatelessWidget {
  const TicketShareCard({super.key, required this.ticket});
  final Ticket ticket;

  static const logo = AssetImage('assets/brand/logo.png');
  static const width = 380.0;

  @override
  Widget build(BuildContext context) {
    final t = ticket;
    final e = t.event;
    final tk = context.tokens;
    final bg = tk.surfaceLow;
    final site = Uri.parse(Env.siteUrl).host;
    return Container(
      width: width,
      color: bg,
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Image(image: logo, height: 26, filterQuality: FilterQuality.high),
              const Spacer(),
              Text('Digital ticket', style: context.text.labelMedium?.copyWith(color: context.colors.onSurfaceVariant)),
            ],
          ),
          const SizedBox(height: 16),
          TicketFrame(
            notchColor: bg,
            header: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Pill(t.isMultiUse ? 'Active' : 'Valid', tone: PillTone.brand, dense: true),
                    const Spacer(),
                    Flexible(
                      child: Text(
                        e.societyName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall?.copyWith(color: tk.onNight.withValues(alpha: 0.75)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(e.name, style: context.text.headlineSmall?.copyWith(color: tk.onNight)),
                const SizedBox(height: 6),
                Text(
                  formatWhen(e.startsAt, e.endsAt),
                  style: context.text.bodyMedium?.copyWith(color: tk.onNight.withValues(alpha: 0.85)),
                ),
                if (e.venue?.isNotEmpty == true)
                  Text(e.venue!, style: context.text.bodyMedium?.copyWith(color: tk.onNight.withValues(alpha: 0.85))),
              ],
            ),
            body: Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 22),
              child: Column(
                children: [
                  TicketQrView(ticket: t),
                  const SizedBox(height: 14),
                  Text(
                    t.holderName ?? t.ticketTypeName,
                    style: context.text.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  if (t.holderName != null)
                    Text(
                      t.ticketTypeName,
                      style: context.text.titleSmall?.copyWith(color: context.colors.primary),
                      textAlign: TextAlign.center,
                    ),
                  const SizedBox(height: 4),
                  Text('#${t.code}', style: monoStyle(size: 14, color: context.colors.onSurfaceVariant)),
                  if (t.requiresStudentCard) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: tk.warningContainer, borderRadius: BorderRadius.circular(12)),
                      child: Row(
                        children: [
                          Icon(Icons.badge_outlined, color: tk.warning, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Bring your university student card to the gate',
                              style: context.text.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            t.isMultiUse
                ? 'Show this QR at the gate of each session.'
                : 'Show this QR at the gate. It lets one person in, once.',
            textAlign: TextAlign.center,
            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          Text(
            site,
            textAlign: TextAlign.center,
            style: context.text.labelSmall?.copyWith(color: context.colors.primary),
          ),
        ],
      ),
    );
  }
}
