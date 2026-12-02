import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/appear.dart';
import 'package:ticklo/core/widgets/avatar.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/skeleton.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/events/presentation/events_providers.dart';

/// Societies tab: approved societies (verified by TickLO), most active first.
class SocietiesScreen extends ConsumerStatefulWidget {
  const SocietiesScreen({super.key});

  @override
  ConsumerState<SocietiesScreen> createState() => _SocietiesScreenState();
}

class _SocietiesScreenState extends ConsumerState<SocietiesScreen> {
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final societies = ref.watch(societiesProvider);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Container(
              color: context.colors.surfaceContainerLowest,
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('Societies', style: context.text.headlineMedium)),
                      const Pill('Verified hosts', tone: PillTone.success, icon: Icons.verified_rounded),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    decoration: InputDecoration(
                      hintText: 'Search societies',
                      prefixIcon: const Icon(Icons.search),
                      fillColor: context.tokens.surfaceLow,
                    ),
                    onChanged: (v) {
                      _debounce?.cancel();
                      _debounce = Timer(
                        const Duration(milliseconds: 350),
                        () => ref.read(societySearchProvider.notifier).set(v),
                      );
                    },
                  ),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: societies.when(
                loading: () => const Padding(padding: EdgeInsets.all(20), child: SkeletonList()),
                error: (_, _) => MessageView(
                  icon: Icons.wifi_off_rounded,
                  title: 'Could not load societies',
                  body: 'Check your internet connection and try again.',
                  action: FilledButton(
                    onPressed: () => ref.invalidate(societiesProvider),
                    child: const Text('Try again'),
                  ),
                ),
                data: (list) => list.isEmpty
                    ? const MessageView(icon: Icons.groups_outlined, title: 'No societies found')
                    : RefreshIndicator(
                        onRefresh: () async => ref.invalidate(societiesProvider),
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                          itemCount: list.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 12),
                          itemBuilder: (context, i) {
                            final s = list[i];
                            return Appear(
                              index: i,
                              child: TCard(
                                onTap: () => context.push(AppRoutes.society(s.slug)),
                                child: Row(
                                  children: [
                                    Avatar(name: s.name, url: s.logoUrl, size: 56, square: true),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  s.name,
                                                  style: context.text.titleMedium,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              Icon(Icons.verified_rounded, size: 16, color: context.colors.primary),
                                            ],
                                          ),
                                          if (s.university != null)
                                            Text(
                                              s.university!.labelWithCity,
                                              style: context.text.bodySmall?.copyWith(
                                                color: context.colors.onSurfaceVariant,
                                              ),
                                            ),
                                          const SizedBox(height: 2),
                                          Text(
                                            s.upcomingCount == 0
                                                ? 'No upcoming events'
                                                : '${s.upcomingCount} upcoming event${s.upcomingCount == 1 ? '' : 's'}',
                                            style: context.text.labelSmall?.copyWith(
                                              fontSize: 12,
                                              color: s.upcomingCount == 0
                                                  ? context.colors.onSurfaceVariant
                                                  : context.colors.primary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Icon(Icons.chevron_right),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
