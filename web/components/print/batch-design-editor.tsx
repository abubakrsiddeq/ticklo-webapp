"use client";

import { useEffect, useMemo, useState } from "react";
import { useRouter } from "next/navigation";
import dynamic from "next/dynamic";
import Link from "next/link";
import { ArrowLeft, Loader2, Save } from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { updatePrintBatchDesign } from "@/app/org/_actions/print";
import { designProblems, normalizeDesign, parseDesign, withTexts, withoutTexts, type PlaceholderValues, type TicketDesign } from "@/lib/print/design";
import { clearDraft, fingerprint, readDraft, useDraftAutosave } from "@/lib/print/draft";
import { TicketTextsForm, cleanTexts, type TicketTexts } from "./ticket-texts-form";
import { useActionTransition } from "@/lib/use-action-transition";

const TicketEditor = dynamic(() => import("./editor/ticket-editor").then((m) => m.TicketEditor), {
  ssr: false,
  loading: () => (
    <div className="flex h-72 items-center justify-center rounded-2xl bg-white shadow-card">
      <Loader2 className="size-8 animate-spin text-muted-foreground" aria-label="Loading editor" />
    </div>
  ),
});

/** D-128: kept in this browser until saved; `base` is the saved design it was started from. */
interface BatchDraft {
  base: string;
  design: TicketDesign;
  texts: TicketTexts;
}

/** Fix the artwork of a batch after it was created. QR codes stay the same. */
export function BatchDesignEditor({
  orgSlug,
  batchId,
  backHref,
  initialDesign,
  values,
  priceLine,
}: {
  orgSlug: string;
  batchId: string;
  backHref: string;
  initialDesign: TicketDesign;
  values: PlaceholderValues;
  priceLine: string;
}) {
  const router = useRouter();
  // D-082: the organizer's texts live beside the editor (the editor only changes the artwork)
  const [startDesign, setStartDesign] = useState(() => withoutTexts(initialDesign));
  const [design, setDesign] = useState(startDesign);
  const [texts, setTexts] = useState<TicketTexts>(initialDesign.texts ?? {});
  const shown = useMemo(() => withTexts(values, texts), [values, texts]);
  const [pending, start] = useActionTransition();
  const problems = designProblems(design);
  // D-128: unsaved changes survive a refresh. The editor opens once the draft (if any) is read;
  // a draft made from an older saved design (changed since, e.g. on another device) is dropped.
  const draftKey = `batch:${batchId}`;
  const base = useMemo(() => fingerprint(initialDesign), [initialDesign]);
  const [ready, setReady] = useState(false);
  const [editorKey, setEditorKey] = useState(0);
  const [drafting, setDrafting] = useState(true);

  useEffect(() => {
    const t = window.setTimeout(() => {
      const d = readDraft<BatchDraft>(draftKey);
      const restored = d && d.base === base ? parseDesign(d.design) : null;
      if (restored) {
        const art = withoutTexts(restored);
        setStartDesign(art);
        setDesign(art);
        setTexts(d?.texts && typeof d.texts === "object" ? d.texts : {});
        toast.success("Your unsaved changes are back", {
          description: "They were kept on this device. Press Save design to use them.",
          action: {
            label: "Undo changes",
            onClick: () => {
              clearDraft(draftKey);
              const saved = withoutTexts(initialDesign);
              setStartDesign(saved);
              setDesign(saved);
              setTexts(initialDesign.texts ?? {});
              setEditorKey((k) => k + 1);
            },
          },
        });
      } else if (d) clearDraft(draftKey);
      setReady(true);
    }, 0);
    return () => window.clearTimeout(t);
  }, [draftKey, base, initialDesign]);

  // Only differences from the saved design are kept (opening the editor alone changes nothing)
  const savedPrint = useMemo(
    () => fingerprint({ design: normalizeDesign(withoutTexts(initialDesign)), texts: cleanTexts(initialDesign.texts) }),
    [initialDesign],
  );
  const changed = useMemo(() => fingerprint({ design, texts: cleanTexts(texts) }) !== savedPrint, [design, texts, savedPrint]);
  const draft = useMemo<BatchDraft | null>(
    () => (ready && drafting && changed ? { base, design, texts } : null),
    [ready, drafting, changed, base, design, texts],
  );
  useDraftAutosave(draftKey, draft);
  useEffect(() => {
    if (ready && drafting && !changed) clearDraft(draftKey);
  }, [ready, drafting, changed, draftKey]);

  return (
    <div className="grid gap-3">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <Button asChild variant="ghost">
          <Link href={backHref}>
            <ArrowLeft /> Back to batch
          </Link>
        </Button>
        <Button
          variant="brand"
          disabled={pending || problems.length > 0}
          onClick={() =>
            start(async () => {
              const res = await updatePrintBatchDesign(orgSlug, batchId, { ...design, texts: cleanTexts(texts) });
              if (res.ok) {
                setDrafting(false);
                clearDraft(draftKey);
                toast.success(res.message ?? "Saved");
                router.push(backHref);
              } else toast.error(res.error);
            })
          }
        >
          {pending ? <Loader2 className="animate-spin" /> : <Save />} Save design
        </Button>
      </div>
      <p className="rounded-xl bg-secondary p-3 text-sm text-navy">
        The QR codes and serial numbers stay the same – only the artwork changes. Tickets you already printed keep working.
      </p>
      <TicketTextsForm design={design} values={values} texts={texts} onChange={setTexts} priceLine={priceLine} />
      {ready ? (
        <TicketEditor key={editorKey} initialDesign={startDesign} values={shown} orgSlug={orgSlug} onDesignChange={setDesign} />
      ) : (
        <div className="flex h-72 items-center justify-center rounded-2xl bg-white shadow-card">
          <Loader2 className="size-8 animate-spin text-muted-foreground" aria-label="Loading editor" />
        </div>
      )}
    </div>
  );
}
