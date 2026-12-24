-- ============================================================================
-- ASTRALITH v2.25.2 - RLS INITPLAN PERFORMANCE & COVERING FK INDEXES
-- Resolves all Supabase Advisor `auth_rls_initplan` (7 policies) and
-- `unindexed_foreign_keys` (4 foreign keys), and restricts user policies
-- strictly to the `authenticated` role.
-- ============================================================================

-- 1. Optimize all 7 user-owned RLS policies: use `(select auth.uid())` & `to authenticated`
drop policy if exists "Users manage own profile" on public.profiles;
create policy "Users manage own profile"
  on public.profiles for all
  to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

drop policy if exists "Users manage own cards" on public.cards;
create policy "Users manage own cards"
  on public.cards for all
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "Users manage own recipients" on public.recipients;
create policy "Users manage own recipients"
  on public.recipients for all
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "Users manage own transactions" on public.transactions;
create policy "Users manage own transactions"
  on public.transactions for all
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "Users manage own recurring bills" on public.recurring_bills;
create policy "Users manage own recurring bills"
  on public.recurring_bills for all
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "Users manage own savings goals" on public.savings_goals;
create policy "Users manage own savings goals"
  on public.savings_goals for all
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "Users manage own debt records" on public.debt_records;
create policy "Users manage own debt records"
  on public.debt_records for all
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- 2. Add covering indexes for all 4 unindexed foreign keys
create index if not exists idx_app_telemetry_user_id
  on public.app_telemetry (user_id);

create index if not exists idx_recurring_bills_card_id
  on public.recurring_bills (card_id);

create index if not exists idx_transactions_card_id
  on public.transactions (card_id);

create index if not exists idx_transactions_recipient_id
  on public.transactions (recipient_id);
