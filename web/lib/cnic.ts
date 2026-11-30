// D-095: Pakistani CNIC in forms. 13 digits, typed plain or as XXXXX-XXXXXXX-X,
// stored as XXXXX-XXXXXXX-X (the first digit is never 0).
export const CNIC_HINT = "Enter a CNIC number, e.g. 35202-1234567-1";
export const CNIC_PLACEHOLDER = "35202-1234567-1";

/** 3520212345671 or 35202-1234567-1 -> 35202-1234567-1; null when it is not a CNIC. */
export function normalizeCnic(input: string): string | null {
  const raw = String(input ?? "").trim().replace(/\s/g, "");
  if (!/^[1-9]\d{12}$/.test(raw) && !/^[1-9]\d{4}-\d{7}-\d$/.test(raw)) return null;
  const digits = raw.replace(/-/g, "");
  return `${digits.slice(0, 5)}-${digits.slice(5, 12)}-${digits.slice(12)}`;
}

/** While typing: digits only, dashes added after the 5th and 12th digit. */
export function cnicInput(v: string): string {
  const d = v.replace(/\D/g, "").slice(0, 13);
  if (d.length <= 5) return d;
  if (d.length <= 12) return `${d.slice(0, 5)}-${d.slice(5)}`;
  return `${d.slice(0, 5)}-${d.slice(5, 12)}-${d.slice(12)}`;
}
