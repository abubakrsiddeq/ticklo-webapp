import { describe, expect, it } from "vitest";
import { FORM_ARG, navigationOf, readActionCall } from "@/lib/api/app-action-call";

// D-133: the Flutter app runs website actions through /api/app/action
const known = (n: string) => ["orders.approve", "events.create"].includes(n);
const json = (body: unknown) =>
  new Request("https://x/api/app/action", { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify(body) });

describe("readActionCall", () => {
  it("reads a JSON call with its arguments", async () => {
    expect(await readActionCall(json({ name: "orders.approve", args: ["tech", "id-1"] }), known)).toEqual({
      name: "orders.approve",
      args: ["tech", "id-1"],
    });
  });

  it("refuses names that are not listed, odd names and too many arguments", async () => {
    expect(await readActionCall(json({ name: "orders.delete", args: [] }), known)).toBeNull();
    expect(await readActionCall(json({ name: "__proto__", args: [] }), known)).toBeNull();
    expect(await readActionCall(json({ name: "orders.approve", args: [1, 2, 3, 4, 5, 6, 7] }), known)).toBeNull();
    expect(await readActionCall(json({ name: "orders.approve", args: "x" }), known)).toBeNull();
  });

  it("refuses a body that is too large or not JSON", async () => {
    const big = json({ name: "orders.approve", args: ["x".repeat(2000)] });
    expect(await readActionCall(big, known, 1000)).toBeNull();
    const bad = new Request("https://x", { method: "POST", headers: { "content-type": "application/json" }, body: "{" });
    expect(await readActionCall(bad, known)).toBeNull();
  });

  it("turns multipart fields and files into the FormData argument", async () => {
    const fd = new FormData();
    fd.append("$name", "events.create");
    fd.append("$args", JSON.stringify(["tech", FORM_ARG]));
    fd.append("name", "Qawali Night");
    fd.append("poster", new File([new Uint8Array([1, 2, 3])], "p.png", { type: "image/png" }));
    const call = await readActionCall(new Request("https://x", { method: "POST", body: fd }), known);
    expect(call?.name).toBe("events.create");
    const form = call?.args[1] as FormData;
    expect(form.get("name")).toBe("Qawali Night");
    expect((form.get("poster") as File).size).toBe(3);
    expect(form.get("$name")).toBeNull();
  });
});

describe("navigationOf", () => {
  it("turns redirect and notFound into data", () => {
    expect(navigationOf({ digest: "NEXT_REDIRECT;replace;/org/tech/events/qawali;307;" })).toEqual({ redirect: "/org/tech/events/qawali" });
    expect(navigationOf({ digest: "NEXT_HTTP_ERROR_FALLBACK;404" })).toEqual({ notFound: true });
    expect(navigationOf(new Error("boom"))).toBeNull();
  });
});
