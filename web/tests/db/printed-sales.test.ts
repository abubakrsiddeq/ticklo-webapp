import { afterAll, beforeAll, describe, expect, it } from "vitest";
import type { Client } from "pg";
import { SEED, asService, asUser, book, connect, createEvent, createUser, expectTL, items, rpc } from "./helpers";

let c: Client;
beforeAll(async () => {
  c = await connect();
});
afterAll(async () => {
  await c.end();
});

const design = {
  version: 1,
  width: 1800,
  height: 650,
  background: "#ffffff",
  layers: [
    { id: "qr", type: "qr", x: 1050, y: 70, size: 290 },
    { id: "brand", type: "brand", x: 1050, y: 490, width: 290, height: 102 },
  ],
};

async function setup(qty: number, price = 200000) {
  const ev = await createEvent(c, [{ price, quantity: 500 }]);
  const b = await asUser(c, SEED.organizer, () =>
    rpc<{ batch_id: string }>(c, "create_print_batch", [ev.eventId, ev.typeIds[0], qty, "QWL", JSON.stringify(design), null, null], [
      "uuid", "uuid", "int", "text", "jsonb", "text", "text",
    ]),
  );
  return { ...ev, batchId: b.batch_id };
}

const createPromo = (eventId: string, code: string, value: number, maxUses: number | null = null) =>
  org(() =>
    rpc<string>(c, "save_promo_code", [eventId, null, code, "percent", value, maxUses, 1, null, null, null, true, null], [
      "uuid", "uuid", "text", "text", "int", "int", "int", "uuid[]", "timestamptz", "timestamptz", "bool", "text",
    ]),
  );

const org = <T>(fn: () => Promise<T>) => asUser(c, SEED.organizer, fn);
const seller = (eventId: string, name: string, userId: string | null = null) =>
  org(() => rpc<string>(c, "save_print_seller", [eventId, null, name, "03001234567", userId], ["uuid", "uuid", "text", "text", "uuid"]));
const assign = (eventId: string, sellerId: string | null, from: number, to: number) =>
  org(() => rpc<number>(c, "assign_printed_tickets", [eventId, sellerId, from, to], ["uuid", "uuid", "int", "int"]));
const setSharedStock = (eventId: string, shared: boolean) =>
  org(() => rpc(c, "set_shared_print_stock", [eventId, shared], ["uuid", "bool"]));
const sell = (user: string, eventId: string, from: number, to: number, method = "cash", comp = false) =>
  asUser(c, user, () => rpc<number>(c, "mark_printed_sold", [eventId, from, to, method, comp, null, null], ["uuid", "int", "int", "text", "bool", "text", "text"]));
const ticketId = async (eventId: string, serial: number) =>
  (await c.query("select id from public.tickets where event_id = $1 and serial_no = $2", [eventId, serial])).rows[0].id as string;
const scan = async (eventId: string, serial: number) =>
  asService(c, async () =>
    rpc<{ result: string }>(c, "perform_check_in", [await ticketId(eventId, serial), eventId, SEED.organizer, "scan", "t"], ["uuid", "uuid", "uuid", "checkin_method", "text"]),
  );
const stats = (eventId: string) =>
  org(() =>
    rpc<{ printed_sold: number; printed_comp: number; printed_revenue_paisa: number; printed_cash_paisa: number; by_type: { printed_sold: number }[] }>(
      c, "event_stats", [eventId], ["uuid"],
    ),
  );

describe("printed ticket sales (SAL-01 .. SAL-08)", () => {
  it("handles the 50 printed / 40 sold / 38 scanned / 10 returned example", async () => {
    const { eventId } = await setup(50);
    const ali = await seller(eventId, "Ali");
    expect(await assign(eventId, ali, 1, 50)).toBe(50);

    // Ali sells 35 by range (cash), 3 by JazzCash, and 2 more are only found at the gate
    expect(await sell(SEED.organizer, eventId, 1, 35)).toBe(35);
    expect(await sell(SEED.organizer, eventId, 36, 38, "jazzcash")).toBe(3);
    for (let s = 1; s <= 36; s++) expect((await scan(eventId, s)).result).toBe("ok");
    expect((await scan(eventId, 39)).result).toBe("ok");
    expect((await scan(eventId, 40)).result).toBe("ok");
    const gate = await c.query("select sale_status, sale_source, sale_price_paisa from public.tickets where event_id = $1 and serial_no = 40", [eventId]);
    expect(gate.rows[0]).toEqual({ sale_status: "sold", sale_source: "scan", sale_price_paisa: 200000 });

    // 10 come back unsold: dead at the gate, places back on sale
    expect(await org(() => rpc<number>(c, "return_printed_tickets", [eventId, 41, 50, "unsold"], ["uuid", "int", "int", "text"]))).toBe(10);
    const r = await scan(eventId, 45);
    expect(r.result).toBe("cancelled");

    // Cash: Ali hands over Rs 78,000
    await org(() => rpc(c, "add_print_cash", [eventId, ali, 7800000, "cash", "first part"], ["uuid", "uuid", "int8", "text", "text"]));

    const st = await stats(eventId);
    expect(st.printed_sold).toBe(40);
    expect(Number(st.printed_revenue_paisa)).toBe(40 * 200000);
    expect(Number(st.printed_cash_paisa)).toBe(7800000);
    expect(st.by_type[0].printed_sold).toBe(40);
    const avail = await org(() => c.query("select remaining from public.event_availability($1)", [eventId]));
    expect(avail.rows[0].remaining).toBe(500 - 40);

    // Settle → locked
    await org(() => rpc(c, "settle_print_seller", [ali, true], ["uuid", "bool"]));
    await expectTL(org(() => rpc(c, "add_print_cash", [eventId, ali, 200000, "cash", null], ["uuid", "uuid", "int8", "text", "text"])), "SETTLED");
    await expectTL(org(() => rpc(c, "undo_printed_sale", [eventId, 1, 2], ["uuid", "int", "int"])), "SETTLED");
    await org(() => rpc(c, "settle_print_seller", [ali, false], ["uuid", "bool"]));
    await org(() => rpc(c, "add_print_cash", [eventId, ali, 200000, "cash", "rest"], ["uuid", "uuid", "int8", "text", "text"]));
    expect(Number((await stats(eventId)).printed_cash_paisa)).toBe(8000000);
  });

  it("free passes count as used but not as revenue", async () => {
    const { eventId } = await setup(5);
    expect(await sell(SEED.organizer, eventId, 1, 2, "cash", true)).toBe(2);
    expect((await scan(eventId, 1)).result).toBe("ok");
    const st = await stats(eventId);
    expect(st.printed_comp).toBe(2);
    expect(st.printed_sold).toBe(0);
    expect(Number(st.printed_revenue_paisa)).toBe(0);
  });

  it("'require sale' batches refuse unsold tickets at the gate", async () => {
    const { eventId, batchId } = await setup(3);
    await org(() => rpc(c, "set_print_batch_options", [batchId, true, 150000], ["uuid", "bool", "int8"]));
    expect((await scan(eventId, 1)).result).toBe("not_sold");
    const t = await c.query("select status, sale_status from public.tickets where event_id = $1 and serial_no = 1", [eventId]);
    expect(t.rows[0]).toEqual({ status: "valid", sale_status: "in_stock" });
    await sell(SEED.organizer, eventId, 1, 1);
    expect((await scan(eventId, 1)).result).toBe("ok");
  });

  it("team sellers can only sell their own tickets, by QR or range", async () => {
    const { eventId } = await setup(10);
    const member = await createUser(c, "Seller Sara");
    await c.query("insert into public.organization_members (org_id, user_id, role) values ($1, $2, 'scanner')", [SEED.org, member.id]);
    const sara = await seller(eventId, "", member.id);
    const name = await c.query("select name from public.print_sellers where id = $1", [sara]);
    expect(name.rows[0].name).toBe("Seller Sara");
    await assign(eventId, sara, 1, 5);

    expect(await sell(member.id, eventId, 1, 10)).toBe(5); // only 1–5 are hers
    const t6 = await ticketId(eventId, 6);
    const res = await asUser(c, member.id, () =>
      rpc<{ result: string }>(c, "sell_printed_ticket", [t6, "cash", false, null, null], ["uuid", "text", "bool", "text", "text"]),
    );
    expect(res.result).toBe("not_yours");
    await assign(eventId, sara, 6, 6);
    const ok = await asUser(c, member.id, () =>
      rpc<{ result: string; serial: string; price_paisa: number }>(c, "sell_printed_ticket", [t6, "easypaisa", false, "Bilal", "03111111111"], ["uuid", "text", "bool", "text", "text"]),
    );
    expect(ok).toMatchObject({ result: "ok", serial: "QWL-0006", price_paisa: 200000 });
    const again = await asUser(c, member.id, () =>
      rpc<{ result: string }>(c, "sell_printed_ticket", [t6, "cash", false, null, null], ["uuid", "text", "bool", "text", "text"]),
    );
    expect(again.result).toBe("already_sold");

    const stock = await asUser(c, member.id, () => c.query("select serial, sale_status from public.my_print_stock($1)", [eventId]));
    expect(stock.rowCount).toBe(6);
    const events = await asUser(c, member.id, () => c.query("select event_id, access from public.my_sell_events()"));
    expect(events.rows.some((e) => e.event_id === eventId && e.access === "seller")).toBe(true);

    // outsiders: nothing
    await expectTL(sell(SEED.student, eventId, 7, 7), "FORBIDDEN");
    await expectTL(asUser(c, member.id, () => rpc(c, "assign_printed_tickets", [eventId, sara, 7, 10], ["uuid", "uuid", "int", "int"])), "FORBIDDEN");
  });

  it("shows a seller their remaining handover balance, including cash corrections", async () => {
    const { eventId } = await setup(2);
    const member = await createUser(c, "Seller balance");
    const outsider = await createUser(c, "Not a seller");
    await c.query(
      "insert into public.organization_members (org_id, user_id, role) values ($1, $2, 'scanner')",
      [SEED.org, member.id],
    );
    const sellerId = await seller(eventId, "", member.id);
    await assign(eventId, sellerId, 1, 2);
    await sell(member.id, eventId, 1, 2);
    await org(() =>
      rpc(c, "add_print_cash", [eventId, sellerId, 100000, "cash", "handover"], [
        "uuid", "uuid", "int8", "text", "text",
      ]),
    );
    await org(() =>
      rpc(c, "add_print_cash", [eventId, sellerId, -35000, "cash", "balance correction"], [
        "uuid", "uuid", "int8", "text", "text",
      ]),
    );

    const balance = await asUser(c, member.id, () =>
      rpc<number>(c, "my_print_balance", [eventId], ["uuid"]),
    );
    expect(Number(balance)).toBe(335000);
    await expectTL(
      asUser(c, outsider.id, () => rpc(c, "my_print_balance", [eventId], ["uuid"])),
      "FORBIDDEN",
    );
  });

  it("lets all sellers access shared stock, while crediting sales to the seller who records them", async () => {
    const { eventId } = await setup(6);
    const alice = await createUser(c, "Seller Alice");
    const bob = await createUser(c, "Seller Bob");
    await c.query(
      "insert into public.organization_members (org_id, user_id, role) values ($1, $2, 'scanner'), ($1, $3, 'scanner')",
      [SEED.org, alice.id, bob.id],
    );
    const aliceSeller = await seller(eventId, "", alice.id);
    const bobSeller = await seller(eventId, "", bob.id);
    await assign(eventId, aliceSeller, 1, 3);
    await assign(eventId, bobSeller, 4, 6);
    await setSharedStock(eventId, true);
    const promoId = await createPromo(eventId, "SHARED10", 10);

    for (const user of [alice.id, bob.id]) {
      const stock = await asUser(c, user, () => c.query("select serial_no from public.my_print_stock($1) order by serial_no", [eventId]));
      expect(stock.rows.map((r) => r.serial_no)).toEqual([1, 2, 3, 4, 5, 6]);
    }

    expect(await sell(alice.id, eventId, 1, 2)).toBe(2);
    expect(await sell(bob.id, eventId, 1, 2)).toBe(0);
    const sharedTicket = await ticketId(eventId, 3);
    const promos = await asUser(c, bob.id, () =>
      c.query("select code from public.printed_sale_promos($1, $2)", [eventId, sharedTicket]),
    );
    expect(promos.rows).toEqual([{ code: "SHARED10" }]);
    const scanned = await asUser(c, bob.id, () =>
      rpc<{ result: string }>(
        c,
        "sell_printed_ticket",
        [sharedTicket, "cash", false, null, null, promoId],
        ["uuid", "text", "bool", "text", "text", "uuid"],
      ),
    );
    expect(scanned.result).toBe("ok");
    expect(await sell(bob.id, eventId, 4, 4)).toBe(1);
    await expectTL(assign(eventId, aliceSeller, 5, 5), "INVALID_STATE");
    const credited = await c.query("select serial_no, seller_id from public.tickets where event_id = $1 order by serial_no", [eventId]);
    expect(credited.rows.map((r) => r.seller_id)).toEqual([
      aliceSeller,
      aliceSeller,
      bobSeller,
      bobSeller,
      null,
      null,
    ]);

    await setSharedStock(eventId, false);
    expect(await sell(alice.id, eventId, 5, 6)).toBe(0);
    await assign(eventId, bobSeller, 5, 6);
    expect(await sell(bob.id, eventId, 5, 6)).toBe(2);
  });

  it("shows applicable active promos and applies them atomically to QR sales", async () => {
    const { eventId } = await setup(2, 50000);
    const promoId = await createPromo(eventId, "TEAM20", 20, 1);
    await createPromo(eventId, "TEAM30", 30);
    const first = await ticketId(eventId, 1);
    const second = await ticketId(eventId, 2);

    const options = await org(async () => {
      const result = await c.query("select * from public.printed_sale_promos($1, $2)", [eventId, first]);
      return result.rows as { id: string; code: string; discount_type: string; discount_value: number }[];
    });
    expect(options).toEqual([
      { id: promoId, code: "TEAM20", discount_type: "percent", discount_value: 20, note: null },
      expect.objectContaining({ code: "TEAM30", discount_value: 30 }),
    ]);

    const sold = await org(() =>
      rpc<{ result: string; price_paisa: number; discount_paisa: number; promo_code: string }>(
        c, "sell_printed_ticket", [first, "cash", false, "Buyer", "03001234567", promoId],
        ["uuid", "text", "bool", "text", "text", "uuid"],
      ),
    );
    expect(sold).toMatchObject({ result: "ok", price_paisa: 40000, discount_paisa: 10000, promo_code: "TEAM20" });
    const saved = await c.query(
      "select promo_code_id, sale_discount_paisa, sale_price_paisa from public.tickets where id = $1",
      [first],
    );
    expect(saved.rows[0]).toEqual({ promo_code_id: promoId, sale_discount_paisa: "10000", sale_price_paisa: 40000 });
    const stockView = await org(() =>
      c.query(
        "select sale_price_paisa, sale_discount_paisa, promo_code from public.my_print_stock($1) where serial_no = 1",
        [eventId],
      ),
    );
    expect(stockView.rows[0]).toEqual({ sale_price_paisa: 40000, sale_discount_paisa: "10000", promo_code: "TEAM20" });
    await expectTL(org(() => rpc(c, "delete_promo_code", [promoId], ["uuid"])), "INVALID_STATE");

    const exhausted = await org(async () => {
      const result = await c.query("select * from public.printed_sale_promos($1, $2)", [eventId, second]);
      return result.rows as { code: string }[];
    });
    expect(exhausted.some((p) => p.code === "TEAM20")).toBe(false);
    await expectTL(
      org(() =>
        rpc(c, "sell_printed_ticket", [second, "cash", false, null, null, promoId], ["uuid", "text", "bool", "text", "text", "uuid"]),
      ),
      "INVALID_STATE",
    );

    await org(() => rpc(c, "undo_printed_sale", [eventId, 1, 1], ["uuid", "int", "int"]));
    const undone = await c.query(
      "select promo_code_id, sale_discount_paisa, sale_price_paisa from public.tickets where id = $1",
      [first],
    );
    expect(undone.rows[0]).toEqual({ promo_code_id: null, sale_discount_paisa: "0", sale_price_paisa: null });
  });

  it("only moves unsold tickets and keeps sellers with tickets", async () => {
    const { eventId } = await setup(10);
    const a = await seller(eventId, "A");
    const b = await seller(eventId, "B");
    await assign(eventId, a, 1, 10);
    await sell(SEED.organizer, eventId, 1, 4);
    expect(await assign(eventId, b, 1, 10)).toBe(6);
    await expectTL(org(() => rpc(c, "delete_print_seller", [a], ["uuid"])), "INVALID_STATE");
    expect(await org(() => rpc<number>(c, "undo_printed_sale", [eventId, 1, 4], ["uuid", "int", "int"]))).toBe(4);
    const empty = await seller(eventId, "Nobody");
    await org(() => rpc(c, "delete_print_seller", [empty], ["uuid"]));
    // an online booking is unaffected by sale columns
    const u = await createUser(c);
    const ev2 = await createEvent(c, [{ price: 0, quantity: 5 }]);
    await book(c, u.id, ev2.eventId, items([ev2.typeIds[0], 1]));
    const t = await c.query("select t.sale_status, t.seller_id from public.tickets t join public.orders o on o.id = t.order_id where o.user_id = $1", [u.id]);
    expect(t.rows[0]).toEqual({ sale_status: null, seller_id: null });
  });

  it("hides sellers' money from other people", async () => {
    const { eventId } = await setup(2);
    const a = await seller(eventId, "A");
    await org(() => rpc(c, "add_print_cash", [eventId, a, 100000, "cash", null], ["uuid", "uuid", "int8", "text", "text"]));
    const seen = await asUser(c, SEED.student, () => c.query("select id from public.print_cash_entries where event_id = $1", [eventId]));
    expect(seen.rowCount).toBe(0);
    const sellers = await asUser(c, SEED.student, () => c.query("select id from public.print_sellers where event_id = $1", [eventId]));
    expect(sellers.rowCount).toBe(0);
  });

  it("records a gate sale: scan → sold with method, moved to the organizer desk (D-042)", async () => {
    const { eventId } = await setup(3);
    const a = await seller(eventId, "Ali");
    await assign(eventId, a, 1, 3);
    const tid = await ticketId(eventId, 1);
    const res = await asService(c, () =>
      rpc<{ result: string; gate_sold: boolean; sale_price_paisa: number }>(c, "perform_check_in", [tid, eventId, SEED.organizer, "scan", "t"], ["uuid", "uuid", "uuid", "checkin_method", "text"]),
    );
    expect(res).toMatchObject({ result: "ok", gate_sold: true, sale_price_paisa: 200000 });
    // someone else can't fill in the method
    const other = await asUser(c, SEED.member, () => rpc<{ result: string }>(c, "record_gate_sale", [tid, "cash"], ["uuid", "text"]));
    expect(other.result).toBe("skipped");
    const ok = await org(() => rpc<{ result: string }>(c, "record_gate_sale", [tid, "jazzcash"], ["uuid", "text"]));
    expect(ok.result).toBe("ok");
    const row = await c.query("select sale_method, seller_id, sale_source from public.tickets where id = $1", [tid]);
    expect(row.rows[0]).toEqual({ sale_method: "jazzcash", seller_id: null, sale_source: "scan" });
    // a ticket that was already sold is not a gate sale
    await sell(SEED.organizer, eventId, 2, 2);
    const r2 = await scan(eventId, 2);
    expect((r2 as unknown as { gate_sold: boolean }).gate_sold).toBe(false);
    const has = await org(() => c.query("select public.event_has_printed($1) as h", [eventId]));
    expect(has.rows[0].h).toBe(true);
    const no = await asUser(c, SEED.student, () => c.query("select public.event_has_printed($1) as h", [eventId]));
    expect(no.rows[0].h).toBe(false);
  });
});
