import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_theme.dart';

/// "No internet" strip above content that comes from the phone's saved copy.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: context.tokens.infoContainer, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          Icon(Icons.wifi_off_rounded, size: 18, color: context.tokens.info),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message, style: context.text.bodySmall?.copyWith(fontSize: 13, color: context.tokens.info)),
          ),
        ],
      ),
    );
  }
}
