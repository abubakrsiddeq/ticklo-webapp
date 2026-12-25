import type { Metadata } from "next";
import Image from "next/image";
import { notFound } from "next/navigation";
import { Briefcase, Camera, Globe } from "lucide-react";
import { EventGrid } from "@/components/event-card";
import { EmptyState } from "@/components/empty-state";
import { getSocietyPage } from "@/lib/queries/public";
import { orgPath } from "@/lib/site";
import { universityLabel } from "@/lib/university-label";
import { isDemoOrg, pageMetadata } from "@/lib/seo";

type Params = { society: string };

export async function generateMetadata({ params }: { params: Promise<Params> }): Promise<Metadata> {
  const data = await getSocietyPage((await params).society);
  if (!data) return { title: "Society not found" };
  const { org } = data;
  const uni = org.universities;
  const at = uni ? ` at ${universityLabel(uni)}` : "";
  const about = org.about?.trim() ?? "";
  // D-092: say where the society is, unless the society's own text already starts with its name
  const lead = about.toLowerCase().startsWith(org.name.trim().toLowerCase()) ? "" : `${org.name}${at}. `;
  return pageMetadata({
    title: `${org.name}${uni?.short_name ? ` (${uni.short_name})` : ""}`,
    description: about ? `${lead}${about}` : `${org.name}${at} on TickLO. See upcoming events and book tickets online.`,
    path: orgPath(org.slug),
    image: org.logo_url ? { url: org.logo_url, alt: `${org.name} logo` } : null,
    noindex: isDemoOrg(org.slug), // D-149
  });
}

const ICONS = { linkedin: Briefcase, instagram: Camera, website: Globe } as const;
const LABELS = { linkedin: "LinkedIn", instagram: "Instagram", website: "Website" } as const;

// EVT-07: logo, about, upcoming and past events
export default async function SocietyPage({ params }: { params: Promise<Params> }) {
  const data = await getSocietyPage((await params).society);
  if (!data) notFound();
  const { org, upcoming, past } = data;
  const links = Object.entries((org.social_links ?? {}) as Record<string, string>).filter(([k, v]) => k in ICONS && /^https?:\/\//i.test(v ?? ""));

  return (
    <div className="mx-auto max-w-6xl px-4 py-8">
      <header className="mb-10 flex flex-col gap-5 rounded-[2rem] bg-white p-6 shadow-card ring-1 ring-navy/[0.06] sm:flex-row sm:items-center sm:p-8">
        <div className="relative size-24 shrink-0 overflow-hidden rounded-3xl bg-navy shadow-lift">
          {org.logo_url ? (
            <Image src={org.logo_url} alt={`${org.name} logo`} fill sizes="80px" className="object-cover" />
          ) : (
            <span className="flex size-full items-center justify-center font-heading text-3xl font-bold text-white">{org.name[0]}</span>
          )}
        </div>
        <div className="min-w-0">
          <h1 className="text-3xl font-bold tracking-tight text-navy sm:text-4xl">{org.name}</h1>
          <p className="text-muted-foreground">
            {org.type === "department" ? "Department" : "Society"}
            {org.universities ? ` · ${universityLabel(org.universities)}` : ""}
          </p>
          {links.length ? (
            <div className="mt-3 flex flex-wrap gap-2">
              {links.map(([k, v]) => {
                const Icon = ICONS[k as keyof typeof ICONS];
                return (
                  <a key={k} href={v} target="_blank" rel="noopener noreferrer" className="inline-flex h-11 items-center gap-1.5 rounded-lg px-3 text-sm font-medium text-navy ring-1 ring-border hover:bg-secondary">
                    <Icon className="size-4" aria-hidden /> {LABELS[k as keyof typeof LABELS]}
                  </a>
                );
              })}
            </div>
          ) : null}
        </div>
      </header>
      {org.about ? <p className="mb-8 max-w-3xl whitespace-pre-line text-slate-700">{org.about}</p> : null}

      <h2 className="mb-5 text-2xl font-bold text-navy">Upcoming events</h2>
      {upcoming.length ? <EventGrid events={upcoming} /> : <EmptyState title="No upcoming events" description="Follow the society on social media for announcements." />}

      {past.length ? (
        <>
          <h2 className="mt-12 mb-5 text-2xl font-bold text-navy">Past events</h2>
          <EventGrid events={past} />
        </>
      ) : null}
    </div>
  );
}
