import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ticklo/core/config/env.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/avatar.dart';
import 'package:ticklo/core/widgets/circle_icon_button.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/segmented_tabs.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/events/presentation/events_providers.dart';
import 'package:ticklo/features/events/presentation/widgets/event_card.dart';
import 'package:ticklo/features/events/presentation/widgets/share_sheet.dart';
import 'package:url_launcher/url_launcher.dart';

/// EVT-07 society profile: logo, about, links, upcoming and past events.
class SocietyScreen extends ConsumerStatefulWidget {
  const SocietyScreen({super.key, required this.idOrSlug});
  final String idOrSlug;

  @override
  ConsumerState<SocietyScreen> createState() => _SocietyScreenState();
}

class _SocietyScreenState extends ConsumerState<SocietyScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final page = ref.watch(societyPageProvider(widget.idOrSlug));
    final data = page.value;
    return Scaffold(
      appBar: TAppBar(
        title: 'Society profile',
        center: true,
        actions: [
          if (data != null)
            CircleIconButton(
              icon: Icons.ios_share_rounded,
              tooltip: 'Share',
              onPressed: () => showShareSheet(
                context,
                title: data.society.name,
                url: Env.site('/s/${data.society.slug}').toString(),
                message: '${data.society.name} on TickLO: upcoming events and tickets',
              ),
            ),
        ],
      ),
      body: page.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => MessageView(
          icon: Icons.wifi_off_rounded,
          title: 'Could not load this society',
          action: FilledButton(
            onPressed: () => ref.invalidate(societyPageProvider(widget.idOrSlug)),
            child: const Text('Try again'),
          ),
        ),
        data: (p) {
          if (p == null) return const MessageView(icon: Icons.search_off, title: 'Society not found');
          final s = p.society;
          final events = _tab == 0 ? p.upcoming : p.past;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            children: [
              TCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Avatar(name: s.name, url: s.logoUrl, size: 84, square: true),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(s.name, style: context.text.headlineSmall, textAlign: TextAlign.center),
                        ),
                        const SizedBox(width: 6),
                        Icon(Icons.verified_rounded, color: context.colors.primary, size: 20),
                      ],
                    ),
                    if (s.university != null)
                      Text(
                        s.university!.labelWithCity,
                        style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
                      ),
                    if (s.about?.trim().isNotEmpty == true) ...[
                      const SizedBox(height: 12),
                      Text(s.about!.trim(), style: context.text.bodyMedium, textAlign: TextAlign.center),
                    ],
                    if (p.links.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          for (final (label, url) in p.links)
                            ActionChip(
                              label: Text(label),
                              onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),
              SegmentedTabs(
                labels: ['Upcoming (${p.upcoming.length})', 'Past (${p.past.length})'],
                selected: _tab,
                onChanged: (i) => setState(() => _tab = i),
              ),
              const SizedBox(height: 14),
              if (events.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Text(
                    _tab == 0 ? 'No upcoming events right now.' : 'No past events yet.',
                    textAlign: TextAlign.center,
                    style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
                  ),
                )
              else
                for (final e in events) ...[EventRowCard(event: e), const SizedBox(height: 12)],
            ],
          );
        },
      ),
    );
  }
}
