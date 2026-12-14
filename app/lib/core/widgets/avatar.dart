import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'package:ticklo/core/images/optimized_image.dart';
import 'package:ticklo/core/theme/app_theme.dart';

/// Round photo with initials when there is none.
class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.name, this.url, this.size = 48, this.square = false});

  final String name;
  final String? url;
  final double size;

  /// Society logos sit in a rounded square.
  final bool square;

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return (parts.first[0] + (parts.length > 1 ? parts.last[0] : '')).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final radius = square ? BorderRadius.circular(size * 0.26) : BorderRadius.circular(size);
    final fallback = Container(
      color: context.tokens.successContainer,
      alignment: Alignment.center,
      child: Text(
        _initials,
        style: context.text.titleMedium?.copyWith(fontSize: size * 0.34, color: context.colors.primary),
      ),
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: context.colors.outlineVariant),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: url == null || url!.isEmpty
            ? fallback
            : CachedNetworkImage(
                imageUrl: optimizedImageUrl(url!, size > 64 ? 256 : 128),
                httpHeaders: optimizedImageHeaders,
                fit: square ? BoxFit.contain : BoxFit.cover,
                errorWidget: (_, _, _) => fallback,
                placeholder: (_, _) => fallback,
              ),
      ),
    );
  }
}
