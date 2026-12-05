import { appleAppSiteAssociation, wellKnownJson } from "@/lib/app-links";

// D-132: iOS checks this before opening /e/ and /s/ links in the app.
export const dynamic = "force-static";

export function GET() {
  return wellKnownJson(appleAppSiteAssociation());
}
