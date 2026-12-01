import { SiteHeader } from "@/components/site-header";
import { SiteFooter } from "@/components/site-footer";

// D-097: My societies and Register a society keep the website header; a society's dashboard has its own app shell.
export default function OrgSiteLayout({ children }: { children: React.ReactNode }) {
  return (
    <>
      <SiteHeader />
      <main className="mx-auto w-full max-w-6xl flex-1 px-4 py-8 sm:py-10">{children}</main>
      <SiteFooter showCta={false} />
    </>
  );
}
