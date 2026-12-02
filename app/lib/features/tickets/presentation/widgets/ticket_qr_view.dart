import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:ticklo/core/theme/app_colors.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/features/tickets/domain/ticket.dart';

/// The QR to show at the gate, or why there is none (used, cancelled, not
/// saved yet). Drawn on the phone from the saved token: no internet needed.
class TicketQrView extends StatelessWidget {
  const TicketQrView({super.key, required this.ticket});
  final Ticket ticket;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return switch (ticket.display) {
      TicketDisplay.qr => Container(
        constraints: const BoxConstraints(maxWidth: 260),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          // Always white behind the QR, also in dark mode, so every scanner reads it.
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: TickloColors.outlineVariant),
        ),
        child: QrImageView(
          data: ticket.qrToken!,
          // Same settings as web/lib/qr.ts
          errorCorrectionLevel: QrErrorCorrectLevel.M,
          backgroundColor: Colors.white,
          padding: const EdgeInsets.all(6),
          eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: TickloColors.navy),
          dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: TickloColors.navy),
          semanticsLabel: 'Ticket QR code, show this at the gate',
        ),
      ),
      TicketDisplay.used => _StateBox(
        icon: Icons.check_rounded,
        title: 'Checked in',
        body: ticket.checkedInAt != null ? 'Used at ${formatTime(ticket.checkedInAt!)}' : 'This ticket was used.',
        bg: t.surfaceLow,
        fg: context.colors.primary,
        filledIcon: true,
      ),
      TicketDisplay.cancelled => _StateBox(
        icon: Icons.block_rounded,
        title: 'Not valid',
        body: ticket.event.isCancelled ? 'The event was cancelled.' : 'This ticket was cancelled.',
        bg: t.dangerContainer,
        fg: t.danger,
      ),
      TicketDisplay.qrMissing => _StateBox(
        icon: Icons.cloud_download_outlined,
        title: 'QR not saved yet',
        body: 'Connect to the internet once and pull down on My tickets. Then it works offline.',
        bg: t.infoContainer,
        fg: t.info,
      ),
    };
  }
}

class _StateBox extends StatelessWidget {
  const _StateBox({
    required this.icon,
    required this.title,
    required this.body,
    required this.bg,
    required this.fg,
    this.filledIcon = false,
  });
  final IconData icon;
  final String title;
  final String body;
  final Color bg;
  final Color fg;
  final bool filledIcon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 220,
      height: 220,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: context.colors.outlineVariant),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(color: filledIcon ? fg : Colors.transparent, shape: BoxShape.circle),
            child: Icon(icon, size: filledIcon ? 30 : 48, color: filledIcon ? Colors.white : fg),
          ),
          const SizedBox(height: 12),
          Text(title, style: context.text.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: 4),
          Text(body, style: context.text.bodySmall, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
