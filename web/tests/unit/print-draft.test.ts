import { describe, expect, it } from "vitest";
import { DRAFT_MAX_AGE_MS, clearDraft, fingerprint, readDraft, writeDraft, type DraftStore } from "@/lib/print/draft";

function memoryStore(): DraftStore & { map: Map<string, string> } {
  const map = new Map<string, string>();
  return {
    map,
    getItem: (k) => map.get(k) ?? null,
    setItem: (k, v) => void map.set(k, v),
    removeItem: (k) => void map.delete(k),
  };
}

describe("print design drafts (D-128)", () => {
  it("keeps a draft and reads it back after a refresh", () => {
    const s = memoryStore();
    writeDraft("wizard:e1", { step: "edit", texts: { event_name: "Qawwali Night" } }, 1000, s);
    expect(readDraft("wizard:e1", 2000, s)).toEqual({ step: "edit", texts: { event_name: "Qawwali Night" } });
    expect(readDraft("wizard:e2", 2000, s)).toBeNull();
  });

  it("drops old drafts", () => {
    const s = memoryStore();
    writeDraft("batch:b1", { a: 1 }, 0, s);
    expect(readDraft("batch:b1", DRAFT_MAX_AGE_MS + 1, s)).toBeNull();
    expect(s.map.size).toBe(0);
  });

  it("ignores broken data and can be cleared", () => {
    const s = memoryStore();
    s.setItem("ticklo:print-draft:v1:x", "{not json");
    expect(readDraft("x", 0, s)).toBeNull();
    writeDraft("y", { a: 1 }, 0, s);
    clearDraft("y", s);
    expect(readDraft("y", 0, s)).toBeNull();
  });

  it("never throws when storage is missing or full", () => {
    const full: DraftStore = {
      getItem: () => null,
      setItem: () => {
        throw new Error("QuotaExceededError");
      },
      removeItem: () => undefined,
    };
    expect(() => writeDraft("z", { a: 1 }, 0, full)).not.toThrow();
    expect(() => writeDraft("z", { a: 1 }, 0, null)).not.toThrow();
    expect(readDraft("z", 0, null)).toBeNull();
  });

  it("fingerprints tell designs apart", () => {
    expect(fingerprint({ a: 1, b: [1, 2] })).toBe(fingerprint({ a: 1, b: [1, 2] }));
    expect(fingerprint({ a: 1 })).not.toBe(fingerprint({ a: 2 }));
  });
});
