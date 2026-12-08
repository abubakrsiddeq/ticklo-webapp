"use client";

import { useRouter } from "next/navigation";
import { toast } from "sonner";
import { Card, CardContent } from "@/components/ui/card";
import { Switch } from "@/components/ui/switch";
import { setSharedPrintStock } from "@/app/org/_actions/print-sales";
import { useActionTransition } from "@/lib/use-action-transition";

export function SharedStockToggle({
  orgSlug,
  eventId,
  shared,
  disabled,
}: {
  orgSlug: string;
  eventId: string;
  shared: boolean;
  disabled: boolean;
}) {
  const router = useRouter();
  const [pending, start] = useActionTransition();

  const update = (enabled: boolean) => {
    const form = new FormData();
    if (enabled) form.set("shared", "on");
    start(async () => {
      const result = await setSharedPrintStock(orgSlug, eventId, form);
      if (result.ok) toast.success(result.message ?? "Saved");
      else toast.error(result.error);
      router.refresh();
    });
  };

  return (
    <Card>
      <CardContent className="flex items-start justify-between gap-4 py-4">
        <div className="grid gap-1">
          <p className="font-semibold text-navy">Let every seller sell any ticket</p>
          <p className="text-sm text-muted-foreground">
            {shared
              ? "All active sellers can sell any unsold ticket. Each sale is credited to the seller who records it. Turning this off leaves unsold tickets with the organizer, ready to assign again."
              : "Each seller is limited to assigned serials. Turn this on to return unsold tickets to the organizer and let every active seller sell them without fixed ranges."}
          </p>
        </div>
        <Switch
          checked={shared}
          onCheckedChange={update}
          disabled={disabled || pending}
          aria-label="Let every seller sell any ticket"
        />
      </CardContent>
    </Card>
  );
}
