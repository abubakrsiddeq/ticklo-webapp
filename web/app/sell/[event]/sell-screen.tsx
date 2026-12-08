"use client";

import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { useRouter } from "next/navigation";
import type { IScannerControls } from "@zxing/browser";
import { Camera, CameraOff, CheckCircle2, Gift, Loader2, XCircle } from "lucide-react";
import { toast } from "sonner";
import Link from "next/link";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { InstallHint } from "@/components/install-hint";
import { formatPKR } from "@/lib/format";
import { compressSerials, SALE_METHODS } from "@/lib/print/sales";
import { failureFeedback, successFeedback, unlockAudio } from "@/lib/scan/feedback";
import { cn } from "@/lib/utils";
import { phoneInput } from "@/lib/phone";
import { discountLabel } from "@/lib/referrals";
import { printedSalePromos, sellByToken, sellRange, type SellResult } from "../actions";
import type { PrintedSalePromo } from "@/lib/sell";
import { useActionTransition } from "@/lib/use-action-transition";

interface StockRow {
  serial: string;
  serial_no: number;
  ticket_type: string;
  price_paisa: number;
  sale_price_paisa: number | null;
  sale_discount_paisa: number;
  promo_code: string | null;
  sale_status: string;
  status: string;
  sale_method: string | null;
  sold_at: string | null;
  seller_name: string | null;
}

const QUICK_METHODS = SALE_METHODS.filter((m) => ["cash", "jazzcash", "easypaisa", "bank"].includes(m.key));

function describe(r: SellResult): { ok: boolean; title: string; sub?: string } {
  switch (r.result) {
    case "ok":
      return {
        ok: true,
        title: r.comp ? "Free pass" : "Sold",
        sub: `${r.serial} · ${r.ticket_type}${r.comp ? "" : ` · ${formatPKR(r.price_paisa ?? 0, { freeLabel: "Free" })}${r.promo_code ? ` · ${r.promo_code} (${formatPKR(r.discount_paisa ?? 0)} off)` : ""}`}`,
      };
    case "already_sold":
      return { ok: false, title: "Already sold", sub: `${r.serial} was sold before.` };
    case "not_yours":
      return { ok: false, title: "Not your ticket", sub: `${r.serial} was given to another seller.` };
    case "returned":
      return { ok: false, title: "Returned ticket", sub: `${r.serial} was returned – don't sell it.` };
    case "voided":
      return { ok: false, title: "Voided ticket", sub: `${r.serial} is lost/stolen – don't sell it.` };
    case "not_allowed":
      return { ok: false, title: "Not allowed", sub: "You are not a seller for this event." };
    case "not_found":
      return { ok: false, title: "Not a printed ticket", sub: "This QR is not a paper ticket of this event." };
    default:
      return { ok: false, title: "Invalid", sub: "Not a TickLO ticket, or the code is damaged." };
  }
}

/**
 * SAL-03: seller's phone. Scan a paper ticket's QR → choose how it was paid →
 * the sale is recorded at once. Or sell by serial numbers.
 */
export function SellScreen({
  eventId,
  eventName,
  sellerName,
  initialStock,
  sharedStock,
  balanceDuePaisa,
}: {
  eventId: string;
  eventName: string;
  sellerName: string;
  initialStock: StockRow[];
  sharedStock: boolean;
  balanceDuePaisa: number | null;
}) {
  const router = useRouter();
  const videoRef = useRef<HTMLVideoElement>(null);
  const controlsRef = useRef<IScannerControls | null>(null);
  const pendingRef = useRef(false);
  const [camera, setCamera] = useState<"idle" | "starting" | "on" | "error">("idle");
  const [token, setToken] = useState<string | null>(null);
  const [method, setMethod] = useState<string>("cash");
  const [comp, setComp] = useState(false);
  const [buyerName, setBuyerName] = useState("");
  const [buyerPhone, setBuyerPhone] = useState("");
  const [promos, setPromos] = useState<PrintedSalePromo[]>([]);
  const [promoId, setPromoId] = useState<string | null>(null);
  const [result, setResult] = useState<{ ok: boolean; title: string; sub?: string } | null>(null);
  const [pending, start] = useActionTransition();

  const mine = useMemo(() => {
    const inStock = initialStock.filter((s) => s.sale_status === "in_stock" && s.status === "valid");
    const sold = initialStock.filter((s) => s.sale_status === "sold");
    return {
      inStock,
      sold: sold.length,
      comp: initialStock.filter((s) => s.sale_status === "comp").length,
      value: sold.reduce((sum, s) => sum + (s.sale_price_paisa ?? s.price_paisa), 0),
    };
  }, [initialStock]);
  const balanceValue = balanceDuePaisa === null ? mine.value : Math.abs(balanceDuePaisa);
  const balanceLabel =
    balanceDuePaisa === null
      ? "to hand over"
      : balanceDuePaisa > 0
        ? "due to organizer"
        : balanceDuePaisa < 0
          ? "extra handed over"
          : "settled";

  const onDecoded = useCallback((text: string) => {
    if (pendingRef.current) return;
    pendingRef.current = true;
    start(async () => {
      try {
        const res = await printedSalePromos(eventId, text);
        if (!res.ok) {
          toast.error(res.error);
          pendingRef.current = false;
          return;
        }
        setPromos(res.data ?? []);
        setPromoId(null);
        setToken(text);
      } catch (error) {
        pendingRef.current = false;
        throw error;
      }
    });
  }, [eventId, start]);

  const startCamera = useCallback(async () => {
    unlockAudio();
    if (!navigator.mediaDevices?.getUserMedia) {
      setCamera("error");
      return;
    }
    setCamera("starting");
    try {
      const { BrowserQRCodeReader } = await import("@zxing/browser");
      const reader = new BrowserQRCodeReader(undefined, { delayBetweenScanAttempts: 120, delayBetweenScanSuccess: 600 });
      controlsRef.current = await reader.decodeFromConstraints(
        { video: { facingMode: { ideal: "environment" } }, audio: false },
        videoRef.current ?? undefined,
        (res) => {
          if (res) onDecoded(res.getText());
        },
      );
      setCamera("on");
    } catch {
      setCamera("error");
    }
  }, [onDecoded]);

  useEffect(() => () => controlsRef.current?.stop(), []);

  // Open the camera straight away – the seller came here to scan (D-042)
  useEffect(() => {
    const t = setTimeout(() => void startCamera(), 0);
    return () => clearTimeout(t);
  }, [startCamera]);

  const finish = (view: { ok: boolean; title: string; sub?: string }) => {
    if (view.ok) successFeedback();
    else failureFeedback();
    setResult(view);
    setToken(null);
    setBuyerName("");
    setBuyerPhone("");
    setPromoId(null);
    setTimeout(() => {
      setResult(null);
      pendingRef.current = false;
    }, 2000);
    router.refresh();
  };

  const confirmSale = () =>
    start(async () => {
      unlockAudio();
      if (!token) return;
      const res = await sellByToken(eventId, token, { method, comp, buyerName, buyerPhone, promoId: promoId ?? undefined });
      if (!res.ok || !res.data) {
        toast.error(res.ok ? "Could not sell – try again." : res.error);
        setToken(null);
        pendingRef.current = false;
        return;
      }
      finish(describe(res.data));
    });

  return (
    <div className="mx-auto flex w-full max-w-lg flex-1 flex-col gap-4 px-4 pb-8">
      <div>
        <p className="truncate font-semibold">{eventName}</p>
        <p className="text-xs text-slate-300">Signed in as {sellerName}</p>
        {sharedStock ? <p className="mt-1 text-xs font-semibold text-amber-200">Shared stock · any unsold ticket can be sold</p> : null}
      </div>

      <div className="grid grid-cols-3 gap-2 text-center">
        <div className="rounded-xl bg-white/10 p-3">
          <p className="font-heading text-2xl font-bold tabular-nums">{mine.inStock.length}</p>
          <p className="text-xs text-slate-300">to sell</p>
        </div>
        <div className="rounded-xl bg-white/10 p-3">
          <p className="font-heading text-2xl font-bold tabular-nums">{mine.sold}</p>
          <p className="text-xs text-slate-300">sold{mine.comp ? ` · ${mine.comp} free` : ""}</p>
        </div>
        <div className="rounded-xl bg-white/10 p-3">
          <p className="font-heading text-lg font-bold tabular-nums">{formatPKR(balanceValue)}</p>
          <p className="text-xs text-slate-300">{balanceLabel}</p>
        </div>
      </div>

      <div className="relative aspect-square overflow-hidden rounded-2xl bg-black">
        <video ref={videoRef} className="size-full object-cover" muted playsInline autoPlay aria-label="Camera preview" />
        {camera !== "on" ? (
          <div className="absolute inset-0 flex flex-col items-center justify-center gap-3 p-6 text-center">
            {camera === "starting" ? (
              <Loader2 className="size-10 animate-spin text-slate-300" aria-label="Starting camera" />
            ) : camera === "error" ? (
              <>
                <CameraOff className="size-12 text-red-300" aria-hidden />
                <p className="text-sm text-slate-300">Camera not available. Allow camera access, or sell by serial number below.</p>
                <Button variant="secondary" onClick={startCamera}>
                  Try again
                </Button>
              </>
            ) : (
              <>
                <Camera className="size-12 text-slate-300" aria-hidden />
                <Button variant="brand" size="lg" onClick={startCamera}>
                  Scan a ticket to sell
                </Button>
              </>
            )}
          </div>
        ) : (
          <div className="pointer-events-none absolute inset-0 flex items-center justify-center" aria-hidden>
            <div className="size-2/3 rounded-3xl border-4 border-amber-300 shadow-[0_0_0_9999px_rgba(0,0,0,0.35)]" />
          </div>
        )}
      </div>

      {/* Payment method for the next sale */}
      <div className="grid gap-2">
        <p className="text-sm text-slate-300">Next sale is paid by</p>
        <div className="flex flex-wrap gap-2">
          {QUICK_METHODS.map((m) => (
            <button
              key={m.key}
              type="button"
              onClick={() => {
                setMethod(m.key);
                setComp(false);
              }}
              className={cn("rounded-full px-3 py-2 text-sm font-semibold", !comp && method === m.key ? "bg-brand text-navy" : "bg-white/10 text-white")}
            >
              {m.label}
            </button>
          ))}
          <button type="button" onClick={() => { setComp(true); setPromoId(null); }} className={cn("flex items-center gap-1 rounded-full px-3 py-2 text-sm font-semibold", comp ? "bg-amber-300 text-navy" : "bg-white/10 text-white")}>
            <Gift className="size-4" aria-hidden /> Free pass
          </button>
        </div>
      </div>

      {/* Sell by serial numbers */}
      <form
        className="grid gap-2 rounded-2xl bg-white/5 p-3"
        onSubmit={(e) => {
          e.preventDefault();
          const fd = new FormData(e.currentTarget);
          fd.set("method", method);
          fd.set("comp", comp ? "1" : "0");
          const form = e.currentTarget;
          start(async () => {
            const res = await sellRange(eventId, fd);
            if (res.ok) {
              toast.success(res.message ?? "Sold");
              form.reset();
              router.refresh();
            } else toast.error(res.error);
          });
        }}
      >
        <p className="text-sm font-semibold">Sell by serial number</p>
        <div className="grid grid-cols-2 gap-2">
          <Input name="from" placeholder="From (QWL-0012)" required className="bg-white font-mono text-navy" autoComplete="off" />
          <Input name="to" placeholder="To (optional)" className="bg-white font-mono text-navy" autoComplete="off" />
        </div>
        <Button type="submit" variant="secondary" disabled={pending}>
          {comp ? "Give free passes" : `Mark sold (${SALE_METHODS.find((m) => m.key === method)?.label})`}
        </Button>
      </form>

      <div className="text-navy">
        <InstallHint
          title="Put the Sell screen on your home screen"
          note="Add TickLO to your home screen. Then press and hold the icon → “Sell tickets”."
          storageKey="ticklo-sell-install-dismissed"
        />
      </div>

      <p className="text-center text-sm">
        <Link href="/event-day?list=1" className="font-semibold text-brand-light hover:underline">
          Back to Event day
        </Link>
      </p>

      {mine.inStock.length ? (
        <details className="rounded-2xl bg-white/5 p-3 text-sm">
          <summary className="cursor-pointer font-semibold">
            {sharedStock ? "Shared unsold tickets" : "My unsold tickets"} ({mine.inStock.length})
          </summary>
          <p className="mt-2 font-mono text-xs break-words text-slate-300">{compressSerials(mine.inStock.map((s) => ({ prefix: s.serial.replace(/-\d+$/, ""), serial_no: s.serial_no })))}</p>
        </details>
      ) : null}

      {/* Confirm the scanned ticket */}
      {token && !result ? (
        <div className="fixed inset-x-0 bottom-0 z-40 max-h-[85dvh] overflow-y-auto rounded-t-3xl bg-white p-5 text-navy shadow-2xl" role="dialog" aria-label="Confirm sale">
          <p className="font-heading text-xl font-bold">{comp ? "Give as free pass?" : `Sell – paid by ${SALE_METHODS.find((m) => m.key === method)?.label}?`}</p>
          <p className="mb-3 text-sm text-muted-foreground">Ticket scanned. Select a promo if applicable, then enter buyer details.</p>
          {!comp && promos.length ? (
            <div className="mb-3 grid gap-2">
              <p className="text-sm font-semibold">Promo code</p>
              <button
                type="button"
                onClick={() => setPromoId(null)}
                className={cn("flex items-center justify-between rounded-xl border p-3 text-left", promoId === null ? "border-brand bg-brand/10" : "border-slate-200")}
              >
                <span>No promo</span>
                <span className="text-sm text-muted-foreground">Regular price</span>
              </button>
              {promos.map((promo) => (
                <button
                  key={promo.id}
                  type="button"
                  onClick={() => setPromoId(promo.id)}
                  className={cn("flex items-center justify-between gap-3 rounded-xl border p-3 text-left", promoId === promo.id ? "border-brand bg-brand/10" : "border-slate-200")}
                >
                  <span>
                    <span className="block font-mono font-bold">{promo.code}</span>
                    {promo.note ? <span className="block text-xs text-muted-foreground">{promo.note}</span> : null}
                  </span>
                  <span className="shrink-0 text-sm font-semibold">{discountLabel(promo.discount_type, promo.discount_value)}</span>
                </button>
              ))}
            </div>
          ) : null}
          <div className="mb-3 grid grid-cols-2 gap-2">
            <Input value={buyerName} onChange={(e) => setBuyerName(e.target.value)} placeholder="Buyer name" maxLength={80} />
            <Input value={buyerPhone} onChange={(e) => setBuyerPhone(phoneInput(e.target.value))} placeholder="0300 1234567" maxLength={16} type="tel" inputMode="tel" />
          </div>
          <div className="grid grid-cols-2 gap-2">
            <Button
              variant="outline"
              onClick={() => {
                setToken(null);
                pendingRef.current = false;
              }}
              disabled={pending}
            >
              Cancel
            </Button>
            <Button variant="brand" onClick={confirmSale} disabled={pending}>
              {pending ? <Loader2 className="animate-spin" /> : null} {comp ? "Free pass" : "Sold"}
            </Button>
          </div>
        </div>
      ) : null}

      {result ? (
        <button
          type="button"
          onClick={() => {
            setResult(null);
            pendingRef.current = false;
          }}
          className={`fixed inset-0 z-50 flex flex-col items-center justify-center gap-3 p-6 text-center ${result.ok ? "bg-amber-400 text-navy" : "bg-red-600 text-white"}`}
          aria-live="assertive"
        >
          {result.ok ? <CheckCircle2 className="size-24" aria-hidden /> : <XCircle className="size-24" aria-hidden />}
          <span className="font-heading text-5xl font-bold">{result.title}</span>
          {result.sub ? <span className="text-xl opacity-90">{result.sub}</span> : null}
          {/* D-086: a sale is not an entry */}
          {result.ok ? <span className="mt-2 rounded-xl bg-navy px-4 py-2 text-lg font-bold text-white">Give the ticket. Entry is at the gate.</span> : null}
        </button>
      ) : null}
    </div>
  );
}
