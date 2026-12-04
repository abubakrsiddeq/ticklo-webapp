import type { Enums } from "@/lib/database.types";

export type PaymentAccountKind = Enums<"payment_account_kind">;

export const ACCOUNT_KIND_LABEL: Record<PaymentAccountKind, string> = {
  bank: "Bank account",
  jazzcash: "JazzCash",
  easypaisa: "Easypaisa",
  wallet: "Other wallet",
};

/** D-127: banks and other wallets show the name the society typed (kept in bank_name). */
export function accountLabel(a: { kind: PaymentAccountKind; bank_name: string | null }): string {
  if (a.kind === "bank") return a.bank_name ?? "Bank account";
  if (a.kind === "wallet") return a.bank_name ?? "Mobile wallet";
  return ACCOUNT_KIND_LABEL[a.kind];
}

/** What the account number is called: banks have account numbers, wallets a mobile number. */
export function accountNumberLabel(kind: PaymentAccountKind): string {
  if (kind === "bank") return "Account number";
  if (kind === "wallet") return "Wallet / mobile number";
  return "Mobile number";
}
