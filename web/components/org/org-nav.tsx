"use client";

// D-096 / D-097: organizer app shell navigation.
// Desktop: a full-height light sidebar (society switcher, search, society pages, your events with
// the open event's 4 groups, help, account) that folds into an icon rail, and a top bar with
// breadcrumbs. Phones: a top bar (society switcher, search, account) and a bottom bar.
// Everything hides on the full-screen paper ticket designer.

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
  ChevronRight,
  ChevronsLeft,
  ChevronsRight,
  ChevronsUpDown,
  ExternalLink,
  Globe,
  History,
  LayoutDashboard,
  LogOut,
  MessageCircle,
  Plus,
  Search,
  Settings2,
  Shield,
  Ticket,
  User,
  Users,
  Wallet,
  type LucideIcon,
} from "lucide-react";
import { Avatar, AvatarFallback, AvatarImage } from "@/components/ui/avatar";
import { Button } from "@/components/ui/button";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuLabel,
  DropdownMenuSeparator,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import { Tooltip, TooltipContent, TooltipTrigger } from "@/components/ui/tooltip";
import {
  activeItem,
  breadcrumbs,
  eventDot,
  eventGroupOf,
  eventGroups,
  isFullScreen,
  societyNav,
  societyNavActive,
  type DotTone,
  type EventGroup,
  type EventGroupKey,
  type SocietyNavKey,
} from "@/lib/org-nav";
import { roleLabel } from "@/lib/roles";
import { cn } from "@/lib/utils";
import { useOrgShell, type NavEvent, type NavSociety } from "./shell";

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

const DOT_TONES: Record<DotTone, string> = {
  live: "bg-brand",
  waiting: "bg-amber-400",
  draft: "bg-slate-300",
  back: "bg-red-500",
  off: "bg-slate-400",
};

function initials(name: string) {
  return (
    name
      .split(/\s+/)
      .filter(Boolean)
      .slice(0, 2)
      .map((p) => p[0]?.toUpperCase())
      .join("") || "?"
  );
}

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

/** Tooltip on the right, only while the sidebar is folded into icons. */
function RailTip({ show, label, children }: { show: boolean; label: string; children: React.ReactElement }) {
  if (!show) return children;
  return (
    <Tooltip>
      <TooltipTrigger asChild>{children}</TooltipTrigger>
      <TooltipContent side="right">{label}</TooltipContent>
    </Tooltip>
  );
}

export function SocietyLogo({ society, size = "md" }: { society: Pick<NavSociety, "name" | "logoUrl">; size?: "xs" | "sm" | "md" }) {
  return (
    <span className={cn("relative shrink-0 overflow-hidden bg-navy", size === "xs" ? "size-6 rounded-md" : size === "sm" ? "size-8 rounded-lg" : "size-9 rounded-xl")}>
      {society.logoUrl ? (
        <Image src={society.logoUrl} alt="" fill sizes="36px" className="object-cover" />
      ) : (
        <span className={cn("flex size-full items-center justify-center font-heading font-bold text-white", size === "xs" ? "text-[11px]" : "text-sm")}>{society.name[0]}</span>
      )}
    </span>
  );
}

function EventThumb({ event, active }: { event: NavEvent; active?: boolean }) {
  return (
    <span className={cn("relative size-6 shrink-0 overflow-hidden rounded-md bg-secondary ring-1 ring-navy/10", active && "ring-2 ring-brand")}>
      {event.posterUrl ? (
        <Image src={event.posterUrl} alt="" fill sizes="24px" className="object-cover" />
      ) : (
        <span className="flex size-full items-center justify-center text-xs" aria-hidden>
          {FORMAT_EMOJI[event.format] ?? "🎟"}
        </span>
      )}
    </span>
  );
}

function Dot({ status }: { status: string }) {
  const d = eventDot(status);
  return (
    <span className={cn("size-2 shrink-0 rounded-full", DOT_TONES[d.tone])} title={d.label}>
      <span className="sr-only">{d.label}</span>
    </span>
  );
}

function SideLink({
  href,
  icon: Icon,
  label,
  active,
  badge,
  nested,
  rail,
}: {
  href: string;
  icon: LucideIcon;
  label: string;
  active: boolean;
  badge?: number;
  nested?: boolean;
  rail: boolean;
}) {
  return (
    <RailTip show={rail} label={badge ? `${label} (${badge})` : label}>
      <Link
        href={href}
        aria-current={active ? "page" : undefined}
        aria-label={rail ? label : undefined}
        className={cn(
          "relative flex items-center gap-3 rounded-lg text-sm font-medium transition-colors",
          nested ? "h-8" : "h-9",
          rail ? "justify-center px-0" : "px-2.5",
          active
            ? cn(
                "bg-brand-soft font-semibold text-brand-strong",
                !nested && "before:absolute before:inset-y-1.5 before:-left-3 before:w-[3px] before:rounded-r-full before:bg-brand",
              )
            : "text-slate-600 hover:bg-navy/[0.04] hover:text-navy",
        )}
      >
        <Icon className={cn("shrink-0", nested ? "size-4" : "size-5", active ? "text-brand-strong" : "text-slate-500")} aria-hidden />
        {rail ? (badge ? <span className="absolute top-1 right-1 size-2 rounded-full bg-red-600" aria-hidden /> : null) : <span className="min-w-0 flex-1 truncate">{label}</span>}
        {rail ? null : <Badge count={badge} />}
      </Link>
    </RailTip>
  );
}

/** Slack-style society switcher: logo, name, and every society the person runs. */
function SocietySwitcher({ rail, compact }: { rail?: boolean; compact?: boolean }) {
  const { data } = useOrgShell();
  const { society } = data;
  return (
    <DropdownMenu>
      <DropdownMenuTrigger
        className={cn(
          "flex min-w-0 items-center gap-2.5 rounded-xl text-left outline-none hover:bg-navy/[0.04] focus-visible:ring-2 focus-visible:ring-brand/40",
          rail ? "size-11 justify-center" : compact ? "h-10 max-w-[60vw] px-1.5" : "h-12 w-full px-2",
        )}
        aria-label={`${society.name}: switch society`}
      >
        <SocietyLogo society={society} size={compact ? "sm" : "md"} />
        {rail ? null : (
          <>
            <span className="min-w-0 flex-1">
              <span className="block truncate font-heading text-sm font-bold text-navy">{society.name}</span>
              {compact ? null : <span className="block truncate text-xs text-muted-foreground">Organizer dashboard</span>}
            </span>
            <ChevronsUpDown className="size-4 shrink-0 text-muted-foreground" aria-hidden />
          </>
        )}
      </DropdownMenuTrigger>
      <DropdownMenuContent align="start" className="w-64">
        <DropdownMenuLabel>Your societies</DropdownMenuLabel>
        {data.societies.map((s) => (
          <DropdownMenuItem key={s.slug} asChild>
            <Link href={`/org/${s.slug}`} className="flex min-h-11 items-center gap-2.5">
              <SocietyLogo society={s} size="xs" />
              <span className="min-w-0 flex-1">
                <span className={cn("block truncate text-sm", s.slug === society.slug && "font-semibold")}>{s.name}</span>
                <span className="block text-xs text-muted-foreground">{roleLabel(s.role)}</span>
              </span>
              {s.slug === society.slug ? <span className="size-2 rounded-full bg-brand" aria-label="Open now" /> : null}
            </Link>
          </DropdownMenuItem>
        ))}
        <DropdownMenuSeparator />
        {society.status === "approved" ? (
          <DropdownMenuItem asChild>
            <Link href={`/s/${society.slug}`} className="min-h-11">
              <ExternalLink /> Your public page
            </Link>
          </DropdownMenuItem>
        ) : null}
        <DropdownMenuItem asChild>
          <Link href="/org/new" className="min-h-11">
            <Plus /> Register a society
          </Link>
        </DropdownMenuItem>
        <DropdownMenuItem asChild>
          <Link href="/" className="min-h-11">
            <Globe /> TickLO website
          </Link>
        </DropdownMenuItem>
      </DropdownMenuContent>
    </DropdownMenu>
  );
}

/** Avatar menu: profile, tickets, help, website, log out. */
function AccountMenu({ variant }: { variant: "full" | "rail" | "compact" }) {
  const { data } = useOrgShell();
  const { user } = data;
  const avatar = (
    <Avatar className="size-8">
      {user.avatarUrl ? <AvatarImage src={user.avatarUrl} alt="" /> : null}
      <AvatarFallback className="bg-navy text-xs font-semibold text-white">{initials(user.name)}</AvatarFallback>
    </Avatar>
  );
  return (
    <DropdownMenu>
      <DropdownMenuTrigger
        className={cn(
          "flex min-w-0 items-center gap-2.5 rounded-xl outline-none hover:bg-navy/[0.04] focus-visible:ring-2 focus-visible:ring-brand/40",
          variant === "full" ? "h-12 w-full px-2 text-left" : "size-11 justify-center",
        )}
        aria-label="Your account"
      >
        {avatar}
        {variant === "full" ? (
          <>
            <span className="min-w-0 flex-1">
              <span className="block truncate text-sm font-semibold text-navy">{user.name}</span>
              <span className="block truncate text-xs text-muted-foreground">{user.email}</span>
            </span>
            <ChevronsUpDown className="size-4 shrink-0 text-muted-foreground" aria-hidden />
          </>
        ) : null}
      </DropdownMenuTrigger>
      <DropdownMenuContent align={variant === "compact" ? "end" : "start"} side={variant === "compact" ? "bottom" : "top"} className="w-60">
        <DropdownMenuLabel className="grid">
          <span className="truncate">{user.name}</span>
          <span className="truncate text-xs font-normal text-muted-foreground">{user.email}</span>
        </DropdownMenuLabel>
        <DropdownMenuSeparator />
        <DropdownMenuItem asChild>
          <Link href="/me/profile" className="min-h-11">
            <User /> My profile
          </Link>
        </DropdownMenuItem>
        <DropdownMenuItem asChild>
          <Link href="/me/tickets" className="min-h-11">
            <Ticket /> My tickets
          </Link>
        </DropdownMenuItem>
        {user.isAdmin ? (
          <DropdownMenuItem asChild>
            <Link href="/admin" className="min-h-11">
              <Shield /> Admin
            </Link>
          </DropdownMenuItem>
        ) : null}
        <DropdownMenuItem asChild>
          <a href={data.helpHref} target="_blank" rel="noopener noreferrer" className="min-h-11">
            <MessageCircle /> Help on WhatsApp
          </a>
        </DropdownMenuItem>
        <DropdownMenuItem asChild>
          <Link href="/" className="min-h-11">
            <Globe /> TickLO website
          </Link>
        </DropdownMenuItem>
        <DropdownMenuSeparator />
        <form action="/auth/signout" method="post">
          <DropdownMenuItem asChild>
            <button type="submit" className="min-h-11 w-full">
              <LogOut /> Log out
            </button>
          </DropdownMenuItem>
        </form>
      </DropdownMenuContent>
    </DropdownMenu>
  );
}

function SearchButton({ rail }: { rail: boolean }) {
  const { openSearch } = useOrgShell();
  return (
    <RailTip show={rail} label="Search (Ctrl K)">
      <button
        type="button"
        onClick={openSearch}
        aria-label="Search"
        className={cn(
          "flex h-9 items-center gap-2.5 rounded-lg bg-white text-sm text-muted-foreground ring-1 ring-navy/[0.08] hover:text-navy hover:ring-navy/20",
          rail ? "w-11 justify-center" : "w-full px-2.5",
        )}
      >
        <Search className="size-4 shrink-0" aria-hidden />
        {rail ? null : (
          <>
            <span className="flex-1 text-left">Search</span>
            <kbd className="rounded border border-navy/10 bg-secondary px-1.5 text-[11px] font-medium">Ctrl K</kbd>
          </>
        )}
      </button>
    </RailTip>
  );
}

export function OrgSidebar() {
  const pathname = usePathname();
  const { data, base, current, collapsed: rail, toggleCollapsed } = useOrgShell();
  if (isFullScreen(pathname)) return null;
  const bySlug = new Map(data.events.map((e) => [e.slug, e]));
  const listed = data.recent.map((s) => bySlug.get(s)).filter((e): e is NavEvent => Boolean(e));
  if (current && !listed.includes(current)) listed.unshift(current);

  return (
    <aside
      className={cn(
        "no-print sticky top-0 hidden h-dvh shrink-0 flex-col border-r border-navy/[0.08] bg-[#F7F9FB] transition-[width] duration-200 lg:flex",
        rail ? "w-[72px]" : "w-64",
      )}
      aria-label="Dashboard menu"
    >
      <div className={cn("grid gap-2 p-3", rail && "justify-items-center")}>
        <SocietySwitcher rail={rail} />
        <SearchButton rail={rail} />
      </div>

      <div className={cn("grid flex-1 content-start gap-6 overflow-y-auto px-3 py-3", rail && "justify-items-stretch")}>
        <nav aria-label="Society">
          <ul className="grid gap-0.5">
            {societyNav(base, data.isOwner, data.pendingTotal).map((item) => (
              <li key={item.key}>
                <SideLink rail={rail} href={item.href} icon={SOCIETY_ICONS[item.key]} label={item.label} badge={item.badge} active={!current && societyNavActive(pathname, item)} />
              </li>
            ))}
          </ul>
        </nav>

        <nav aria-label="Your events" className="grid gap-1">
          {rail ? <span className="mx-auto mb-1 h-px w-8 bg-navy/10" aria-hidden /> : <p className="px-2.5 text-[11px] font-semibold tracking-widest text-muted-foreground uppercase">Your events</p>}
          {listed.length ? (
            <ul className="grid gap-0.5">
              {listed.map((e) => {
                const isCurrent = e === current;
                const eventBase = `${base}/events/${e.slug}`;
                return (
                  <li key={e.slug}>
                    <RailTip show={rail} label={e.name}>
                      <Link
                        href={eventBase}
                        aria-label={rail ? e.name : undefined}
                        className={cn(
                          "relative flex h-9 items-center gap-2.5 rounded-lg text-sm transition-colors",
                          rail ? "justify-center" : "px-2.5",
                          isCurrent ? "font-semibold text-navy" : "text-slate-600 hover:bg-navy/[0.04] hover:text-navy",
                        )}
                      >
                        <EventThumb event={e} active={isCurrent && rail} />
                        {rail ? (
                          e.pending && !isCurrent ? <span className="absolute top-1 right-2 size-2 rounded-full bg-red-600" aria-hidden /> : null
                        ) : (
                          <>
                            <span className="min-w-0 flex-1 truncate" title={e.name}>
                              {e.name}
                            </span>
                            {e.pending && !isCurrent ? <Badge count={e.pending} /> : <Dot status={e.status} />}
                          </>
                        )}
                      </Link>
                    </RailTip>
                    {isCurrent ? <EventGroupLinks rail={rail} pathname={pathname} groups={eventGroups(eventBase, { format: e.format, showSchedule: false, pending: e.pending })} base={eventBase} /> : null}
                  </li>
                );
              })}
            </ul>
          ) : rail ? null : (
            <p className="px-2.5 text-sm text-muted-foreground">No events yet.</p>
          )}
          <RailTip show={rail} label="New event">
            <Button asChild variant="brand" size={rail ? "icon" : "default"} className={cn("mt-2", rail ? "mx-auto" : "w-full")}>
              <Link href={`${base}/events/new`} aria-label={rail ? "New event" : undefined}>
                <CalendarPlus aria-hidden /> {rail ? null : "New event"}
              </Link>
            </Button>
          </RailTip>
        </nav>
      </div>

      <div className={cn("grid gap-1 border-t border-navy/[0.08] p-3", rail && "justify-items-center")}>
        <RailTip show={rail} label="Help on WhatsApp">
          <a
            href={data.helpHref}
            target="_blank"
            rel="noopener noreferrer"
            aria-label={rail ? "Help on WhatsApp" : undefined}
            className={cn("flex h-9 items-center gap-3 rounded-lg text-sm font-medium text-slate-600 hover:bg-navy/[0.04] hover:text-brand-strong", rail ? "w-11 justify-center" : "px-2.5")}
          >
            <MessageCircle className="size-5 shrink-0 text-slate-500" aria-hidden />
            {rail ? null : "Need help? WhatsApp us"}
          </a>
        </RailTip>
        <AccountMenu variant={rail ? "rail" : "full"} />
        <RailTip show={rail} label="Open menu">
          <button
            type="button"
            onClick={toggleCollapsed}
            aria-label={rail ? "Open menu" : "Fold menu into icons"}
            className={cn("flex h-9 items-center gap-3 rounded-lg text-sm text-muted-foreground hover:bg-navy/[0.04] hover:text-navy", rail ? "w-11 justify-center" : "px-2.5")}
          >
            {rail ? <ChevronsRight className="size-5" aria-hidden /> : <ChevronsLeft className="size-5" aria-hidden />}
            {rail ? null : "Collapse"}
          </button>
        </RailTip>
      </div>
    </aside>
  );
}

function EventGroupLinks({ pathname, groups, base, rail }: { pathname: string; groups: EventGroup[]; base: string; rail: boolean }) {
  const active = eventGroupOf(pathname, base);
  return (
    <ul className={cn("mt-0.5 mb-1 grid animate-in gap-0.5 duration-200 fade-in-0 slide-in-from-top-1", rail ? "" : "ml-[21px] border-l border-navy/10 pl-2")}>
      {groups.map((g) => (
        <li key={g.key}>
          <SideLink rail={rail} nested href={g.href} icon={GROUP_ICONS[g.key]} label={g.label} badge={g.badge} active={active === g.key} />
        </li>
      ))}
    </ul>
  );
}

/** Top of the page: breadcrumbs on desktop; society switcher, search and account on phones. */
export function OrgTopBar() {
  const pathname = usePathname();
  const { data, base, current, openSearch } = useOrgShell();
  const crumbs = breadcrumbs(pathname, { base, name: data.society.name, isOwner: data.isOwner }, current);
  return (
    <header className="no-print sticky top-0 z-30 flex h-14 shrink-0 items-center gap-2 border-b border-navy/[0.08] bg-white/85 px-3 backdrop-blur-md sm:px-6 lg:px-8">
      <div className="flex min-w-0 flex-1 items-center lg:hidden">
        <SocietySwitcher compact />
      </div>
      <nav aria-label="Breadcrumb" className="hidden min-w-0 flex-1 lg:block">
        <ol className="flex min-w-0 items-center gap-1.5 text-sm">
          {crumbs.map((c, i) => (
            <li key={`${c.label}-${i}`} className={cn("flex min-w-0 items-center gap-1.5", i === 0 && crumbs.length > 2 && "shrink-0")}>
              {i > 0 ? <ChevronRight className="size-3.5 shrink-0 text-slate-300" aria-hidden /> : null}
              {c.href ? (
                <Link href={c.href} className="truncate text-muted-foreground hover:text-navy">
                  {c.label}
                </Link>
              ) : (
                <span className="truncate font-semibold text-navy" aria-current="page">
                  {c.label}
                </span>
              )}
            </li>
          ))}
        </ol>
      </nav>
      <button type="button" onClick={openSearch} aria-label="Search" className="flex size-11 items-center justify-center rounded-xl text-slate-600 hover:bg-navy/[0.04] lg:hidden">
        <Search className="size-5" aria-hidden />
      </button>
      {current ? null : (
        <Button asChild variant="brand" size="sm" className="hidden lg:inline-flex">
          <Link href={`${base}/events/new`}>
            <CalendarPlus aria-hidden /> New event
          </Link>
        </Button>
      )}
      <div className="lg:hidden">
        <AccountMenu variant="compact" />
      </div>
    </header>
  );
}

/** Phones and tablets: fixed bar at the bottom, like an app; a green pill slides to the open tab. */
export function OrgBottomBar() {
  const pathname = usePathname();
  const { data, base, current } = useOrgShell();
  if (isFullScreen(pathname)) return null;

  let links: { key: string; href: string; icon: LucideIcon; label: string; active: boolean; badge?: number }[];
  if (current) {
    const eventBase = `${base}/events/${current.slug}`;
    const active = eventGroupOf(pathname, eventBase);
    links = eventGroups(eventBase, { format: current.format, showSchedule: false, pending: current.pending }).map((g) => ({
      key: g.key,
      href: g.href,
      icon: GROUP_ICONS[g.key],
      label: g.label,
      active: active === g.key,
      badge: g.badge,
    }));
  } else {
    links = societyNav(base, data.isOwner, data.pendingTotal).map((i) => ({
      key: i.key,
      href: i.href,
      icon: SOCIETY_ICONS[i.key],
      label: i.label === "Payment accounts" ? "Accounts" : i.label,
      active: societyNavActive(pathname, i),
      badge: i.badge,
    }));
  }
  const activeIndex = links.findIndex((l) => l.active);

  return (
    <nav
      data-bottom-bar
      aria-label={current ? "Event menu" : "Society menu"}
      className="no-print fixed inset-x-0 bottom-0 z-40 border-t border-navy/10 bg-white/95 pb-[env(safe-area-inset-bottom)] shadow-lift backdrop-blur lg:hidden"
    >
      <ul className="relative mx-auto grid max-w-lg" style={{ gridTemplateColumns: `repeat(${links.length}, minmax(0, 1fr))` }}>
        {activeIndex >= 0 ? (
          <span
            className="pointer-events-none absolute top-[9px] left-0 flex justify-center transition-transform duration-300 ease-out motion-reduce:transition-none"
            style={{ width: `${100 / links.length}%`, transform: `translateX(${activeIndex * 100}%)` }}
            aria-hidden
          >
            <span className="h-7 w-14 rounded-full bg-brand-soft" />
          </span>
        ) : null}
        {links.map((l) => {
          const Icon = l.icon;
          return (
            <li key={l.key}>
              <Link
                href={l.href}
                aria-current={l.active ? "page" : undefined}
                className={cn("relative flex h-16 flex-col items-center justify-center gap-1 text-[11px] font-semibold transition-colors", l.active ? "text-brand-strong" : "text-slate-500")}
              >
                <span className="relative flex h-7 w-14 items-center justify-center">
                  <Icon className="size-5" aria-hidden />
                  <Badge count={l.badge} className="absolute -top-1 left-1/2 ml-1.5" />
                </span>
                <span className="max-w-full truncate px-1">{l.label}</span>
              </Link>
            </li>
          );
        })}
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

/** Phones: jump to another event without going back to the list. */
export function EventSwitcher({ current }: { current: string }) {
  const { data, base } = useOrgShell();
  if (data.events.length < 2) return null;
  return (
    <DropdownMenu>
      <DropdownMenuTrigger className="inline-flex h-9 items-center gap-1 rounded-full bg-secondary px-3 text-sm font-medium text-navy hover:bg-brand-soft lg:hidden">
        Switch event <ChevronDown className="size-4" aria-hidden />
      </DropdownMenuTrigger>
      <DropdownMenuContent align="end" className="max-h-80 w-72 overflow-y-auto">
        <DropdownMenuLabel>Your events</DropdownMenuLabel>
        {data.events.map((e) => (
          <DropdownMenuItem key={e.slug} asChild>
            <Link href={`${base}/events/${e.slug}`} className={cn("flex min-h-11 items-center gap-2.5", e.slug === current && "font-semibold")}>
              <EventThumb event={e} />
              <span className="min-w-0 flex-1 truncate">{e.name}</span>
              {e.pending ? <Badge count={e.pending} /> : <Dot status={e.status} />}
            </Link>
          </DropdownMenuItem>
        ))}
      </DropdownMenuContent>
    </DropdownMenu>
  );
}
