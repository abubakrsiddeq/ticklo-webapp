import type { Metadata } from "next";
import { NO_INDEX } from "@/lib/seo";
import { SiteHeader } from "@/components/site-header";
import { SiteFooter } from "@/components/site-footer";

export const metadata: Metadata = { title: { default: "My sessions", template: "%s | TickLO" }, robots: NO_INDEX };

export default function ManageLayout({ children }: { children: React.ReactNode }) {
  return (
    <>
      <SiteHeader />
      <main className="mx-auto w-full max-w-6xl flex-1 px-4 py-8">{children}</main>
      <SiteFooter showCta={false} />
    </>
  );
}
