-- D-127: "Other wallet" payment accounts (NayaPay, SadaPay, UPaisa …). The wallet's name is kept
-- in bank_name, like a bank's name, and is required for this kind.
alter type public.payment_account_kind add value if not exists 'wallet';

-- kind::text so the new enum value is not used in the same transaction that adds it
alter table public.payment_accounts
  add constraint payment_accounts_wallet_name
  check (kind::text <> 'wallet' or (bank_name is not null and char_length(bank_name) between 2 and 80));
