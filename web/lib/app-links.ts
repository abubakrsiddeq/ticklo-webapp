/**
 * D-132, D-134: links to this site open in the TickLO app when it is installed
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
 * D-134: every page of the site opens in the app, except these. They finish a
 * login or an email link inside the browser (the PKCE verifier and the session
 * cookie live there), or are files and APIs, not pages.
 */
export const WEB_ONLY_PATHS = ["/auth/*", "/reset-password*", "/confirm-email*", "/api/*", "/.well-known/*", "/_next/*", "/brand/*", "/icons/*"] as const;

/**
 * Android cannot leave paths out, so its intent filter lists every page instead:
 * the home page ("/") plus these prefixes. A new top-level page on the website
 * needs a line here and in app/android/app/src/main/AndroidManifest.xml (a unit
 * test checks the two match) and a mapping in app/lib/core/router/web_links.dart.
 */
export const ANDROID_PATH_PREFIXES = [
  "/e/",
  "/events",
  "/event-day",
  "/s/",
  "/societies",
  "/me",
  "/checkout",
  "/login",
  "/signup",
  "/scan",
  "/sell",
  "/manage",
  "/org",
  "/admin",
  "/invite",
  "/about",
  "/contact",
  "/privacy",
  "/terms",
  "/account-deletion",
  "/not-allowed",
  "/offline",
] as const;

/**
 * Pages the app shows with its own screens (attendees, organizers, admins and team
 * invites; D-143): where the website offers "Open in the TickLO app".
 */
export const NATIVE_APP_PATHS = [
  "/",
  "/events",
  "/e/",
  "/s/",
  "/societies",
  "/me",
  "/checkout",
  "/event-day",
  "/scan",
  "/sell",
  "/manage",
  "/org",
  "/admin",
  "/invite/",
] as const;

/** The paper ticket editor: the app opens it on the website, so no bar there. */
const TICKET_EDITOR = /^\/org\/[^/]+\/events\/[^/]+\/print\/(new|[^/]+\/design)\/?$/;

/** True when the "Open in the app" bar makes sense on this page. */
export const isNativeAppPath = (pathname: string) =>
  !TICKET_EDITOR.test(pathname) &&
  NATIVE_APP_PATHS.some((p) => (p === "/" ? pathname === "/" : pathname === p || pathname.startsWith(p.endsWith("/") ? p : `${p}/`)));

export const PLAY_STORE_URL = `https://play.google.com/store/apps/details?id=${ANDROID_PACKAGE}`;

/**
 * Android "open in app" link for a page of this site: opens the TickLO app when it
 * is installed (even before Android has checked assetlinks.json), Google Play when not.
 */
export function androidIntentUrl(host: string, pathAndQuery: string): string {
  const path = pathAndQuery.startsWith("/") ? pathAndQuery : `/${pathAndQuery}`;
  return `intent://${host}${path}#Intent;scheme=https;package=${ANDROID_PACKAGE};S.browser_fallback_url=${encodeURIComponent(PLAY_STORE_URL)};end`;
}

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
      details: [
        {
          appIDs: [IOS_APP_ID],
          // Read in order: the web-only paths first, then everything else.
          components: [...WEB_ONLY_PATHS.map((path) => ({ "/": path, exclude: true })), { "/": "*" }],
        },
      ],
    },
  };
}

/** Both files: plain JSON, cached for an hour, never a redirect (the phones refuse redirects). */
export function wellKnownJson(body: unknown): Response {
  return Response.json(body, {
    headers: { "Cache-Control": "public, max-age=3600", "Content-Type": "application/json" },
  });
}
