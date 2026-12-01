import Link from "next/link";
import { Alert, AlertDescription, AlertTitle } from "@/components/ui/alert";
import { StatusBadge } from "@/components/status-badge";
import { ActionButton } from "@/components/action-button";
import { HelpLink, OrgBottomBar, OrgSidebar, SocietyLogo, type NavEvent, type NavSociety } from "@/components/org/org-nav";
import { requireOrgStaff } from "@/lib/auth";
import { helpWhatsAppLink, splitEvents } from "@/lib/org-nav";
import { getOrgNavData } from "@/lib/queries/org-nav";
import { CONTACT } from "@/lib/site";
import { serverNow } from "@/lib/time";
import { createClient } from "@/lib/supabase/server";
import { resubmitOrganization } from "../_actions/org";
import { TransferBanner } from "./transfer-banner";

export default async function SocietyLayout({ children, params }: { children: React.ReactNode; params: Promise<{ society: string }> }) {
  const { society } = await params;
  const { org, isOwner, viaAdmin, user } = await requireOrgStaff(society, `/org/${society}`);
  // D-096: sidebar (desktop) and bottom bar (phones) replace the society and event tab rows
  const navData = getOrgNavData(org.id);
  // D-093: is this Member being asked to take over the society? (owners never are)
  const transfer = isOwner
    ? null
    : ((await (await createClient()).rpc("org_owner_transfer", { p_org_id: org.id })).data as {
        id: string;
        to_user: string;
        from_name: string | null;
        expires_at: string;
      } | null);
  const offer = transfer && transfer.to_user === user.id ? transfer : null;
  const { events, pendingTotal } = await navData;
  const navSociety: NavSociety = { slug: org.slug, name: org.name, status: org.status, logoUrl: org.logo_url };
  const navEvents: NavEvent[] = events.map((e) => ({ slug: e.slug, name: e.name, status: e.status, format: e.format, pending: e.pending }));
  const { upcoming, drafts } = splitEvents(events, serverNow());
  const recent = [...upcoming, ...drafts].slice(0, 6).map((e) => e.slug);
  const helpHref = helpWhatsAppLink(CONTACT.whatsapp, org.name);

  return (
    <div className="lg:flex lg:gap-8">
      <OrgSidebar society={navSociety} isOwner={isOwner} events={navEvents} recent={recent} pendingTotal={pendingTotal} helpHref={helpHref} />
      <OrgBottomBar society={navSociety} isOwner={isOwner} events={navEvents} pendingTotal={pendingTotal} />
      <div className="min-w-0 flex-1">
      {/* Phones and tablets: the society at the top (the sidebar shows it on desktop) */}
      <div className="no-print mb-5 flex items-center gap-3 lg:hidden">
        <SocietyLogo society={navSociety} size="sm" />
        <div className="min-w-0 flex-1">
          <div className="flex flex-wrap items-center gap-2">
            <p className="truncate font-heading text-lg font-bold text-navy">{org.name}</p>
            {org.status === "approved" ? null : <StatusBadge status={org.status} />}
          </div>
          <HelpLink href={helpHref} className="text-xs" />
        </div>
        {org.status === "approved" ? (
          <Link href={`/s/${org.slug}`} className="inline-flex h-9 shrink-0 items-center rounded-full bg-secondary px-3 text-xs font-medium text-navy hover:bg-brand-soft hover:text-brand-strong">
            Public page
          </Link>
        ) : null}
      </div>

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
      </div>
    </div>
  );
}
