import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/copy_chip.dart';
import 'package:url_launcher/url_launcher.dart';

/// Share an event, a session or a society: link with Copy, WhatsApp with a
/// ready message, the phone's share sheet and a QR to show a friend.
Future<void> showShareSheet(
  BuildContext context, {
  required String title,
  required String url,
  required String message,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) {
      final text = '$message\n$url';
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Share $title',
                style: sheetContext.text.headlineSmall,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
                decoration: BoxDecoration(
                  color: sheetContext.tokens.surfaceLow,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: sheetContext.colors.outlineVariant),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(url, maxLines: 1, overflow: TextOverflow.ellipsis, style: monoStyle(size: 13)),
                    ),
                    CopyChip(value: url),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFF128C4A)),
                onPressed: () async {
                  final wa = Uri.parse('whatsapp://send?text=${Uri.encodeComponent(text)}');
                  final ok = await launchUrl(wa).catchError((_) => false);
                  if (!ok) {
                    await launchUrl(
                      Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}'),
                      mode: LaunchMode.externalApplication,
                    );
                  }
                },
                icon: const Icon(Icons.chat_rounded),
                label: const Text('Share on WhatsApp'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => SharePlus.instance.share(ShareParams(text: text, subject: title)),
                icon: const Icon(Icons.ios_share_rounded),
                label: const Text('More apps'),
              ),
              const SizedBox(height: 18),
              Center(
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: sheetContext.colors.outlineVariant),
                  ),
                  child: QrImageView(
                    data: url,
                    size: 150,
                    backgroundColor: Colors.white,
                    eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Color(0xFF0A1F33)),
                    dataModuleStyle: const QrDataModuleStyle(
                      dataModuleShape: QrDataModuleShape.square,
                      color: Color(0xFF0A1F33),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'A friend can scan this with their phone camera',
                textAlign: TextAlign.center,
                style: sheetContext.text.bodySmall?.copyWith(color: sheetContext.colors.onSurfaceVariant),
              ),
            ],
          ),
        ),
      );
    },
  );
}
