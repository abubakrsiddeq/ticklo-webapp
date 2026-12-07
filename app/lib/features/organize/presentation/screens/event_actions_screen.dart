import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/error_box.dart';
import 'package:ticklo/core/widgets/field_label.dart';
import 'package:ticklo/core/widgets/info_banner.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/skeleton.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/organize/data/event_hub_repository.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/data/organize_repository.dart';
import 'package:ticklo/features/organize/domain/org_event.dart';
import 'package:ticklo/features/organize/presentation/widgets/org_form.dart';

/// ORG-11 / ORG-14 / D-128 Event actions (design 90): duplicate, move into a
/// festival, delete a draft, and cancel a live event (owner only).
class EventActionsScreen extends ConsumerWidget {
  const EventActionsScreen({super.key, required this.society, required this.event});
  final String society;
  final String event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (society: society, event: event);
    final hubAsync = ref.watch(eventHubProvider(key));
    final hub = hubAsync.value;
    if (hub == null) {
      return Scaffold(
        appBar: const TAppBar(title: 'Event actions', center: true),
        body: hubAsync.hasError
            ? MessageView(icon: Icons.error_outline, title: 'Could not open the event', body: actionError(hubAsync.error!))
            : const SingleChildScrollView(padding: EdgeInsets.all(20), child: SkeletonList(tall: true)),
      );
    }
    final e = hub.event;
    final now = DateTime.now();
    final festivals = [
      for (final f in ref.watch(orgHomeProvider(society)).value?.events ?? const <OrgEvent>[])
        if (f.isFestival && f.id != e.id && f.status != 'cancelled' && !f.endsAt.isBefore(now)) f,
    ];
    final canMove = e.status != 'cancelled' && !e.isFestival && hub.stats.totalTickets == 0 && festivals.isNotEmpty;
    return Scaffold(
      appBar: TAppBar(title: 'Event actions', subtitle: e.name, center: true),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          _Duplicate(hub: hub),
          if (canMove) ...[const SizedBox(height: 14), _Move(hub: hub, festivals: festivals)],
          if (e.isDraft) ...[const SizedBox(height: 14), _DeleteDraft(hub: hub)],
          if (e.isLive) ...[const SizedBox(height: 14), _Cancel(hub: hub)],
          if (e.status == 'cancelled') ...[
            const SizedBox(height: 14),
            InfoBanner(
              tone: PillTone.danger,
              icon: Icons.block,
              title: 'Cancelled${e.cancelledAt == null ? '' : ' on ${formatDate(e.cancelledAt!)}'}',
              body: e.cancelReason,
            ),
          ],
        ],
      ),
    );
  }
}

/// Runs an action with a busy state and an error; refreshes the society's events.
mixin _Runs<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  bool busy = false;
  String? error;

  Future<ApiResultLike?> run(String name, List<Object?> args) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final res = await ref.read(orgActionsProvider).run(name, args);
      unawaited(HapticFeedback.mediumImpact());
      return (redirect: res.redirect, message: res.message);
    } on Object catch (e) {
      if (mounted) setState(() => error = actionError(e));
      return null;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
}

typedef ApiResultLike = ({String? redirect, String? message});

/// The event slug in a website path `/org/<s>/events/<slug>/...`.
String? _eventSlugOf(String? path) => Uri.tryParse(path ?? '')?.pathSegments.elementAtOrNull(3);

class _Duplicate extends ConsumerStatefulWidget {
  const _Duplicate({required this.hub});
  final EventHub hub;

  @override
  ConsumerState<_Duplicate> createState() => _DuplicateState();
}

class _DuplicateState extends ConsumerState<_Duplicate> with _Runs {
  Future<void> _go() async {
    final h = widget.hub;
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final res = await run('events.duplicate', [h.org.slug, h.event.id]);
    if (res == null) return;
    ref.invalidate(orgHomeProvider(h.org.slug));
    messenger.showSnackBar(
      const SnackBar(content: Text('Copy created as a draft, one week later. Check its date before you send it.')),
    );
    final slug = _eventSlugOf(res.redirect);
    if (slug == null) return;
    router.pop();
    unawaited(router.pushReplacement(AppRoutes.orgEvent(h.org.slug, slug)));
    unawaited(router.push(AppRoutes.orgEvent(h.org.slug, slug, 'details')));
  }

  @override
  Widget build(BuildContext context) {
    return TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.copy_all_outlined, color: context.colors.onSurface),
              const SizedBox(width: 10),
              Expanded(child: Text('Duplicate event', style: context.text.titleMedium)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Creates a new draft with the same poster, ticket types, schedule and payment accounts, one week later.',
            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
          ),
          if (error != null) ...[const SizedBox(height: 10), ErrorBox(message: error!)],
          const SizedBox(height: 12),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: context.tokens.night,
              foregroundColor: context.tokens.onNight,
            ),
            onPressed: busy ? null : _go,
            child: Text(
              busy ? 'Copying…' : 'Duplicate ${widget.hub.event.name}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _Move extends ConsumerStatefulWidget {
  const _Move({required this.hub, required this.festivals});
  final EventHub hub;
  final List<OrgEvent> festivals;

  @override
  ConsumerState<_Move> createState() => _MoveState();
}

class _MoveState extends ConsumerState<_Move> with _Runs {
  late String _festival = widget.festivals.first.id;
  String _kind = 'workshop';

  Future<void> _go() async {
    final h = widget.hub;
    final f = widget.festivals.firstWhere((x) => x.id == _festival);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Move "${h.event.name}" into ${f.name}?'),
        content: const Text(
          'This event and its link are removed, so share the festival link instead. '
          'Its tickets, ticket form and printed tickets move with it.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep as it is')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Move')),
        ],
      ),
    );
    if (!(ok ?? false) || !mounted) return;
    final router = GoRouter.of(context);
    final res = await run('events.moveToFestival', [h.org.slug, h.event.id, _festival, _kind]);
    if (res == null) return;
    ref.invalidate(orgHomeProvider(h.org.slug));
    router.pop();
    unawaited(router.pushReplacement(AppRoutes.orgEvent(h.org.slug, f.slug)));
    unawaited(router.push(AppRoutes.orgEvent(h.org.slug, f.slug, 'schedule')));
  }

  @override
  Widget build(BuildContext context) {
    final single = widget.hub.sessionCount == 0;
    return TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.drive_file_move_outline, color: context.colors.onSurface),
              const SizedBox(width: 10),
              Expanded(child: Text('Move into a festival', style: context.text.titleMedium)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            single
                ? 'It becomes one session of the festival. Only before anyone books.'
                : 'Its competitions become sessions of the festival. Only before anyone books.',
            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          const FieldLabel('Festival'),
          DropdownButtonFormField<String>(
            initialValue: _festival,
            isExpanded: true,
            items: [
              for (final f in widget.festivals)
                DropdownMenuItem(
                  value: f.id,
                  child: Text('${f.name} (${formatEventRange(f.startsAt, f.endsAt)})', overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (v) => setState(() => _festival = v ?? _festival),
          ),
          if (single) ...[
            const SizedBox(height: 12),
            const FieldLabel('It becomes a'),
            ChoiceRow<String>(
              options: const [('workshop', 'Workshop'), ('concert', 'Night'), ('talk', 'Talk'), ('other', 'Other')],
              value: _kind,
              onChanged: (v) => setState(() => _kind = v),
            ),
          ],
          if (error != null) ...[const SizedBox(height: 10), ErrorBox(message: error!)],
          const SizedBox(height: 12),
          OutlinedButton(onPressed: busy ? null : _go, child: Text(busy ? 'Moving…' : 'Move into festival')),
        ],
      ),
    );
  }
}

class _DeleteDraft extends ConsumerStatefulWidget {
  const _DeleteDraft({required this.hub});
  final EventHub hub;

  @override
  ConsumerState<_DeleteDraft> createState() => _DeleteDraftState();
}

class _DeleteDraftState extends ConsumerState<_DeleteDraft> with _Runs {
  Future<void> _go() async {
    final h = widget.hub;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete "${h.event.name}"?'),
        content: const Text('The draft, its tickets and schedule are deleted. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: ctx.colors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (!(ok ?? false) || !mounted) return;
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final res = await run('events.deleteDraft', [h.org.slug, h.event.id]);
    if (res == null) return;
    ref.invalidate(orgHomeProvider(h.org.slug));
    messenger.showSnackBar(const SnackBar(content: Text('Draft deleted.')));
    router.pop();
    if (router.canPop()) {
      router.pop();
    } else {
      router.go(AppRoutes.orgHome(h.org.slug));
    }
  }

  @override
  Widget build(BuildContext context) {
    return TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Delete this draft', style: context.text.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Only drafts and sent back events can be deleted.',
            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
          ),
          if (error != null) ...[const SizedBox(height: 10), ErrorBox(message: error!)],
          const SizedBox(height: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: context.colors.error),
            onPressed: busy ? null : _go,
            icon: const Icon(Icons.delete_outline),
            label: Text(busy ? 'Deleting…' : 'Delete draft'),
          ),
        ],
      ),
    );
  }
}

class _Cancel extends ConsumerStatefulWidget {
  const _Cancel({required this.hub});
  final EventHub hub;

  @override
  ConsumerState<_Cancel> createState() => _CancelState();
}

class _CancelState extends ConsumerState<_Cancel> with _Runs {
  final _confirm = TextEditingController();
  final _reason = TextEditingController();

  @override
  void dispose() {
    _confirm.dispose();
    _reason.dispose();
    super.dispose();
  }

  bool get _ready =>
      _confirm.text.trim().toLowerCase() == widget.hub.event.name.trim().toLowerCase() &&
      _reason.text.trim().length >= 5;

  Future<void> _go() async {
    final h = widget.hub;
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    // The website's confirm word; the app asks for the event name instead (stronger).
    final res = await run('events.cancel', [
      h.org.slug,
      h.event.id,
      {'reason': _reason.text.trim(), 'confirm': 'CANCEL'},
    ]);
    if (res == null) return;
    final key = (society: h.org.slug, event: h.event.slug);
    ref
      ..invalidate(eventHubProvider(key))
      ..invalidate(orgEventProvider(key))
      ..invalidate(orgHomeProvider(h.org.slug));
    messenger.showSnackBar(SnackBar(content: Text(res.message ?? 'Event cancelled.')));
    nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.hub;
    final danger = context.tokens.danger;
    return TCard(
      borderColor: danger.withValues(alpha: 0.5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('Cancel event', style: context.text.titleMedium?.copyWith(color: danger))),
              const Pill('Owner only', tone: PillTone.danger, dense: true),
            ],
          ),
          const SizedBox(height: 10),
          if (!h.org.isOwner)
            Text(
              'Need to cancel this event? Only the society owner can do that.',
              style: context.text.bodyMedium,
            )
          else ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.tokens.dangerContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'All ${h.stats.totalTickets} ticket holders are emailed and their QR codes stop working. '
                'TickLO has no refund system: return payments yourself. This cannot be undone.',
                style: context.text.bodySmall?.copyWith(color: danger),
              ),
            ),
            const SizedBox(height: 12),
            LabeledField(
              label: 'Type "${h.event.name}" to confirm',
              controller: _confirm,
              hint: h.event.name,
              onChanged: (_) => setState(() {}),
            ),
            LabeledField(
              label: 'Reason and refund note for buyers',
              controller: _reason,
              maxLines: 3,
              hint: 'e.g. Postponed due to campus maintenance. Refunds will be sent via JazzCash within 3 days.',
              capitalization: TextCapitalization.sentences,
              formatters: [LengthLimitingTextInputFormatter(1000)],
              onChanged: (_) => setState(() {}),
            ),
            if (error != null) ...[ErrorBox(message: error!), const SizedBox(height: 10)],
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: danger),
              onPressed: busy || !_ready ? null : _go,
              child: Text(busy ? 'Cancelling…' : 'Cancel event & email buyers'),
            ),
          ],
        ],
      ),
    );
  }
}
