-- ============================================================================
-- ASTRALITH PHASE 3 - SUPABASE POSTGRESQL CLOUD SYNC SCHEMA
-- Secure HTTPS/TLS 1.3 + Row Level Security (RLS) per authenticated user
-- Run this SQL in your Supabase Project -> SQL Editor
-- ============================================================================

create extension if not exists "pgcrypto";

-- 1. User Profiles
create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  name text not null,
  handle text not null,
  avatar_url text,
  primary_currency text not null default 'USD',
  language_code text not null default 'en',
  updated_at timestamptz not null default now(),
  created_at timestamptz not null default now()
);

-- 2. Cards / Wallets
create table if not exists public.cards (
  id text primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  label text not null,
  last_four text not null,
  color_theme text not null,
  balance numeric(18, 2) not null default 0,
  currency text not null default 'USD',
  monthly_limit numeric(18, 2),
  is_frozen boolean not null default false,
  is_active boolean not null default true,
  updated_at timestamptz not null default now(),
  created_at timestamptz not null default now()
);

-- 3. Recipients & Own Accounts
create table if not exists public.recipients (
  id text primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  name text not null,
  handle text,
  avatar_url text,
  bank_name text not null,
  account_last_four text not null,
  color_theme text not null,
  is_own_account boolean not null default false,
  is_frequent boolean not null default false,
  linked_card_id text,
  updated_at timestamptz not null default now()
);

-- 4. Transactions
create table if not exists public.transactions (
  id text primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  card_id text not null references public.cards (id) on delete cascade,
  recipient_id text references public.recipients (id) on delete set null,
  type text not null check (type in ('EXPENSE', 'INCOME', 'TRANSFER')),
  amount numeric(18, 2) not null,
  currency text not null default 'USD',
  merchant_name text not null,
  category text not null,
  note text,
  status text not null default 'COMPLETED' check (status in ('COMPLETED', 'PENDING', 'FAILED')),
  created_at timestamptz not null default now()
);

-- 5. Recurring Bills
create table if not exists public.recurring_bills (
  id text primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  title text not null,
  amount numeric(18, 2) not null,
  currency text not null default 'USD',
  card_id text not null references public.cards (id) on delete cascade,
  due_day integer not null check (due_day between 1 and 28),
  category text not null,
  frequency text not null default 'MONTHLY' check (frequency in ('WEEKLY', 'MONTHLY', 'YEARLY')),
  is_active boolean not null default true,
  auto_post boolean not null default true,
  last_posted_month text,
  updated_at timestamptz not null default now()
);

-- Indexes for fast queries
create index if not exists idx_cards_user on public.cards (user_id);
create index if not exists idx_recipients_user on public.recipients (user_id);
create index if not exists idx_transactions_user_created on public.transactions (user_id, created_at desc);
create index if not exists idx_recurring_bills_user on public.recurring_bills (user_id);

-- ============================================================================
-- ROW LEVEL SECURITY (RLS)
-- ============================================================================
alter table public.profiles enable row level security;
alter table public.cards enable row level security;
alter table public.recipients enable row level security;
alter table public.transactions enable row level security;
alter table public.recurring_bills enable row level security;

drop policy if exists "Users manage own profile" on public.profiles;
create policy "Users manage own profile"
  on public.profiles for all
  using (auth.uid() = id)
  with check (auth.uid() = id);

drop policy if exists "Users manage own cards" on public.cards;
create policy "Users manage own cards"
  on public.cards for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "Users manage own recipients" on public.recipients;
create policy "Users manage own recipients"
  on public.recipients for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "Users manage own transactions" on public.transactions;
create policy "Users manage own transactions"
  on public.transactions for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "Users manage own recurring bills" on public.recurring_bills;
create policy "Users manage own recurring bills"
  on public.recurring_bills for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- 6. App Releases (In-App Auto-Updater feed — readable by all clients, writable only by service role/dashboard)
create table if not exists public.app_releases (
  id uuid primary key default gen_random_uuid(),
  version text not null unique,
  build_number integer not null,
  download_url text not null,
  changelog_id text not null default '',
  changelog_en text not null default '',
  is_mandatory boolean not null default false,
  published_at timestamptz not null default now()
);

alter table public.app_releases enable row level security;

drop policy if exists "Public can read app releases" on public.app_releases;
create policy "Public can read app releases"
  on public.app_releases for select
  using (true);
