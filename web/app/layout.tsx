import type { Metadata, Viewport } from "next";
import { Inter, Space_Grotesk } from "next/font/google";
import { Toaster } from "@/components/ui/sonner";
import { TooltipProvider } from "@/components/ui/tooltip";
import { ServiceWorkerRegister } from "@/components/sw-register";
import { OpenInAppBar } from "@/components/open-in-app";
import { isSupabaseConfigured, publicEnv } from "@/lib/env";
import { COMPANY, CONTACT, SITE_NAME, SOCIAL } from "@/lib/site";
import { DEFAULT_DESCRIPTION, DEFAULT_TITLE, KEYWORDS, OG_IMAGE } from "@/lib/seo";
import "./globals.css";

const inter = Inter({ subsets: ["latin"], variable: "--font-inter", display: "swap" });
const grotesk = Space_Grotesk({ subsets: ["latin"], variable: "--font-grotesk", display: "swap" });

export const metadata: Metadata = {
  metadataBase: new URL(publicEnv.siteUrl),
  // D-092: pages set a short title ("About us"); the template adds the brand
  title: { default: DEFAULT_TITLE, template: `%s | ${SITE_NAME}` },
  description: DEFAULT_DESCRIPTION,
  keywords: KEYWORDS,
  applicationName: SITE_NAME,
  authors: [{ name: COMPANY.legalName, url: COMPANY.website }],
  creator: COMPANY.legalName,
  publisher: COMPANY.legalName,
  category: "events",
  robots: { index: true, follow: true, googleBot: { index: true, follow: true, "max-image-preview": "large", "max-snippet": -1 } },
  appleWebApp: { capable: true, title: SITE_NAME, statusBarStyle: "default" },
  openGraph: {
    type: "website",
    siteName: SITE_NAME,
    locale: "en_PK",
    url: "/",
    title: DEFAULT_TITLE,
    description: DEFAULT_DESCRIPTION,
    images: [OG_IMAGE],
  },
  twitter: { card: "summary_large_image", title: DEFAULT_TITLE, description: DEFAULT_DESCRIPTION, images: [OG_IMAGE.url] },
  // Google Search Console "HTML tag" check; set GOOGLE_SITE_VERIFICATION on Hostinger
  verification: process.env.GOOGLE_SITE_VERIFICATION ? { google: process.env.GOOGLE_SITE_VERIFICATION } : undefined,
  formatDetection: { telephone: false },
};

export const viewport: Viewport = {
  themeColor: "#0B1F3A",
  width: "device-width",
  initialScale: 1,
  viewportFit: "cover",
};

// Organization structured data: lets search engines link the site to TickLO's social pages.
// WebSite + SearchAction (D-092): the site name in results and a search box that opens Events.
const ORG_JSON_LD = JSON.stringify({
  "@context": "https://schema.org",
  "@graph": [
    {
      "@type": "Organization",
      "@id": `${publicEnv.siteUrl}/#organization`,
      name: SITE_NAME,
      url: publicEnv.siteUrl,
      logo: `${publicEnv.siteUrl}/icon.png`,
      email: CONTACT.supportEmail,
      sameAs: SOCIAL.map((s) => s.href),
      parentOrganization: { "@type": "Organization", name: COMPANY.legalName, url: COMPANY.website },
    },
    {
      "@type": "WebSite",
      "@id": `${publicEnv.siteUrl}/#website`,
      name: SITE_NAME,
      url: publicEnv.siteUrl,
      inLanguage: "en-PK",
      publisher: { "@id": `${publicEnv.siteUrl}/#organization` },
      potentialAction: {
        "@type": "SearchAction",
        target: { "@type": "EntryPoint", urlTemplate: `${publicEnv.siteUrl}/events?q={search_term_string}` },
        "query-input": "required name=search_term_string",
      },
    },
  ],
}).replace(/</g, "\\u003c");

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" className={`${inter.variable} ${grotesk.variable} h-full antialiased`}>
      <body className="flex min-h-full flex-col">
        <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: ORG_JSON_LD }} />
        {/* D-134: Android phones that opened the website instead of the app */}
        <OpenInAppBar />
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
