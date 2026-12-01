import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:ticklo/core/theme/app_colors.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/features/tickets/domain/ticket.dart';

/// The QR to show at the gate, or why there is none (used, cancelled, not
/// saved yet). Drawn on the phone from the saved token: no internet needed.
class TicketQrView extends StatelessWidget {
  const TicketQrView({super.key, required this.ticket});
  final Ticket ticket;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return switch (ticket.display) {
      TicketDisplay.qr => Column(
        children: [
          Container(
            constraints: const BoxConstraints(maxWidth: 340),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              // Always white behind the QR, also in dark mode, so every scanner reads it.
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: TickloColors.green, width: 4),
            ),
            child: QrImageView(
              data: ticket.qrToken!,
              // Same settings as web/lib/qr.ts
              errorCorrectionLevel: QrErrorCorrectLevel.M,
              backgroundColor: Colors.white,
              padding: const EdgeInsets.all(8),
              eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: TickloColors.navy),
              dataModuleStyle: const QrDataModuleStyle(
                dataModuleShape: QrDataModuleShape.square,
                color: TickloColors.navy,
              ),
              semanticsLabel: 'Ticket QR code, show this at the gate',
            ),
          ),
          const SizedBox(height: 12),
          SelectableText(
            ticket.code,
            style: theme.textTheme.titleMedium?.copyWith(fontFamily: 'monospace', letterSpacing: 3),
          ),
        ],
      ),
      TicketDisplay.used => _StateBox(
        icon: Icons.check_circle_outline,
        title: ticket.checkedInAt != null ? 'Used at ${formatTime(ticket.checkedInAt!)}' : 'Used',
        body: 'This ticket has been checked in.',
        color: theme.colorScheme.onSurfaceVariant,
      ),
      TicketDisplay.cancelled => _StateBox(
        icon: Icons.cancel_outlined,
        title: 'Cancelled',
        body: ticket.event.isCancelled
            ? 'The event was cancelled. This ticket is not valid.'
            : 'This ticket was cancelled and is not valid.',
        color: theme.colorScheme.error,
      ),
      TicketDisplay.qrMissing => _StateBox(
        icon: Icons.cloud_download_outlined,
        title: 'QR not saved yet',
        body:
            'Connect to the internet once and pull down on My tickets. After that the QR '
            'stays on this phone and works without internet.',
        color: theme.colorScheme.primary,
      ),
    };
  }
}

class _StateBox extends StatelessWidget {
  const _StateBox({required this.icon, required this.title, required this.body, required this.color});
  final IconData icon;
  final String title;
  final String body;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 340),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(24)),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 64, color: color),
            const SizedBox(height: 12),
            Text(title, style: theme.textTheme.headlineSmall, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(body, style: theme.textTheme.bodyMedium, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
