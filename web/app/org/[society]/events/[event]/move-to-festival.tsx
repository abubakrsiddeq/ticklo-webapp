"use client";

import { useState } from "react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle, DialogTrigger } from "@/components/ui/dialog";
import { FormField } from "@/components/form-field";
import { NativeSelect } from "@/components/native-select";
import { SubmitButton } from "@/components/submit-button";
import { moveEventToFestival } from "@/app/org/_actions/events";
import { useActionTransition } from "@/lib/use-action-transition";

const KINDS = [
  { key: "workshop", label: "Workshop" },
  { key: "concert", label: "Concert / night" },
  { key: "talk", label: "Talk / panel" },
  { key: "other", label: "Other" },
];

/** D-128: move a single (or competition) event into one of the society's festivals as a session. */
export function MoveToFestivalButton({
  orgSlug,
  eventId,
  eventName,
  festivals,
  hasSessions,
}: {
  orgSlug: string;
  eventId: string;
  eventName: string;
  festivals: { id: string; name: string; when: string }[];
  /** A competition event moves its competitions as they are, so no kind is asked. */
  hasSessions: boolean;
}) {
  const [open, setOpen] = useState(false);
  const [festivalId, setFestivalId] = useState(festivals[0]?.id ?? "");
  const [kind, setKind] = useState("other");
  const [pending, start] = useActionTransition();

  return (
    <Dialog open={open} onOpenChange={setOpen}>
      <DialogTrigger asChild>
        <Button variant="outline">Move into a festival</Button>
      </DialogTrigger>
      <DialogContent>
        <DialogHeader>
          <DialogTitle>Move &quot;{eventName}&quot; into a festival?</DialogTitle>
          <DialogDescription>
            {hasSessions
              ? "Its competitions become sessions of the festival, with their forms, entry fees and managers."
              : "It becomes one session of the festival. Its tickets become that session's own tickets and its ticket form moves with it."}{" "}
            Printed tickets go along with their sellers and cash: the same paper and QR keep working at the gate. Not possible once it has
            online bookings or check-ins, or when its printed serial numbers are already used by the festival. This event and its link are
            removed, so share the festival&apos;s link instead.
          </DialogDescription>
        </DialogHeader>
        <form
          className="grid gap-3"
          onSubmit={(e) => {
            e.preventDefault();
            start(async () => {
              const res = await moveEventToFestival(orgSlug, eventId, festivalId, kind);
              if (res && !res.ok) toast.error(res.error);
            });
          }}
        >
          <FormField id="move-festival" label="Festival" required hint="Its dates must cover this event's time.">
            <NativeSelect id="move-festival" value={festivalId} onChange={(e) => setFestivalId(e.target.value)}>
              {festivals.map((f) => (
                <option key={f.id} value={f.id}>
                  {f.name} ({f.when})
                </option>
              ))}
            </NativeSelect>
          </FormField>
          {hasSessions ? null : (
            <FormField id="move-kind" label="It becomes a" required>
              <NativeSelect id="move-kind" value={kind} onChange={(e) => setKind(e.target.value)}>
                {KINDS.map((k) => (
                  <option key={k.key} value={k.key}>
                    {k.label}
                  </option>
                ))}
              </NativeSelect>
            </FormField>
          )}
          <DialogFooter>
            <Button type="button" variant="ghost" onClick={() => setOpen(false)}>
              Keep as it is
            </Button>
            <SubmitButton pending={pending} pendingText="Moving…" disabled={!festivalId}>
              Move into festival
            </SubmitButton>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  );
}
