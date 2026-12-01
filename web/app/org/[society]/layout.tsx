import { Suspense } from "react";
import { cookies } from "next/headers";
import Link from "next/link";
import { Alert, AlertDescription, AlertTitle } from "@/components/ui/alert";
import { ActionButton } from "@/components/action-button";
import { SiteAnnouncement } from "@/components/site-announcement";
import { OrgBottomBar, OrgSidebar, OrgTopBar } from "@/components/org/org-nav";
import { OrgShellProvider, type OrgShellData } from "@/components/org/shell";
import { requireOrgStaff } from "@/lib/auth";
import { SIDEBAR_COOKIE, helpWhatsAppLink, splitEvents } from "@/lib/org-nav";
import { getOrgNavData } from "@/lib/queries/org-nav";
import { CONTACT } from "@/lib/site";
import { serverNow } from "@/lib/time";
import { createClient } from "@/lib/supabase/server";
import { resubmitOrganization } from "../_actions/org";
import { TransferBanner } from "./transfer-banner";

export default async function SocietyLayout({ children, params }: { children: React.ReactNode; params: Promise<{ society: string }> }) {
  const { society } = await params;
  const { org, isOwner, viaAdmin, user } = await requireOrgStaff(society, `/org/${society}`);
  // D-096 / D-097: the dashboard is its own app shell (sidebar, top bar, bottom bar), without the website header
  const supabase = await createClient();
  const navData = getOrgNavData(org.id);
  const societiesQuery = supabase
    .from("organization_members")
    .select("role, organizations!inner ( slug, name, logo_url )")
    .eq("user_id", user.id)
    .neq("role", "scanner");
  const collapsed = (await cookies()).get(SIDEBAR_COOKIE)?.value === "collapsed";
  // D-093: is this Member being asked to take over the society? (owners never are)
  const transfer = isOwner
    ? null
    : ((await supabase.rpc("org_owner_transfer", { p_org_id: org.id })).data as {
        id: string;
        to_user: string;
        from_name: string | null;
        expires_at: string;
      } | null);
  const offer = transfer && transfer.to_user === user.id ? transfer : null;
  const [{ events, pendingTotal }, { data: memberships }] = await Promise.all([navData, societiesQuery]);
  const { upcoming, drafts } = splitEvents(events, serverNow());
  const societies = (memberships ?? []).map((m) => ({ slug: m.organizations.slug, name: m.organizations.name, role: m.role, logoUrl: m.organizations.logo_url }));
  // D-084: an admin working in a society they are not a member of still sees it in the switcher
  if (!societies.some((x) => x.slug === org.slug)) societies.unshift({ slug: org.slug, name: org.name, role: "owner", logoUrl: org.logo_url });
  const shell: OrgShellData = {
    society: { slug: org.slug, name: org.name, status: org.status, logoUrl: org.logo_url },
    societies,
    isOwner,
    events: events.map((e) => ({ slug: e.slug, name: e.name, status: e.status, format: e.format, pending: e.pending, posterUrl: e.poster_url })),
    recent: [...upcoming, ...drafts].slice(0, 6).map((e) => e.slug),
    pendingTotal,
    helpHref: helpWhatsAppLink(CONTACT.whatsapp, org.name),
    user: {
      name: user.profile.full_name?.trim() || user.email.split("@")[0] || "You",
      email: user.email,
      avatarUrl: user.profile.avatar_url,
      isAdmin: Boolean(user.profile.is_admin),
    },
  };

  return (
    <OrgShellProvider data={shell} initialCollapsed={collapsed}>
      <div className="app-shell flex min-h-dvh flex-1 bg-white">
        <OrgSidebar />
        <div className="flex min-w-0 flex-1 flex-col">
          <OrgTopBar />
          <Suspense fallback={null}>
            <SiteAnnouncement />
          </Suspense>
          <main className="mx-auto w-full max-w-6xl flex-1 px-4 py-6 sm:px-6 lg:px-8 lg:py-8">
      {offer ? (
        <TransferBanner orgSlug={org.slug} orgName={org.name} transferId={offer.id} fromName={offer.from_name ?? "The owner"} expiresAt={offer.expires_at} />
      ) : null}
      {viaAdmin ? (
        <Alert className="mb-4 border-blue-200 bg-blue-50">
          <AlertTitle>You are working in this society as TickLO admin</AlertTitle>
          <AlertDescription>
            You can change everything an owner can. Changes are saved under your name in the audit log.{" "}
            <Link href={`/admin/societies/${org.id}`} className="underline">
              Back to admin
            </Link>
          </AlertDescription>
        </Alert>
      ) : null}
      {org.status === "pending" ? (
        <Alert className="mb-4">
          <AlertTitle>Waiting for TickLO approval</AlertTitle>
          <AlertDescription>
            You can set up payment accounts, your team and draft events now. Events can be submitted once your society is approved.
          </AlertDescription>
        </Alert>
      ) : null}
      {org.status === "rejected" ? (
        <Alert variant="destructive" className="mb-4">
          <AlertTitle>Society not approved</AlertTitle>
          <AlertDescription className="grid gap-2">
            <span>
              Reason: {org.review_note ?? "Not given"} ·{" "}
              <Link href={`/org/${org.slug}/history`} className="underline">
                See history
              </Link>
            </span>
            {isOwner ? (
              <span>
                Update your details in Profile, then{" "}
                <ActionButton size="sm" variant="outline" action={resubmitOrganization.bind(null, org.slug)}>
                  Send for review again
                </ActionButton>
              </span>
            ) : null}
          </AlertDescription>
        </Alert>
      ) : null}
      {org.status === "suspended" ? (
        <Alert variant="destructive" className="mb-4">
          <AlertTitle>Society suspended</AlertTitle>
          <AlertDescription>
            {org.suspended_reason ? `Reason: ${org.suspended_reason}. ` : ""}
            Ticket sales are stopped and nothing can be changed. Tickets already sold still work at the gate. Contact TickLO support.
          </AlertDescription>
        </Alert>
      ) : null}

      {children}
          </main>
        </div>
        <OrgBottomBar />
      </div>
    </OrgShellProvider>
  );
}
