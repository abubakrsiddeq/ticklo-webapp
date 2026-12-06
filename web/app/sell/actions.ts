"use server";

import { z } from "zod";
import { createClient } from "@/lib/supabase/server";
import { fail, ok, type ActionResult } from "@/lib/errors";
import { parseSerial, SALE_METHODS } from "@/lib/print/sales";
import { printedSalePromosCore, sellByTokenCore, type PrintedSalePromo, type SellResult } from "@/lib/sell";

// Sell screen for sellers and organizers (SAL-03, D-041).

const uuid = z.string().uuid();
const METHODS: string[] = SALE_METHODS.map((m) => m.key);

export type { SellResult } from "@/lib/sell";

/** Active promo codes that apply to this scanned paper ticket. */
export async function printedSalePromos(eventId: string, token: string): Promise<ActionResult<PrintedSalePromo[]>> {
  if (!uuid.safeParse(eventId).success) return { ok: false, error: "Not allowed." };
  return printedSalePromosCore(await createClient(), eventId, token);
}

/** The seller scanned a ticket's QR: check our signature, then mark it sold. */
export async function sellByToken(
  eventId: string,
  token: string,
  input: { method: string; comp: boolean; buyerName?: string; buyerPhone?: string; promoId?: string },
): Promise<ActionResult<SellResult>> {
  if (!uuid.safeParse(eventId).success) return { ok: false, error: "Not allowed." };
  return sellByTokenCore(await createClient(), token, input);
}

/** Sell by serial numbers (QR damaged, or a whole book at once). */
export async function sellRange(eventId: string, form: FormData): Promise<ActionResult<{ count: number }>> {
  if (!uuid.safeParse(eventId).success) return { ok: false, error: "Not allowed." };
  const from = parseSerial(String(form.get("from") ?? ""));
  const to = parseSerial(String(form.get("to") ?? "")) ?? from;
  if (from === null || to === null || to < from) return { ok: false, error: "Enter serial numbers, e.g. QWL-0012 to QWL-0020." };
  const comp = form.get("comp") === "1";
  const method = String(form.get("method") ?? "cash");
  if (!comp && !METHODS.includes(method)) return { ok: false, error: "Choose how it was paid." };
  const supabase = await createClient();
  const { data, error } = await supabase.rpc("mark_printed_sold", {
    p_event_id: eventId,
    p_from: from,
    p_to: to,
    p_method: method,
    p_comp: comp,
    p_buyer_name: null,
    p_buyer_phone: null,
  });
  if (error) return fail(error);
  const n = Number(data ?? 0);
  return n ? ok({ count: n }, `${n} ${n === 1 ? "ticket" : "tickets"} ${comp ? "given as free passes" : "sold"}.`) : { ok: false, error: "No tickets changed – they may be sold already or not given to you." };
}
