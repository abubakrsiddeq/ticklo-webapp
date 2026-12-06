import "server-only";
import { z } from "zod";
import type { SupabaseClient } from "@supabase/supabase-js";
import type { Database } from "@/lib/database.types";
import { fail, ok, type ActionResult } from "@/lib/errors";
import { serverEnv } from "@/lib/env.server";
import { verifyStaticTicketToken } from "@/lib/qr-token";
import { SALE_METHODS } from "@/lib/print/sales";
import { optionalPhone, PHONE_HINT } from "@/lib/phone";

// Selling a paper ticket by its QR, shared by the website's Sell screen and the app's
// /api/app/sell route (D-111). The QR signature is checked here, never in the app.

type Db = SupabaseClient<Database>;
const METHODS: string[] = SALE_METHODS.map((m) => m.key);

export interface SellResult {
  result: "ok" | "already_sold" | "not_yours" | "returned" | "voided" | "not_found" | "not_allowed" | "invalid";
  serial?: string;
  ticket_type?: string;
  price_paisa?: number;
  discount_paisa?: number;
  promo_code?: string | null;
  comp?: boolean;
  sale_status?: string;
}

export interface PrintedSalePromo {
  id: string;
  code: string;
  discount_type: "fixed" | "percent";
  discount_value: number;
  note: string | null;
}

const buyer = z.object({
  name: z.string().trim().max(80).optional(),
  phone: z
    .string()
    .trim()
    .max(20)
    .optional()
    .refine((v) => optionalPhone(v) !== false, PHONE_HINT)
    .transform((v) => optionalPhone(v) || undefined),
});

export async function sellByTokenCore(
  supabase: Db,
  token: string,
  input: { method: string; comp: boolean; buyerName?: string; buyerPhone?: string; promoId?: string },
): Promise<ActionResult<SellResult>> {
  if (!serverEnv.qrSigningSecret) return { ok: false, error: "QR codes are not set up on the server. Contact TickLO support." };
  const ticketId = verifyStaticTicketToken(String(token ?? ""), serverEnv.qrSigningSecret);
  if (!ticketId) return ok({ result: "invalid" });
  if (!input.comp && !METHODS.includes(input.method)) return { ok: false, error: "Choose how it was paid." };
  if (input.promoId && !z.string().uuid().safeParse(input.promoId).success) return { ok: false, error: "That promo code is not valid for this sale." };
  const b = buyer.safeParse({ name: input.buyerName, phone: input.buyerPhone });
  if (!b.success) return { ok: false, error: b.error.issues[0]?.message ?? "Check the buyer's name and phone." };
  const { data, error } = await supabase.rpc("sell_printed_ticket", {
    p_ticket_id: ticketId,
    p_method: input.method,
    p_comp: input.comp,
    p_buyer_name: b.data.name || null,
    p_buyer_phone: b.data.phone || null,
    p_promo_id: input.promoId ?? null,
  });
  if (error) return fail(error);
  return ok(data as unknown as SellResult & { event_id?: string });
}

export async function printedSalePromosCore(
  supabase: Db,
  eventId: string,
  token: string,
): Promise<ActionResult<PrintedSalePromo[]>> {
  if (!serverEnv.qrSigningSecret) return { ok: false, error: "QR codes are not set up on the server. Contact TickLO support." };
  const ticketId = verifyStaticTicketToken(String(token ?? ""), serverEnv.qrSigningSecret);
  if (!ticketId) return ok([]);
  const { data, error } = await supabase.rpc("printed_sale_promos", {
    p_event_id: eventId,
    p_ticket_id: ticketId,
  });
  if (error) return fail(error);
  return ok((data ?? []) as PrintedSalePromo[]);
}
