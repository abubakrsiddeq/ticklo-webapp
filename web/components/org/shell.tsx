"use client";

// D-097: the organizer app shell's shared state: the society data every part needs,
// the sidebar collapsed or not (remembered in a cookie so the server draws it right),
// and the search box (Ctrl+K / Cmd+K).

import { createContext, useCallback, useContext, useEffect, useMemo, useRef, useState } from "react";
import { usePathname, useRouter } from "next/navigation";
import { ArrowRight, CalendarDays, ExternalLink, LayoutDashboard, Search, Sparkles, Users } from "lucide-react";
import { Dialog, DialogContent, DialogDescription, DialogTitle } from "@/components/ui/dialog";
import { SIDEBAR_COOKIE, eventSlugOf, filterPalette, paletteItems, type PaletteGroup, type PaletteItem } from "@/lib/org-nav";
import { cn } from "@/lib/utils";

export interface NavEvent {
  slug: string;
  name: string;
  status: string;
  format: string;
  pending: number;
  posterUrl: string | null;
}

export interface NavSociety {
  slug: string;
  name: string;
  status: string;
  logoUrl: string | null;
}

export interface ShellSociety {
  slug: string;
  name: string;
  role: string;
  logoUrl: string | null;
}

export interface ShellUser {
  name: string;
  email: string;
  avatarUrl: string | null;
  isAdmin: boolean;
}

export interface OrgShellData {
  society: NavSociety;
  /** Every society the person runs (for the switcher). */
  societies: ShellSociety[];
  isOwner: boolean;
  events: NavEvent[];
  /** Live, upcoming and draft events listed in the sidebar (slugs, in order). */
  recent: string[];
  pendingTotal: number;
  helpHref: string;
  user: ShellUser;
}

interface ShellState {
  data: OrgShellData;
  base: string;
  /** The event the page is inside, if any. */
  current: NavEvent | undefined;
  collapsed: boolean;
  toggleCollapsed: () => void;
  openSearch: () => void;
}

const ShellContext = createContext<ShellState | null>(null);

export function useOrgShell(): ShellState {
  const ctx = useContext(ShellContext);
  if (!ctx) throw new Error("useOrgShell must be used inside OrgShellProvider");
  return ctx;
}

export function OrgShellProvider({ data, initialCollapsed, children }: { data: OrgShellData; initialCollapsed: boolean; children: React.ReactNode }) {
  const pathname = usePathname();
  const [collapsed, setCollapsed] = useState(initialCollapsed);
  const [searchOpen, setSearchOpen] = useState(false);
  const base = `/org/${data.society.slug}`;
  const slug = eventSlugOf(pathname, base);
  const current = slug ? data.events.find((e) => e.slug === slug) : undefined;

  const toggleCollapsed = useCallback(() => {
    setCollapsed((c) => {
      const next = !c;
      document.cookie = `${SIDEBAR_COOKIE}=${next ? "collapsed" : "open"}; path=/; max-age=31536000; samesite=lax`;
      return next;
    });
  }, []);
  const openSearch = useCallback(() => setSearchOpen(true), []);

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === "k") {
        e.preventDefault();
        setSearchOpen((o) => !o);
      }
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, []);

  const value = useMemo(() => ({ data, base, current, collapsed, toggleCollapsed, openSearch }), [data, base, current, collapsed, toggleCollapsed, openSearch]);
  return (
    <ShellContext.Provider value={value}>
      {children}
      <CommandPalette open={searchOpen} onOpenChange={setSearchOpen} />
    </ShellContext.Provider>
  );
}

const GROUP_ORDER: PaletteGroup[] = ["This event", "Events", "Society", "Actions"];
const GROUP_ICONS: Record<PaletteGroup, typeof Search> = { "This event": LayoutDashboard, Events: CalendarDays, Society: Users, Actions: Sparkles };

function CommandPalette({ open, onOpenChange }: { open: boolean; onOpenChange: (open: boolean) => void }) {
  const { data, base, current } = useOrgShell();
  const router = useRouter();
  const [query, setQuery] = useState("");
  const [index, setIndex] = useState(0);
  const listRef = useRef<HTMLUListElement>(null);

  const all = useMemo(
    () =>
      paletteItems({
        societyBase: base,
        societySlug: data.society.slug,
        isOwner: data.isOwner,
        approved: data.society.status === "approved",
        events: data.events,
        current,
        helpHref: data.helpHref,
      }),
    [base, data, current],
  );
  const results = useMemo(() => {
    const found = filterPalette(all, query);
    return GROUP_ORDER.flatMap((g) => found.filter((i) => i.group === g));
  }, [all, query]);
  const active = Math.min(index, Math.max(0, results.length - 1));

  const close = (next: boolean) => {
    onOpenChange(next);
    if (!next) {
      setQuery("");
      setIndex(0);
    }
  };
  const go = (item: PaletteItem) => {
    close(false);
    if (item.external) window.open(item.href, "_blank", "noopener,noreferrer");
    else router.push(item.href);
  };
  const onKeyDown = (e: React.KeyboardEvent) => {
    if (e.key === "ArrowDown" || e.key === "ArrowUp") {
      e.preventDefault();
      const next = e.key === "ArrowDown" ? (active + 1) % Math.max(1, results.length) : (active - 1 + results.length) % Math.max(1, results.length);
      setIndex(next);
      listRef.current?.querySelector(`[data-index="${next}"]`)?.scrollIntoView({ block: "nearest" });
    } else if (e.key === "Enter" && results[active]) {
      e.preventDefault();
      go(results[active]);
    }
  };

  return (
    <Dialog open={open} onOpenChange={close}>
      <DialogContent className="top-[12vh] translate-y-0 gap-0 overflow-hidden p-0 sm:max-w-xl" showCloseButton={false}>
        <DialogTitle className="sr-only">Search</DialogTitle>
        <DialogDescription className="sr-only">Jump to a page, an event or an action.</DialogDescription>
        <div className="flex items-center gap-3 border-b border-navy/[0.08] px-4">
          <Search className="size-5 shrink-0 text-muted-foreground" aria-hidden />
          <input
            autoFocus
            value={query}
            onChange={(e) => {
              setQuery(e.target.value);
              setIndex(0);
            }}
            onKeyDown={onKeyDown}
            placeholder="Search pages, events, actions…"
            aria-label="Search"
            role="combobox"
            aria-expanded="true"
            aria-controls="org-search-results"
            aria-activedescendant={results[active] ? `org-search-${results[active].id}` : undefined}
            className="h-14 min-w-0 flex-1 bg-transparent text-base text-navy outline-none placeholder:text-muted-foreground"
          />
          <kbd className="hidden rounded-md border border-navy/10 bg-secondary px-1.5 py-0.5 text-[11px] font-medium text-muted-foreground sm:inline">Esc</kbd>
        </div>
        <ul id="org-search-results" ref={listRef} role="listbox" className="max-h-[60vh] overflow-y-auto p-2">
          {results.length ? (
            results.map((item, i) => {
              const Icon = GROUP_ICONS[item.group];
              const header = i === 0 || results[i - 1].group !== item.group;
              return (
                <li key={item.id} role="presentation">
                  {header ? <p className="px-3 pt-3 pb-1 text-xs font-semibold tracking-wide text-muted-foreground uppercase">{item.group}</p> : null}
                  <button
                    type="button"
                    id={`org-search-${item.id}`}
                    role="option"
                    aria-selected={i === active}
                    data-index={i}
                    onMouseMove={() => setIndex(i)}
                    onClick={() => go(item)}
                    className={cn("flex min-h-11 w-full items-center gap-3 rounded-xl px-3 text-left text-sm", i === active ? "bg-brand-soft text-brand-strong" : "text-navy")}
                  >
                    <Icon className="size-4 shrink-0 opacity-70" aria-hidden />
                    <span className="min-w-0 flex-1 truncate font-medium">{item.label}</span>
                    {item.external ? <ExternalLink className="size-4 shrink-0 opacity-60" aria-hidden /> : i === active ? <ArrowRight className="size-4 shrink-0" aria-hidden /> : null}
                  </button>
                </li>
              );
            })
          ) : (
            <li className="px-3 py-8 text-center text-sm text-muted-foreground">Nothing found for &ldquo;{query}&rdquo;.</li>
          )}
        </ul>
        <p className="hidden border-t border-navy/[0.08] px-4 py-2 text-xs text-muted-foreground sm:block">↑ ↓ to move · Enter to open · Ctrl K (⌘K on Mac) any time</p>
      </DialogContent>
    </Dialog>
  );
}
