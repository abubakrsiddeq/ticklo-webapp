import 'package:flutter/material.dart';

/// The TickLO logo, white version in dark mode.
class TickloLogo extends StatelessWidget {
  const TickloLogo({super.key, this.height = 32});
  final double height;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Image.asset(
      dark ? 'assets/brand/logo-on-dark.png' : 'assets/brand/logo.png',
      height: height,
      semanticLabel: 'TickLO',
    );
  }
}
