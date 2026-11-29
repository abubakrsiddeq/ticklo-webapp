import type { Metadata } from "next";
import Link from "next/link";
import { IdCard, Users } from "lucide-react";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { requireUser } from "@/lib/auth";
import { listUniversityChoices } from "@/lib/queries/public";
import { formatPhone } from "@/lib/phone";
import { createClient } from "@/lib/supabase/server";
import { roleLabel } from "@/lib/roles";
import { Pill } from "@/components/status-badge";
import { LeaveOrgButton } from "@/components/leave-org-button";
import { ProfileForm } from "./profile-form";
import { DeleteAccount } from "./delete-account";

export const metadata: Metadata = { title: "Profile", robots: { index: false } };

export default async function ProfilePage() {
  const user = await requireUser("/me/profile");
  const [universities, { data: teams }] = await Promise.all([
    listUniversityChoices(),
    (await createClient()).rpc("my_org_memberships"),
  ]);
  const p = user.profile;
  return (
    <div className="grid gap-6">
      <div>
        <p className="text-sm font-semibold tracking-widest text-brand-strong uppercase">Account</p>
        <h1 className="mt-1 text-3xl font-bold tracking-tight text-navy sm:text-4xl">Profile</h1>
      </div>
      <Card>
        <CardHeader>
          <CardTitle>Your details</CardTitle>
          <CardDescription>{user.email}</CardDescription>
        </CardHeader>
        <CardContent>
          <ProfileForm
            defaults={{ full_name: p.full_name ?? "", phone: formatPhone(p.phone), university_id: p.university_id ?? "", new_university_name: "", new_university_city: "" }}
            avatarUrl={p.avatar_url}
            universities={universities}
          />
        </CardContent>
      </Card>
      {/* AUTH-05: no university email check; student card per ticket type instead */}
      <Card>
        <CardHeader>
          <CardTitle className="flex items-center gap-2">
            <IdCard className="size-5 text-brand-strong" aria-hidden /> Student verification
          </CardTitle>
        </CardHeader>
        <CardContent className="text-sm text-muted-foreground">
          You don&apos;t need a university email. When a ticket type says <strong>student card required</strong>, you upload
          a photo of your card with the payment and show the same card at the gate.
        </CardContent>
      </Card>
      {/* D-093: every society team you are in; Members and gate volunteers can leave here */}
      {teams?.length ? (
        <Card>
          <CardHeader>
            <CardTitle className="flex items-center gap-2">
              <Users className="size-5 text-brand-strong" aria-hidden /> Your society teams
            </CardTitle>
          </CardHeader>
          <CardContent>
            <ul className="divide-y">
              {teams.map((t) => (
                <li key={t.org_id} className="flex flex-wrap items-center justify-between gap-2 py-3">
                  <div className="flex min-w-0 flex-wrap items-center gap-2">
                    {t.role === "scanner" ? (
                      <span className="font-medium text-navy">{t.org_name}</span>
                    ) : (
                      <Link href={`/org/${t.org_slug}`} className="font-medium text-navy underline-offset-2 hover:underline">
                        {t.org_name}
                      </Link>
                    )}
                    <Pill tone={t.role === "owner" ? "success" : "neutral"}>{roleLabel(t.role)}</Pill>
                  </div>
                  {t.role === "owner" ? (
                    <Link href={`/org/${t.org_slug}/team`} className="text-sm text-brand-strong underline">
                      Hand over to leave
                    </Link>
                  ) : (
                    <LeaveOrgButton orgSlug={t.org_slug} orgName={t.org_name} />
                  )}
                </li>
              ))}
            </ul>
          </CardContent>
        </Card>
      ) : null}
      <Card>
        <CardHeader>
          <CardTitle>Account</CardTitle>
        </CardHeader>
        <CardContent>
          <DeleteAccount requestedAt={p.deletion_requested_at} />
        </CardContent>
      </Card>
    </div>
  );
}
