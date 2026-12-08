import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/utils/pk_formats.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/organize/data/ambassadors_repository.dart';
import 'package:ticklo/features/organize/data/event_hub_repository.dart';
import 'package:ticklo/features/organize/domain/ambassador_logic.dart';
import 'package:ticklo/features/organize/presentation/screens/ambassadors_screen.dart';
import 'package:ticklo/features/organize/presentation/widgets/ambassador_sheets.dart';

/// AMB-09 / AMB-10 Add & applications (design 105): accept or decline
/// students who applied, add an ambassador (team member or outside person),
/// and change an existing ambassador's code or details.
class AmbassadorAddScreen extends StatelessWidget {
  const AmbassadorAddScreen({super.key, required this.society, required this.event});
  final String society;
  final String event;

  @override
  Widget build(BuildContext context) => AmbassadorScaffold(
    society: society,
    event: event,
    title: 'Add & applications',
    builder: (context, data, key) {
      final apps = data.pendingApps;
      final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          Text('Applications (${apps.length})', style: context.text.titleMedium),
          const SizedBox(height: 4),
          Text(
            data.settings.applicationsOpen
                ? 'Students apply from the event page. Accepted students get their own link and code.'
                : 'Applications are off. Turn on "Take applications" in the program settings to let students apply.',
            style: muted,
          ),
          const SizedBox(height: 10),
          if (apps.isEmpty)
            TCard(child: Text('No applications waiting.', style: context.text.bodyMedium))
          else
            for (final a in apps) ...[
              _ApplicationCard(app: a, data: data, eventKey: key),
              const SizedBox(height: 10),
            ],
          const SizedBox(height: 14),
          if (data.editable) ...[
            TCard(
              child: SellerSheet(data: data, eventKey: key, inline: true),
            ),
            const SizedBox(height: 18),
          ],
          if (data.rows.isNotEmpty) ...[
            Text('Edit an existing code', style: context.text.titleMedium),
            const SizedBox(height: 10),
            TCard(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Column(
                children: [
                  for (final (i, r) in data.rows.indexed) ...[
                    if (i > 0) const Divider(height: 1),
                    ListTile(
                      title: Text(r.name, style: context.text.titleSmall),
                      subtitle: Text(
                        ambassadorUrl(data.org.slug, data.event.slug, r.refCode).replaceFirst(RegExp('^https?://'), ''),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: monoStyle(size: 12, color: context.colors.onSurfaceVariant),
                      ),
                      trailing: Text(
                        r.refCode,
                        style: monoStyle(size: 14, weight: FontWeight.w700, color: context.colors.primary),
                      ),
                      onTap: data.editable
                          ? () => showFormSheet<void>(
                              context,
                              CodeSheet(eventKey: key, slug: data.org.slug, row: r),
                            )
                          : null,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      );
    },
  );
}

class _ApplicationCard extends ConsumerStatefulWidget {
  const _ApplicationCard({required this.app, required this.data, required this.eventKey});
  final AmbassadorApplication app;
  final AmbassadorData data;
  final EventKey eventKey;

  @override
  ConsumerState<_ApplicationCard> createState() => _ApplicationCardState();
}

class _ApplicationCardState extends ConsumerState<_ApplicationCard> {
  bool _busy = false;

  Future<void> _decide(bool approve) async {
    if (!approve) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Decline ${widget.app.name}?'),
          content: const Text('They see that the application was not accepted.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not now')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Decline')),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    setState(() => _busy = true);
    await runAmbassadorAction(context, ref, widget.eventKey, 'ambassadors.decideApplication', [
      widget.data.org.slug,
      widget.app.id,
      approve,
    ]);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.app;
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    return TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(a.name, style: context.text.titleSmall),
          Text(
            [formatPhone(a.phone), a.university, 'applied ${formatShortDateTime(a.createdAt)}']
                .whereType<String>()
                .where((s) => s.isNotEmpty)
                .join(' · '),
            style: muted,
          ),
          if (a.message?.isNotEmpty == true) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: context.tokens.surfaceLow, borderRadius: BorderRadius.circular(12)),
              child: Text('"${a.message}"', style: context.text.bodySmall?.copyWith(fontStyle: FontStyle.italic)),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                a.pastEvents > 0 ? Icons.verified_outlined : Icons.history,
                size: 16,
                color: a.pastEvents > 0 ? context.tokens.success : context.colors.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Expanded(child: Text(a.record, style: muted)),
            ],
          ),
          if (widget.data.editable) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 42)),
                    onPressed: _busy ? null : () => _decide(false),
                    child: const Text('Decline'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 42)),
                    onPressed: _busy ? null : () => _decide(true),
                    child: const Text('Accept'),
                  ),
                ),
              ],
            ),
          ] else
            const Align(alignment: Alignment.centerLeft, child: Pill('Event cancelled', dense: true)),
        ],
      ),
    );
  }
}
