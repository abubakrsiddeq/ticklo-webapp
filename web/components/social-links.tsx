import { SOCIAL, type SocialName } from "@/lib/site";
import { cn } from "@/lib/utils";

// lucide 1.x has no brand icons, so these use the same 24px stroke style (paths from lucide's old set, ISC).
const PATHS: Record<SocialName, React.ReactNode> = {
  Instagram: (
    <>
      <rect width="20" height="20" x="2" y="2" rx="5" ry="5" />
      <path d="M16 11.37A4 4 0 1 1 12.63 8 4 4 0 0 1 16 11.37z" />
      <line x1="17.5" x2="17.51" y1="6.5" y2="6.5" />
    </>
  ),
  Facebook: <path d="M18 2h-3a5 5 0 0 0-5 5v3H7v4h3v8h4v-8h3l1-4h-4V7a1 1 0 0 1 1-1h3z" />,
  LinkedIn: (
    <>
      <path d="M16 8a6 6 0 0 1 6 6v7h-4v-7a2 2 0 0 0-2-2 2 2 0 0 0-2 2v7h-4v-7a6 6 0 0 1 6-6z" />
      <rect width="4" height="12" x="2" y="9" />
      <circle cx="4" cy="4" r="2" />
    </>
  ),
};

export function SocialIcon({ name, className }: { name: SocialName; className?: string }) {
  return (
    <svg
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      strokeWidth={2}
      strokeLinecap="round"
      strokeLinejoin="round"
      className={cn("size-5", className)}
      aria-hidden
    >
      {PATHS[name]}
    </svg>
  );
}

/** Round icon buttons linking to TickLO's social pages. `dark` for navy backgrounds. */
export function SocialLinks({ tone = "light", className }: { tone?: "light" | "dark"; className?: string }) {
  return (
    <ul className={cn("flex flex-wrap gap-2", className)} aria-label="TickLO on social media">
      {SOCIAL.map((s) => (
        <li key={s.name}>
          <a
            href={s.href}
            target="_blank"
            rel="noopener noreferrer"
            aria-label={`TickLO on ${s.name}`}
            title={s.name}
            className={cn(
              "flex size-11 items-center justify-center rounded-full transition-colors",
              tone === "dark"
                ? "bg-white/10 text-slate-200 ring-1 ring-white/10 hover:bg-brand hover:text-white"
                : "bg-white text-navy shadow-sm ring-1 ring-navy/[0.08] hover:bg-brand-strong hover:text-white",
            )}
          >
            <SocialIcon name={s.name} />
          </a>
        </li>
      ))}
    </ul>
  );
}
