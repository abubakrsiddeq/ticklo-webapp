"use client";

import { useEffect, useRef } from "react";

/**
 * D-128: unfinished paper ticket designs are kept in this browser (localStorage) while the
 * organizer works, so a refresh, a closed tab or a crash does not lose the design. Drafts are
 * small (pictures are uploaded URLs, not data) and are dropped after DRAFT_MAX_AGE_MS, after the
 * tickets are created or the batch design is saved, or when the organizer starts fresh.
 */
const PREFIX = "ticklo:print-draft:v1:";
export const DRAFT_MAX_AGE_MS = 14 * 24 * 60 * 60 * 1000;

interface Stored<T> {
  savedAt: number;
  data: T;
}

export type DraftStore = Pick<Storage, "getItem" | "setItem" | "removeItem">;

function store(): DraftStore | null {
  try {
    return typeof window === "undefined" ? null : window.localStorage;
  } catch {
    return null; // storage blocked (private mode, cookies off)
  }
}

export function readDraft<T>(key: string, now = Date.now(), s: DraftStore | null = store()): T | null {
  if (!s) return null;
  try {
    const raw = s.getItem(PREFIX + key);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as Partial<Stored<T>>;
    if (typeof parsed?.savedAt !== "number" || parsed.data === undefined || now - parsed.savedAt > DRAFT_MAX_AGE_MS) {
      s.removeItem(PREFIX + key);
      return null;
    }
    return parsed.data as T;
  } catch {
    return null;
  }
}

export function writeDraft<T>(key: string, data: T, now = Date.now(), s: DraftStore | null = store()): void {
  if (!s) return;
  try {
    s.setItem(PREFIX + key, JSON.stringify({ savedAt: now, data } satisfies Stored<T>));
  } catch {
    // full or blocked: the draft is a convenience, never an error for the organizer
  }
}

export function clearDraft(key: string, s: DraftStore | null = store()): void {
  try {
    s?.removeItem(PREFIX + key);
  } catch {
    // ignore
  }
}

/** Short, stable fingerprint of a JSON value (tells whether the saved design changed since). */
export function fingerprint(value: unknown): string {
  const text = JSON.stringify(value) ?? "";
  let h = 5381;
  for (let i = 0; i < text.length; i++) h = ((h << 5) + h + text.charCodeAt(i)) | 0;
  return `${text.length.toString(36)}.${(h >>> 0).toString(36)}`;
}

/**
 * Writes `data` to the draft a moment after it stops changing, and right away when the page is
 * being left (refresh, tab closed). Pass `null` to write nothing (not restored yet, or finished).
 * `data` should be memoised so it only changes when the draft does.
 */
export function useDraftAutosave<T>(key: string, data: T | null, delayMs = 400): void {
  const latest = useRef<T | null>(data);
  const dirty = useRef(false);

  useEffect(() => {
    latest.current = data;
    if (data === null) {
      dirty.current = false;
      return;
    }
    dirty.current = true;
    const t = window.setTimeout(() => {
      writeDraft(key, data);
      dirty.current = false;
    }, delayMs);
    return () => window.clearTimeout(t);
  }, [key, data, delayMs]);

  useEffect(() => {
    const flush = () => {
      if (dirty.current && latest.current !== null) {
        writeDraft(key, latest.current);
        dirty.current = false;
      }
    };
    window.addEventListener("pagehide", flush);
    window.addEventListener("beforeunload", flush);
    return () => {
      window.removeEventListener("pagehide", flush);
      window.removeEventListener("beforeunload", flush);
    };
  }, [key]);
}
