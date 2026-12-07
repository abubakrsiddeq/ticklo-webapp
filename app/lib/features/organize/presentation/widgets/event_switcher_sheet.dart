import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/features/organize/data/organize_repository.dart';
import 'package:ticklo/features/organize/domain/org_event.dart';
import 'package:ticklo/features/organize/domain/org_logic.dart';
import 'package:ticklo/features/organize/presentation/widgets/org_widgets.dart';

/// Switch to another event of the same society (EventSwitcher on the website).
Future<void> showEventSwitcher(BuildContext context, {required String society, required String current}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _EventSwitcher(society: society, current: current),
    );

class _EventSwitcher extends ConsumerWidget {
  const _EventSwitcher({required this.society, required this.current});
  final String society;
  final String current;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final home = ref.watch(orgHomeProvider(society));
    final events = home.value?.events ?? const <OrgEvent>[];
    final groups = splitEvents(events, DateTime.now());
    void open(OrgEvent e) {
      Navigator.of(context).pop();
      if (e.slug == current) return;
      context.pushReplacement(AppRoutes.orgEvent(society, e.slug));
    }

    Widget group(String title, List<OrgEvent> list) => list.isEmpty
        ? const SizedBox.shrink()
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 4),
                child: Text(title, style: context.text.titleSmall?.copyWith(color: context.colors.onSurfaceVariant)),
              ),
              for (final e in list)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  leading: StatusDot(status: e.status),
                  minLeadingWidth: 12,
                  selected: e.slug == current,
                  title: Text(e.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(formatDay(e.startsAt)),
                  trailing: e.slug == current
                      ? Icon(Icons.check_circle_outline, color: context.colors.primary)
                      : (e.pending > 0
                            ? Text('${e.pending} to check', style: TextStyle(color: context.tokens.danger))
                            : null),
                  onTap: () => open(e),
                ),
            ],
          );

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
        child: home.isLoading && events.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              )
            : ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                children: [
                  Text('Switch event', style: context.text.headlineSmall),
                  group('Live and upcoming', groups.upcoming),
                  group('Drafts', groups.drafts),
                  group('Past', groups.past),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      context.push(AppRoutes.newEvent(society));
                    },
                    icon: const Icon(Icons.add),
                    label: const Text('New event'),
                  ),
                ],
              ),
      ),
    );
  }
}
