import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_colors.dart';

/// Event poster with a branded placeholder when there is none (or it fails).
class Poster extends StatelessWidget {
  const Poster({super.key, required this.url, required this.name});
  final String? url;
  final String name;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      color: TickloColors.navy,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(16),
      child: Text(
        name,
        textAlign: TextAlign.center,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.titleLarge?.copyWith(color: TickloColors.greenLight),
      ),
    );
    if (url == null || url!.isEmpty) return placeholder;
    return CachedNetworkImage(
      imageUrl: url!,
      fit: BoxFit.cover,
      placeholder: (_, _) => Container(color: TickloColors.navy.withValues(alpha: 0.08)),
      errorWidget: (_, _, _) => placeholder,
    );
  }
}
