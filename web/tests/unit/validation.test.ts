import { describe, expect, it } from "vitest";
import { eventSchema, ticketTypeSchema, cancelEventSchema } from "@/lib/validation/event";
import { paymentAccountSchema } from "@/lib/validation/payments";
import { signupSchema } from "@/lib/validation/auth";
import { profileSchema } from "@/lib/validation/profile";

const validEvent = {
  name: "Winter Gala",
  description: "",
  venue: "Sports Complex",
  starts_at: "2026-12-14T18:00",
  ends_at: "2026-12-14T23:00",
  capacity: "300",
  visibility: "public",
  max_tickets_per_order: "5",
  attendee_names: "off",
  attendee_university: "off",
  format: "single",
};

describe("shared zod schemas (NFR-05)", () => {
  it("validates events, including end after start", () => {
    expect(eventSchema.safeParse(validEvent).success).toBe(true);
    const bad = eventSchema.safeParse({ ...validEvent, ends_at: "2026-12-14T17:00" });
    expect(bad.success).toBe(false);
    expect(bad.error?.issues[0].path).toEqual(["ends_at"]);
    expect(eventSchema.safeParse({ ...validEvent, max_tickets_per_order: "50" }).success).toBe(false);
    // FES-15: the kind of event is required and limited to the three formats
    expect(eventSchema.safeParse({ ...validEvent, format: "festival" }).success).toBe(true);
    expect(eventSchema.safeParse({ ...validEvent, format: "party" }).success).toBe(false);
    const { format: _f, ...noFormat } = validEvent;
    void _f;
    expect(eventSchema.safeParse(noFormat).success).toBe(false);
  });

  it("does not ask a festival for capacity or max per order (D-062)", () => {
    const { capacity: _c, max_tickets_per_order: _m, ...noLimits } = validEvent;
    void _c;
    void _m;
    expect(eventSchema.safeParse({ ...noLimits, format: "festival" }).success).toBe(true);
    const single = eventSchema.safeParse({ ...noLimits, format: "single" });
    expect(single.success).toBe(false);
    expect(single.error?.issues.map((i) => i.path[0]).sort()).toEqual(["capacity", "max_tickets_per_order"]);
    expect(eventSchema.safeParse({ ...validEvent, format: "competition", capacity: "0" }).success).toBe(false);
  });

  it("validates ticket types (price in rupees, 0 = free)", () => {
    const base = { name: "VIP", description: "", price: "2500", quantity: "100", sale_starts_at: "", sale_ends_at: "", requires_student_card: false, early_price: "", early_until: "" };
    // D-072: early bird needs both fields and must be lower than the price
    expect(ticketTypeSchema.safeParse({ ...base, early_price: "2000" }).success).toBe(false);
    expect(ticketTypeSchema.safeParse({ ...base, early_price: "3000", early_until: "2026-12-01T10:00" }).success).toBe(false);
    expect(ticketTypeSchema.safeParse({ ...base, early_price: "2000", early_until: "2026-12-01T10:00" }).success).toBe(true);
    expect(ticketTypeSchema.safeParse(base).success).toBe(true);
    expect(ticketTypeSchema.safeParse({ ...base, price: "0" }).success).toBe(true);
    expect(ticketTypeSchema.safeParse({ ...base, price: "-5" }).success).toBe(false);
    expect(ticketTypeSchema.safeParse({ ...base, sale_starts_at: "2026-12-10T10:00", sale_ends_at: "2026-12-09T10:00" }).success).toBe(false);
  });

  it("requires typing CANCEL to cancel an event", () => {
    expect(cancelEventSchema.safeParse({ reason: "Venue unavailable", confirm: "CANCEL" }).success).toBe(true);
    expect(cancelEventSchema.safeParse({ reason: "Venue unavailable", confirm: "cancel" }).success).toBe(false);
  });

  it("validates payment accounts (bank name + IBAN format)", () => {
    const bank = { kind: "bank", bank_name: "Meezan Bank", account_title: "LUMS Music", account_number: "0211-0105678901", iban: "PK36MEZN0002110105678901" };
    expect(paymentAccountSchema.safeParse(bank).success).toBe(true);
    expect(paymentAccountSchema.safeParse({ ...bank, bank_name: "" }).success).toBe(false);
    expect(paymentAccountSchema.safeParse({ ...bank, iban: "GB00XXXX" }).success).toBe(false);
    expect(paymentAccountSchema.safeParse({ kind: "jazzcash", bank_name: "", account_title: "Ayesha", account_number: "03001234567", iban: "" }).success).toBe(true);
    // D-127: another wallet needs its name
    const wallet = { kind: "wallet", bank_name: "NayaPay", account_title: "Ayesha", account_number: "03001234567", iban: "" };
    expect(paymentAccountSchema.safeParse(wallet).success).toBe(true);
    expect(paymentAccountSchema.safeParse({ ...wallet, bank_name: "" }).success).toBe(false);
  });

  it("accepts any email at signup (AUTH-05) and checks the profile phone", () => {
    expect(signupSchema.safeParse({ full_name: "Ali Raza", email: "ali@gmail.com", password: "password1" }).success).toBe(true);
    expect(signupSchema.safeParse({ full_name: "Ali Raza", email: "ali@gmail.com", password: "short" }).success).toBe(false);
    expect(profileSchema.safeParse({ full_name: "Ali Raza", phone: "0300 1234567", university_id: "" }).success).toBe(true);
    expect(profileSchema.safeParse({ full_name: "Ali Raza", phone: "123", university_id: "" }).success).toBe(false);
    // D-057: "Other" needs a typed name and city
    const base = { full_name: "Ali Raza", phone: "0300 1234567" };
    expect(profileSchema.safeParse({ ...base, university_id: "other", new_university_name: "University of Sargodha", new_university_city: "Sargodha" }).success).toBe(true);
    expect(profileSchema.safeParse({ ...base, university_id: "other", new_university_name: "", new_university_city: "Sargodha" }).success).toBe(false);
    expect(profileSchema.safeParse({ ...base, university_id: "other", new_university_name: "University of Sargodha" }).success).toBe(false);
    expect(profileSchema.safeParse({ ...base, university_id: "something" }).success).toBe(false);
  });
});
