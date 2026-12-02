import 'package:share_plus/share_plus.dart';
import 'package:ticklo/core/config/env.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/utils/qr_png.dart';
import 'package:ticklo/features/ambassador/domain/ambassador_stats.dart';
import 'package:url_launcher/url_launcher.dart';

/// The ambassador's link: `/e/{society}/{event}?ref=ALI` (AMB-03).
String ambassadorLink(AmbassadorStats s) =>
    Env.site('/e/${s.orgSlug}/${s.eventSlug}?ref=${Uri.encodeQueryComponent(s.code)}').toString();

/// Ready Roman Urdu WhatsApp text (same as shareMessage in web/lib/referrals.ts).
String ambassadorMessage(AmbassadorStats s) {
  final discount = s.discountLabel;
  return [
    '🎟️ *${s.eventName}*',
    formatEventRange(s.startsAt, s.endsAt),
    '',
    discount != null ? 'Mere link se ticket lo aur $discount pao 👇' : 'Ticket yahan se book karo 👇',
    ambassadorLink(s),
    '',
    'Code: *${s.code}*',
  ].join('\n');
}

Future<void> shareOnWhatsApp(String text) async {
  final ok = await launchUrl(Uri.parse('whatsapp://send?text=${Uri.encodeComponent(text)}')).catchError((_) => false);
  if (!ok) {
    await launchUrl(
      Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}'),
      mode: LaunchMode.externalApplication,
    );
  }
}

Future<void> shareMoreApps(AmbassadorStats s) =>
    SharePlus.instance.share(ShareParams(text: ambassadorMessage(s), subject: s.eventName));

/// The link as a QR picture friends can scan in person.
Future<void> shareQrImage(AmbassadorStats s) async {
  final png = await qrPng(ambassadorLink(s));
  if (png == null) return;
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile.fromData(png, name: 'ticklo-${s.code}.png', mimeType: 'image/png')],
    ),
  );
}
