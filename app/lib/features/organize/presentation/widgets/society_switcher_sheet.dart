import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/settings/app_prefs.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/avatar.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/organize/data/organize_repository.dart';
import 'package:ticklo/features/organize/domain/org.dart';

/// ORG-01 society switcher: the societies I run, our public page, Register a society.
Future<void> showSocietySwitcher(BuildContext context, {required String current}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _SwitcherSheet(current: current),
);

class _SwitcherSheet extends ConsumerWidget {
  const _SwitcherSheet({required this.current});
  final String current;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orgs = ref.watch(myOrgsProvider).value ?? const <Org>[];
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            Text('Switch society', style: context.text.headlineSmall),
            const SizedBox(height: 14),
            for (final o in orgs) ...[
              TCard(
                borderColor: o.slug == current ? context.colors.primary : null,
                borderWidth: o.slug == current ? 1.5 : 1,
                color: o.slug == current ? context.tokens.successContainer.withValues(alpha: 0.4) : null,
                onTap: () {
                  ref.read(appPrefsProvider).setLastOrg(o.slug);
                  Navigator.of(context).pop();
                  final router = GoRouter.of(context);
                  final here = router.routeInformationProvider.value.uri.path;
                  if (here.startsWith('/org/')) {
                    router.pushReplacement(AppRoutes.orgHome(o.slug));
                  } else {
                    ref.invalidate(myOrgsProvider);
                  }
                },
                child: Row(
                  children: [
                    Avatar(name: o.name, url: o.logoUrl, size: 44, square: true),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(o.name, style: context.text.titleMedium),
                          const SizedBox(height: 2),
                          Wrap(
                            spacing: 6,
                            children: [
                              Text(o.roleLabel, style: context.text.bodySmall),
                              if (!o.isApproved)
                                Pill(
                                  switch (o.status) {
                                    'pending' => 'Waiting for TickLO',
                                    'rejected' => 'Sent back',
                                    _ => 'Suspended',
                                  },
                                  tone: o.isPending ? PillTone.warning : PillTone.danger,
                                  dense: true,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      o.slug == current ? Icons.check_circle_outline : Icons.chevron_right,
                      color: o.slug == current ? context.colors.primary : null,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
            if (orgs.any((o) => o.slug == current && o.isApproved))
              TCard(
                color: context.tokens.surfaceLow,
                onTap: () {
                  Navigator.of(context).pop();
                  context.push(AppRoutes.society(current));
                },
                child: Row(
                  children: [
                    const Icon(Icons.public),
                    const SizedBox(width: 12),
                    Expanded(child: Text('Our public page', style: context.text.titleSmall)),
                    const Icon(Icons.open_in_new, size: 18),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                context.push(AppRoutes.registerSociety);
              },
              icon: const Icon(Icons.add_business_outlined),
              label: const Text('Register a society'),
            ),
          ],
        ),
      ),
    );
  }
}
