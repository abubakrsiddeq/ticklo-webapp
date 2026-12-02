import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/widgets/circle_icon_button.dart';
import 'package:ticklo/core/widgets/ticklo_logo.dart';

/// Back button with the small TickLO logo in the middle (auth screens).
class AuthHeader extends StatelessWidget {
  const AuthHeader({super.key, this.onBack});
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: Stack(
        alignment: Alignment.center,
        children: [
          const TickloLogo(height: 22),
          Align(
            alignment: Alignment.centerLeft,
            child: CircleIconButton(
              icon: Icons.arrow_back,
              tooltip: 'Back',
              onPressed: onBack ?? () => context.canPop() ? context.pop() : context.go(AppRoutes.events),
            ),
          ),
        ],
      ),
    );
  }
}
