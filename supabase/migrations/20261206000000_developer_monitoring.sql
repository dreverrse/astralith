-- ============================================================================
-- ASTRALITH DEVELOPER MONITORING, TELEMETRY & ANNOUNCEMENTS (v2.3.0)
-- Privacy-first aggregate analytics, anonymous error logs, in-app broadcasts,
-- and strict server-side admin allowlist (`public.admin_users`).
--
-- HOW TO ACTIVATE (Run once in Supabase Dashboard -> SQL Editor):
-- 1. Paste & run this entire file.
-- 2. Register your developer email as admin (replace with YOUR Supabase login email):
--      insert into public.admin_users (email, role)
--      values ('your-admin-email@example.com', 'owner')
--      on conflict (email) do nothing;
-- ============================================================================

create extension if not exists "pgcrypto";

-- 1. Admin Allowlist (Zero public access; editable only via Supabase SQL Editor / service role)
create table if not exists public.admin_users (
  email text primary key,
  role text not null default 'owner',
  created_at timestamptz not null default now()
);

alter table public.admin_users enable row level security;

-- Helper function: verifies the current JWT belongs to an authorized admin email
create or replace function public.is_astralith_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.admin_users a
    where lower(a.email) = lower(coalesce(auth.jwt() ->> 'email', ''))
  );
$$;

revoke all on function public.is_astralith_admin() from public;
grant execute on function public.is_astralith_admin() to authenticated;

-- 2. Anonymous Per-Install Heartbeat Telemetry (ZERO personal financial data)
create table if not exists public.app_telemetry (
  install_id text primary key,
  user_id uuid references auth.users (id) on delete set null,
  app_version text not null default '0.0.0',
  build_number integer not null default 0,
  platform text not null default 'android',
  os_version text not null default '',
  language_code text not null default 'en',
  primary_currency text not null default 'USD',
  is_authenticated boolean not null default false,
  is_demo_mode boolean not null default false,
  session_count integer not null default 1,
  first_seen_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now()
);

create index if not exists idx_app_telemetry_last_seen on public.app_telemetry (last_seen_at desc);
create index if not exists idx_app_telemetry_version on public.app_telemetry (app_version, build_number);

alter table public.app_telemetry enable row level security;
-- No direct table policies for anon/authenticated: writes go strictly through report_app_heartbeat RPC

-- 3. Anonymous Error & Crash Logs
create table if not exists public.app_error_logs (
  id uuid primary key default gen_random_uuid(),
  install_id text not null default 'unknown',
  app_version text not null default '0.0.0',
  build_number integer not null default 0,
  platform text not null default 'android',
  error_type text not null default 'Error',
  error_message text not null default '',
  stack_trace text not null default '',
  context text not null default '',
  resolved boolean not null default false,
  created_at timestamptz not null default now()
);

create index if not exists idx_app_error_logs_created on public.app_error_logs (created_at desc);
create index if not exists idx_app_error_logs_resolved on public.app_error_logs (resolved, created_at desc);

alter table public.app_error_logs enable row level security;
-- No direct table policies for anon/authenticated: writes go strictly through report_app_error RPC

-- 4. In-App Developer Announcements (Readable by all apps when active; managed only by admins)
create table if not exists public.app_announcements (
  id uuid primary key default gen_random_uuid(),
  title_id text not null,
  title_en text not null,
  body_id text not null default '',
  body_en text not null default '',
  severity text not null default 'info' check (severity in ('info', 'update', 'warning')),
  action_url text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_app_announcements_active on public.app_announcements (is_active, created_at desc);

alter table public.app_announcements enable row level security;

drop policy if exists "Public can read active announcements" on public.app_announcements;
create policy "Public can read active announcements"
  on public.app_announcements for select
  using (is_active = true);

-- ============================================================================
-- CLIENT-SAFE WRITE RPCs (Anonymous / Authenticated App Clients)
-- ============================================================================

create or replace function public.report_app_heartbeat(
  p_install_id text,
  p_app_version text,
  p_build_number integer,
  p_platform text default 'android',
  p_os_version text default '',
  p_language_code text default 'en',
  p_primary_currency text default 'USD',
  p_is_authenticated boolean default false,
  p_is_demo_mode boolean default false
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  clean_id text := left(trim(coalesce(p_install_id, '')), 64);
begin
  if length(clean_id) < 8 then
    return;
  end if;

  insert into public.app_telemetry (
    install_id,
    user_id,
    app_version,
    build_number,
    platform,
    os_version,
    language_code,
    primary_currency,
    is_authenticated,
    is_demo_mode,
    session_count,
    first_seen_at,
    last_seen_at
  )
  values (
    clean_id,
    auth.uid(),
    left(trim(coalesce(p_app_version, '0.0.0')), 24),
    greatest(0, coalesce(p_build_number, 0)),
    left(lower(trim(coalesce(p_platform, 'android'))), 24),
    left(trim(coalesce(p_os_version, '')), 64),
    left(lower(trim(coalesce(p_language_code, 'en'))), 8),
    left(upper(trim(coalesce(p_primary_currency, 'USD'))), 8),
    coalesce(p_is_authenticated, false),
    coalesce(p_is_demo_mode, false),
    1,
    now(),
    now()
  )
  on conflict (install_id) do update set
    user_id = coalesce(auth.uid(), public.app_telemetry.user_id),
    app_version = excluded.app_version,
    build_number = excluded.build_number,
    platform = excluded.platform,
    os_version = excluded.os_version,
    language_code = excluded.language_code,
    primary_currency = excluded.primary_currency,
    is_authenticated = excluded.is_authenticated,
    is_demo_mode = excluded.is_demo_mode,
    session_count = public.app_telemetry.session_count + 1,
    last_seen_at = now();
end;
$$;

revoke all on function public.report_app_heartbeat(text, text, integer, text, text, text, text, boolean, boolean) from public;
grant execute on function public.report_app_heartbeat(text, text, integer, text, text, text, text, boolean, boolean) to anon, authenticated;

create or replace function public.report_app_error(
  p_install_id text,
  p_app_version text,
  p_build_number integer,
  p_platform text default 'android',
  p_error_type text default 'Error',
  p_error_message text default '',
  p_stack_trace text default '',
  p_context text default ''
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.app_error_logs (
    install_id,
    app_version,
    build_number,
    platform,
    error_type,
    error_message,
    stack_trace,
    context
  )
  values (
    left(trim(coalesce(p_install_id, 'unknown')), 64),
    left(trim(coalesce(p_app_version, '0.0.0')), 24),
    greatest(0, coalesce(p_build_number, 0)),
    left(lower(trim(coalesce(p_platform, 'android'))), 24),
    left(trim(coalesce(p_error_type, 'Error')), 80),
    left(trim(coalesce(p_error_message, '')), 600),
    left(trim(coalesce(p_stack_trace, '')), 2400),
    left(trim(coalesce(p_context, '')), 120)
  );
end;
$$;

revoke all on function public.report_app_error(text, text, integer, text, text, text, text, text) from public;
grant execute on function public.report_app_error(text, text, integer, text, text, text, text, text) to anon, authenticated;

-- ============================================================================
-- ADMIN-ONLY RPCs (Strictly gated by public.is_astralith_admin())
-- Returns ONLY aggregate counts, version telemetry, error logs & announcements.
-- NEVER exposes any user's personal balances, transactions, notes, or debts.
-- ============================================================================

create or replace function public.admin_get_dashboard_summary()
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  result jsonb;
begin
  if not public.is_astralith_admin() then
    raise exception 'Access denied: admin privileges required';
  end if;

  select jsonb_build_object(
    'generated_at', now(),
    'users', jsonb_build_object(
      'total_registered', (select count(*) from auth.users),
      'new_24h', (select count(*) from auth.users where created_at >= now() - interval '24 hours'),
      'new_7d', (select count(*) from auth.users where created_at >= now() - interval '7 days'),
      'new_30d', (select count(*) from auth.users where created_at >= now() - interval '30 days'),
      'synced_profiles', (select count(*) from public.profiles)
    ),
    'activity', jsonb_build_object(
      'total_installs', (select count(*) from public.app_telemetry),
      'dau', (select count(*) from public.app_telemetry where last_seen_at >= now() - interval '24 hours'),
      'wau', (select count(*) from public.app_telemetry where last_seen_at >= now() - interval '7 days'),
      'mau', (select count(*) from public.app_telemetry where last_seen_at >= now() - interval '30 days'),
      'demo_installs', (select count(*) from public.app_telemetry where is_demo_mode = true),
      'total_sessions', coalesce((select sum(session_count) from public.app_telemetry), 0)
    ),
    'vault_aggregates', jsonb_build_object(
      'cards', (select count(*) from public.cards),
      'transactions', (select count(*) from public.transactions),
      'recurring_bills', (select count(*) from public.recurring_bills),
      'savings_goals', (select count(*) from public.savings_goals),
      'debt_records', (select count(*) from public.debt_records)
    ),
    'versions', coalesce((
      select jsonb_agg(row_to_json(v))
      from (
        select app_version, build_number, count(*)::int as installs
        from public.app_telemetry
        group by app_version, build_number
        order by build_number desc, installs desc
        limit 10
      ) v
    ), '[]'::jsonb),
    'languages', coalesce((
      select jsonb_agg(row_to_json(l))
      from (
        select language_code, count(*)::int as installs
        from public.app_telemetry
        group by language_code
        order by installs desc
      ) l
    ), '[]'::jsonb),
    'currencies', coalesce((
      select jsonb_agg(row_to_json(c))
      from (
        select primary_currency, count(*)::int as installs
        from public.app_telemetry
        group by primary_currency
        order by installs desc
      ) c
    ), '[]'::jsonb),
    'daily_active_14d', coalesce((
      select jsonb_agg(row_to_json(d) order by d.day)
      from (
        select
          to_char(gs::date, 'YYYY-MM-DD') as day,
          (
            select count(*)::int
            from public.app_telemetry t
            where t.last_seen_at::date = gs::date
          ) as active_installs,
          (
            select count(*)::int
            from auth.users u
            where u.created_at::date = gs::date
          ) as new_users
        from generate_series(
          (now() - interval '13 days')::date,
          now()::date,
          interval '1 day'
        ) gs
      ) d
    ), '[]'::jsonb),
    'errors', jsonb_build_object(
      'unresolved_count', (select count(*) from public.app_error_logs where resolved = false),
      'total_count', (select count(*) from public.app_error_logs),
      'recent', coalesce((
        select jsonb_agg(row_to_json(e))
        from (
          select id, install_id, app_version, build_number, platform,
                 error_type, error_message, stack_trace, context, resolved, created_at
          from public.app_error_logs
          order by created_at desc
          limit 40
        ) e
      ), '[]'::jsonb)
    ),
    'announcements', coalesce((
      select jsonb_agg(row_to_json(a))
      from (
        select id, title_id, title_en, body_id, body_en, severity, action_url, is_active, created_at, updated_at
        from public.app_announcements
        order by created_at desc
        limit 25
      ) a
    ), '[]'::jsonb),
    'releases', coalesce((
      select jsonb_agg(row_to_json(r))
      from (
        select id, version, build_number, download_url, changelog_id, changelog_en, is_mandatory, published_at
        from public.app_releases
        order by build_number desc
        limit 10
      ) r
    ), '[]'::jsonb)
  ) into result;

  return result;
end;
$$;

revoke all on function public.admin_get_dashboard_summary() from public;
grant execute on function public.admin_get_dashboard_summary() to authenticated;

create or replace function public.admin_toggle_error_resolved(
  p_error_id uuid,
  p_resolved boolean
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_astralith_admin() then
    raise exception 'Access denied: admin privileges required';
  end if;
  update public.app_error_logs
  set resolved = coalesce(p_resolved, true)
  where id = p_error_id;
end;
$$;

revoke all on function public.admin_toggle_error_resolved(uuid, boolean) from public;
grant execute on function public.admin_toggle_error_resolved(uuid, boolean) to authenticated;

create or replace function public.admin_clear_resolved_errors()
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  deleted_count integer;
begin
  if not public.is_astralith_admin() then
    raise exception 'Access denied: admin privileges required';
  end if;
  delete from public.app_error_logs where resolved = true;
  get diagnostics deleted_count = row_count;
  return deleted_count;
end;
$$;

revoke all on function public.admin_clear_resolved_errors() from public;
grant execute on function public.admin_clear_resolved_errors() to authenticated;

create or replace function public.admin_upsert_announcement(
  p_id uuid default null,
  p_title_id text default '',
  p_title_en text default '',
  p_body_id text default '',
  p_body_en text default '',
  p_severity text default 'info',
  p_action_url text default null,
  p_is_active boolean default true
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  out_id uuid;
  clean_sev text := case when p_severity in ('info', 'update', 'warning') then p_severity else 'info' end;
begin
  if not public.is_astralith_admin() then
    raise exception 'Access denied: admin privileges required';
  end if;

  if p_id is not null then
    update public.app_announcements
    set
      title_id = p_title_id,
      title_en = p_title_en,
      body_id = p_body_id,
      body_en = p_body_en,
      severity = clean_sev,
      action_url = nullif(trim(coalesce(p_action_url, '')), ''),
      is_active = coalesce(p_is_active, true),
      updated_at = now()
    where id = p_id
    returning id into out_id;
  end if;

  if out_id is null then
    insert into public.app_announcements (
      title_id, title_en, body_id, body_en, severity, action_url, is_active
    )
    values (
      p_title_id,
      p_title_en,
      p_body_id,
      p_body_en,
      clean_sev,
      nullif(trim(coalesce(p_action_url, '')), ''),
      coalesce(p_is_active, true)
    )
    returning id into out_id;
  end if;

  return out_id;
end;
$$;

revoke all on function public.admin_upsert_announcement(uuid, text, text, text, text, text, text, boolean) from public;
grant execute on function public.admin_upsert_announcement(uuid, text, text, text, text, text, text, boolean) to authenticated;

create or replace function public.admin_delete_announcement(p_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_astralith_admin() then
    raise exception 'Access denied: admin privileges required';
  end if;
  delete from public.app_announcements where id = p_id;
end;
$$;

revoke all on function public.admin_delete_announcement(uuid) from public;
grant execute on function public.admin_delete_announcement(uuid) to authenticated;

create or replace function public.admin_publish_release(
  p_version text,
  p_build_number integer,
  p_download_url text,
  p_changelog_id text default '',
  p_changelog_en text default '',
  p_is_mandatory boolean default false
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  out_id uuid;
begin
  if not public.is_astralith_admin() then
    raise exception 'Access denied: admin privileges required';
  end if;

  insert into public.app_releases (
    version, build_number, download_url, changelog_id, changelog_en, is_mandatory, published_at
  )
  values (
    trim(p_version),
    p_build_number,
    trim(p_download_url),
    coalesce(p_changelog_id, ''),
    coalesce(p_changelog_en, ''),
    coalesce(p_is_mandatory, false),
    now()
  )
  on conflict (version) do update set
    build_number = excluded.build_number,
    download_url = excluded.download_url,
    changelog_id = excluded.changelog_id,
    changelog_en = excluded.changelog_en,
    is_mandatory = excluded.is_mandatory,
    published_at = now()
  returning id into out_id;

  return out_id;
end;
$$;

revoke all on function public.admin_publish_release(text, integer, text, text, text, boolean) from public;
grant execute on function public.admin_publish_release(text, integer, text, text, text, boolean) to authenticated;
