import type { Metadata } from "next";
import Image from "next/image";
import Link from "next/link";
import { notFound } from "next/navigation";
import { cookies } from "next/headers";
import { ArrowUpRight, Ban, CalendarPlus, Clock, MapPin, ShieldCheck, Ticket } from "lucide-react";
import { Alert, AlertDescription, AlertTitle } from "@/components/ui/alert";
import { Button } from "@/components/ui/button";
import { Poster } from "@/components/poster";
import { PosterHero } from "@/components/poster-hero";
import { getEventPage } from "@/lib/queries/public";
import { getCurrentUser } from "@/lib/auth";
import { dateParts, daysUntilLabel, formatDate, formatDateTime, formatPKR, formatTime } from "@/lib/format";
import { absoluteUrl, eventPath, orgPath } from "@/lib/site";
import { clip, eventJsonLd, isDemoOrg, jsonLd, type EventSeo } from "@/lib/seo";
import { googleCalendarUrl } from "@/lib/calendar";
import { serverNow } from "@/lib/time";
import { formatPhone } from "@/lib/phone";
import { createClient } from "@/lib/supabase/server";
import { isSupabaseConfigured } from "@/lib/env";
import { normalizeCode, refCookieName, rewardLabel, REF_PARAM, type DiscountType } from "@/lib/referrals";
import type { CodePreview } from "@/lib/booking";
import { BookingWidget, type AttendeeSetting, type WidgetReferral, type WidgetTicketType } from "./booking-widget";
import { CompetitionCard } from "@/components/sessions/competition-card";
import type { WaitlistEntry } from "@/components/waitlist-button";
import { priceNow, ticketSaleEnd } from "@/lib/sessions";
import { ticketFieldsOf } from "@/lib/registration-form";
import { RefCapture } from "./ref-capture";
import { AmbassadorCta } from "./ambassador-cta";
import { ShareBar } from "./share-bar";
import { PublicSchedule } from "@/components/sessions/public-schedule";
import { optimizedImageUrl } from "@/lib/images";

type Params = { society: string; event: string };

// EVT-04: share preview (poster, name, date) for WhatsApp / Instagram
export async function generateMetadata({ params }: { params: Promise<Params> }): Promise<Metadata> {
  const { society, event: eventSlug } = await params;
  const data = await getEventPage(society, eventSlug);
  if (!data) return { title: "Event not found" };
  const { event, org } = data;
  const when = `${formatDate(event.starts_at)} · ${formatTime(event.starts_at)} PKT`;
  const uni = org.universities;
  // D-092: date, place and society first (what people search for), then the event's own words
  const description = clip(
    `${when} at ${event.venue}. By ${org.name}${uni ? `, ${uni.name}` : ""}. Book your tickets online on TickLO.${event.description ? ` ${event.description}` : ""}`,
  );
  const url = absoluteUrl(eventPath(org.slug, event.slug));
  const image = event.poster_url
    ? { url: optimizedImageUrl(event.poster_url, 1200), alt: `${event.name} poster` } // D-144
    : { url: "/brand/ticklo-og.png", width: 1200, height: 630, alt: "TickLO" };
  return {
    title: `${event.name} ${event.format === "competition" ? "Registration" : "Tickets"}`,
    description,
    alternates: { canonical: url },
    robots: event.visibility === "link_only" || isDemoOrg(org.slug) ? { index: false, follow: false } : undefined, // D-149: demo
    openGraph: {
      title: `${event.name} – ${when}`,
      description,
      url,
      type: "website",
      siteName: "TickLO",
      locale: "en_PK",
      images: [image],
    },
    twitter: {
      card: "summary_large_image",
      title: event.name,
      description,
      images: [image.url],
    },
  };
}

type AmbassadorInfo = { applications_open: boolean; reward_type: string; reward_value: number; has_milestones: boolean; my_status: "pending" | "approved" | "rejected" | "ambassador" | null };

/** AMB-03: who sent this visitor (?ref=ALI, or remembered for 7 days) and is the program taking ambassadors? */
async function referralContext(eventId: string, published: boolean, urlRef: string | null) {
  if (!published || !isSupabaseConfigured) return { referral: null, fromUrl: false, info: null };
  const jar = await cookies();
  const code = urlRef ?? normalizeCode(jar.get(refCookieName(eventId))?.value);
  const supabase = await createClient();
  const [preview, info] = await Promise.all([
    code && code.length <= 16 ? supabase.rpc("referral_preview", { p_event_id: eventId, p_code: code }) : Promise.resolve({ data: null }),
    supabase.rpc("event_ambassador_info", { p_event_id: eventId }),
  ]);
  const p = preview.data as null | { kind: string | null; valid: boolean; code: string; name?: string; discount_type?: DiscountType; discount_value?: number };
  const referral: WidgetReferral | null =
    p && p.valid && p.kind === "ambassador"
      ? { code: p.code, name: p.name ?? null, discountType: p.discount_type ?? "none", discountValue: p.discount_value ?? 0 }
      : null;
  return { referral, fromUrl: Boolean(urlRef && referral), info: (info.data as AmbassadorInfo | null) ?? null };
}

async function promoContext(eventId: string, published: boolean, promoCode: string | null): Promise<CodePreview | null> {
  if (!published || !promoCode || promoCode.length > 16 || !isSupabaseConfigured) return null;
  const supabase = await createClient();
  const { data } = await supabase.rpc("referral_preview", { p_event_id: eventId, p_code: promoCode });
  const preview = data as null | {
    kind: "promo" | "ambassador" | null;
    valid: boolean;
    reason?: string;
    code: string;
    name?: string;
    discount_type?: DiscountType;
    discount_value?: number;
    min_tickets?: number;
    ticket_type_ids?: string[] | null;
  };
  if (!preview?.valid || preview.kind !== "promo") return null;
  return {
    kind: "promo",
    code: preview.code,
    name: preview.name ?? null,
    discountType: preview.discount_type ?? "none",
    discountValue: preview.discount_value ?? 0,
    minTickets: preview.min_tickets ?? 1,
    ticketTypeIds: preview.ticket_type_ids ?? null,
  };
}

export default async function EventPage({ params, searchParams }: { params: Promise<Params>; searchParams: Promise<Record<string, string | string[] | undefined>> }) {
  const { society, event: eventSlug } = await params;
  const sp = await searchParams;
  const [data, user] = await Promise.all([getEventPage(society, eventSlug), getCurrentUser()]);
  if (!data) notFound();
  const { event, org, ticketTypes, sessions } = data;
  const urlRef = normalizeCode(typeof sp[REF_PARAM] === "string" ? sp[REF_PARAM] : null);
  const promoCode = normalizeCode(typeof sp.promo === "string" ? sp.promo : null);
  const [{ referral, fromUrl, info }, promo] = await Promise.all([
    referralContext(event.id, event.status === "published", urlRef),
    promoContext(event.id, event.status === "published", promoCode),
  ]);

  const now = serverNow();
  const started = new Date(event.starts_at).getTime() <= now;
  const ended = new Date(event.ends_at).getTime() < now;
  const cancelled = event.status === "cancelled";
  const isPreview = event.status !== "published" && !cancelled; // organizer/admin viewing a draft

  // D-044: competition entry fees are paid through team registration, not the ticket list
  const types: WidgetTicketType[] = ticketTypes.filter((t) => !t.registration_session_id).map((t) => {
    const start = t.sale_starts_at ? new Date(t.sale_starts_at).getTime() : null;
    // D-064: festival tickets sell until their session starts
    const end = new Date(ticketSaleEnd(event.format, t, sessions, event)).getTime();
    const saleState = start && now < start ? "not_started" : now >= end ? "ended" : "on";
    return {
      id: t.id,
      name: t.name,
      description: t.description,
      price_paisa: t.price_paisa,
      remaining: t.remaining,
      requires_student_card: t.requires_student_card,
      saleState,
      saleStartsAt: t.sale_starts_at,
      all_sessions: t.all_sessions,
      session_ids: t.session_ids,
      early_price_paisa: t.early_price_paisa,
      early_until: t.early_until,
    };
  });

  // D-084: TickLO paused sales, or the society is suspended / deleted
  const paused = Boolean(event.sales_paused_at) || org.status === "suspended" || Boolean(org.deleted_at);
  const onSale = !cancelled && !ended && !isPreview && !paused && types.some((t) => t.saleState === "on" && t.remaining > 0);
  const closedReason = cancelled
    ? "This event was cancelled. Ticket sales are closed."
    : ended
      ? "This event has ended."
      : paused
        ? "Ticket sales are paused for now. Tickets already bought still work."
        : isPreview
        ? "Preview – tickets go on sale after TickLO approves this event."
        : types.every((t) => t.remaining <= 0)
          ? "Sold out."
          : started && event.format !== "festival"
            ? "Online booking closed when the event started."
            : types.some((t) => t.saleState === "not_started")
              ? "Ticket sale has not started yet."
              : "Ticket sale is closed.";

  const pagePath = eventPath(org.slug, event.slug);
  const eventOpen = !cancelled && !ended && !paused && event.status === "published";
  // D-064: a session's "Get ticket" button picks a ticket on sale that opens it by name
  const sessionTickets: Record<string, { id: string; price: number }> = {};
  for (const s of sessions) {
    if (s.kind === "competition") continue;
    const t = types.find((x) => !x.all_sessions && x.session_ids.includes(s.id) && x.saleState === "on" && x.remaining > 0);
    if (t) sessionTickets[s.id] = { id: t.id, price: priceNow(t.price_paisa, t.early_price_paisa, t.early_until, now) };
  }
  const hasPass = types.some((t) => t.all_sessions && t.saleState === "on" && t.remaining > 0);
  const competitions = sessions.filter((s) => s.kind === "competition");
  const showCompetitionCard = competitions.length > 0 && (event.format === "competition" || !types.length);
  // D-070: a festival also shows its competitions in the sidebar, after the tickets
  const showCompeteBelow = competitions.length > 0 && !showCompetitionCard && event.format === "festival";
  const onSaleTypes = types.filter((t) => t.saleState === "on" && t.remaining > 0);
  const fromPrice = onSaleTypes.length ? Math.min(...onSaleTypes.map((t) => priceNow(t.price_paisa, t.early_price_paisa, t.early_until, now))) : null;
  const preselect = typeof sp.ticket === "string" ? sp.ticket : null;
  // D-071: my waitlist entries here (place in line, or a place held for me)
  const waitlist: Record<string, WaitlistEntry> = {};
  if (user && isSupabaseConfigured) {
    const { data: mine } = await (await createClient()).rpc("my_waitlist");
    for (const w of mine ?? []) {
      if (w.event_slug !== event.slug || w.org_slug !== org.slug) continue;
      waitlist[w.ticket_type_id ?? w.session_id ?? ""] = { id: w.id, status: w.status, line_position: w.line_position, offer_expires_at: w.offer_expires_at };
    }
  }
  const loginHref = `/login?next=${encodeURIComponent(pagePath)}`;
  const needs =
    user && (!user.profile.full_name || !user.profile.phone)
      ? { full_name: user.profile.full_name ?? "", phone: formatPhone(user.profile.phone) }
      : null;
  const uni = org.universities;

  const ambassadorPerk = info ? rewardLabel(info.reward_type, info.reward_value) ?? (info.has_milestones ? "earn rewards" : null) : null;
  const showAmbassador = Boolean(info && !cancelled && !ended && (info.applications_open || info.my_status === "ambassador" || info.my_status === "pending"));

  // D-131: header facts – one status pill, a calendar tile, time, venue with a map link
  const soldOut = types.length > 0 && types.every((t) => t.remaining <= 0);
  const status: { label: string; tone: "live" | "muted" | "warn" | "danger" } | null = cancelled
    ? { label: "Cancelled", tone: "danger" }
    : ended
      ? { label: "Ended", tone: "muted" }
      : isPreview
        ? { label: "Preview", tone: "muted" }
        : paused
          ? { label: "Sales paused", tone: "warn" }
          : onSale
            ? { label: started ? "Happening now" : "Tickets on sale", tone: "live" }
            : soldOut
              ? { label: "Sold out", tone: "danger" }
              : types.some((t) => t.saleState === "not_started")
                ? { label: "Sale opens soon", tone: "warn" }
                : null;
  const toneClass = {
    live: "bg-brand-soft text-brand-strong ring-brand/25",
    muted: "bg-secondary text-slate-600 ring-navy/10",
    warn: "bg-warning-soft text-warning ring-warning/25",
    danger: "bg-danger-soft text-red-800 ring-red-800/15",
  } as const;
  const tile = dateParts(event.starts_at);
  const sameDay = formatDate(event.starts_at) === formatDate(event.ends_at);
  const countdown = !started && !cancelled ? daysUntilLabel(event.starts_at, now) : null;
  const mapsUrl = `https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(uni?.city && !event.venue.toLowerCase().includes(uni.city.toLowerCase()) ? `${event.venue}, ${uni.city}` : event.venue)}`;
  const shareText = `${event.name} · ${formatDate(event.starts_at)}, ${formatTime(event.starts_at)} at ${event.venue}. Get your tickets on TickLO:`;

  const seo: EventSeo = {
    name: event.name,
    description: event.description,
    url: absoluteUrl(pagePath),
    startsAt: event.starts_at,
    endsAt: event.ends_at,
    cancelled,
    venue: event.venue,
    university: uni ? { name: uni.name, city: uni.city } : null,
    image: event.poster_url,
    orgName: org.name,
    orgUrl: absoluteUrl(orgPath(org.slug)),
    offers: types.length
      ? {
          prices: types.map((t) => priceNow(t.price_paisa, t.early_price_paisa, t.early_until, now)),
          availability: onSale ? "on_sale" : types.every((t) => t.remaining <= 0) ? "sold_out" : types.some((t) => t.saleState === "not_started") ? "not_started" : "closed",
          validFrom: types.map((t) => t.saleStartsAt).filter((d): d is string => Boolean(d)).sort()[0] ?? null,
        }
      : null,
  };

  return (
    <article className="mx-auto max-w-6xl px-4 pt-6 pb-28 sm:pt-10 lg:pb-10">
      {fromUrl && referral ? <RefCapture eventId={event.id} code={referral.code} /> : null}
      {/* D-092: Event rich result (public events only, not previews or link-only) */}
      {event.visibility === "public" && !isPreview && !isDemoOrg(org.slug) ? (
        <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: jsonLd(eventJsonLd(seo)) }} />
      ) : null}
      {cancelled ? (
        <Alert variant="destructive" className="mb-6">
          <Ban />
          <AlertTitle>Cancelled</AlertTitle>
          <AlertDescription>
            {org.name} cancelled this event.{event.cancel_reason ? ` Reason: ${event.cancel_reason}` : ""} Ticket holders have been
            emailed. For payments, contact the society directly.
          </AlertDescription>
        </Alert>
      ) : null}
      {isPreview ? (
        <Alert className="mb-6">
          <AlertTitle>Preview</AlertTitle>
          <AlertDescription>Only your team and TickLO admins can see this page until the event is approved.</AlertDescription>
        </Alert>
      ) : null}

      <div className="grid gap-8 lg:grid-cols-[minmax(0,1fr)_400px] lg:gap-10 xl:grid-cols-[minmax(0,1fr)_420px]">
        <div className="min-w-0">
          {event.poster_url ? (
            <PosterHero src={event.poster_url} name={event.name} />
          ) : (
            <div className="relative overflow-hidden rounded-3xl bg-navy shadow-lift">
              <Poster src={null} name={event.name} className="aspect-[16/9] w-full" />
            </div>
          )}

          <header className="mt-6 sm:mt-8">
            <div className="flex flex-wrap items-center gap-2">
              <Link
                href={orgPath(org.slug)}
                className="flex min-w-0 items-center gap-2 rounded-full bg-white py-1 pr-3 pl-1 text-sm font-semibold text-navy shadow-card ring-1 ring-navy/[0.06] transition hover:ring-brand/40"
              >
                {org.logo_url ? (
                  <Image src={org.logo_url} alt="" width={26} height={26} className="size-[26px] rounded-full object-cover" />
                ) : (
                  <span className="grid size-[26px] place-items-center rounded-full bg-navy text-xs font-bold text-white" aria-hidden>
                    {org.name.slice(0, 1).toUpperCase()}
                  </span>
                )}
                <span className="truncate">{org.name}</span>
                {uni ? <span className="hidden font-normal text-muted-foreground sm:inline">· {uni.short_name ?? uni.name}</span> : null}
              </Link>
              {status ? (
                <span className={`flex items-center gap-1.5 rounded-full px-3 py-1 text-xs font-semibold ring-1 ${toneClass[status.tone]}`}>
                  {status.tone === "live" ? <span className="animate-live size-2 rounded-full bg-brand" aria-hidden /> : null}
                  {status.label}
                </span>
              ) : null}
            </div>
            <h1 className={`mt-4 text-4xl leading-[1.05] font-bold tracking-tight text-balance text-navy sm:text-5xl lg:text-6xl ${cancelled ? "line-through decoration-2" : ""}`}>
              {event.name}
            </h1>

            <div className="mt-6 divide-y divide-navy/[0.06] overflow-hidden rounded-3xl bg-white shadow-card ring-1 ring-navy/[0.06]">
              <div className="flex items-center gap-4 p-4 sm:p-5">
                <div className="grid w-14 shrink-0 overflow-hidden rounded-2xl text-center ring-1 ring-navy/10" aria-hidden>
                  <span className="bg-brand-strong py-0.5 text-[11px] font-bold tracking-wider text-white">{tile.month}</span>
                  <span className="font-heading py-1 text-2xl leading-none font-bold text-navy">{tile.day}</span>
                </div>
                <div className="min-w-0 flex-1">
                  <p className="font-semibold text-navy">
                    {sameDay ? formatDate(event.starts_at) : `${formatDate(event.starts_at)} to ${formatDate(event.ends_at)}`}
                  </p>
                  <p className="mt-0.5 flex flex-wrap items-center gap-x-2 text-sm text-muted-foreground">
                    <span className="flex items-center gap-1">
                      <Clock className="size-3.5" aria-hidden />
                      {sameDay
                        ? `${formatTime(event.starts_at)} – ${formatTime(event.ends_at)}`
                        : `${formatTime(event.starts_at)} until ${formatDateTime(event.ends_at)}`}{" "}
                      PKT
                    </span>
                  </p>
                </div>
                {countdown ? (
                  <span className="hidden shrink-0 rounded-full bg-navy px-3 py-1 text-xs font-semibold text-white sm:inline">{countdown}</span>
                ) : null}
              </div>
              <div className="flex items-center gap-4 p-4 sm:p-5">
                <span className="grid size-14 shrink-0 place-items-center rounded-2xl bg-brand-soft text-brand-strong" aria-hidden>
                  <MapPin className="size-6" />
                </span>
                <div className="min-w-0 flex-1">
                  <p className="font-semibold text-navy">{event.venue}</p>
                  {uni ? <p className="mt-0.5 text-sm text-muted-foreground">{uni.city ? `${uni.name}, ${uni.city}` : uni.name}</p> : null}
                </div>
                <a
                  href={mapsUrl}
                  target="_blank"
                  rel="noopener noreferrer"
                  className="flex min-h-11 shrink-0 items-center gap-1 text-sm font-semibold text-brand-strong hover:underline"
                >
                  Map <ArrowUpRight className="size-4" aria-hidden />
                </a>
              </div>
              {fromPrice !== null ? (
                <div className="flex items-center gap-4 p-4 sm:p-5">
                  <span className="grid size-14 shrink-0 place-items-center rounded-2xl bg-secondary text-navy" aria-hidden>
                    <Ticket className="size-6" />
                  </span>
                  <div className="min-w-0 flex-1">
                    <p className="font-semibold text-navy">
                      {onSaleTypes.length > 1 ? "From " : ""}
                      {formatPKR(fromPrice, { freeLabel: "Free entry" })}
                    </p>
                    <p className="mt-0.5 text-sm text-muted-foreground">Pay {org.name} directly. No TickLO fees.</p>
                  </div>
                  <a href="#tickets" className="hidden min-h-11 shrink-0 items-center text-sm font-semibold text-brand-strong hover:underline lg:flex">
                    Get tickets
                  </a>
                </div>
              ) : null}
            </div>

            <div className="mt-4 flex flex-wrap items-center gap-2">
              {!ended && !cancelled ? (
                <Button asChild variant="outline" size="sm" className="rounded-full">
                  <a
                    href={googleCalendarUrl({
                      name: event.name,
                      starts_at: event.starts_at,
                      ends_at: event.ends_at,
                      venue: event.venue,
                      url: absoluteUrl(pagePath),
                      details: event.description,
                    })}
                    target="_blank"
                    rel="noopener noreferrer"
                  >
                    <CalendarPlus /> Add to calendar
                  </a>
                </Button>
              ) : null}
              {!cancelled && !isPreview ? <ShareBar url={absoluteUrl(pagePath)} title={event.name} text={shareText} /> : null}
            </div>
          </header>

          {event.description ? (
            <section className="mt-8 rounded-3xl bg-white p-6 shadow-card ring-1 ring-navy/[0.06] sm:p-8" aria-labelledby="about-heading">
              <h2 id="about-heading" className="text-xl font-bold text-navy sm:text-2xl">
                About this event
              </h2>
              <div className="mt-3 text-[15px] leading-relaxed whitespace-pre-line text-slate-700 sm:text-base">{event.description}</div>
            </section>
          ) : null}
          {sessions.length ? (
            <PublicSchedule
              sessions={sessions}
              eventVenue={event.venue}
              registerBase={`${pagePath}/register`}
              eventUrl={absoluteUrl(pagePath)}
              open={eventOpen}
              now={now}
              sessionTickets={sessionTickets}
              hasPass={hasPass}
              sessionBase={`${pagePath}/s`}
            />
          ) : null}

          <section className="mt-8 flex flex-wrap items-center gap-4 rounded-3xl bg-white p-5 shadow-card ring-1 ring-navy/[0.06] sm:p-6" aria-label="Organiser">
            {org.logo_url ? (
              <Image src={org.logo_url} alt="" width={56} height={56} className="size-14 shrink-0 rounded-2xl object-cover ring-1 ring-navy/10" />
            ) : (
              <span className="grid size-14 shrink-0 place-items-center rounded-2xl bg-navy text-xl font-bold text-white" aria-hidden>
                {org.name.slice(0, 1).toUpperCase()}
              </span>
            )}
            <div className="min-w-0 flex-1">
              <p className="text-xs font-semibold tracking-wider text-muted-foreground uppercase">Organised by</p>
              <p className="text-lg leading-snug font-bold text-navy">{org.name}</p>
              {uni ? <p className="text-sm text-muted-foreground">{uni.name}</p> : null}
            </div>
            <Button asChild variant="outline" className="w-full rounded-full sm:w-auto">
              <Link href={orgPath(org.slug)}>View society</Link>
            </Button>
          </section>
        </div>

        <aside className="grid gap-4 lg:sticky lg:top-28 lg:self-start">
          {showCompetitionCard ? (
            <CompetitionCard
              competitions={competitions}
              registerBase={`${pagePath}/register`}
              now={now}
              eventOpen={eventOpen}
              notOpenText={cancelled ? "This event was cancelled." : ended ? "This event has ended." : paused ? "Registration is paused for now." : "Registration opens after TickLO approves this event."}
              waitlist={waitlist}
              loggedIn={Boolean(user)}
              loginHref={loginHref}
            />
          ) : null}
          {types.length ? (
          <BookingWidget
            eventId={event.id}
            types={types}
            maxPerOrder={event.max_tickets_per_order}
            onSale={onSale}
            closedReason={closedReason}
            loggedIn={Boolean(user)}
            loginHref={`/login?next=${encodeURIComponent(promo ? `${pagePath}?promo=${encodeURIComponent(promo.code)}` : pagePath)}`}
            needs={needs}
            referral={referral}
            initialPromo={promo}
            attendeeNames={event.attendee_names as AttendeeSetting}
            attendeeUniversity={event.attendee_university as AttendeeSetting}
            buyerName={user?.profile.full_name ?? ""}
            preselect={preselect}
            format={event.format}
            waitlist={waitlist}
            waitlistOpen={eventOpen}
            now={now}
            eventFields={event.format === "festival" ? undefined : ticketFieldsOf({ member: event.ticket_form }, { names: event.attendee_names, university: event.attendee_university })}
            sessions={sessions.map((x) => ({ id: x.id, name: x.name, kind: x.kind, starts_at: x.starts_at, ends_at: x.ends_at, pass_access: x.pass_access, questions: x.questions, attendee_names: x.attendee_names, attendee_university: x.attendee_university, form: x.form }))}
          />
          ) : null}
          {showCompeteBelow ? (
            <CompetitionCard
              competitions={competitions}
              registerBase={`${pagePath}/register`}
              now={now}
              eventOpen={eventOpen}
              title="Compete"
              notOpenText={cancelled ? "This event was cancelled." : ended ? "This event has ended." : paused ? "Registration is paused for now." : "Registration opens after TickLO approves this event."}
              waitlist={waitlist}
              loggedIn={Boolean(user)}
              loginHref={loginHref}
            />
          ) : null}
          <p className="flex items-start justify-center gap-1.5 px-2 text-center text-xs text-muted-foreground">
            <ShieldCheck className="mt-px size-3.5 shrink-0 text-brand-strong" aria-hidden />
            <span>You pay {org.name} directly by bank transfer or wallet. TickLO charges no fees.</span>
          </p>
          {showAmbassador && info ? (
            <AmbassadorCta
              eventId={event.id}
              loggedIn={Boolean(user)}
              loginHref={`/login?next=${encodeURIComponent(pagePath)}`}
              status={info.my_status}
              perk={ambassadorPerk ? (ambassadorPerk.startsWith("Rs") || /^\d/.test(ambassadorPerk) ? `earn ${ambassadorPerk}` : ambassadorPerk) : null}
            />
          ) : null}
        </aside>
      </div>
      {/* D-070: on phones the sidebar is far below – a bar to jump to it */}
      {eventOpen && (onSaleTypes.length || competitions.length) ? (
        <div className="fixed inset-x-0 bottom-0 z-40 px-3 pb-[max(0.75rem,env(safe-area-inset-bottom))] lg:hidden">
          <div className="mx-auto flex max-w-6xl items-center justify-between gap-3 rounded-2xl bg-navy py-2.5 pr-2.5 pl-4 text-white shadow-lift">
            <p className="min-w-0 text-sm">
              <span className="block truncate text-xs text-white/70">{event.name}</span>
              <span className="font-heading text-base font-bold">
                {fromPrice !== null
                  ? `${onSaleTypes.length > 1 ? "From " : ""}${formatPKR(fromPrice, { freeLabel: "Free" })}`
                  : `${competitions.length} competition${competitions.length === 1 ? "" : "s"}`}
              </span>
            </p>
            <Button asChild variant="brand" className="shrink-0 rounded-xl px-5">
              <a href={onSaleTypes.length ? "#tickets" : "#register"}>{onSaleTypes.length ? "Get tickets" : "Register"}</a>
            </Button>
          </div>
        </div>
      ) : null}
    </article>
  );
}
