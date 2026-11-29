"use client";

import { useState } from "react";
import { useRouter } from "next/navigation";
import { toast } from "sonner";
import { Crown } from "lucide-react";
import { Input } from "@/components/ui/input";
import { FormField } from "@/components/form-field";
import { NativeSelect } from "@/components/native-select";
import { SubmitButton } from "@/components/submit-button";
import { ActionButton } from "@/components/action-button";
import { cancelOwnerTransfer, requestOwnerTransfer } from "@/app/org/_actions/manage";
import { useActionTransition } from "@/lib/use-action-transition";
import { formatDate } from "@/lib/format";

export interface OpenTransfer {
  id: string;
  to_name: string | null;
  to_email: string | null;
  expires_at: string;
}

// D-093: the owner hands the society over to a Member, who must accept
export function TransferCard({
  orgSlug,
  orgName,
  members,
  open,
}: {
  orgSlug: string;
  orgName: string;
  members: { user_id: string; name: string }[];
  open: OpenTransfer | null;
}) {
  const router = useRouter();
  const [pending, start] = useActionTransition();
  const [to, setTo] = useState("");
  const [confirm, setConfirm] = useState("");

  if (open) {
    return (
      <div className="grid gap-3">
        <p>
          Waiting for <strong>{open.to_name ?? open.to_email}</strong> to accept. You stay the owner until they do. The request ends on{" "}
          {formatDate(open.expires_at)}.
        </p>
        <div>
          <ActionButton variant="outline" size="sm" action={cancelOwnerTransfer.bind(null, orgSlug, open.id)}>
            Cancel request
          </ActionButton>
        </div>
      </div>
    );
  }

  if (!members.length) {
    return (
      <p className="text-sm text-muted-foreground">
        Only a <strong>Member</strong> can become the owner. Invite the next head as a Member first (or change a gate volunteer to Member
        above), then come back here.
      </p>
    );
  }

  const same = (a: string, b: string) => a.trim().replace(/\s+/g, " ").toLowerCase() === b.trim().replace(/\s+/g, " ").toLowerCase();

  return (
    <form
      className="grid gap-3"
      noValidate
      onSubmit={(e) => {
        e.preventDefault();
        start(async () => {
          const res = await requestOwnerTransfer(orgSlug, to, confirm);
          if (res.ok) {
            toast.success(res.message ?? "Request sent");
            setConfirm("");
            router.refresh();
          } else toast.error(res.error);
        });
      }}
    >
      <FormField id="transfer-to" label="New owner" required>
        <NativeSelect id="transfer-to" value={to} onChange={(e) => setTo(e.target.value)}>
          <option value="">Pick a Member…</option>
          {members.map((m) => (
            <option key={m.user_id} value={m.user_id}>
              {m.name}
            </option>
          ))}
        </NativeSelect>
      </FormField>
      <FormField id="transfer-confirm" label={`Type "${orgName}" to confirm`} required>
        <Input id="transfer-confirm" value={confirm} onChange={(e) => setConfirm(e.target.value)} autoComplete="off" />
      </FormField>
      <div>
        <SubmitButton pending={pending} pendingText="Sending…" disabled={!to || !same(confirm, orgName)}>
          <Crown aria-hidden /> Send request
        </SubmitButton>
      </div>
    </form>
  );
}
