import type { Metadata, Viewport } from "next";
import { Inter, Space_Grotesk } from "next/font/google";
import { Toaster } from "@/components/ui/sonner";
import { TooltipProvider } from "@/components/ui/tooltip";
import { ServiceWorkerRegister } from "@/components/sw-register";
import { isSupabaseConfigured, publicEnv } from "@/lib/env";
import { COMPANY, CONTACT, SITE_NAME, SOCIAL, TAGLINE } from "@/lib/site";
import "./globals.css";

const inter = Inter({ subsets: ["latin"], variable: "--font-inter", display: "swap" });
const grotesk = Space_Grotesk({ subsets: ["latin"], variable: "--font-grotesk", display: "swap" });

export const metadata: Metadata = {
  metadataBase: new URL(publicEnv.siteUrl),
  title: { default: `${SITE_NAME} – university event tickets`, template: `%s · ${SITE_NAME}` },
  description: `Book tickets for university society events across Pakistan. ${TAGLINE}`,
  applicationName: SITE_NAME,
  appleWebApp: { capable: true, title: SITE_NAME, statusBarStyle: "default" },
  openGraph: { siteName: SITE_NAME, type: "website", locale: "en_PK" },
  formatDetection: { telephone: false },
};

export const viewport: Viewport = {
  themeColor: "#0B1F3A",
  width: "device-width",
  initialScale: 1,
  viewportFit: "cover",
};

// Organization structured data: lets search engines link the site to TickLO's social pages.
const ORG_JSON_LD = JSON.stringify({
  "@context": "https://schema.org",
  "@type": "Organization",
  name: SITE_NAME,
  url: publicEnv.siteUrl,
  logo: `${publicEnv.siteUrl}/icon.png`,
  email: CONTACT.supportEmail,
  sameAs: SOCIAL.map((s) => s.href),
  parentOrganization: { "@type": "Organization", name: COMPANY.legalName, url: COMPANY.website },
}).replace(/</g, "\\u003c");

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" className={`${inter.variable} ${grotesk.variable} h-full antialiased`}>
      <body className="flex min-h-full flex-col">
        <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: ORG_JSON_LD }} />
        <TooltipProvider>{isSupabaseConfigured ? children : <SetupNotice />}</TooltipProvider>
        <Toaster />
        <ServiceWorkerRegister />
      </body>
    </html>
  );
}

function SetupNotice() {
  return (
    <main className="mx-auto max-w-xl px-4 py-16">
      <h1 className="text-2xl font-bold text-navy">TickLO needs its Supabase settings</h1>
      <p className="mt-3 text-muted-foreground">
        Copy <code>web/.env.example</code> to <code>web/.env.local</code> and fill in <code>NEXT_PUBLIC_SUPABASE_URL</code>,{" "}
        <code>NEXT_PUBLIC_SUPABASE_ANON_KEY</code> and <code>SUPABASE_SERVICE_ROLE_KEY</code>, then restart the server. See README.md.
      </p>
    </main>
  );
}
