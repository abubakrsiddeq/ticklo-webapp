import type { Metadata } from "next";
import { NO_INDEX } from "@/lib/seo";

// D-092: private area, never in search results
export const metadata: Metadata = { robots: NO_INDEX };

// D-097: (site) pages add the website header and footer; /org/<society> renders its own app shell.
export default function OrgRootLayout({ children }: { children: React.ReactNode }) {
  return children;
}
