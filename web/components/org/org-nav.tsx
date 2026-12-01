"use client";

// D-096: organizer dashboard navigation. Desktop: a sidebar with the society and the
// current event's 4 groups. Phones: a bottom bar (society items, or the event's groups
// inside an event). Both hide on the full-screen paper ticket designer.

import Image from "next/image";
import Link from "next/link";
import { usePathname } from "next/navigation";
import {
  Banknote,
  Building2,
  CalendarDays,
  CalendarPlus,
  ChartColumn,
  ChevronDown,
  ExternalLink,
  History,
  LayoutDashboard,
  MessageCircle,
  Settings2,
  Users,
  Wallet,
  type LucideIcon,
} from "lucide-react";
import { StatusBadge } from "@/components/status-badge";
import { Button } from "@/components/ui/button";
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuLabel, DropdownMenuTrigger } from "@/components/ui/dropdown-menu";
import {
  activeItem,
  eventGroupOf,
  eventGroups,
  eventSlugOf,
  isFullScreen,
  societyNav,
  societyNavActive,
  type EventGroup,
  type EventGroupKey,
  type SocietyNavKey,
} from "@/lib/org-nav";
import { cn } from "@/lib/utils";

export interface NavEvent {
  slug: string;
  name: string;
  status: string;
  format: string;
  pending: number;
}

export interface NavSociety {
  slug: string;
  name: string;
  status: string;
  logoUrl: string | null;
}

const SOCIETY_ICONS: Record<SocietyNavKey, LucideIcon> = {
  events: CalendarDays,
  team: Users,
  accounts: Wallet,
  profile: Building2,
  history: History,
};

const GROUP_ICONS: Record<EventGroupKey, LucideIcon> = {
  overview: LayoutDashboard,
  setup: Settings2,
  sales: Banknote,
  report: ChartColumn,
};

const FORMAT_EMOJI: Record<string, string> = { festival: "🎪", competition: "🏆" };

function Badge({ count, className }: { count?: number; className?: string }) {
  if (!count) return null;
  return (
    <span
      className={cn("inline-flex min-w-5 items-center justify-center rounded-full bg-red-600 px-1.5 text-[11px] leading-5 font-bold text-white tabular-nums", className)}
      aria-label={`${count} to check`}
    >
      {count > 99 ? "99+" : count}
    </span>
  );
}

export function SocietyLogo({ society, size = "md" }: { society: NavSociety; size?: "sm" | "md" }) {
  return (
    <span className={cn("relative shrink-0 overflow-hidden bg-navy", size === "sm" ? "size-10 rounded-xl" : "size-12 rounded-2xl")}>
      {society.logoUrl ? (
        <Image src={society.logoUrl} alt="" fill sizes="48px" className="object-cover" />
      ) : (
        <span className="flex size-full items-center justify-center font-heading text-lg font-bold text-white">{society.name[0]}</span>
      )}
    </span>
  );
}

export function HelpLink({ href, className }: { href: string; className?: string }) {
  return (
    <a
      href={href}
      target="_blank"
      rel="noopener noreferrer"
      className={cn("inline-flex items-center gap-2 text-sm font-medium text-slate-600 hover:text-brand-strong", className)}
    >
      <MessageCircle className="size-4" aria-hidden /> Need help? WhatsApp us
    </a>
  );
}

function SideLink({ href, icon: Icon, label, active, badge, nested }: { href: string; icon: LucideIcon; label: string; active: boolean; badge?: number; nested?: boolean }) {
  return (
    <Link
      href={href}
      aria-current={active ? "page" : undefined}
      className={cn(
        "flex h-10 items-center gap-2.5 rounded-xl px-3 text-sm font-medium transition-colors",
        nested && "h-9 pl-4",
        active ? "bg-navy text-white" : "text-slate-600 hover:bg-secondary hover:text-navy",
      )}
    >
      <Icon className="size-4 shrink-0" aria-hidden />
      <span className="min-w-0 flex-1 truncate">{label}</span>
      <Badge count={badge} />
    </Link>
  );
}

export function OrgSidebar({
  society,
  isOwner,
  events,
  recent,
  pendingTotal,
  helpHref,
}: {
  society: NavSociety;
  isOwner: boolean;
  /** Every event of the society (to find the current one). */
  events: NavEvent[];
  /** Live, upcoming and draft events listed in the sidebar (slugs, in order). */
  recent: string[];
  pendingTotal: number;
  helpHref: string;
}) {
  const pathname = usePathname();
  if (isFullScreen(pathname)) return null;
  const base = `/org/${society.slug}`;
  const currentSlug = eventSlugOf(pathname, base);
  const bySlug = new Map(events.map((e) => [e.slug, e]));
  const listed = recent.map((s) => bySlug.get(s)).filter((e): e is NavEvent => Boolean(e));
  const current = currentSlug ? bySlug.get(currentSlug) : undefined;
  if (current && !listed.includes(current)) listed.unshift(current);

  return (
    <aside className="no-print hidden w-56 shrink-0 lg:block" aria-label="Dashboard menu">
      <div className="sticky top-24 grid max-h-[calc(100dvh-7rem)] gap-5 overflow-y-auto pb-6">
        <div className="grid gap-3 rounded-2xl bg-white p-3 shadow-card ring-1 ring-navy/[0.06]">
          <div className="flex items-center gap-3">
            <SocietyLogo society={society} />
            <div className="min-w-0">
              <p className="truncate font-heading font-bold text-navy" title={society.name}>
                {society.name}
              </p>
              <StatusBadge status={society.status} />
            </div>
          </div>
          {society.status === "approved" ? (
            <Link href={`/s/${society.slug}`} className="inline-flex items-center gap-1 text-xs font-medium text-brand-strong hover:underline">
              Your public page <ExternalLink className="size-3" aria-hidden />
            </Link>
          ) : null}
        </div>

        <nav aria-label="Society">
          <ul className="grid gap-0.5">
            {societyNav(base, isOwner, pendingTotal).map((item) => (
              <li key={item.key}>
                <SideLink href={item.href} icon={SOCIETY_ICONS[item.key]} label={item.label} badge={item.badge} active={!current && societyNavActive(pathname, item)} />
              </li>
            ))}
          </ul>
        </nav>

        <nav aria-label="Your events" className="grid gap-1">
          <p className="px-3 text-xs font-semibold tracking-widest text-muted-foreground uppercase">Your events</p>
          {listed.length ? (
            <ul className="grid gap-0.5">
              {listed.map((e) => {
                const isCurrent = e === current;
                const eventBase = `${base}/events/${e.slug}`;
                return (
                  <li key={e.slug}>
                    <Link
                      href={eventBase}
                      className={cn(
                        "flex min-h-10 items-center gap-2 rounded-xl px-3 py-2 text-sm transition-colors",
                        isCurrent ? "font-semibold text-navy" : "text-slate-600 hover:bg-secondary hover:text-navy",
                      )}
                    >
                      <span aria-hidden>{FORMAT_EMOJI[e.format] ?? "🎟"}</span>
                      <span className="min-w-0 flex-1 truncate" title={e.name}>
                        {e.name}
                      </span>
                      {isCurrent ? null : <Badge count={e.pending} />}
                    </Link>
                    {isCurrent ? <EventGroupLinks pathname={pathname} groups={eventGroups(eventBase, { format: e.format, showSchedule: false, pending: e.pending })} base={eventBase} /> : null}
                  </li>
                );
              })}
            </ul>
          ) : (
            <p className="px-3 text-sm text-muted-foreground">No events yet.</p>
          )}
          <Button asChild variant="brand" className="mt-1">
            <Link href={`${base}/events/new`}>
              <CalendarPlus aria-hidden /> New event
            </Link>
          </Button>
        </nav>

        <HelpLink href={helpHref} className="px-3" />
      </div>
    </aside>
  );
}

function EventGroupLinks({ pathname, groups, base }: { pathname: string; groups: EventGroup[]; base: string }) {
  const active = eventGroupOf(pathname, base);
  return (
    <ul className="mt-0.5 mb-1 ml-3 grid gap-0.5 border-l-2 border-brand/30 pl-2">
      {groups.map((g) => (
        <li key={g.key}>
          <SideLink nested href={g.href} icon={GROUP_ICONS[g.key]} label={g.label} badge={g.badge} active={active === g.key} />
        </li>
      ))}
    </ul>
  );
}

function BarLink({ href, icon: Icon, label, active, badge }: { href: string; icon: LucideIcon; label: string; active: boolean; badge?: number }) {
  return (
    <Link
      href={href}
      aria-current={active ? "page" : undefined}
      className={cn("relative flex h-16 flex-col items-center justify-center gap-1 text-[11px] font-semibold", active ? "text-brand-strong" : "text-slate-500")}
    >
      <span className={cn("flex h-7 w-12 items-center justify-center rounded-full", active && "bg-brand-soft")}>
        <Icon className="size-5" aria-hidden />
      </span>
      <span className="max-w-full truncate px-1">{label}</span>
      <Badge count={badge} className="absolute top-1.5 left-1/2 ml-2" />
    </Link>
  );
}

/** Phones and tablets: fixed bar at the bottom, like an app. */
export function OrgBottomBar({ society, isOwner, events, pendingTotal }: { society: NavSociety; isOwner: boolean; events: NavEvent[]; pendingTotal: number }) {
  const pathname = usePathname();
  if (isFullScreen(pathname)) return null;
  const base = `/org/${society.slug}`;
  const slug = eventSlugOf(pathname, base);
  const event = slug ? events.find((e) => e.slug === slug) : undefined;

  let links: { key: string; href: string; icon: LucideIcon; label: string; active: boolean; badge?: number }[];
  if (event) {
    const eventBase = `${base}/events/${event.slug}`;
    const active = eventGroupOf(pathname, eventBase);
    links = eventGroups(eventBase, { format: event.format, showSchedule: false, pending: event.pending }).map((g) => ({
      key: g.key,
      href: g.href,
      icon: GROUP_ICONS[g.key],
      label: g.label,
      active: active === g.key,
      badge: g.badge,
    }));
  } else {
    links = societyNav(base, isOwner, pendingTotal).map((i) => ({
      key: i.key,
      href: i.href,
      icon: SOCIETY_ICONS[i.key],
      label: i.label === "Payment accounts" ? "Accounts" : i.label,
      active: societyNavActive(pathname, i),
      badge: i.badge,
    }));
  }

  return (
    <nav
      data-bottom-bar
      aria-label={event ? "Event menu" : "Society menu"}
      className="no-print fixed inset-x-0 bottom-0 z-40 border-t border-navy/10 bg-white/95 pb-[env(safe-area-inset-bottom)] shadow-lift backdrop-blur lg:hidden"
    >
      <ul className="mx-auto grid max-w-lg" style={{ gridTemplateColumns: `repeat(${links.length}, minmax(0, 1fr))` }}>
        {links.map((l) => (
          <li key={l.key}>
            <BarLink href={l.href} icon={l.icon} label={l.label} active={l.active} badge={l.badge} />
          </li>
        ))}
      </ul>
    </nav>
  );
}

/** The sub-tabs of the event group the page belongs to, and one line saying what the page is for. */
export function EventSubnav({ base, groups }: { base: string; groups: EventGroup[] }) {
  const pathname = usePathname();
  const group = groups.find((g) => g.key === eventGroupOf(pathname, base));
  if (!group || group.items.length === 0) return null;
  const current = activeItem(pathname, group.items);
  return (
    <div className="no-print mb-6 grid gap-2">
      <nav aria-label={group.label} className="overflow-x-auto border-b border-navy/10">
        <ul className="flex min-w-max gap-1">
          {group.items.map((i) => {
            const active = i === current;
            return (
              <li key={i.href}>
                <Link
                  href={i.href}
                  aria-current={active ? "page" : undefined}
                  className={cn(
                    "-mb-px inline-flex h-11 items-center gap-2 border-b-2 px-3 text-sm font-semibold whitespace-nowrap transition-colors",
                    active ? "border-brand text-navy" : "border-transparent text-slate-500 hover:text-navy",
                  )}
                >
                  {i.label}
                  <Badge count={i.badge} />
                </Link>
              </li>
            );
          })}
        </ul>
      </nav>
      {current?.hint ? <p className="text-sm text-muted-foreground">{current.hint}</p> : null}
    </div>
  );
}

/** Phones: tap the event name to jump to another event. */
export function EventSwitcher({ societySlug, current, events }: { societySlug: string; current: string; events: NavEvent[] }) {
  if (events.length < 2) return null;
  return (
    <DropdownMenu>
      <DropdownMenuTrigger className="inline-flex h-9 items-center gap-1 rounded-full bg-secondary px-3 text-sm font-medium text-navy hover:bg-brand-soft lg:hidden">
        Switch event <ChevronDown className="size-4" aria-hidden />
      </DropdownMenuTrigger>
      <DropdownMenuContent align="start" className="max-h-80 w-72 overflow-y-auto">
        <DropdownMenuLabel>Your events</DropdownMenuLabel>
        {events.map((e) => (
          <DropdownMenuItem key={e.slug} asChild>
            <Link href={`/org/${societySlug}/events/${e.slug}`} className={cn("flex items-center gap-2", e.slug === current && "font-semibold")}>
              <span aria-hidden>{FORMAT_EMOJI[e.format] ?? "🎟"}</span>
              <span className="min-w-0 flex-1 truncate">{e.name}</span>
              <Badge count={e.pending} />
            </Link>
          </DropdownMenuItem>
        ))}
      </DropdownMenuContent>
    </DropdownMenu>
  );
}
