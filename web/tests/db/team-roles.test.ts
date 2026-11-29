import { afterAll, beforeAll, describe, expect, it } from "vitest";
import { randomUUID } from "node:crypto";
import type { Client } from "pg";
import { SEED, asService, asUser, book, connect, createEvent, createUser, expectTL, items, rpc } from "./helpers";

// D-093: owner hand-over, leaving, members invite gate volunteers, owner-only
// cancel, undo a check-in, phone last 4 digits on the gate list.

let c: Client;
beforeAll(async () => {
  c = await connect();
});
afterAll(async () => {
  await c.end();
});

async function createOrg(ownerId: string, name = "Hand Over Society") {
  const id = randomUUID();
  await c.query(
    `insert into public.organizations (id, slug, name, university_id, type, status, created_by)
     values ($1, $2, $3, '10000000-0000-4000-8000-000000000001', 'society', 'approved', $4)`,
    [id, `handover-${id.slice(0, 8)}`, name, ownerId],
  );
  await c.query("insert into public.organization_members (org_id, user_id, role) values ($1, $2, 'owner')", [id, ownerId]);
  return id;
}
const addMember = (orgId: string, userId: string, role: string) =>
  c.query("insert into public.organization_members (org_id, user_id, role) values ($1, $2, $3)", [orgId, userId, role]);
const roleOf = async (orgId: string, userId: string) =>
  (await c.query("select role from public.organization_members where org_id = $1 and user_id = $2", [orgId, userId])).rows[0]?.role ?? null;

const request = (as: string, org: string, to: string, name = "Hand Over Society") =>
  asUser(c, as, () => rpc<{ transfer_id: string; to_email: string }>(c, "request_owner_transfer", [org, to, name], ["uuid", "uuid", "text"]));
const respond = (as: string, id: string, accept: boolean) =>
  asUser(c, as, () => rpc<{ accepted: boolean; from_email: string }>(c, "respond_owner_transfer", [id, accept], ["uuid", "bool"]));
const openTransfer = (as: string, org: string) =>
  asUser(c, as, () => rpc<{ id: string; to_user: string } | null>(c, "org_owner_transfer", [org], ["uuid"]));

describe("owner hand-over (D-093)", () => {
  it("only the owner asks, only a Member can be picked, the name must match", async () => {
    const owner = await createUser(c, "Old Owner");
    const member = await createUser(c, "Next Owner");
    const vol = await createUser(c, "Gate Vol");
    const org = await createOrg(owner.id);
    await addMember(org, member.id, "member");
    await addMember(org, vol.id, "scanner");

    await expectTL(request(member.id, org, member.id), "FORBIDDEN");
    await expectTL(request(owner.id, org, vol.id), "NOT_A_MEMBER");
    await expectTL(request(owner.id, org, owner.id), "INVALID_STATE");
    await expectTL(request(owner.id, org, member.id, "Wrong name"), "CONFIRM_MISMATCH");
    // admins change owners from the admin panel, not through this request
    await expectTL(request(SEED.admin, org, member.id), "FORBIDDEN");

    const r = await request(owner.id, org, member.id, "  hand over   SOCIETY ");
    expect(r.to_email).toBe(member.email);
    expect((await openTransfer(member.id, org))?.to_user).toBe(member.id);
    // a gate volunteer sees nothing
    expect(await openTransfer(vol.id, org)).toBeNull();
  });

  it("accepting swaps the roles; the old owner becomes a Member", async () => {
    const owner = await createUser(c);
    const member = await createUser(c);
    const other = await createUser(c);
    const org = await createOrg(owner.id);
    await addMember(org, member.id, "member");
    await addMember(org, other.id, "member");
    const { transfer_id } = await request(owner.id, org, member.id);

    await expectTL(respond(other.id, transfer_id, true), "FORBIDDEN");
    await expectTL(respond(owner.id, transfer_id, true), "FORBIDDEN");
    const res = await respond(member.id, transfer_id, true);
    expect(res).toMatchObject({ accepted: true, from_email: owner.email });
    expect(await roleOf(org, member.id)).toBe("owner");
    expect(await roleOf(org, owner.id)).toBe("member");
    await expectTL(respond(member.id, transfer_id, true), "INVALID_STATE");
    expect(await openTransfer(member.id, org)).toBeNull();
    const log = await c.query("select action from public.audit_log where target_id = $1 and action like 'org.owner_transfer%' order by created_at", [org]);
    expect(log.rows.map((x) => x.action)).toEqual(["org.owner_transfer_request", "org.owner_transfer_accept"]);
  });

  it("declining, cancelling, a new request and an expired request close the old one", async () => {
    const owner = await createUser(c);
    const a = await createUser(c);
    const b = await createUser(c);
    const org = await createOrg(owner.id);
    await addMember(org, a.id, "member");
    await addMember(org, b.id, "member");

    const first = await request(owner.id, org, a.id);
    await respond(a.id, first.transfer_id, false);
    expect(await roleOf(org, owner.id)).toBe("owner");

    const second = await request(owner.id, org, a.id);
    const third = await request(owner.id, org, b.id); // replaces the second
    await expectTL(respond(a.id, second.transfer_id, true), "INVALID_STATE");
    await asUser(c, owner.id, () => rpc(c, "cancel_owner_transfer", [third.transfer_id], ["uuid"]));
    await expectTL(respond(b.id, third.transfer_id, true), "INVALID_STATE");

    const fourth = await request(owner.id, org, b.id);
    await c.query("update public.org_owner_transfers set expires_at = now() - interval '1 minute' where id = $1", [fourth.transfer_id]);
    expect(await openTransfer(owner.id, org)).toBeNull();
    await expectTL(respond(b.id, fourth.transfer_id, true), "INVALID_STATE");
  });

  it("refuses when the team changed since the request", async () => {
    const owner = await createUser(c);
    const member = await createUser(c);
    const org = await createOrg(owner.id);
    await addMember(org, member.id, "member");
    const { transfer_id } = await request(owner.id, org, member.id);
    await asUser(c, owner.id, () => rpc(c, "update_member_role", [org, member.id, "scanner"], ["uuid", "uuid", "org_role"]));
    expect(await openTransfer(owner.id, org)).toBeNull();
    await expectTL(respond(member.id, transfer_id, true), "INVALID_STATE");
    expect(await roleOf(org, owner.id)).toBe("owner");
  });
});

describe("leaving a society (D-093)", () => {
  it("members and gate volunteers leave; the owner must hand over first", async () => {
    const owner = await createUser(c);
    const member = await createUser(c);
    const vol = await createUser(c);
    const org = await createOrg(owner.id);
    await addMember(org, member.id, "member");
    await addMember(org, vol.id, "scanner");
    const { transfer_id } = await request(owner.id, org, member.id);

    const mine = await asUser(c, vol.id, () => c.query("select * from public.my_org_memberships()"));
    expect(mine.rows.map((r) => [r.org_id, r.role])).toEqual([[org, "scanner"]]);

    await expectTL(asUser(c, owner.id, () => rpc(c, "leave_org", [org], ["uuid"])), "OWNER_MUST_TRANSFER");
    await asUser(c, vol.id, () => rpc(c, "leave_org", [org], ["uuid"]));
    await asUser(c, member.id, () => rpc(c, "leave_org", [org], ["uuid"]));
    expect(await roleOf(org, vol.id)).toBeNull();
    expect(await roleOf(org, member.id)).toBeNull();
    // the hand-over to the person who left is closed
    expect((await c.query("select cancelled_at from public.org_owner_transfers where id = $1", [transfer_id])).rows[0].cancelled_at).not.toBeNull();
    await expectTL(asUser(c, vol.id, () => rpc(c, "leave_org", [org], ["uuid"])), "NOT_A_MEMBER");
  });

  it("removes the person's gate assignments", async () => {
    const vol = await createUser(c, "Leaving Vol");
    await addMember(SEED.org, vol.id, "scanner");
    const { eventId } = await createEvent(c, [{ price: 0 }]);
    await asUser(c, SEED.organizer, () => rpc(c, "assign_scanner", [eventId, vol.id], ["uuid", "uuid"]));
    await asUser(c, vol.id, () => rpc(c, "leave_org", [SEED.org], ["uuid"]));
    expect((await c.query("select count(*)::int as n from public.event_staff where user_id = $1", [vol.id])).rows[0].n).toBe(0);
  });
});

describe("members invite gate volunteers (D-093)", () => {
  it("a Member invites and revokes gate volunteers, never Members", async () => {
    const email = `${randomUUID().slice(0, 8)}@vol.test`;
    await expectTL(asUser(c, SEED.member, () => rpc(c, "invite_to_org", [SEED.org, email, "member"], ["uuid", "text", "org_role"])), "FORBIDDEN");
    await expectTL(asUser(c, SEED.scanner, () => rpc(c, "invite_to_org", [SEED.org, email, "scanner"], ["uuid", "text", "org_role"])), "FORBIDDEN");
    const inv = await asUser(c, SEED.member, () => rpc<{ invite_id: string }>(c, "invite_to_org", [SEED.org, email, "scanner"], ["uuid", "text", "org_role"]));
    // the Member sees gate volunteer invites, not the owner's Member invites
    const ownerEmail = `${randomUUID().slice(0, 8)}@core.test`;
    const memberInv = await asUser(c, SEED.organizer, () => rpc<{ invite_id: string }>(c, "invite_to_org", [SEED.org, ownerEmail, "member"], ["uuid", "text", "org_role"]));
    const seen = await asUser(c, SEED.member, () => c.query("select id from public.org_invites where org_id = $1 and accepted_at is null and revoked_at is null", [SEED.org]));
    const ids = seen.rows.map((r) => r.id);
    expect(ids).toContain(inv.invite_id);
    expect(ids).not.toContain(memberInv.invite_id);
    // and cannot turn the owner's Member invite into a gate volunteer one, or revoke it
    await expectTL(asUser(c, SEED.member, () => rpc(c, "invite_to_org", [SEED.org, ownerEmail, "scanner"], ["uuid", "text", "org_role"])), "ALREADY_INVITED");
    await expectTL(asUser(c, SEED.member, () => rpc(c, "revoke_invite", [memberInv.invite_id], ["uuid"])), "FORBIDDEN");
    await asUser(c, SEED.member, () => rpc(c, "revoke_invite", [inv.invite_id], ["uuid"]));
    expect((await c.query("select revoked_at from public.org_invites where id = $1", [inv.invite_id])).rows[0].revoked_at).not.toBeNull();
  });
});

describe("only the owner cancels a published event (D-093)", () => {
  it("refuses a Member, allows the owner and admins", async () => {
    const a = await createEvent(c, [{ price: 0 }]);
    await expectTL(asUser(c, SEED.member, () => rpc(c, "cancel_event", [a.eventId, "Venue fell through"], ["uuid", "text"])), "FORBIDDEN");
    await asUser(c, SEED.organizer, () => rpc(c, "cancel_event", [a.eventId, "Venue fell through"], ["uuid", "text"]));
    const b = await createEvent(c, [{ price: 0 }]);
    await asUser(c, SEED.admin, () => rpc(c, "cancel_event", [b.eventId, "Rain"], ["uuid", "text"]));
    const st = await c.query("select status from public.events where id = any($1)", [[a.eventId, b.eventId]]);
    expect(st.rows.every((r) => r.status === "cancelled")).toBe(true);
  });
});

describe("undo a check-in (D-093)", () => {
  const scanMain = (ticketId: string, eventId: string, actor: string) =>
    asService(c, () => rpc<{ result: string }>(c, "perform_check_in", [ticketId, eventId, actor, "scan", "t"], ["uuid", "uuid", "uuid", "checkin_method", "text"]));
  const undo = (as: string, ticketId: string, sessionId: string | null = null) =>
    asUser(c, as, () => rpc<{ result: string; holder_name: string }>(c, "undo_check_in", [ticketId, sessionId, "test"], ["uuid", "uuid", "text"]));
  async function setup() {
    const { eventId, typeIds } = await createEvent(c, [{ price: 0, quantity: 20 }]);
    await asUser(c, SEED.organizer, () => rpc(c, "assign_scanner", [eventId, SEED.scanner], ["uuid", "uuid"]));
    const u = await createUser(c, "Undo Guest");
    await c.query("update public.profiles set phone = '+923001239876' where id = $1", [u.id]);
    const o = await book(c, u.id, eventId, items([typeIds[0], 2]));
    const t = (await c.query("select id from public.tickets where order_id = $1 order by code", [o.order_id])).rows.map((r) => r.id as string);
    return { eventId, t };
  }
  const ticket = async (id: string) =>
    (await c.query("select status, entry_at, checked_in_at, checked_in_by from public.tickets where id = $1", [id])).rows[0];

  it("a gate volunteer undoes their own scan within 2 minutes, and it can be scanned again", async () => {
    const { eventId, t } = await setup();
    expect((await scanMain(t[0], eventId, SEED.scanner)).result).toBe("ok");
    const r = await undo(SEED.scanner, t[0]);
    expect(r).toMatchObject({ result: "ok", holder_name: "Undo Guest" });
    expect(await ticket(t[0])).toMatchObject({ status: "valid", entry_at: null, checked_in_at: null, checked_in_by: null });
    expect((await scanMain(t[0], eventId, SEED.scanner)).result).toBe("ok");
    const log = await c.query("select result::text from public.checkins where ticket_id = $1 order by id", [t[0]]);
    expect(log.rows.map((x) => x.result)).toEqual(["ok", "undone", "ok"]);
    await expectTL(undo(SEED.scanner, t[1]), "NOT_CHECKED_IN");
  });

  it("a gate volunteer cannot undo after 2 minutes or someone else's scan; organizers can", async () => {
    const { eventId, t } = await setup();
    await scanMain(t[0], eventId, SEED.scanner);
    await c.query("update public.tickets set entry_at = now() - interval '3 minutes' where id = $1", [t[0]]);
    await expectTL(undo(SEED.scanner, t[0]), "UNDO_NOT_ALLOWED");
    await scanMain(t[1], eventId, SEED.organizer);
    await expectTL(undo(SEED.scanner, t[1]), "UNDO_NOT_ALLOWED");
    await undo(SEED.member, t[0]);
    await undo(SEED.organizer, t[1]);
    expect((await ticket(t[0])).status).toBe("valid");
    expect((await ticket(t[1])).status).toBe("valid");
    // a random student cannot
    await scanMain(t[0], eventId, SEED.organizer);
    await expectTL(undo(SEED.student, t[0]), "FORBIDDEN");
  });

  it("undoing a session door keeps the main entry, and the other way round", async () => {
    const { eventId, t } = await setup();
    const ev = await c.query("select starts_at from public.events where id = $1", [eventId]);
    const start = new Date(ev.rows[0].starts_at).getTime();
    const sessionId = await asUser(c, SEED.organizer, () =>
      rpc<string>(c, "save_session", [eventId, null, JSON.stringify({ name: "Talk", kind: "talk", starts_at: new Date(start + 60_000).toISOString(), ends_at: new Date(start + 3600_000).toISOString() })], ["uuid", "uuid", "jsonb"]),
    );
    await asService(c, () => rpc(c, "session_check_in", [t[0], sessionId, SEED.organizer, "scan", "t"], ["uuid", "uuid", "uuid", "checkin_method", "text"]));
    await scanMain(t[0], eventId, SEED.organizer);
    await undo(SEED.organizer, t[0], sessionId);
    expect((await ticket(t[0])).status).toBe("checked_in");
    expect((await ticket(t[0])).entry_at).not.toBeNull();
    expect((await c.query("select count(*)::int as n from public.session_checkins where ticket_id = $1", [t[0]])).rows[0].n).toBe(0);
    await undo(SEED.organizer, t[0]);
    expect(await ticket(t[0])).toMatchObject({ status: "valid", entry_at: null, checked_in_at: null });

    // session first, then gate undone → still checked in from the session
    await asService(c, () => rpc(c, "session_check_in", [t[1], sessionId, SEED.organizer, "scan", "t"], ["uuid", "uuid", "uuid", "checkin_method", "text"]));
    await scanMain(t[1], eventId, SEED.organizer);
    await undo(SEED.organizer, t[1]);
    const row = await ticket(t[1]);
    expect(row.status).toBe("checked_in");
    expect(row.entry_at).toBeNull();
    expect(row.checked_in_at).not.toBeNull();
  });

  it("the gate list shows only the last 4 digits of the phone", async () => {
    const { eventId } = await setup();
    const rows = await asUser(c, SEED.scanner, () => c.query("select * from public.scanner_attendees($1)", [eventId]));
    expect(rows.rows[0].phone_last4).toBe("9876");
    expect(Object.values(rows.rows[0]).some((v) => typeof v === "string" && v.includes("3001239876"))).toBe(false);
  });
});
