import { CheckCircle2, Clock, Flag, Hourglass, Rocket, Share2, XCircle, type LucideIcon } from "lucide-react";
import { cn } from "@/lib/utils";

type Tone = "brand" | "urgent" | "info" | "danger" | "neutral";

const TONES: Record<Tone, { box: string; icon: string }> = {
  brand: { box: "bg-brand-soft ring-brand/30", icon: "bg-brand-strong text-white" },
  urgent: { box: "bg-blue-50 ring-blue-200", icon: "bg-blue-600 text-white" },
  info: { box: "bg-white ring-navy/[0.08]", icon: "bg-navy text-white" },
  danger: { box: "bg-danger-soft ring-red-200", icon: "bg-red-600 text-white" },
  neutral: { box: "bg-secondary ring-navy/[0.06]", icon: "bg-slate-500 text-white" },
};

export const NEXT_STEP_ICONS = { rocket: Rocket, hourglass: Hourglass, share: Share2, flag: Flag, clock: Clock, done: CheckCircle2, stop: XCircle } satisfies Record<string, LucideIcon>;

/** D-096: the one thing to do now, at the top of the event overview. */
export function NextStep({
  tone = "brand",
  icon,
  eyebrow = "Next step",
  title,
  children,
  actions,
}: {
  tone?: Tone;
  icon: keyof typeof NEXT_STEP_ICONS;
  eyebrow?: string;
  title: string;
  children?: React.ReactNode;
  actions?: React.ReactNode;
}) {
  const Icon = NEXT_STEP_ICONS[icon];
  const t = TONES[tone];
  return (
    <section className={cn("flex flex-col gap-4 rounded-2xl p-5 shadow-card ring-1 sm:flex-row sm:items-center", t.box)} aria-label={eyebrow}>
      <span className={cn("flex size-12 shrink-0 items-center justify-center rounded-2xl", t.icon)}>
        <Icon className="size-6" aria-hidden />
      </span>
      <div className="min-w-0 flex-1">
        <p className="text-xs font-semibold tracking-widest text-muted-foreground uppercase">{eyebrow}</p>
        <p className="font-heading text-lg font-bold text-navy">{title}</p>
        {children ? <div className="mt-1 text-sm text-slate-700">{children}</div> : null}
      </div>
      {actions ? <div className="flex flex-wrap gap-2 sm:justify-end">{actions}</div> : null}
    </section>
  );
}
