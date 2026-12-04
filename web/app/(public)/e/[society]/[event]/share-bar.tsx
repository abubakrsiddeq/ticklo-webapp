"use client";

import { useState, useSyncExternalStore } from "react";
import { Check, Link2, Share2 } from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { copyText } from "@/lib/clipboard";
import { whatsappShareUrl } from "@/lib/referrals";

const noSubscribe = () => () => {};

/** D-131: attendee "Share" on the event page. The phone's share sheet when it has one, otherwise WhatsApp; plus copy link. */
export function ShareBar({ url, title, text }: { url: string; title: string; text: string }) {
  const canShare = useSyncExternalStore(noSubscribe, () => typeof navigator.share === "function", () => false);
  const [copied, setCopied] = useState(false);

  async function copy() {
    await copyText(url);
    setCopied(true);
    toast.success("Link copied");
    setTimeout(() => setCopied(false), 1500);
  }

  async function share() {
    try {
      await navigator.share({ title, text, url });
    } catch {
      // cancelled
    }
  }

  return (
    <>
      {canShare ? (
        <Button type="button" variant="outline" size="sm" className="rounded-full" onClick={share}>
          <Share2 /> Share
        </Button>
      ) : (
        <Button asChild variant="outline" size="sm" className="rounded-full">
          <a href={whatsappShareUrl(`${text} ${url}`)} target="_blank" rel="noopener noreferrer">
            <Share2 /> <span className="sm:hidden">WhatsApp</span>
            <span className="hidden sm:inline">Share on WhatsApp</span>
          </a>
        </Button>
      )}
      <Button type="button" variant="outline" size="sm" className="rounded-full" onClick={copy} aria-label="Copy event link">
        {copied ? <Check className="text-brand-strong" /> : <Link2 />}
        <span className="hidden sm:inline">{copied ? "Copied" : "Copy link"}</span>
      </Button>
    </>
  );
}
