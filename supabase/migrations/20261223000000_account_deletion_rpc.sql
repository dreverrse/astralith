-- ============================================================================
-- ASTRALITH v2.22.0 - PERMANENT SELF-SERVICE ACCOUNT DELETION RPC & TABLES
-- Guarantees public.delete_my_account() exists in Supabase migrations so
-- authenticated users can permanently delete their auth.users account + cascade
-- all personal financial tables safely via RLS/SECURITY DEFINER.
-- ============================================================================

create table if not exists public.savings_goals (
  id text primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  title text not null,
  target_amount numeric(18, 2) not null,
  saved_amount numeric(18, 2) not null default 0,
  currency text not null default 'USD',
  color_theme text not null,
  icon_name text not null default 'sparkle',
  deadline timestamptz,
  note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_savings_goals_user on public.savings_goals (user_id);
alter table public.savings_goals enable row level security;

drop policy if exists "Users manage own savings goals" on public.savings_goals;
create policy "Users manage own savings goals"
  on public.savings_goals for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

create table if not exists public.debt_records (
  id text primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  person_name text not null,
  type text not null check (type in ('PAYABLE', 'RECEIVABLE')),
  total_amount numeric(18, 2) not null,
  paid_amount numeric(18, 2) not null default 0,
  currency text not null default 'USD',
  due_date timestamptz,
  note text,
  is_settled boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_debt_records_user on public.debt_records (user_id);
alter table public.debt_records enable row level security;

drop policy if exists "Users manage own debt records" on public.debt_records;
create policy "Users manage own debt records"
  on public.debt_records for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

create or replace function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null then
    raise exception 'Not authenticated';
  end if;
  delete from auth.users where id = uid;
end;
$$;

revoke all on function public.delete_my_account() from public;
grant execute on function public.delete_my_account() to authenticated;
