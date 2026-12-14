import { describe, expect, it } from "vitest";
import { isPublicStorageUrl, optimizedImageUrl } from "@/lib/images";

// D-144: posters and logos go through /_next/image, not straight to Supabase
describe("optimizedImageUrl", () => {
  const poster = "https://abc.supabase.co/storage/v1/object/public/posters/org/1f2e.jpg";

  it("rewrites a public storage file to the site's optimizer", () => {
    expect(optimizedImageUrl(poster, 384)).toBe(`/_next/image?url=${encodeURIComponent(poster)}&w=384&q=75`);
  });

  it("leaves other addresses alone", () => {
    expect(optimizedImageUrl("/brand/ticklo-og.png", 1200)).toBe("/brand/ticklo-og.png");
    expect(optimizedImageUrl("data:image/png;base64,AAAA", 384)).toBe("data:image/png;base64,AAAA");
    const signed = "https://abc.supabase.co/storage/v1/object/sign/payment-proofs/x.jpg?token=t";
    expect(optimizedImageUrl(signed, 640)).toBe(signed);
  });

  it("only treats http(s) public storage paths as storage files", () => {
    expect(isPublicStorageUrl(poster)).toBe(true);
    expect(isPublicStorageUrl("javascript:/storage/v1/object/public/x")).toBe(false);
    expect(isPublicStorageUrl("not a url")).toBe(false);
  });
});
