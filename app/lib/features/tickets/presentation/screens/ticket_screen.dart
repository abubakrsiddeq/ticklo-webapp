import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:share_plus/share_plus.dart';

import 'package:ticklo/core/theme/app_colors.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/circle_icon_button.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/offline_banner.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/core/widgets/ticket_frame.dart';
import 'package:ticklo/features/tickets/domain/ticket.dart';
import 'package:ticklo/features/tickets/presentation/tickets_providers.dart';
import 'package:ticklo/features/tickets/presentation/widgets/ticket_qr_view.dart';

/// TKT-02..TKT-05: a ticket with its QR, from the saved copy (no internet
/// needed). Swipe between the tickets of the same order. The screen goes to
/// full brightness while a QR is shown so the gate scanner reads it quickly.
class TicketScreen extends ConsumerStatefulWidget {
  const TicketScreen({super.key, required this.ticketId});
  final String ticketId;

  @override
  ConsumerState<TicketScreen> createState() => _TicketScreenState();
}

class _TicketScreenState extends ConsumerState<TicketScreen> {
  bool _bright = false;
  PageController? _pages;
  late String _currentId = widget.ticketId;

  @override
  void dispose() {
    _pages?.dispose();
    if (_bright) unawaited(_resetBrightness());
    super.dispose();
  }

  Future<void> _resetBrightness() async {
    try {
      await ScreenBrightness.instance.resetApplicationScreenBrightness();
    } on Object {
      // Not supported on this device: nothing to undo.
    }
  }

  void _setBright(bool on) {
    if (on == _bright) return;
    _bright = on;
    unawaited(() async {
      try {
        on
            ? await ScreenBrightness.instance.setApplicationScreenBrightness(1)
            : await ScreenBrightness.instance.resetApplicationScreenBrightness();
      } on Object {
        // Not supported on this device: the QR still shows.
      }
    }());
  }

  /// The QR as a PNG (white background, navy modules) for sharing or saving.
  Future<void> _shareQr(Ticket t, {required bool save}) async {
    final token = t.qrToken;
    if (token == null) return;
    final painter = QrPainter(
      data: token,
      version: QrVersions.auto,
      errorCorrectionLevel: QrErrorCorrectLevel.M,
      eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: TickloColors.navy),
      dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: TickloColors.navy),
    );
    const size = 900.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..drawRect(const Rect.fromLTWH(0, 0, size, size), Paint()..color = Colors.white);
    canvas.translate(60, 60);
    painter.paint(canvas, const Size(size - 120, size - 120));
    final image = await recorder.endRecording().toImage(size.toInt(), size.toInt());
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    if (bytes == null) return;
    final file = XFile.fromData(bytes.buffer.asUint8List(), name: 'ticket-${t.code}.png', mimeType: 'image/png');
    await SharePlus.instance.share(
      ShareParams(
        files: [file],
        text: save
            ? null
            : '${t.event.name}: ticket for ${t.holderName ?? t.ticketTypeName}. Show this QR at the gate. Each ticket works once.',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(myTicketsProvider);
    final data = async.value;
    final first = data?.byId(widget.ticketId);

    ref.listen(ticketLiveUpdatesProvider(_currentId), (_, next) {
      final row = next.value;
      if (row != null) unawaited(ref.read(myTicketsProvider.notifier).applyLiveUpdate(_currentId, row));
    });

    if (data == null && async.hasError) {
      return Scaffold(
        appBar: AppBar(),
        body: MessageView(
          icon: Icons.wifi_off_outlined,
          title: 'Could not load this ticket',
          body: 'Connect to the internet once. After that it also opens without internet.',
          action: FilledButton(onPressed: () => ref.invalidate(myTicketsProvider), child: const Text('Try again')),
        ),
      );
    }
    if (data == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (first == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const MessageView(
          icon: Icons.search_off,
          title: 'Ticket not found',
          body: 'It is not one of your tickets, or it was removed.',
        ),
      );
    }

    final siblings = first.orderId == null
        ? [first]
        : (data.tickets.where((t) => t.orderId == first.orderId).toList()
            ..sort((a, b) => a.createdAt.compareTo(b.createdAt)));
    final startIndex = siblings.indexWhere((t) => t.id == widget.ticketId).clamp(0, siblings.length - 1);
    _pages ??= PageController(initialPage: startIndex);
    final index = siblings.indexWhere((t) => t.id == _currentId).clamp(0, siblings.length - 1);
    final current = siblings[index];

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _setBright(current.display == TicketDisplay.qr);
    });

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: [
                  CircleIconButton(icon: Icons.close, tooltip: 'Close', onPressed: () => context.pop()),
                  const Spacer(),
                  if (current.display == TicketDisplay.qr)
                    const Pill('Brightness: Full', tone: PillTone.outline, icon: Icons.brightness_high_rounded),
                  const Spacer(),
                  SizedBox(
                    width: 40,
                    child: Text(
                      '${index + 1} of ${siblings.length}',
                      textAlign: TextAlign.right,
                      style: context.text.labelMedium,
                    ),
                  ),
                ],
              ),
            ),
            if (data.isOffline)
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: OfflineBanner(
                  message: 'No internet. This QR is saved on your phone and still works at the gate.',
                ),
              ),
            Expanded(
              child: PageView.builder(
                controller: _pages,
                itemCount: siblings.length,
                onPageChanged: (i) => setState(() => _currentId = siblings[i].id),
                itemBuilder: (context, i) => SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: Column(
                    children: [
                      _TicketView(ticket: siblings[i]),
                      if (siblings[i].isMultiUse) ...[const SizedBox(height: 16), _Sessions(ticket: siblings[i])],
                    ],
                  ),
                ),
              ),
            ),
            if (siblings.length > 1)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(80, 40)),
                      onPressed: index == 0
                          ? null
                          : () => _pages!.previousPage(
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeOut,
                            ),
                      icon: const Icon(Icons.chevron_left),
                      label: const Text('Prev'),
                    ),
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < siblings.length; i++)
                            Container(
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: i == index ? context.colors.primary : context.colors.outlineVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(80, 40)),
                      onPressed: index == siblings.length - 1
                          ? null
                          : () => _pages!.nextPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [Text('Next'), Icon(Icons.chevron_right)],
                      ),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: current.qrToken == null ? null : () => _shareQr(current, save: false),
                      icon: const Icon(Icons.share_outlined),
                      label: const Text('Share QR'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: current.qrToken == null ? null : () => _shareQr(current, save: true),
                      icon: const Icon(Icons.download_rounded),
                      label: const Text('Save image'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TicketView extends StatelessWidget {
  const _TicketView({required this.ticket});
  final Ticket ticket;

  @override
  Widget build(BuildContext context) {
    final t = ticket;
    final e = t.event;
    final t2 = context.tokens;
    final (pill, tone) = switch (t.display) {
      TicketDisplay.used => (
        t.checkedInAt != null ? 'Used at ${formatTime(t.checkedInAt!)}' : 'Used',
        PillTone.neutral,
      ),
      TicketDisplay.cancelled => ('Cancelled', PillTone.danger),
      _ => (t.isMultiUse ? 'Active' : 'Valid', PillTone.brand),
    };
    return TicketFrame(
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Pill(pill, tone: tone, dense: true),
              const Spacer(),
              Text(
                t.display == TicketDisplay.qr ? 'Works offline' : e.societyName,
                style: context.text.bodySmall?.copyWith(color: t2.onNight.withValues(alpha: 0.75)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(e.name, style: context.text.headlineSmall?.copyWith(color: t2.onNight)),
          const SizedBox(height: 6),
          Text(
            formatWhen(e.startsAt, e.endsAt),
            style: context.text.bodyMedium?.copyWith(color: t2.onNight.withValues(alpha: 0.85)),
          ),
          if (e.venue?.isNotEmpty == true)
            Text(e.venue!, style: context.text.bodyMedium?.copyWith(color: t2.onNight.withValues(alpha: 0.85))),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 22),
        child: Column(
          children: [
            TicketQrView(ticket: t),
            const SizedBox(height: 14),
            Text(t.holderName ?? t.ticketTypeName, style: context.text.headlineSmall, textAlign: TextAlign.center),
            if (t.holderName != null)
              Text(t.ticketTypeName, style: context.text.titleSmall?.copyWith(color: context.colors.primary)),
            const SizedBox(height: 4),
            SelectableText('#${t.code}', style: monoStyle(size: 14, color: context.colors.onSurfaceVariant)),
            if (t.requiresStudentCard && t.display == TicketDisplay.qr) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: t2.warningContainer, borderRadius: BorderRadius.circular(14)),
                child: Row(
                  children: [
                    Icon(Icons.badge_outlined, color: t2.warning),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Bring your university student card to show at the gate',
                        style: context.text.bodySmall?.copyWith(fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// "This ticket opens": the festival sessions with a tick once entered.
class _Sessions extends ConsumerWidget {
  const _Sessions({required this.ticket});
  final Ticket ticket;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(ticketSessionsProvider(ticket.id));
    final list = sessions.value;
    final now = DateTime.now();
    final nextId = list
        ?.where((s) => s.enteredAt == null && s.startsAt.isAfter(now.subtract(const Duration(hours: 4))))
        .firstOrNull
        ?.id;
    return TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('This ticket opens', style: context.text.titleMedium)),
              if (list != null)
                Text(
                  '${list.where((s) => s.enteredAt != null).length} of ${list.length} entered',
                  style: context.text.labelSmall,
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'The QR stays active for every remaining session.',
            style: context.text.bodySmall?.copyWith(color: context.colors.primary),
          ),
          const SizedBox(height: 10),
          if (list == null)
            Text(
              sessions.hasError ? 'Connect to the internet to see which sessions you entered.' : 'Loading…',
              style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
            )
          else
            for (final s in list)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: s.enteredAt != null
                      ? context.tokens.surfaceLow
                      : (s.id == nextId ? context.tokens.successContainer : context.tokens.card),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: s.id == nextId ? context.colors.primary : context.colors.outlineVariant),
                ),
                child: Row(
                  children: [
                    Icon(
                      s.enteredAt != null
                          ? Icons.check_circle
                          : (s.id == nextId ? Icons.qr_code_2_rounded : Icons.schedule),
                      color: s.enteredAt != null || s.id == nextId ? context.colors.primary : context.colors.outline,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.name, style: context.text.titleSmall),
                          Text(
                            s.enteredAt != null
                                ? 'Entered at ${formatTime(s.enteredAt!)}'
                                : '${formatDay(s.startsAt)}, ${formatTime(s.startsAt)}${s.venue == null ? '' : ' · ${s.venue}'}',
                            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    if (s.enteredAt != null)
                      Text('Entered', style: context.text.labelSmall?.copyWith(color: context.colors.primary))
                    else if (s.id == nextId)
                      Text('Next', style: context.text.labelSmall?.copyWith(color: context.colors.primary)),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
