import { readFileSync } from "node:fs";
import { join } from "node:path";
import { describe, expect, it } from "vitest";
import {
  ANDROID_CERT_SHA256,
  ANDROID_PATH_PREFIXES,
  WEB_ONLY_PATHS,
  androidIntentUrl,
  appleAppSiteAssociation,
  assetLinks,
  isNativeAppPath,
} from "@/lib/app-links";

// D-132, D-134: the files phones read to open TickLO links in the app
describe("app links", () => {
  it("lists the Android app and well-formed SHA-256 fingerprints", () => {
    const [entry] = assetLinks();
    expect(entry.target.package_name).toBe("com.bkrtechsolutions.ticklo");
    expect(entry.relation).toEqual(["delegate_permission/common.handle_all_urls"]);
    for (const fp of ANDROID_CERT_SHA256) expect(fp).toMatch(/^([0-9A-F]{2}:){31}[0-9A-F]{2}$/);
  });

  it("gives iOS every page except login and email links, exclusions first", () => {
    const [d] = appleAppSiteAssociation().applinks.details;
    expect(d.appIDs).toEqual(["P6L37ZAQ5N.com.bkrtechsolutions.ticklo"]);
    expect(d.components.at(-1)).toEqual({ "/": "*" });
    const excluded = d.components.filter((c) => "exclude" in c && c.exclude).map((c) => c["/"]);
    expect(excluded).toEqual([...WEB_ONLY_PATHS]);
    for (const p of ["/auth/*", "/reset-password*", "/confirm-email*", "/api/*"]) expect(excluded).toContain(p);
  });

  it("keeps Android off login and email links", () => {
    for (const p of ["/auth/confirm", "/auth/callback", "/reset-password/update", "/confirm-email", "/api/app/orders"]) {
      expect(ANDROID_PATH_PREFIXES.some((x) => p.startsWith(x))).toBe(false);
    }
  });

  it("matches the Android intent filter in the app", () => {
    const manifest = readFileSync(join(__dirname, "../../../app/android/app/src/main/AndroidManifest.xml"), "utf8");
    const inManifest = [...manifest.matchAll(/android:pathPrefix="([^"]+)"/g)].map((m) => m[1]);
    expect(inManifest).toEqual([...ANDROID_PATH_PREFIXES]);
    expect(manifest).toContain('android:path="/"');
    // D-147: the app claims links of the live domain, on both phones
    expect(manifest).toContain('android:host="tickloapp.site"');
    const entitlements = readFileSync(join(__dirname, "../../../app/ios/Runner/Runner.entitlements"), "utf8");
    expect(entitlements).toContain("<string>applinks:tickloapp.site</string>");
  });

  it("covers every top-level page of the website on Android", () => {
    const pages = ["e", "events", "event-day", "s", "societies", "me", "checkout", "login", "signup", "scan", "sell", "manage", "org", "admin", "invite", "about", "contact", "privacy", "terms", "account-deletion", "not-allowed", "offline"];
    for (const p of pages) expect(ANDROID_PATH_PREFIXES.some((x) => `/${p}/x`.startsWith(x))).toBe(true);
  });

  it("knows which pages the app shows itself", () => {
    for (const p of ["/", "/events", "/e/a/b", "/s/a", "/societies", "/me/tickets", "/checkout/x"]) expect(isNativeAppPath(p)).toBe(true);
    // D-143: organizer, admin, event day and invite pages are in the app too
    for (const p of ["/org", "/org/a", "/org/a/events/b/payments", "/org/a/events/b/print/c", "/admin/orders", "/scan/x", "/sell/x/promote", "/manage", "/event-day", "/invite/abc"])
      expect(isNativeAppPath(p)).toBe(true);
    for (const p of ["/privacy", "/about", "/eventsx", "/orgx", "/invite", "/login", "/auth/confirm", "/org/a/events/b/print/new", "/org/a/events/b/print/c/design"])
      expect(isNativeAppPath(p)).toBe(false);
  });

  it("builds an Android intent link with a Google Play fallback", () => {
    expect(androidIntentUrl("tickloapp.site", "/e/a/b?ref=ALI")).toBe(
      "intent://tickloapp.site/e/a/b?ref=ALI#Intent;scheme=https;package=com.bkrtechsolutions.ticklo;S.browser_fallback_url=https%3A%2F%2Fplay.google.com%2Fstore%2Fapps%2Fdetails%3Fid%3Dcom.bkrtechsolutions.ticklo;end",
    );
  });
});
