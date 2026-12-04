import { afterAll, beforeAll, describe, expect, it } from "vitest";
import type { Client } from "pg";
import { SEED, asService, asUser, connect, createEvent, createUser, expectTL, items, rpc, type OrderResult } from "./helpers";

// D-128: a festival session can become its own event, and a single event can move into a festival

let c: Client;
beforeAll(async () => {
  c = await connect();
});
afterAll(async () => {
  await c.end();
});

const org = <T>(fn: () => Promise<T>) => asUser(c, SEED.organizer, fn);
const iso = (ms: number) => new Date(ms).toISOString();

async function festival() {
  const { eventId } = await createEvent(c, []);
  await c.query("update public.events set format = 'festival', capacity = 100000 where id = $1", [eventId]);
  return eventId;
}

async function times(eventId: string) {
  const r = await c.query("select starts_at, ends_at from public.events where id = $1", [eventId]);
  return { start: new Date(r.rows[0].starts_at).getTime(), end: new Date(r.rows[0].ends_at).getTime() };
}

async function session(eventId: string, data: Record<string, unknown>) {
  const t = await times(eventId);
  const body = { starts_at: iso(t.start + 60_000), ends_at: iso(t.start + 3600_000), ...data };
  return org(() => rpc<string>(c, "save_session", [eventId, null, JSON.stringify(body)], ["uuid", "uuid", "jsonb"]));
}

async function sessionTicket(eventId: string, sessionId: string, name: string, price = 50000, quantity = 30) {
  const r = await c.query(
    "insert into public.ticket_types (event_id, name, price_paisa, quantity, all_sessions) values ($1, $2, $3, $4, false) returning id",
    [eventId, name, price, quantity],
  );
  await c.query("insert into public.ticket_type_sessions (ticket_type_id, session_id) values ($1, $2)", [r.rows[0].id, sessionId]);
  return r.rows[0].id as string;
}

const moveOut = (sessionId: string, actor: string = SEED.organizer) =>
  asUser(c, actor, () => rpc<string>(c, "move_session_to_event", [sessionId, null], ["uuid", "text"]));
const moveIn = (eventId: string, festivalId: string, kind = "workshop", actor: string = SEED.organizer) =>
  asUser(c, actor, () => rpc<string>(c, "move_event_to_festival", [eventId, festivalId, kind], ["uuid", "uuid", "text"]));

describe("festival session → its own event", () => {
  it("a workshop becomes a single draft event with its own tickets and form", async () => {
    const fest = await festival();
    const ws = await session(fest, { name: "AI Workshop", kind: "workshop", capacity: 40, pass_access: false, description: "Hands on", venue: "Lab 3" });
    await c.query("update public.event_sessions set form = $2, attendee_names = 'required' where id = $1", [
      ws,
      JSON.stringify({ member: [{ id: "name", label: "Full name", type: "text", required: true }], team: [] }),
    ]);
    await sessionTicket(fest, ws, "Workshop seat", 50000, 30);

    const stranger = await createUser(c, "Stranger");
    await expectTL(moveOut(ws, stranger.id), "FORBIDDEN");

    const slug = await moveOut(ws);
    const ev = (
      await c.query(
        "select id, name, status, format, capacity, venue, description, attendee_names, ticket_form from public.events where org_id = $1 and slug = $2",
        [SEED.org, slug],
      )
    ).rows[0];
    expect(ev).toMatchObject({ name: "AI Workshop", status: "draft", format: "single", capacity: 40, venue: "Lab 3", description: "Hands on", attendee_names: "required" });
    expect(ev.ticket_form).toEqual([{ id: "name", label: "Full name", type: "text", required: true }]);
    const types = (await c.query("select name, price_paisa, quantity, all_sessions from public.ticket_types where event_id = $1", [ev.id])).rows;
    expect(types).toEqual([{ name: "Workshop seat", price_paisa: 50000, quantity: 30, all_sessions: true }]);
    expect((await c.query("select count(*)::int n from public.event_sessions where id = $1", [ws])).rows[0].n).toBe(0);
    expect((await c.query("select count(*)::int n from public.ticket_types where event_id = $1", [fest])).rows[0].n).toBe(0);
    expect((await c.query("select count(*)::int n from public.event_payment_accounts where event_id = $1", [ev.id])).rows[0].n).toBe(1);
  });

  it("a competition becomes a competition event and keeps its entry fee", async () => {
    const fest = await festival();
    const comp = await session(fest, { name: "Speed Coding", kind: "competition", capacity: 10, team_min: 2, team_max: 3, fee_paisa: 150000 });
    const slug = await moveOut(comp);
    const ev = (await c.query("select id, format from public.events where org_id = $1 and slug = $2", [SEED.org, slug])).rows[0];
    expect(ev.format).toBe("competition");
    expect((await c.query("select event_id from public.event_sessions where id = $1", [comp])).rows[0].event_id).toBe(ev.id);
    const fee = (await c.query("select event_id, price_paisa, registration_session_id from public.ticket_types where registration_session_id = $1", [comp])).rows;
    expect(fee).toEqual([{ event_id: ev.id, price_paisa: 150000, registration_session_id: comp }]);
  });

  it("refuses once tickets or passes for the session are booked, and for non-festivals", async () => {
    const fest = await festival();
    const ws = await session(fest, { name: "Booked Workshop", kind: "workshop", pass_access: false });
    const type = await sessionTicket(fest, ws, "Seat");
    const buyer = await createUser(c, "Buyer");
    await asUser(c, buyer.id, () =>
      rpc<OrderResult>(c, "create_order", [fest, items([type, 1]), null, null, null, null, null, null], ["uuid", "jsonb", "text", "text", "text", "text", "jsonb", "uuid"]),
    );
    await expectTL(moveOut(ws), "INVALID_STATE");

    // an expired hold does not block, and is removed
    await c.query("update public.orders set status = 'expired' where event_id = $1", [fest]);
    await moveOut(ws);
    expect((await c.query("select count(*)::int n from public.orders where event_id = $1", [fest])).rows[0].n).toBe(0);

    // a sold festival pass opens every session "included in passes"
    const fest2 = await festival();
    const night = await session(fest2, { name: "Night", kind: "concert", pass_access: true });
    const pass = (await c.query("insert into public.ticket_types (event_id, name, price_paisa, quantity) values ($1, 'Pass', 0, 50) returning id", [fest2])).rows[0].id;
    await asUser(c, buyer.id, () =>
      rpc<OrderResult>(c, "create_order", [fest2, items([pass, 1]), null, null, null, null, null, null], ["uuid", "jsonb", "text", "text", "text", "text", "jsonb", "uuid"]),
    );
    await expectTL(moveOut(night), "INVALID_STATE");

    const single = (await createEvent(c, [{ price: 0 }])).eventId;
    const s2 = await session(single, { name: "Inner", kind: "talk" });
    await expectTL(moveOut(s2), "INVALID_STATE");
  });
});

describe("single event → festival session", () => {
  it("becomes one session with its tickets as session tickets; the old event is gone", async () => {
    const fest = await festival();
    const t = await times(fest);
    const { eventId, typeIds } = await createEvent(c, [{ name: "General", price: 30000, quantity: 50 }], { status: "draft" });
    await c.query("update public.events set name = 'Qawwali Night', starts_at = $2, ends_at = $3, capacity = 200 where id = $1", [
      eventId,
      iso(t.start + 3600_000),
      iso(t.start + 7200_000),
    ]);

    await expectTL(moveIn(eventId, fest, "competition"), "INVALID_ITEMS");
    const sessionId = await moveIn(eventId, fest, "concert");
    const s = (await c.query("select name, kind, capacity, pass_access, listed from public.event_sessions where id = $1", [sessionId])).rows[0];
    expect(s).toEqual({ name: "Qawwali Night", kind: "concert", capacity: 200, pass_access: false, listed: true });
    const types = (
      await c.query(
        `select tt.name, tt.price_paisa, tt.all_sessions, x.session_id from public.ticket_types tt
         join public.ticket_type_sessions x on x.ticket_type_id = tt.id where tt.event_id = $1`,
        [fest],
      )
    ).rows;
    expect(types).toEqual([{ name: "General", price_paisa: 30000, all_sessions: false, session_id: sessionId }]);
    expect((await c.query("select count(*)::int n from public.events where id = $1", [eventId])).rows[0].n).toBe(0);
    expect((await c.query("select count(*)::int n from public.ticket_types where id = $1", [typeIds[0]])).rows[0].n).toBe(0);
  });

  it("checks dates, bookings, formats and society", async () => {
    const fest = await festival();
    const t = await times(fest);
    const { eventId } = await createEvent(c, [{ price: 0 }]);
    // createEvent makes the same dates as the festival; push it outside
    await c.query("update public.events set starts_at = $2, ends_at = $3 where id = $1", [eventId, iso(t.end + 3600_000), iso(t.end + 7200_000)]);
    await expectTL(moveIn(eventId, fest), "INVALID_ITEMS");
    await c.query("update public.events set starts_at = $2, ends_at = $3 where id = $1", [eventId, iso(t.start), iso(t.start + 3600_000)]);

    await expectTL(moveIn(fest, eventId), "INVALID_STATE"); // a festival cannot go inside
    const other = await festival();
    await expectTL(moveIn(eventId, eventId), "INVALID_STATE");

    const type = (await c.query("select id from public.ticket_types where event_id = $1", [eventId])).rows[0].id;
    const buyer = await createUser(c, "Buyer 2");
    await asUser(c, buyer.id, () =>
      rpc<OrderResult>(c, "create_order", [eventId, items([type, 1]), null, null, null, null, null, null], ["uuid", "jsonb", "text", "text", "text", "text", "jsonb", "uuid"]),
    );
    await expectTL(moveIn(eventId, other), "INVALID_STATE");

    const stranger = await createUser(c, "Stranger 2");
    await expectTL(moveIn(eventId, other, "talk", stranger.id), "FORBIDDEN");
  });

  it("a competition event moves its competition into the festival", async () => {
    const fest = await festival();
    const { eventId } = await createEvent(c, [], { status: "draft" });
    await c.query("update public.events set format = 'competition' where id = $1", [eventId]);
    const comp = await session(eventId, { name: "Debate", kind: "competition", capacity: 8, team_min: 2, team_max: 2, fee_paisa: 0 });
    // the festival already has a session with the same link
    await session(fest, { name: "Debate", kind: "talk" });
    const first = await moveIn(eventId, fest);
    expect(first).toBe(comp);
    const s = (await c.query("select event_id, slug from public.event_sessions where id = $1", [comp])).rows[0];
    expect(s).toEqual({ event_id: fest, slug: "debate-2" });
    expect((await c.query("select event_id from public.ticket_types where registration_session_id = $1", [comp])).rows[0].event_id).toBe(fest);
    expect((await c.query("select count(*)::int n from public.events where id = $1", [eventId])).rows[0].n).toBe(0);
  });
});

// D-130: printed tickets move with what moves; the same paper keeps working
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
const printBatch = (eventId: string, typeId: string, qty: number, prefix = "WS") =>
  org(() =>
    rpc<{ batch_id: string }>(c, "create_print_batch", [eventId, typeId, qty, prefix, JSON.stringify(design), null, null], [
      "uuid", "uuid", "int", "text", "jsonb", "text", "text",
    ]),
  );
const printSeller = (eventId: string, name: string) =>
  org(() => rpc<string>(c, "save_print_seller", [eventId, null, name, "03001234567", null], ["uuid", "uuid", "text", "text", "uuid"]));
const cashOf = async (eventId: string) =>
  (await c.query("select seller_id, amount_paisa::int as amount from public.print_cash_entries where event_id = $1 order by amount_paisa", [eventId])).rows;

describe("moves with printed tickets (D-130)", () => {
  it("a session leaves with its printed tickets, seller and the cash handed in for them", async () => {
    const fest = await festival();
    const ws = await session(fest, { name: "Calligraphy", kind: "workshop", pass_access: false });
    const type = await sessionTicket(fest, ws, "Seat", 100000, 50);
    const { batch_id } = await printBatch(fest, type, 5);
    const ali = await printSeller(fest, "Ali");
    await org(() => rpc(c, "assign_printed_tickets", [fest, ali, 1, 5], ["uuid", "uuid", "int", "int"]));
    await org(() => rpc(c, "mark_printed_sold", [fest, 1, 2, "cash", false, null, null], ["uuid", "int", "int", "text", "bool", "text", "text"]));
    await org(() => rpc(c, "add_print_cash", [fest, ali, 300000, "cash", null], ["uuid", "uuid", "int8", "text", "text"]));
    const before = (await c.query("select id from public.tickets where batch_id = $1 order by serial_no", [batch_id])).rows.map((r) => r.id);

    const slug = await moveOut(ws);
    const ev = (await c.query("select id from public.events where org_id = $1 and slug = $2", [SEED.org, slug])).rows[0].id;
    const moved = (await c.query("select id, event_id, seller_id, sale_status from public.tickets where batch_id = $1 order by serial_no", [batch_id])).rows;
    expect(moved.map((t) => t.id)).toEqual(before); // same tickets, same QR
    expect(new Set(moved.map((t) => t.event_id))).toEqual(new Set([ev]));
    expect((await c.query("select event_id from public.print_batches where id = $1", [batch_id])).rows[0].event_id).toBe(ev);
    const newSeller = (await c.query("select id, name from public.print_sellers where event_id = $1", [ev])).rows;
    expect(newSeller.map((s) => s.name)).toEqual(["Ali"]);
    expect(new Set(moved.map((t) => t.seller_id))).toEqual(new Set([newSeller[0].id]));
    // 2 sold × Rs 1,000 = Rs 2,000 of the Rs 3,000 handed in moves
    expect(await cashOf(fest)).toEqual([
      { seller_id: ali, amount: -200000 },
      { seller_id: ali, amount: 300000 },
    ]);
    expect(await cashOf(ev)).toEqual([{ seller_id: newSeller[0].id, amount: 200000 }]);
    // the festival is live and paper is out there: the new event is live too, so the paper still gets in
    expect((await c.query("select status from public.events where id = $1", [ev])).rows[0].status).toBe("published");
    const r = await asService(c, () =>
      rpc<{ result: string }>(c, "perform_check_in", [before[0], ev, SEED.organizer, "scan", "t"], ["uuid", "uuid", "uuid", "checkin_method", "text"]),
    );
    expect(r.result).toBe("ok");
  });

  it("says what keeps a session in the festival", async () => {
    const fest = await festival();
    const ws = await session(fest, { name: "Shared", kind: "workshop", pass_access: true });
    const other = await session(fest, { name: "Other", kind: "talk", pass_access: false });
    const both = (await c.query("insert into public.ticket_types (event_id, name, price_paisa, quantity, all_sessions) values ($1, 'Both', 0, 20, false) returning id", [fest])).rows[0].id;
    await c.query("insert into public.ticket_type_sessions (ticket_type_id, session_id) values ($1, $2), ($1, $3)", [both, ws, other]);
    await printBatch(fest, both, 3, "BT");
    const pass = (await c.query("insert into public.ticket_types (event_id, name, price_paisa, quantity) values ($1, 'Pass', 0, 20) returning id", [fest])).rows[0].id;
    await printBatch(fest, pass, 2, "PS");
    await expect(moveOut(ws)).rejects.toThrow(/TL:INVALID_STATE/);
    try {
      await moveOut(ws);
    } catch (e) {
      const detail = (e as { detail?: string }).detail ?? "";
      expect(detail).toContain("festival passes that include it");
      expect(detail).toContain("3 printed tickets that also open other sessions");
    }
  });

  it("an event moves into a festival with its printed tickets, sellers and cash; serial clashes are refused", async () => {
    const fest = await festival();
    const t = await times(fest);
    const { eventId, typeIds } = await createEvent(c, [{ name: "Entry", price: 50000, quantity: 40 }]);
    await c.query("update public.events set starts_at = $2, ends_at = $3 where id = $1", [eventId, iso(t.start + 60_000), iso(t.start + 3600_000)]);
    const { batch_id } = await printBatch(eventId, typeIds[0], 4, "EV");
    const sara = await printSeller(eventId, "Sara");
    await org(() => rpc(c, "add_print_cash", [eventId, sara, 100000, "cash", null], ["uuid", "uuid", "int8", "text", "text"]));

    // the festival already printed serials 1-2: they clash with the event's 1-4
    const night = await session(fest, { name: "Night", kind: "concert", pass_access: false });
    const nightType = await sessionTicket(fest, night, "Night seat");
    await printBatch(fest, nightType, 2, "NT");
    await expectTL(moveIn(eventId, fest), "INVALID_STATE");

    const fest2 = await festival();
    await c.query("update public.events set status = 'draft' where id = $1", [fest2]);
    await expectTL(moveIn(eventId, fest2, "talk"), "INVALID_STATE"); // its paper could not be scanned in a draft festival
    await c.query("update public.events set status = 'published' where id = $1", [fest2]);
    const sessionId = await moveIn(eventId, fest2, "talk");
    const moved = (await c.query("select distinct event_id, ticket_type_id from public.tickets where batch_id = $1", [batch_id])).rows;
    expect(moved).toHaveLength(1);
    expect(moved[0].event_id).toBe(fest2);
    const link = (await c.query("select session_id from public.ticket_type_sessions where ticket_type_id = $1", [moved[0].ticket_type_id])).rows;
    expect(link).toEqual([{ session_id: sessionId }]);
    expect((await c.query("select event_id from public.print_sellers where id = $1", [sara])).rows[0].event_id).toBe(fest2);
    expect(await cashOf(fest2)).toEqual([{ seller_id: sara, amount: 100000 }]);
    expect((await c.query("select count(*)::int n from public.events where id = $1", [eventId])).rows[0].n).toBe(0);
  });
});
