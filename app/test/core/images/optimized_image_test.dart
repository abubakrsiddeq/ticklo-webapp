import 'package:flutter_test/flutter_test.dart';

import 'package:ticklo/core/images/optimized_image.dart';

/// D-144: posters, logos and avatars load through the website's /_next/image.
void main() {
  const supabase = 'https://abc.supabase.co';
  const site = 'https://ticklo.example.com';
  const poster = '$supabase/storage/v1/object/public/posters/org/1f2e.jpg';

  String opt(String url, int width) => optimizedImageUrl(url, width, supabaseUrl: supabase, siteUrl: site);

  test('rewrites our own public storage files to the website optimizer', () {
    expect(opt(poster, 384), '$site/_next/image?url=${Uri.encodeComponent(poster)}&w=384&q=75');
  });

  test('a trailing slash on the Supabase address still matches', () {
    expect(
      optimizedImageUrl(poster, 1080, supabaseUrl: '$supabase/', siteUrl: site),
      startsWith('$site/_next/image?url='),
    );
  });

  test('never sends private, foreign or odd addresses through the website', () {
    const signed = '$supabase/storage/v1/object/sign/payment-proofs/x.jpg?token=t';
    expect(opt(signed, 640), signed);
    const other = 'https://evil.example/storage/v1/object/public/posters/x.jpg';
    expect(opt(other, 640), other);
    const sneaky = '$supabase/storage/v1/object/public/../sign/payment-proofs/x.jpg';
    expect(opt(sneaky, 640), sneaky);
  });

  test('a width the website does not accept keeps the original', () {
    expect(opt(poster, 500), poster);
  });
}
