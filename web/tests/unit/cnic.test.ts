import { describe, expect, it } from "vitest";
import { cnicInput, normalizeCnic } from "@/lib/cnic";
import { checkAnswers, checkRegistration, looksSensitive, repeatedMemberMessage, repeatedMembers, teamPayload, DEFAULT_FORM, type FormField } from "@/lib/registration-form";

const cnic: FormField = { id: "f_cnic", type: "cnic", label: "CNIC", required: true, hidden: false };

describe("CNIC field (D-095)", () => {
  it("accepts 13 digits with or without dashes and stores XXXXX-XXXXXXX-X", () => {
    expect(normalizeCnic("35202-1234567-1")).toBe("35202-1234567-1");
    expect(normalizeCnic("3520212345671")).toBe("35202-1234567-1");
    expect(normalizeCnic(" 35202 1234567 1 ")).toBe("35202-1234567-1");
  });

  it("refuses anything else", () => {
    for (const bad of ["", "35202-1234567", "352021-234567-1", "35202-1234567-12", "05202-1234567-1", "3520A-1234567-1", "35202_1234567_1"]) {
      expect(normalizeCnic(bad)).toBeNull();
    }
  });

  it("formats while typing", () => {
    expect(cnicInput("352")).toBe("352");
    expect(cnicInput("35202")).toBe("35202");
    expect(cnicInput("352021")).toBe("35202-1");
    expect(cnicInput("352021234567")).toBe("35202-1234567");
    expect(cnicInput("3520212345671999")).toBe("35202-1234567-1");
    expect(cnicInput("35202-abc1234567-1")).toBe("35202-1234567-1");
  });

  it("is checked in forms and sent formatted", () => {
    expect(checkAnswers([cnic], { f_cnic: "35202-123456-1" }).f_cnic).toMatch(/CNIC/);
    expect(checkAnswers([cnic], { f_cnic: "" }).f_cnic).toBe("Required");
    expect(checkAnswers([cnic], { f_cnic: "3520212345671" })).toEqual({});
    expect(teamPayload([cnic], { f_cnic: "3520212345671" })).toEqual({ f_cnic: "35202-1234567-1" });
  });

  it("always shows the sensitive-detail note", () => {
    expect(looksSensitive("Your ID", "cnic")).toBe(true);
    expect(looksSensitive("Your ID", "short_text")).toBe(false);
  });

  it("the same CNIC twice in one team is refused, typed either way", () => {
    const r = repeatedMembers([{ name: "Ali Khan", answers: { f_cnic: "3520212345671" } }, { name: "Sara Ahmed", answers: { f_cnic: "35202-1234567-1" } }], ["f_cnic"]);
    expect(r).toEqual([{ index: 1, of: 0, field: "cnic", fieldId: "f_cnic" }]);
    expect(repeatedMemberMessage(r[0]!)).toBe("Member 2 has the same CNIC as member 1. Each member must be a different person.");
    expect(repeatedMembers([{ name: "Ali Khan", answers: { f_cnic: "35202-1234567-1" } }, { name: "Sara Ahmed", answers: { f_cnic: "35202-1234567-2" } }], ["f_cnic"])).toEqual([]);
    expect(repeatedMembers([{ name: "Ali Khan", answers: { f_cnic: "35202-1234567-1" } }, { name: "Sara Ahmed", answers: { f_cnic: "35202-1234567-1" } }])).toEqual([]);
  });

  it("marks the repeated CNIC box in the form", () => {
    const form = { member: [...DEFAULT_FORM.member.map((f) => ({ ...f, required: f.id === "name" })), { ...cnic, required: false }], team: [] };
    const errs = checkRegistration(form, [{ name: "Ali Khan", f_cnic: "3520212345671" }, { name: "Sara Ahmed", f_cnic: "35202-1234567-1" }], {}, "Team A");
    expect(errs["m1-f_cnic"]).toBe("Same CNIC as member 1");
  });
});
