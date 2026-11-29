import type { Metadata } from "next";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { StatusBadge, Pill } from "@/components/status-badge";
import { ActionButton } from "@/components/action-button";
import { LeaveOrgButton } from "@/components/leave-org-button";
import { requireOrgStaff } from "@/lib/auth";
import { createClient } from "@/lib/supabase/server";
import { formatDate } from "@/lib/format";
import { serverNow } from "@/lib/time";
import { revokeInvite } from "@/app/org/_actions/manage";
import { InviteForm } from "./invite-form";
import { roleLabel } from "@/lib/roles";
import { MemberRowActions } from "./member-row-actions";
import { TransferCard, type OpenTransfer } from "./transfer-card";

export const metadata: Metadata = { title: "Team" };

// ORG-03: invite members/scanners by email; owner can change roles or remove.
// D-093: Members see the team and invite gate volunteers; the owner hands over.
export default async function TeamPage({ params }: { params: Promise<{ society: string }> }) {
  const { society } = await params;
  const { org, user, isOwner, viaAdmin } = await requireOrgStaff(society, `/org/${society}/team`);
  const supabase = await createClient();
  const now = serverNow();
  const [{ data: team }, { data: invites }, { data: transfer }] = await Promise.all([
    supabase.rpc("org_team", { p_org_id: org.id }),
    // RLS: the owner sees every invite, Members only gate volunteer invites
    supabase
      .from("org_invites")
      .select("id, email, role, created_at, expires_at")
      .eq("org_id", org.id)
      .is("accepted_at", null)
      .is("revoked_at", null)
      .order("created_at", { ascending: false }),
    isOwner ? supabase.rpc("org_owner_transfer", { p_org_id: org.id }) : Promise.resolve({ data: null }),
  ]);
  const members = (team ?? []).filter((m) => m.role === "member").map((m) => ({ user_id: m.user_id, name: m.full_name ?? m.email ?? "Member" }));
  const realOwner = isOwner && !viaAdmin;

  return (
    <div className="grid gap-6">
      <Card>
        <CardHeader>
          <CardTitle>Invite someone</CardTitle>
          <CardDescription>
            <strong>Members</strong> run events, verify payments, sell paper tickets and invite gate volunteers. Only the owner adds
            Members, changes payment accounts, cancels a published event or hands over the society. <strong>Gate volunteers</strong>{" "}
            can only let people in (scan tickets) at events you add them to.
          </CardDescription>
        </CardHeader>
        <CardContent>
          <InviteForm orgSlug={org.slug} canInviteMembers={isOwner} />
          {!isOwner ? <p className="mt-2 text-sm text-muted-foreground">Need another Member? Ask the society owner.</p> : null}
        </CardContent>
      </Card>

      <Card>
        <CardHeader>
          <CardTitle>Team ({team?.length ?? 0})</CardTitle>
        </CardHeader>
        <CardContent>
          <ul className="divide-y">
            {(team ?? []).map((m) => (
              <li key={m.user_id} className="flex flex-col gap-2 py-3 sm:flex-row sm:items-center sm:justify-between">
                <div className="min-w-0">
                  <p className="font-medium text-navy">
                    {m.full_name ?? "No name yet"} {m.user_id === user.id ? <span className="text-muted-foreground">(you)</span> : null}
                  </p>
                  <p className="truncate text-sm text-muted-foreground">{m.email}</p>
                </div>
                {m.role === "owner" ? (
                  <Pill tone="success">Owner</Pill>
                ) : isOwner ? (
                  <MemberRowActions orgSlug={org.slug} userId={m.user_id} name={m.full_name ?? m.email ?? "member"} role={m.role} />
                ) : (
                  <Pill tone="neutral">{roleLabel(m.role)}</Pill>
                )}
              </li>
            ))}
          </ul>
        </CardContent>
      </Card>

      {invites?.length ? (
        <Card>
          <CardHeader>
            <CardTitle>Pending invites</CardTitle>
          </CardHeader>
          <CardContent>
            <ul className="divide-y">
              {invites.map((i) => {
                const expired = new Date(i.expires_at).getTime() < now;
                return (
                  <li key={i.id} className="flex flex-wrap items-center justify-between gap-2 py-3">
                    <div className="min-w-0">
                      <p className="break-all font-medium text-navy">{i.email}</p>
                      <p className="text-sm text-muted-foreground">
                        {roleLabel(i.role)} · sent {formatDate(i.created_at)} · expires {formatDate(i.expires_at)}
                      </p>
                    </div>
                    <div className="flex items-center gap-2">
                      {expired ? <StatusBadge status="expired" /> : null}
                      <ActionButton variant="ghost" size="sm" action={revokeInvite.bind(null, org.slug, i.id)}>
                        Revoke
                      </ActionButton>
                    </div>
                  </li>
                );
              })}
            </ul>
          </CardContent>
        </Card>
      ) : null}

      {realOwner ? (
        <Card>
          <CardHeader>
            <CardTitle>Hand over the society</CardTitle>
            <CardDescription>
              New head this year? Pick a Member to become the owner. They get an email and must accept. Then they become the owner and
              you stay in the team as a Member.
            </CardDescription>
          </CardHeader>
          <CardContent>
            <TransferCard orgSlug={org.slug} orgName={org.name} members={members} open={(transfer as OpenTransfer | null) ?? null} />
          </CardContent>
        </Card>
      ) : null}
      {isOwner && viaAdmin ? (
        <p className="text-sm text-muted-foreground">
          As TickLO admin you change the owner from the admin panel (Users → Roles), without waiting for anyone to accept.
        </p>
      ) : null}

      {!isOwner ? (
        <Card>
          <CardHeader>
            <CardTitle>Leave this society</CardTitle>
            <CardDescription>Stepping down? You lose access to this dashboard straight away.</CardDescription>
          </CardHeader>
          <CardContent>
            <LeaveOrgButton orgSlug={org.slug} orgName={org.name} goHome />
          </CardContent>
        </Card>
      ) : null}
    </div>
  );
}
