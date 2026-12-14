import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'package:ticklo/core/images/optimized_image.dart';
import 'package:ticklo/core/theme/app_colors.dart';
import 'package:ticklo/core/theme/app_theme.dart';

/// The address [Poster] and the event page's PosterHero load (D-144): the same
/// one, so the file downloads and decodes once.
String posterImageUrl(String url, {bool compact = false}) => optimizedImageUrl(url, compact ? 384 : 1080);

/// Event poster with a branded placeholder when there is none (or it fails).
/// [fit] contain keeps the whole poster visible (event page), cover fills a
/// thumbnail.
class Poster extends StatelessWidget {
  const Poster({super.key, required this.url, required this.name, this.fit = BoxFit.cover, this.compact = false});
  final String? url;
  final String name;
  final BoxFit fit;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [TickloColors.navy, Color(0xFF123A4E), Color(0xFF0B5A3A)],
        ),
      ),
      alignment: Alignment.center,
      padding: EdgeInsets.all(compact ? 6 : 16),
      child: compact
          ? const Icon(Icons.confirmation_number_outlined, color: TickloColors.greenLight)
          : Text(
              name,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: context.text.headlineSmall?.copyWith(color: Colors.white),
            ),
    );
    if (url == null || url!.isEmpty) return placeholder;
    return CachedNetworkImage(
      imageUrl: posterImageUrl(url!, compact: compact),
      httpHeaders: optimizedImageHeaders,
      fit: fit,
      fadeInDuration: const Duration(milliseconds: 220),
      fadeOutDuration: const Duration(milliseconds: 120),
      // Thumbnails decode small so long lists scroll without stutter.
      memCacheWidth: compact ? 240 : 1080,
      placeholder: (_, _) => Container(color: context.tokens.surfaceLow),
      errorWidget: (_, _, _) => placeholder,
    );
  }
}
