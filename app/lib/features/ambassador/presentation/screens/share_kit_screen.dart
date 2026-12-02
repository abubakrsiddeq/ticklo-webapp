import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:ticklo/core/theme/app_colors.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/poster.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/ambassador/data/ambassador_repository.dart';
import 'package:ticklo/features/ambassador/presentation/share_helpers.dart';

/// Share kit: the WhatsApp message with the poster, and a QR to show in person.
class ShareKitScreen extends ConsumerWidget {
  const ShareKitScreen({super.key, required this.eventId});
  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(ambassadorStatsProvider(eventId));
    final s = stats.value;
    return Scaffold(
      appBar: TAppBar(title: 'Share kit', subtitle: s == null ? null : '${s.eventName} · Code ${s.code}'),
      body: stats.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const MessageView(icon: Icons.wifi_off_rounded, title: 'Could not load'),
        data: (s) {
          if (s == null) return const MessageView(icon: Icons.block, title: 'Not available');
          final message = ambassadorMessage(s);
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              TCard(
                padding: EdgeInsets.zero,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Expanded(child: Text('WhatsApp message preview', style: context.text.titleSmall)),
                          Text('Roman Urdu', style: context.text.labelSmall?.copyWith(color: context.colors.primary)),
                        ],
                      ),
                    ),
                    Container(
                      color: const Color(0xFFE7F3EC),
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: SizedBox(
                              height: 160,
                              width: double.infinity,
                              child: Poster(url: s.posterUrl, name: s.eventName),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                            child: Text(message, style: context.text.bodyMedium?.copyWith(color: TickloColors.navy)),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FilledButton.icon(
                            onPressed: () => shareOnWhatsApp(message),
                            icon: const Icon(Icons.chat_rounded),
                            label: const Text('Send on WhatsApp'),
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton(
                            onPressed: () async {
                              await Clipboard.setData(ClipboardData(text: message));
                              if (context.mounted) {
                                ScaffoldMessenger.of(
                                  context,
                                ).showSnackBar(const SnackBar(content: Text('Message copied')));
                              }
                            },
                            child: const Text('Copy message'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              TCard(
                child: Column(
                  children: [
                    Text('Show QR in person', style: context.text.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      s.discountLabel == null
                          ? 'Friends scan this to open ${s.eventName} with your code.'
                          : 'Friends scan this to open ${s.eventName} with your ${s.discountLabel} applied.',
                      textAlign: TextAlign.center,
                      style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: context.colors.outlineVariant),
                      ),
                      child: QrImageView(
                        data: ambassadorLink(s),
                        size: 170,
                        backgroundColor: Colors.white,
                        eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: TickloColors.navy),
                        dataModuleStyle: const QrDataModuleStyle(
                          dataModuleShape: QrDataModuleShape.square,
                          color: TickloColors.navy,
                        ),
                      ),
                    ),
                    TextButton(onPressed: () => shareQrImage(s), child: const Text('Save QR image')),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
