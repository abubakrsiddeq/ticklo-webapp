"use client";

import { useEffect, useState } from "react";
import { usePathname } from "next/navigation";
import { Smartphone, X } from "lucide-react";
import { androidIntentUrl, isNativeAppPath } from "@/lib/app-links";

const DISMISSED_KEY = "ticklo-open-in-app-dismissed"; // time of the tap on ×
const HIDE_DAYS = 14;
const IN_APP_KEY = "ticklo-in-app"; // this tab was opened by the app itself

/**
 * D-134: on Android phones, offers to open the page in the TickLO app. Shown when
 * the phone opened the website instead of the app (Instagram's browser, a typed
 * address, or before Android has checked the link). The button opens the app when it
 * is installed and Google Play when it is not. Not shown inside the app's own
 * browser (?in_app=1), in the installed web app, or for 14 days after ×.
 */
export function OpenInAppBar() {
  const pathname = usePathname();
  const [href, setHref] = useState<string | null>(null);

  useEffect(() => {
    let hide = false;
    try {
      const url = new URL(window.location.href);
      if (url.searchParams.get("in_app") === "1") sessionStorage.setItem(IN_APP_KEY, "1");
      const dismissedAt = Number(localStorage.getItem(DISMISSED_KEY) ?? 0);
      hide = sessionStorage.getItem(IN_APP_KEY) === "1" || Date.now() - dismissedAt < HIDE_DAYS * 86_400_000;
      url.searchParams.delete("in_app");
      const android = /Android/i.test(navigator.userAgent);
      const standalone = window.matchMedia("(display-mode: standalone)").matches;
      const next = android && !standalone && !hide ? androidIntentUrl(url.host, `${url.pathname}${url.search}`) : null;
      const t = setTimeout(() => setHref(next), 0);
      return () => clearTimeout(t);
    } catch {
      // storage blocked: show nothing
    }
  }, [pathname]);

  if (!href || !isNativeAppPath(pathname)) return null;
  const dismiss = () => {
    try {
      localStorage.setItem(DISMISSED_KEY, String(Date.now()));
    } catch {
      /* ignore */
    }
    setHref(null);
  };
  return (
    <div role="region" aria-label="TickLO app" className="no-print flex items-center gap-3 bg-navy px-4 py-2 text-sm text-white">
      <Smartphone className="size-5 shrink-0 text-brand-light" aria-hidden />
      <p className="min-w-0 flex-1 leading-tight">
        <span className="font-semibold">Open in the TickLO app</span>
        <span className="block text-xs text-slate-300">Free on Google Play</span>
      </p>
      <a href={href} className="inline-flex h-9 items-center rounded-lg bg-white px-4 font-semibold text-navy hover:bg-slate-100">
        Open
      </a>
      <button type="button" onClick={dismiss} className="inline-flex size-9 items-center justify-center rounded-lg hover:bg-white/10" aria-label="Dismiss">
        <X className="size-4" />
      </button>
    </div>
  );
}
