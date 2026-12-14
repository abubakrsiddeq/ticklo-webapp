import 'package:ticklo/core/config/env.dart';

/// Posters, logos and avatars through the website's image optimizer (D-144).
///
/// Every image the app reads straight from Supabase Storage counts against the
/// Supabase egress quota, and the originals are up to 1600 px. The website's
/// `/_next/image` fetches the original once, keeps a resized copy on the web
/// server and serves it from there, so the phone downloads less and Supabase
/// is asked rarely.
///
/// Only public files of our own Supabase project are rewritten; anything else
/// (a signed private URL, another host) comes back unchanged, so private files
/// never pass through the website.
///
/// [width] must be one the website accepts: 128, 256, 384, 640, 1080, 1200 or 2048.
String optimizedImageUrl(String url, int width, {String? supabaseUrl, String? siteUrl}) {
  final base = supabaseUrl ?? Env.supabaseUrl;
  final site = siteUrl ?? Env.siteUrl;
  if (base.isEmpty || site.isEmpty || !_widths.contains(width)) return url;
  final prefix = '${base.endsWith('/') ? base.substring(0, base.length - 1) : base}/storage/v1/object/public/';
  if (!url.startsWith(prefix) || url.contains('..')) return url;
  return '$site/_next/image?url=${Uri.encodeComponent(url)}&w=$width&q=75';
}

const _widths = {128, 256, 384, 640, 1080, 1200, 2048};

/// Ask for WebP: smaller than JPEG, and Android and iOS both decode it.
const optimizedImageHeaders = {'Accept': 'image/webp,image/*'};
