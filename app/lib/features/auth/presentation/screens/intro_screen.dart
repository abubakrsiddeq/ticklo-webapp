import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/settings/app_prefs.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/ticklo_logo.dart';
import 'package:ticklo/features/auth/presentation/widgets/intro_illustration.dart';

/// First launch: three short steps, then sign up or just browse (no account
/// needed to look around).
class IntroScreen extends ConsumerStatefulWidget {
  const IntroScreen({super.key});

  @override
  ConsumerState<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends ConsumerState<IntroScreen> {
  final _pages = PageController();
  int _page = 0;

  static const _steps = [
    (
      'Find events at your university',
      'Concerts, qawwali nights, hackathons, dramatics and society socials across LUMS, NUST, FAST, IBA and more.',
    ),
    (
      'Pay the society directly',
      'Send money to the society\'s own bank, JazzCash or Easypaisa account and upload the screenshot. TickLO is free.',
    ),
    (
      'Your QR works even without internet',
      'Tickets are saved on your phone. Show the QR at the gate, even when the campus signal is gone.',
    ),
  ];

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _finish(String route) async {
    await ref.read(appPrefsProvider).markIntroSeen();
    if (mounted) context.go(route);
  }

  void _goTo(int page) =>
      _pages.animateToPage(page, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.surfaceContainerLowest,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const TickloLogo(height: 24),
                  const Spacer(),
                  if (_page < _steps.length - 1)
                    TextButton(onPressed: () => _goTo(_steps.length - 1), child: const Text('Skip')),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: PageView.builder(
                  controller: _pages,
                  itemCount: _steps.length,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (context, i) => SingleChildScrollView(
                    child: Column(
                      children: [
                        IntroIllustration(step: i),
                        const SizedBox(height: 22),
                        _Dots(count: _steps.length, active: _page),
                        const SizedBox(height: 18),
                        Text(_steps[i].$1, style: context.text.displaySmall, textAlign: TextAlign.center),
                        const SizedBox(height: 10),
                        Text(
                          _steps[i].$2,
                          style: context.text.bodyLarge?.copyWith(color: context.colors.onSurfaceVariant),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_page > 0) _SmallPill(label: 'Previous', onTap: () => _goTo(_page - 1)),
                  if (_page > 0 && _page < _steps.length - 1) const SizedBox(width: 10),
                  if (_page < _steps.length - 1)
                    _SmallPill(label: 'Next tip', onTap: () => _goTo(_page + 1), green: true),
                ],
              ),
              const SizedBox(height: 18),
              FilledButton(onPressed: () => _finish(AppRoutes.signup), child: const Text('Get started')),
              const SizedBox(height: 10),
              OutlinedButton(onPressed: () => _finish(AppRoutes.events), child: const Text('Just browse events')),
              const SizedBox(height: 10),
              Text(
                'No account needed to look around. Log in only when you book.',
                style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.active});
  final int count;
  final int active;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (var i = 0; i < count; i++)
        AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          margin: const EdgeInsets.symmetric(horizontal: 3),
          width: i == active ? 22 : 7,
          height: 7,
          decoration: BoxDecoration(
            color: i == active ? context.colors.primary : context.colors.outlineVariant,
            borderRadius: BorderRadius.circular(99),
          ),
        ),
    ],
  );
}

class _SmallPill extends StatelessWidget {
  const _SmallPill({required this.label, required this.onTap, this.green = false});
  final String label;
  final VoidCallback onTap;
  final bool green;

  @override
  Widget build(BuildContext context) => Material(
    color: green ? context.tokens.successContainer : context.tokens.card,
    shape: StadiumBorder(side: BorderSide(color: green ? Colors.transparent : context.colors.outlineVariant)),
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Text(label, style: context.text.labelMedium?.copyWith(fontWeight: FontWeight.w700)),
      ),
    ),
  );
}
