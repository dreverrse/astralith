-- ============================================================================
-- ASTRALITH v2.32.0: Preserve transaction history on card delete + Cloud Vault Extras
-- ============================================================================

-- 1. Preserve transaction history when a wallet card is deleted
alter table public.transactions
  add column if not exists card_label_snapshot text,
  add column if not exists applied_amount numeric(18, 2);

alter table public.transactions
  alter column card_id drop not null;

do $$
declare
  fk_name text;
begin
  select tc.constraint_name into fk_name
  from information_schema.table_constraints tc
  join information_schema.key_column_usage kcu
    on tc.constraint_name = kcu.constraint_name
   and tc.table_schema = kcu.table_schema
  where tc.table_schema = 'public'
    and tc.table_name = 'transactions'
    and tc.constraint_type = 'FOREIGN KEY'
    and kcu.column_name = 'card_id'
  limit 1;

  if fk_name is not null then
    execute format('alter table public.transactions drop constraint %I', fk_name);
  end if;
end $$;

alter table public.transactions
  add constraint transactions_card_id_fkey
  foreign key (card_id) references public.cards (id) on delete set null;

-- Backfill card_label_snapshot for existing rows
update public.transactions t
set card_label_snapshot = c.label
from public.cards c
where t.card_id = c.id
  and t.card_label_snapshot is null;

-- 2. Cloud sync table for auxiliary local vaults (Portfolio, Manual Assets,
--    Emergency Fund, Category Budgets, Daily Limit, Card Designs, QRIS/Loyalty Vault)
create table if not exists public.user_vault_extras (
  user_id uuid primary key references auth.users (id) on delete cascade,
  payload jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

alter table public.user_vault_extras enable row level security;

drop policy if exists "Users manage own vault extras" on public.user_vault_extras;
create policy "Users manage own vault extras"
  on public.user_vault_extras for all
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
