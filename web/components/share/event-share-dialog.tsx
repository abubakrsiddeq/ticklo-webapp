"use client";

import { useMemo, useState, useSyncExternalStore } from "react";
import { Check, Copy, Download, Maximize2, MessageCircle, Share2, X } from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle, DialogTrigger } from "@/components/ui/dialog";
import { SocialIcon } from "@/components/social-links";
import { copyText } from "@/lib/clipboard";
import { whatsappShareUrl } from "@/lib/referrals";
import { facebookShareUrl, linkedinShareUrl, shareText, type ShareTarget } from "@/lib/share";
import { downloadBlob, LOGO_SRC, logoDataUrl, QR_DARK, qrArt, qrPngBlob, qrSvgFile, type QrArt } from "./qr-art";

const noSubscribe = () => () => {};

function QrImage({ art, label, className }: { art: QrArt; label: string; className?: string }) {
  const { plate: p, logo: l } = art;
  return (
    <svg viewBox={`0 0 ${art.total} ${art.total}`} role="img" aria-label={label} className={className}>
      <rect width={art.total} height={art.total} fill="#FFFFFF" />
      <path d={art.path} fill={QR_DARK} shapeRendering="crispEdges" />
      <rect x={p.x} y={p.y} width={p.size} height={p.size} rx={p.r} fill="#FFFFFF" />
      <image href={LOGO_SRC} x={l.x} y={l.y} width={l.w} height={l.h} />
    </svg>
  );
}

/**
 * D-091: organizer's "Share event" box. The link with a ready-made English
 * message for WhatsApp, the phone's share sheet, Facebook and LinkedIn, and a
 * QR code with the TickLO mark (PNG, SVG for print, full screen for a stall).
 */
export function EventShareDialog({ targets, linkOnly, children }: { targets: ShareTarget[]; linkOnly: boolean; children: React.ReactNode }) {
  const [key, setKey] = useState(targets[0]?.key ?? "event");
  const [copied, setCopied] = useState(false);
  // The phone's share sheet (some desktop browsers have it too); false while rendering on the server
  const canShare = useSyncExternalStore(noSubscribe, () => typeof navigator.share === "function", () => false);
  const [busy, setBusy] = useState<"png" | "svg" | null>(null);
  const [full, setFull] = useState(false);
  const t = targets.find((x) => x.key === key) ?? targets[0];
  const art = useMemo(() => (t ? qrArt(t.url) : null), [t]);

  if (!t || !art) return null;
  const plain = shareText(t);

  async function copyLink() {
    await copyText(t.url);
    setCopied(true);
    toast.success("Link copied");
    setTimeout(() => setCopied(false), 1500);
  }

  async function shareNative() {
    try {
      // The url goes separately, so the text leaves it out (apps add it themselves)
      await navigator.share({ title: t.title, text: plain.slice(0, plain.lastIndexOf(t.url)).trimEnd(), url: t.url });
    } catch {
      // cancelled
    }
  }

  function copyMessage() {
    // Facebook and LinkedIn take only the link, so the message is copied for the post
    void copyText(plain).then(() => toast.success("Message copied. Paste it in your post."));
  }

  async function download(kind: "png" | "svg") {
    setBusy(kind);
    try {
      const blob = kind === "png" ? await qrPngBlob(art!) : new Blob([qrSvgFile(art!, await logoDataUrl())], { type: "image/svg+xml" });
      downloadBlob(blob, `${t.fileName}.${kind}`);
    } catch {
      toast.error("Could not make the QR file. Please try again.");
    } finally {
      setBusy(null);
    }
  }

  function openFull() {
    setFull(true);
    // Hide the browser bars too where the browser allows it (laptop at a stall)
    document.documentElement.requestFullscreen?.().catch(() => {});
  }

  function closeFull(open: boolean) {
    if (open) return;
    setFull(false);
    if (document.fullscreenElement) document.exitFullscreen?.().catch(() => {});
  }

  return (
    <>
      <Dialog>
        <DialogTrigger asChild>{children}</DialogTrigger>
        <DialogContent className="gap-5 sm:max-w-md">
          <DialogHeader>
            <DialogTitle>Share event</DialogTitle>
            <DialogDescription>
              {linkOnly ? "Link-only event: only people you send this link to can find it." : "Send the link to your groups, or print the QR code."}
            </DialogDescription>
          </DialogHeader>

          {targets.length > 1 ? (
            <label className="grid gap-1.5 text-sm font-medium text-navy">
              What to share
              <select
                value={key}
                onChange={(e) => setKey(e.target.value)}
                className="h-11 rounded-lg border border-input bg-white px-3 text-sm font-normal"
              >
                {targets.map((x) => (
                  <option key={x.key} value={x.key}>
                    {x.label}
                  </option>
                ))}
              </select>
            </label>
          ) : null}

          <div className="flex items-center gap-2">
            <code className="min-w-0 flex-1 truncate rounded-lg bg-secondary px-3 py-2.5 text-sm">{t.url}</code>
            <Button type="button" variant="outline" size="sm" onClick={copyLink} aria-label="Copy event link">
              {copied ? <Check className="text-brand-strong" /> : <Copy />}
              {copied ? "Copied" : "Copy"}
            </Button>
          </div>

          <div className="grid gap-2">
            <Button asChild size="lg" className="w-full bg-[#25D366] text-white hover:bg-[#1ebe5a]">
              <a href={whatsappShareUrl(shareText(t, { bold: true }))} target="_blank" rel="noopener noreferrer">
                <MessageCircle /> Share on WhatsApp
              </a>
            </Button>
            <div className={canShare ? "grid grid-cols-3 gap-2" : "grid grid-cols-2 gap-2"}>
              {canShare ? (
                <Button type="button" variant="outline" className="h-auto flex-col gap-1 px-1 py-2.5 text-xs" onClick={shareNative}>
                  <Share2 /> More apps
                </Button>
              ) : null}
              <Button asChild variant="outline" className="h-auto flex-col gap-1 px-1 py-2.5 text-xs">
                <a href={facebookShareUrl(t.url)} target="_blank" rel="noopener noreferrer" onClick={copyMessage}>
                  <SocialIcon name="Facebook" className="size-4" /> Facebook
                </a>
              </Button>
              <Button asChild variant="outline" className="h-auto flex-col gap-1 px-1 py-2.5 text-xs">
                <a href={linkedinShareUrl(t.url)} target="_blank" rel="noopener noreferrer" onClick={copyMessage}>
                  <SocialIcon name="LinkedIn" className="size-4" /> LinkedIn
                </a>
              </Button>
            </div>
          </div>

          <div className="grid justify-items-center gap-3 rounded-2xl border p-4">
            <QrImage art={art} label={`QR code for ${t.title}`} className="size-48 rounded-lg" />
            <p className="text-center text-xs text-muted-foreground">Scanning it opens the event page. Put it on posters, standees and stalls.</p>
            <div className="grid w-full grid-cols-3 gap-2">
              <Button type="button" variant="outline" className="h-auto flex-col gap-1 px-1 py-2.5 text-xs" onClick={() => download("png")} disabled={busy !== null}>
                <Download /> {busy === "png" ? "Making…" : "PNG"}
              </Button>
              <Button type="button" variant="outline" className="h-auto flex-col gap-1 px-1 py-2.5 text-xs" onClick={() => download("svg")} disabled={busy !== null}>
                <Download /> {busy === "svg" ? "Making…" : "SVG (print)"}
              </Button>
              <Button type="button" variant="outline" className="h-auto flex-col gap-1 px-1 py-2.5 text-xs" onClick={openFull}>
                <Maximize2 /> Full screen
              </Button>
            </div>
          </div>
        </DialogContent>
      </Dialog>

      <Dialog open={full} onOpenChange={closeFull}>
        <DialogContent
          showCloseButton={false}
          className="top-0 left-0 flex h-dvh max-h-none w-screen max-w-none translate-x-0 translate-y-0 flex-col items-center justify-center gap-4 rounded-none bg-white p-6 text-navy ring-0 sm:max-w-none"
        >
          <DialogTitle className="max-w-3xl text-center font-heading text-2xl font-bold text-balance sm:text-4xl">{t.title}</DialogTitle>
          <DialogDescription className="text-center text-base text-navy/70 sm:text-lg">Scan to get your ticket</DialogDescription>
          <QrImage art={art} label={`QR code for ${t.title}`} className="aspect-square w-[min(80vw,calc(100dvh-14rem))]" />
          <p className="max-w-full truncate font-mono text-sm text-navy/60">{t.url.replace(/^https?:\/\//, "")}</p>
          <Button type="button" variant="outline" size="icon" className="absolute top-4 right-4" onClick={() => closeFull(false)} aria-label="Close full screen">
            <X />
          </Button>
        </DialogContent>
      </Dialog>
    </>
  );
}
