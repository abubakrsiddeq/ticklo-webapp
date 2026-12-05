/**
 * D-132: event and society links open in the TickLO app when it is installed
 * (Android App Links, iOS Universal Links), and in the browser when it is not.
 * The phone downloads the two files below from /.well-known/ to check that this
 * site and the app belong together. Only public values live here.
 */

export const ANDROID_PACKAGE = "com.bkrtechsolutions.ticklo";
export const IOS_APP_ID = "P6L37ZAQ5N.com.bkrtechsolutions.ticklo"; // Apple Team ID + bundle id

/**
 * SHA-256 of the certificates that sign the Android app:
 * - Play app signing key (classical): apps installed from Google Play
 * - upload key: release builds installed by hand (testing)
 * Add Play's post-quantum key here too if Play starts signing with it.
 */
export const ANDROID_CERT_SHA256 = [
  "0A:6B:48:A5:48:4F:B6:18:B0:B6:EF:1E:E5:82:21:49:B6:12:5E:C3:68:D4:7F:4F:59:51:04:35:37:C3:14:8C",
  "0D:D6:F4:6D:AA:2D:B9:D7:54:1B:64:A4:A7:B5:ED:F9:92:3C:E5:19:4A:90:07:BA:97:3D:D1:99:73:56:68:54",
] as const;

/**
 * Paths the app opens. Everything else (checkout, login, email links, dashboards,
 * the web scanner, invites) stays on the website. Keep in step with the intent
 * filter in app/android/app/src/main/AndroidManifest.xml and
 * app/lib/core/router/web_links.dart.
 */
export const APP_PATHS = ["/e/*", "/s/*"] as const;

/** /.well-known/assetlinks.json */
export function assetLinks() {
  return [
    {
      relation: ["delegate_permission/common.handle_all_urls"],
      target: { namespace: "android_app", package_name: ANDROID_PACKAGE, sha256_cert_fingerprints: [...ANDROID_CERT_SHA256] },
    },
  ];
}

/** /.well-known/apple-app-site-association */
export function appleAppSiteAssociation() {
  return {
    applinks: {
      details: [{ appIDs: [IOS_APP_ID], components: APP_PATHS.map((path) => ({ "/": path })) }],
    },
  };
}

/** Both files: plain JSON, cached for an hour, never a redirect (the phones refuse redirects). */
export function wellKnownJson(body: unknown): Response {
  return Response.json(body, {
    headers: { "Cache-Control": "public, max-age=3600", "Content-Type": "application/json" },
  });
}
