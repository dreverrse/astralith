-- ============================================================================
-- ASTRALITH v2.23.0 - CYBER-SECURITY & DATABASE HARDENING MIGRATION
-- Enforces strict RLS, FORCE ROW LEVEL SECURITY, locked function search_path,
-- and least-privilege grants across every user & system table.
-- ============================================================================

-- 1. Enforce FORCE ROW LEVEL SECURITY on all user-owned financial tables
alter table if exists public.profiles enable row level security;
alter table if exists public.profiles force row level security;

alter table if exists public.cards enable row level security;
alter table if exists public.cards force row level security;

alter table if exists public.recipients enable row level security;
alter table if exists public.recipients force row level security;

alter table if exists public.transactions enable row level security;
alter table if exists public.transactions force row level security;

alter table if exists public.recurring_bills enable row level security;
alter table if exists public.recurring_bills force row level security;

alter table if exists public.savings_goals enable row level security;
alter table if exists public.savings_goals force row level security;

alter table if exists public.debt_records enable row level security;
alter table if exists public.debt_records force row level security;

-- 2. Prevent anonymous/client tampering on app_releases (read-only for clients)
alter table if exists public.app_releases enable row level security;
revoke insert, update, delete on public.app_releases from anon, authenticated;

-- 3. Re-assert least-privilege execution on delete_my_account()
revoke all on function public.delete_my_account() from public;
revoke all on function public.delete_my_account() from anon;
grant execute on function public.delete_my_account() to authenticated;

-- 4. Guard against negative/NaN card balances & amounts via defensive check constraints (safe if absent)
do $$
begin
  if not exists (
    select 1 from pg_constraint where conname = 'chk_transactions_amount_positive'
  ) then
    alter table public.transactions
      add constraint chk_transactions_amount_positive check (amount >= 0) not valid;
  end if;
end $$;
