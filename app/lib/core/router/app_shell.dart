import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/features/organize/data/organize_repository.dart';

/// Bottom tabs: Explore, Tickets, Societies, Organize, Profile (D-111, D-133).
/// The branch order must match app_router.dart. Organize only shows for people
/// on a society team (Owner or Member), so the nav index maps to a branch.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  static const organizeBranch = 3;
  static const _destinations = [
    NavigationDestination(icon: Icon(Icons.explore_outlined), selectedIcon: Icon(Icons.explore), label: 'Explore'),
    NavigationDestination(
      icon: Icon(Icons.confirmation_number_outlined),
      selectedIcon: Icon(Icons.confirmation_number),
      label: 'Tickets',
    ),
    NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups), label: 'Societies'),
    NavigationDestination(
      icon: Icon(Icons.dashboard_customize_outlined),
      selectedIcon: Icon(Icons.dashboard_customize),
      label: 'Organize',
    ),
    NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runsSociety = ref.watch(myOrgsProvider.select((o) => o.value?.isNotEmpty ?? false));
    // Opened from a link or the welcome screen: keep the tab visible while there.
    final showOrganize = runsSociety || shell.currentIndex == organizeBranch;
    final branches = [0, 1, 2, if (showOrganize) organizeBranch, 4];
    final selected = branches.indexOf(shell.currentIndex);
    return Scaffold(
      body: TweenAnimationBuilder<double>(
        // Re-runs on every tab change: the new tab fades in.
        key: ValueKey(shell.currentIndex),
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        builder: (context, t, child) => Opacity(opacity: t, child: child),
        child: shell,
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.6))),
        ),
        child: NavigationBar(
          selectedIndex: selected < 0 ? 0 : selected,
          // Tapping the open tab again goes back to its first screen.
          onDestinationSelected: (i) {
            HapticFeedback.selectionClick();
            final b = branches[i];
            shell.goBranch(b, initialLocation: b == shell.currentIndex);
          },
          destinations: [for (final b in branches) _destinations[b]],
        ),
      ),
    );
  }
}
