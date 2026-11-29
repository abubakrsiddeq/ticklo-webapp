"use client";

import { useRouter } from "next/navigation";
import { toast } from "sonner";
import { Crown } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Alert, AlertDescription, AlertTitle } from "@/components/ui/alert";
import { respondOwnerTransfer } from "@/app/org/_actions/manage";
import { useActionTransition } from "@/lib/use-action-transition";
import { formatDate } from "@/lib/format";

// D-093: the Member picked as the next owner accepts or declines
export function TransferBanner({
  orgSlug,
  orgName,
  transferId,
  fromName,
  expiresAt,
}: {
  orgSlug: string;
  orgName: string;
  transferId: string;
  fromName: string;
  expiresAt: string;
}) {
  const router = useRouter();
  const [pending, start] = useActionTransition();
  const answer = (accept: boolean) =>
    start(async () => {
      const res = await respondOwnerTransfer(orgSlug, transferId, accept);
      if (!res.ok) {
        toast.error(res.error);
        router.refresh();
        return;
      }
      toast.success(res.message ?? "Done");
      if (accept) router.push(`/org/${orgSlug}/settings`);
      router.refresh();
    });

  return (
    <Alert className="mb-4 border-amber-200 bg-amber-50">
      <Crown className="text-amber-700" aria-hidden />
      <AlertTitle>{fromName} wants to make you the owner of {orgName}</AlertTitle>
      <AlertDescription className="grid gap-3">
        <span>
          As the owner you manage the team, payment accounts and the society head details, and you can cancel published events.{" "}
          {fromName} stays in the team as a Member. This request ends on {formatDate(expiresAt)}.
        </span>
        <span className="flex flex-wrap gap-2">
          <Button size="sm" variant="brand" disabled={pending} onClick={() => answer(true)}>
            Accept and become owner
          </Button>
          <Button size="sm" variant="outline" disabled={pending} onClick={() => answer(false)}>
            Decline
          </Button>
        </span>
      </AlertDescription>
    </Alert>
  );
}
