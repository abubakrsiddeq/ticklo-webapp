"use client";

import Image from "next/image";
import { Expand, ExternalLink } from "lucide-react";
import { Dialog, DialogContent, DialogTitle, DialogTrigger } from "@/components/ui/dialog";
import { Button } from "@/components/ui/button";
import { optimizedImageUrl } from "@/lib/images";

/**
 * Event page hero poster (D-094).
 *
 * Phone: full width at the poster's own ratio (square stays square), no height cap.
 * Tablet and up: the frame keeps the old fixed height (560px), the poster is shown whole in the
 * middle and a full-colour blurred copy of it fills whatever space is left on the sides (or top
 * and bottom for a landscape poster), so it never crops and never shows empty strips.
 * Tap to see the poster full size.
 */
export function PosterHero({ src, name }: { src: string; name: string }) {
  return (
    <Dialog>
      <DialogTrigger asChild>
        <button
          type="button"
          className="group relative block w-full overflow-hidden rounded-3xl bg-navy shadow-lift md:h-[560px]"
          aria-label={`Open the ${name} poster full size`}
        >
          <Image
            src={src}
            alt=""
            aria-hidden
            fill
            sizes="10vw"
            className="hidden scale-125 object-cover blur-2xl md:block"
          />
          <span className="absolute inset-0 hidden bg-black/15 md:block" aria-hidden />
          {/* width/height only give the ratio until the file loads. */}
          <Image
            src={src}
            alt={`${name} poster`}
            width={1080}
            height={1350}
            priority
            sizes="(max-width: 1024px) 100vw, 760px"
            className="relative block h-auto w-full md:h-full md:object-contain md:drop-shadow-[0_8px_24px_rgb(0_0_0/0.35)]"
          />
          <span className="absolute right-3 bottom-3 flex items-center gap-1.5 rounded-full bg-black/55 px-3 py-1.5 text-xs font-medium text-white opacity-90 transition group-hover:opacity-100">
            <Expand className="size-3.5" aria-hidden /> View poster
          </span>
        </button>
      </DialogTrigger>
      <DialogContent className="max-h-[95vh] max-w-[95vw] gap-3 p-3 sm:max-w-3xl">
        <div className="flex items-center justify-between gap-2 pr-8">
          <DialogTitle className="text-base">{name}</DialogTitle>
          <Button size="sm" variant="ghost" asChild>
            <a href={optimizedImageUrl(src, 2048)} target="_blank" rel="noopener noreferrer">
              <ExternalLink /> Full size
            </a>
          </Button>
        </div>
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img src={optimizedImageUrl(src, 2048)} alt={`${name} poster`} className="mx-auto block max-h-[80vh] w-auto max-w-full rounded-lg" />
      </DialogContent>
    </Dialog>
  );
}
