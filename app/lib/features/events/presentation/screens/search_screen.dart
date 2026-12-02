import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/appear.dart';
import 'package:ticklo/core/widgets/circle_icon_button.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/skeleton.dart';
import 'package:ticklo/features/account/data/profile_repository.dart';
import 'package:ticklo/features/events/data/events_repository.dart';
import 'package:ticklo/features/events/presentation/events_providers.dart';
import 'package:ticklo/features/events/presentation/widgets/event_card.dart';
import 'package:ticklo/features/events/presentation/widgets/filter_sheet.dart';
import 'package:ticklo/features/events/presentation/widgets/session_card.dart';

/// EVT-02 search with university, type and upcoming / past filters.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _text = TextEditingController();
  EventFilters _filters = const EventFilters();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _onText(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => setState(() => _filters = _filters.copyWith(search: v)));
  }

  Future<void> _openFilters() async {
    final f = await showFilterSheet(context, _filters);
    if (f != null) setState(() => _filters = f);
  }

  Widget _chip(String label, VoidCallback onRemove) => InputChip(
    label: Text(label),
    onDeleted: onRemove,
    deleteIcon: const Icon(Icons.close, size: 16),
    backgroundColor: context.tokens.successContainer,
    side: BorderSide.none,
    labelStyle: context.text.labelMedium?.copyWith(color: context.tokens.success, fontWeight: FontWeight.w700),
  );

  @override
  Widget build(BuildContext context) {
    final unis = ref.watch(universitiesProvider).value ?? const [];
    final uniName = unis.where((u) => u.id == _filters.universityId).map((u) => u.labelWithCity).firstOrNull;
    final results = ref.watch(searchResultsProvider(_filters));
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Container(
              color: context.colors.surfaceContainerLowest,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Column(
                children: [
                  Row(
                    children: [
                      CircleIconButton(icon: Icons.arrow_back, tooltip: 'Back', onPressed: () => context.pop()),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _text,
                          autofocus: true,
                          textInputAction: TextInputAction.search,
                          onChanged: _onText,
                          onSubmitted: (v) => setState(() => _filters = _filters.copyWith(search: v)),
                          decoration: InputDecoration(
                            hintText: 'Search events',
                            prefixIcon: const Icon(Icons.search),
                            fillColor: context.tokens.surfaceLow,
                            contentPadding: const EdgeInsets.symmetric(vertical: 12),
                            suffixIcon: IconButton(
                              tooltip: 'Filters',
                              onPressed: _openFilters,
                              icon: const Icon(Icons.tune_rounded),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 36,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        if (uniName != null) ...[
                          _chip(uniName, () => setState(() => _filters = _filters.copyWith(clearUniversity: true))),
                          const SizedBox(width: 8),
                        ],
                        if (_filters.type.isNotEmpty) ...[
                          _chip(typeLabel(_filters.type), () => setState(() => _filters = _filters.copyWith(type: ''))),
                          const SizedBox(width: 8),
                        ],
                        _chip(
                          _filters.past ? 'Past' : 'Upcoming',
                          () => setState(() => _filters = _filters.copyWith(past: !_filters.past)),
                        ),
                        const SizedBox(width: 8),
                        ActionChip(
                          avatar: const Icon(Icons.tune_rounded, size: 16),
                          label: const Text('Filters'),
                          onPressed: _openFilters,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: results.when(
                loading: () => const Padding(padding: EdgeInsets.all(20), child: SkeletonList()),
                error: (_, _) => MessageView(
                  icon: Icons.wifi_off_rounded,
                  title: 'Could not search',
                  body: 'Check your internet connection and try again.',
                  action: FilledButton(
                    onPressed: () => ref.invalidate(searchResultsProvider(_filters)),
                    child: const Text('Try again'),
                  ),
                ),
                data: (r) {
                  if (r.events.isEmpty && r.sessions.isEmpty) {
                    return MessageView(
                      icon: Icons.search_off_rounded,
                      title: 'Nothing of this kind yet',
                      body: _filters.isEmpty
                          ? 'No events are listed right now. Check back soon.'
                          : 'Try widening your search with one of these options.',
                      action: _filters.isEmpty
                          ? null
                          : Column(
                              children: [
                                if (_filters.universityId != null)
                                  FilledButton(
                                    onPressed: () =>
                                        setState(() => _filters = _filters.copyWith(clearUniversity: true)),
                                    child: const Text('Show all universities'),
                                  ),
                                if (!_filters.past) ...[
                                  const SizedBox(height: 10),
                                  OutlinedButton(
                                    onPressed: () => setState(() => _filters = _filters.copyWith(past: true)),
                                    child: const Text('Show past events'),
                                  ),
                                ],
                                TextButton(
                                  onPressed: () {
                                    _text.clear();
                                    setState(() => _filters = const EventFilters());
                                  },
                                  child: const Text('Clear all filters'),
                                ),
                              ],
                            ),
                    );
                  }
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                    children: [
                      Text(
                        '${r.events.length + r.sessions.length} results',
                        style: context.text.labelMedium?.copyWith(color: context.colors.onSurfaceVariant),
                      ),
                      const SizedBox(height: 10),
                      for (final (i, e) in r.events.indexed) ...[
                        Appear(
                          index: i,
                          child: EventRowCard(event: e),
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (r.sessions.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text('Inside festivals', style: context.text.headlineSmall),
                        const SizedBox(height: 10),
                        for (final s in r.sessions) ...[SessionCard(session: s), const SizedBox(height: 12)],
                      ],
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
