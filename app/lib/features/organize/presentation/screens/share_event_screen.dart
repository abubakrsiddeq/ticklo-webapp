import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import 'package:ticklo/core/config/env.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/qr_png.dart';
import 'package:ticklo/core/widgets/copy_chip.dart';
import 'package:ticklo/core/widgets/info_banner.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/skeleton.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/ambassador/presentation/share_helpers.dart' show shareOnWhatsApp;
import 'package:ticklo/features/events/data/event_page_repository.dart';
import 'package:ticklo/features/events/domain/event_page.dart';
import 'package:ticklo/features/events/domain/event_ticket_type.dart';
import 'package:ticklo/features/events/domain/festival_session.dart';
import 'package:ticklo/features/organize/data/event_hub_repository.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/domain/org.dart';
import 'package:ticklo/features/organize/domain/org_event.dart';
import 'package:ticklo/features/organize/domain/session_logic.dart';
import 'package:ticklo/features/organize/domain/share_logic.dart';
import 'package:url_launcher/url_launcher.dart';

/// One page that can be shared: the event itself or one of its sessions.
typedef ShareTarget = ({String key, String label, String title, String byline, String when, String? venue, String url, ShareOffer offer});

/// The event and its sessions as share targets with what each offers now (ShareEventButton).
List<ShareTarget> shareTargets(Org org, OrgEvent event, EventPage? page, DateTime now) {
  final url = Env.site('/e/${org.slug}/${event.slug}').toString();
  final paused = (page?.paused ?? false) || org.isSuspended;
  final types = [
    for (final t in page?.ticketTypes ?? const <EventTicketType>[])
      (
        ticket: (pricePaisa: t.priceNow(now), remaining: t.remaining, sale: page!.saleOf(t, now)),
        all: t.allSessions,
        ids: t.sessionIds,
      ),
  ];
  final sessions = page?.sessions ?? const <FestivalSession>[];
  ShareOffer competition(DateTime ends, bool full) =>
      !paused && now.isBefore(ends) && !full ? const ShareOffer(OfferKind.register) : const ShareOffer(OfferKind.info);
  final competitions = sessions.where((s) => s.isCompetition).toList();
  final eventOffer = paused
      ? const ShareOffer(OfferKind.info)
      : types.isEmpty &&
            competitions.any((s) => competition(s.registrationEndsAt ?? s.startsAt, s.full).kind == OfferKind.register)
      ? const ShareOffer(OfferKind.register)
      : shareOffer([for (final t in types) t.ticket]);
  return [
    (
      key: 'event',
      label: sessions.isEmpty
          ? event.name
          : 'Whole ${event.isCompetition ? 'competition' : (event.isFestival ? 'festival' : 'event')}: ${event.name}',
      title: event.name,
      byline: 'by ${org.name}',
      when: shareWhen(event.startsAt, event.endsAt),
      venue: event.venue,
      url: url,
      offer: eventOffer,
    ),
    for (final s in sessions)
      if (!s.endsAt.isBefore(now))
        (
          key: s.id,
          label: '${sessionKindLabel(s.kind)}: ${s.name}',
          title: s.name,
          byline: 'Part of ${event.name} by ${org.name}',
          when: shareWhen(s.startsAt, s.endsAt),
          venue: (s.venue?.isNotEmpty ?? false) ? s.venue : event.venue,
          url: s.slug == null ? url : '$url/s/${s.slug}',
          offer: paused
              ? const ShareOffer(OfferKind.info)
              : s.isCompetition
              ? competition(s.registrationEndsAt ?? s.startsAt, s.full)
              : shareOffer([
                  for (final t in types)
                    if ((t.all && s.passAccess) || t.ids.contains(s.id)) t.ticket,
                ]),
        ),
  ];
}

/// D-091 Share event (design 88): what to share, the link, a WhatsApp message
/// that adapts to what is on sale, other apps, and a QR for a stall.
class ShareEventScreen extends ConsumerStatefulWidget {
  const ShareEventScreen({super.key, required this.society, required this.event});
  final String society;
  final String event;

  @override
  ConsumerState<ShareEventScreen> createState() => _ShareEventScreenState();
}

class _ShareEventScreenState extends ConsumerState<ShareEventScreen> {
  String _key = 'event';

  @override
  Widget build(BuildContext context) {
    final ev = ref.watch(orgEventProvider((society: widget.society, event: widget.event)));
    final e = ev.value;
    final page = e == null ? null : ref.watch(eventPageProvider(e.event.id));
    if (e == null || (page?.isLoading ?? true)) {
      return Scaffold(
        appBar: const TAppBar(title: 'Share event', center: true),
        body: ev.hasError
            ? MessageView(icon: Icons.error_outline, title: 'Could not open the event', body: actionError(ev.error!))
            : const SingleChildScrollView(padding: EdgeInsets.all(20), child: SkeletonList(tall: true)),
      );
    }
    final event = e.event;
    final now = DateTime.now();
    final over = event.status == 'cancelled' || event.endsAt.isBefore(now);
    if (!event.isLive || over) {
      return Scaffold(
        appBar: const TAppBar(title: 'Share event', center: true),
        body: MessageView(
          icon: over ? Icons.event_busy_outlined : Icons.hourglass_top_rounded,
          title: over ? 'Nothing to share' : 'Share after approval',
          body: over
              ? 'This event is cancelled or over.'
              : 'You can share the event once TickLO approves it. Until then its link only works for your team.',
        ),
      );
    }
    final targets = shareTargets(e.org, event, page?.value, now);
    final t = targets.firstWhere((x) => x.key == _key, orElse: () => targets.first);
    final plain = shareText(
      title: t.title,
      byline: t.byline,
      when: t.when,
      venue: t.venue,
      url: t.url,
      offer: t.offer,
    );
    final bold = shareText(
      title: t.title,
      byline: t.byline,
      when: t.when,
      venue: t.venue,
      url: t.url,
      offer: t.offer,
      bold: true,
    );
    final display = t.url.replaceFirst(RegExp('^https?://'), '');
    return Scaffold(
      appBar: TAppBar(title: 'Share event', subtitle: event.name, center: true),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          if (page?.value?.paused ?? false) ...[
            const InfoBanner(
              tone: PillTone.warning,
              icon: Icons.pause_circle_outline,
              title: 'Sales are paused',
              body: 'People can see the event but cannot book right now.',
            ),
            const SizedBox(height: 14),
          ],
          if (targets.length > 1) ...[
            Text('What to share', style: context.text.titleSmall),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              initialValue: t.key,
              isExpanded: true,
              items: [
                for (final x in targets)
                  DropdownMenuItem(value: x.key, child: Text(x.label, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => setState(() => _key = v ?? 'event'),
            ),
            const SizedBox(height: 14),
          ],
          TCard(
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            child: Row(
              children: [
                Expanded(child: Text(display, maxLines: 1, overflow: TextOverflow.ellipsis, style: monoStyle(size: 14))),
                const SizedBox(width: 8),
                CopyChip(value: t.url, filled: true),
              ],
            ),
          ),
          const SizedBox(height: 14),
          TCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: Text('WhatsApp message', style: context.text.titleSmall)),
                    Text(
                      'Adapts automatically',
                      style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Align(alignment: Alignment.centerLeft, child: Pill(t.offer.label, tone: PillTone.night)),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: context.tokens.successContainer.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(plain, style: context.text.bodyMedium),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFF128C4A)),
                  onPressed: () => shareOnWhatsApp(bold),
                  icon: const Icon(Icons.chat_rounded),
                  label: const Text('Share on WhatsApp'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (final (i, (label, onTap)) in <(String, VoidCallback)>[
                      (
                        'Facebook',
                        () => launchUrl(Uri.parse(facebookShareUrl(t.url)), mode: LaunchMode.externalApplication),
                      ),
                      (
                        'LinkedIn',
                        () => launchUrl(Uri.parse(linkedinShareUrl(t.url)), mode: LaunchMode.externalApplication),
                      ),
                      ('More apps', () => SharePlus.instance.share(ShareParams(text: plain, subject: t.title))),
                    ].indexed) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.tonal(
                          style: FilledButton.styleFrom(minimumSize: const Size(0, 44), padding: EdgeInsets.zero),
                          onPressed: onTap,
                          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          TCard(
            child: Column(
              children: [
                _Qr(url: t.url, size: 170),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonal(
                        style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
                        onPressed: () => _shareQr(t),
                        child: const Text('Save QR image'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 46),
                          backgroundColor: context.tokens.night,
                          foregroundColor: context.tokens.onNight,
                        ),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            fullscreenDialog: true,
                            builder: (_) => _StallQr(title: t.title, url: t.url, display: display),
                          ),
                        ),
                        child: const Text('Full screen stall'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _shareQr(ShareTarget t) async {
    final png = await qrPng(t.url);
    if (png == null) return;
    final slug = t.title.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');
    await SharePlus.instance.share(
      ShareParams(files: [XFile.fromData(png, name: 'ticklo-$slug-qr.png', mimeType: 'image/png')]),
    );
  }
}

class _Qr extends StatelessWidget {
  const _Qr({required this.url, required this.size});
  final String url;
  final double size;

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF0A1F33);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.colors.outlineVariant),
      ),
      child: QrImageView(
        data: url,
        size: size,
        backgroundColor: Colors.white,
        errorCorrectionLevel: QrErrorCorrectLevel.M,
        eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: navy),
        dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: navy),
      ),
    );
  }
}

/// A big QR to put on a laptop or phone at a stall.
class _StallQr extends StatelessWidget {
  const _StallQr({required this.title, required this.url, required this.display});
  final String title;
  final String url;
  final String display;

  @override
  Widget build(BuildContext context) {
    final side = MediaQuery.sizeOf(context).shortestSide * 0.7;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(backgroundColor: Colors.white, foregroundColor: Colors.black, elevation: 0),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Text(
                title,
                textAlign: TextAlign.center,
                style: context.text.headlineMedium?.copyWith(color: const Color(0xFF0A1F33)),
              ),
              const SizedBox(height: 6),
              Text(
                'Scan to get your ticket on TickLO',
                style: context.text.bodyLarge?.copyWith(color: Colors.black54),
              ),
              const SizedBox(height: 24),
              _Qr(url: url, size: side),
              const SizedBox(height: 16),
              Text(display, style: monoStyle(size: 15, color: Colors.black87)),
            ],
          ),
        ),
      ),
    );
  }
}
