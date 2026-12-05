import { describe, expect, it } from "vitest";
import { ANDROID_CERT_SHA256, APP_PATHS, appleAppSiteAssociation, assetLinks } from "@/lib/app-links";

// D-132: the files phones read to open TickLO links in the app
describe("app links", () => {
  it("lists the Android app and well-formed SHA-256 fingerprints", () => {
    const [entry] = assetLinks();
    expect(entry.target.package_name).toBe("com.bkrtechsolutions.ticklo");
    expect(entry.relation).toEqual(["delegate_permission/common.handle_all_urls"]);
    for (const fp of ANDROID_CERT_SHA256) expect(fp).toMatch(/^([0-9A-F]{2}:){31}[0-9A-F]{2}$/);
  });

  it("gives iOS only the event and society pages", () => {
    const { details } = appleAppSiteAssociation().applinks;
    expect(details[0].appIDs).toEqual(["P6L37ZAQ5N.com.bkrtechsolutions.ticklo"]);
    expect(details[0].components).toEqual([{ "/": "/e/*" }, { "/": "/s/*" }]);
  });

  it("never claims checkout, login or email links", () => {
    for (const p of ["/checkout", "/auth", "/login", "/org", "/invite", "/scan", "/me"]) {
      expect(APP_PATHS.some((x) => p.startsWith(x.replace("*", "")))).toBe(false);
    }
  });
});
