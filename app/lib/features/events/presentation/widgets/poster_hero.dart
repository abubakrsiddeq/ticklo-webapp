import 'dart:ui';

import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/poster.dart';

/// Event or session poster at the top of a page: the whole poster on a
/// blurred, tinted copy of itself (the frame follows the poster, D-094).
class PosterHero extends StatelessWidget {
  const PosterHero({super.key, required this.url, required this.name, this.height = 320, this.top, this.heroTag});

  final String? url;
  final String name;
  final double height;

  /// Buttons over the hero (back, share).
  final Widget? top;

  /// Shared with the event card so the poster flies into place.
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    final padTop = MediaQuery.paddingOf(context).top;
    return SizedBox(
      height: height + padTop,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
            child: Opacity(
              opacity: 0.55,
              child: Poster(url: url, name: name),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  context.tokens.infoContainer.withValues(alpha: 0.65),
                  context.colors.surface.withValues(alpha: 0.2),
                ],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(24, padTop + 64, 24, 18),
            child: Center(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: context.colors.shadow.withValues(alpha: 0.18),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: heroTag == null
                      ? Poster(url: url, name: name, fit: BoxFit.contain)
                      : Hero(
                          tag: heroTag!,
                          child: Poster(url: url, name: name, fit: BoxFit.contain),
                        ),
                ),
              ),
            ),
          ),
          if (top != null) Positioned(left: 16, right: 16, top: padTop + 10, child: top!),
        ],
      ),
    );
  }
}
