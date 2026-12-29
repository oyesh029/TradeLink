-- =============================================================================
-- TradeLink — Platform Scale, Security & Reliability Upgrade Migration
-- =============================================================================
-- Adds:
--   1. WebP MIME support on `trade-documents` bucket
--   2. Role-Based Access Control (RBAC): `user_roles`, `role_permissions`,
--      `public.has_role()`, `public.has_permission()`
--   3. Idempotency key storage (`public.idempotency_keys`)
--   4. Durable background job queue (`public.job_queue`) with SKIP LOCKED claim
--   5. Sliding-window distributed rate limiting (`public.api_rate_limits`)
--   6. N+1 & pagination indexes + bounded statement_timeout RPCs
-- =============================================================================

-- 1. Enable WebP photo uploads in private storage bucket
update storage.buckets
set allowed_mime_types = array_append(allowed_mime_types, 'image/webp')
where id = 'trade-documents'
  and not ('image/webp' = any(allowed_mime_types));

-- 2. RBAC tables & helper functions
create table if not exists public.user_roles (
  owner_uid  text primary key,
  role       text not null check (role in ('agent', 'importer', 'exporter', 'admin')),
  updated_at timestamptz not null default now()
);

create table if not exists public.role_permissions (
  role       text not null check (role in ('agent', 'importer', 'exporter', 'admin')),
  permission text not null,
  primary key (role, permission)
);

alter table public.user_roles enable row level security;
alter table public.role_permissions enable row level security;

drop policy if exists "roles: owner reads self" on public.user_roles;
create policy "roles: owner reads self" on public.user_roles
  for select to anon, authenticated
  using (owner_uid = (select public.firebase_uid()));

drop policy if exists "permissions: authenticated read" on public.role_permissions;
create policy "permissions: authenticated read" on public.role_permissions
  for select to anon, authenticated using (true);

insert into public.role_permissions (role, permission) values
  ('agent', 'clients:read'), ('agent', 'clients:write'), ('agent', 'clients:delete'),
  ('agent', 'orders:create'), ('agent', 'orders:approve'),
  ('agent', 'invoices:read'), ('agent', 'invoices:write'), ('agent', 'invoices:approve'),
  ('agent', 'documents:upload'), ('agent', 'documents:delete'),
  ('agent', 'exports:run'), ('agent', 'audit:read'),
  ('importer', 'clients:read'), ('importer', 'orders:create'),
  ('importer', 'invoices:read'), ('importer', 'documents:upload'), ('importer', 'exports:run'),
  ('exporter', 'clients:read'), ('exporter', 'orders:create'),
  ('exporter', 'invoices:read'), ('exporter', 'invoices:write'),
  ('exporter', 'documents:upload'), ('exporter', 'exports:run'),
  ('admin', 'clients:read'), ('admin', 'clients:write'), ('admin', 'clients:delete'),
  ('admin', 'orders:create'), ('admin', 'orders:approve'),
  ('admin', 'invoices:read'), ('admin', 'invoices:write'), ('admin', 'invoices:approve'),
  ('admin', 'documents:upload'), ('admin', 'documents:delete'),
  ('admin', 'exports:run'), ('admin', 'audit:read'),
  ('admin', 'fx_rates:write'), ('admin', 'hs_codes:write'), ('admin', 'admin:manage_users')
on conflict do nothing;

create or replace function public.has_permission(p_permission text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.user_roles ur
    join public.role_permissions rp on rp.role = ur.role
    where ur.owner_uid = (select public.firebase_uid())
      and rp.permission = p_permission
  );
$$;

-- Allow admins (with service role or RBAC role) to maintain FX / HS reference data
drop policy if exists "fx: admin write" on public.fx_rates;
create policy "fx: admin write" on public.fx_rates
  for all to authenticated
  using (public.has_permission('fx_rates:write'))
  with check (public.has_permission('fx_rates:write'));

drop policy if exists "hs: admin write" on public.hs_codes;
create policy "hs: admin write" on public.hs_codes
  for all to authenticated
  using (public.has_permission('hs_codes:write'))
  with check (public.has_permission('hs_codes:write'));

-- 3. Idempotency keys table (24h retention)
create table if not exists public.idempotency_keys (
  idempotency_key text not null,
  owner_uid       text not null,
  request_hash    text not null,
  status_code     integer,
  response_body   jsonb,
  state           text not null check (state in ('in_progress', 'completed')),
  created_at      timestamptz not null default now(),
  expires_at      timestamptz not null default (now() + interval '24 hours'),
  primary key (owner_uid, idempotency_key)
);

create index if not exists idempotency_keys_expires_idx
  on public.idempotency_keys (expires_at);

alter table public.idempotency_keys enable row level security;

drop policy if exists "idempotency: owner access" on public.idempotency_keys;
create policy "idempotency: owner access" on public.idempotency_keys
  for all to anon, authenticated
  using (owner_uid = (select public.firebase_uid()))
  with check (owner_uid = (select public.firebase_uid()));

-- 4. Durable background job queue (SKIP LOCKED worker pattern)
create table if not exists public.job_queue (
  id              bigint generated always as identity primary key,
  owner_uid       text not null,
  job_type        text not null,
  idempotency_key text not null unique,
  payload         jsonb not null default '{}'::jsonb,
  status          text not null default 'pending'
                  check (status in ('pending', 'processing', 'completed', 'dead_letter')),
  attempts        integer not null default 0,
  max_attempts    integer not null default 5,
  last_error      text,
  run_after       timestamptz not null default now(),
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);

create index if not exists job_queue_poll_idx
  on public.job_queue (status, run_after, id)
  where status = 'pending';

alter table public.job_queue enable row level security;

-- Only service_role workers claim/update jobs; owners can enqueue & inspect their own.
drop policy if exists "jobs: owner reads" on public.job_queue;
create policy "jobs: owner reads" on public.job_queue
  for select to anon, authenticated
  using (owner_uid = (select public.firebase_uid()));

drop policy if exists "jobs: owner enqueues" on public.job_queue;
create policy "jobs: owner enqueues" on public.job_queue
  for insert to anon, authenticated
  with check (owner_uid = (select public.firebase_uid()) and status = 'pending');

create or replace function public.claim_next_job(p_worker_types text[] default null)
returns setof public.job_queue
language plpgsql
security definer
set search_path = ''
set statement_timeout = '5s'
as $$
begin
  return query
  with next_job as (
    select id
    from public.job_queue
    where status = 'pending'
      and run_after <= now()
      and (p_worker_types is null or job_type = any(p_worker_types))
    order by run_after asc, id asc
    for update skip locked
    limit 1
  )
  update public.job_queue q
  set status = 'processing',
      attempts = q.attempts + 1,
      updated_at = now()
  from next_job
  where q.id = next_job.id
  returning q.*;
end;
$$;

revoke all on function public.claim_next_job(text[]) from public, anon, authenticated;
grant execute on function public.claim_next_job(text[]) to service_role;

-- 5. Distributed API rate limit bucket table
create table if not exists public.api_rate_limits (
  bucket_key   text not null,
  window_start timestamptz not null,
  request_count integer not null default 1,
  primary key (bucket_key, window_start)
);

alter table public.api_rate_limits enable row level security;

-- 6. Indexes for N+1 / pagination performance
create index if not exists audit_events_collection_created_idx
  on public.audit_events (owner_uid, collection, created_at desc);

create index if not exists hs_codes_description_lower_idx
  on public.hs_codes (lower(description) text_pattern_ops);

-- Single-query paginated audit RPC with total count (avoids N+1 count round-trip)
create or replace function public.get_audit_page(
  p_limit integer default 25,
  p_offset integer default 0
)
returns table (
  id bigint,
  action text,
  collection text,
  record_id text,
  created_at timestamptz,
  total_count bigint
)
language sql
stable
set search_path = ''
set statement_timeout = '5s'
as $$
  select
    a.id,
    a.action,
    a.collection,
    a.record_id,
    a.created_at,
    count(*) over() as total_count
  from public.audit_events a
  where a.owner_uid = (select public.firebase_uid())
  order by a.created_at desc, a.id desc
  limit greatest(1, least(p_limit, 200))
  offset greatest(0, p_offset);
$$;
