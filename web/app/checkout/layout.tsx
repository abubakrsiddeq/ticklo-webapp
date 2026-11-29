import type { Metadata } from "next";
import { NO_INDEX } from "@/lib/seo";
import { SiteHeader } from "@/components/site-header";
import { SiteFooter } from "@/components/site-footer";

// D-092: private area, never in search results
export const metadata: Metadata = { robots: NO_INDEX };

export default function CheckoutLayout({ children }: { children: React.ReactNode }) {
  return (
    <>
      <SiteHeader />
      <main className="mx-auto w-full max-w-2xl flex-1 px-4 py-8 sm:py-12">{children}</main>
      <SiteFooter showCta={false} />
    </>
  );
}
