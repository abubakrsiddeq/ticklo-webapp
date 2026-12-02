import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/segmented_tabs.dart';
import 'package:ticklo/features/account/data/profile_repository.dart';
import 'package:ticklo/features/events/data/events_repository.dart';

/// Event types of the search (web /events, D-070).
const eventTypes = <(String, String)>[
  ('', 'All'),
  ('festival', 'Festivals'),
  ('competition', 'Competitions'),
  ('concert', 'Concerts and nights'),
  ('workshop', 'Workshops'),
];

String typeLabel(String key) => eventTypes.firstWhere((t) => t.$1 == key, orElse: () => ('', key)).$2;

/// Bottom sheet with university, type and when; returns the new filters.
Future<EventFilters?> showFilterSheet(BuildContext context, EventFilters current) => showModalBottomSheet<EventFilters>(
  context: context,
  isScrollControlled: true,
  builder: (_) => _FilterSheet(initial: current),
);

class _FilterSheet extends ConsumerStatefulWidget {
  const _FilterSheet({required this.initial});
  final EventFilters initial;

  @override
  ConsumerState<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends ConsumerState<_FilterSheet> {
  late EventFilters _f = widget.initial;

  Widget _choice(String label, bool selected, VoidCallback onTap) => ChoiceChip(
    label: Text(label),
    selected: selected,
    showCheckmark: false,
    onSelected: (_) => onTap(),
    selectedColor: context.colors.primary,
    labelStyle: context.text.labelMedium?.copyWith(
      color: selected ? context.colors.onPrimary : context.colors.onSurface,
      fontWeight: FontWeight.w700,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final unis = ref.watch(universitiesProvider).value ?? const [];
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text('Filter events', style: context.text.headlineSmall)),
                TextButton(
                  onPressed: () => setState(() => _f = EventFilters(search: _f.search)),
                  child: const Text('Reset all'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text('University', style: context.text.titleSmall),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 140),
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _choice(
                      'All universities',
                      _f.universityId == null,
                      () => setState(() => _f = _f.copyWith(clearUniversity: true)),
                    ),
                    for (final u in unis)
                      _choice(
                        u.labelWithCity,
                        _f.universityId == u.id,
                        () => setState(() => _f = _f.copyWith(universityId: u.id)),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text('Type', style: context.text.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (key, label) in eventTypes)
                  _choice(label, _f.type == key, () => setState(() => _f = _f.copyWith(type: key))),
              ],
            ),
            const SizedBox(height: 18),
            Text('When', style: context.text.titleSmall),
            const SizedBox(height: 8),
            SegmentedTabs(
              labels: const ['Upcoming', 'Past'],
              selected: _f.past ? 1 : 0,
              onChanged: (i) => setState(() => _f = _f.copyWith(past: i == 1)),
            ),
            const SizedBox(height: 20),
            FilledButton(onPressed: () => Navigator.pop(context, _f), child: const Text('Show results')),
          ],
        ),
      ),
    );
  }
}
