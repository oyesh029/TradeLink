-- =============================================================================
-- TradeLink — Supabase schema (PostgreSQL + Storage)
-- =============================================================================
-- Identity: Firebase Authentication is configured as a Supabase *third-party
-- auth* provider (Dashboard → Authentication → Sign In / Providers → Third
-- party auth → Firebase, project id `mad-auth-lab-03`). Every request carries
-- the Firebase ID token, so `auth.jwt() ->> 'sub'` is the Firebase UID.
--
-- Responsibilities:
--   audit_events  append-only compliance trail of every change made in the app
--   fx_rates      shared currency reference data (read-only for clients)
--   hs_codes      shared HS tariff catalogue (read-only for clients)
--   storage       private bucket `trade-documents`, one folder per user
-- =============================================================================

-- Firebase UID of the caller, only for tokens issued by our Firebase project.
create or replace function public.firebase_uid()
returns text
language sql
stable
set search_path = ''
as $$
  select case
    when (select auth.jwt()) ->> 'iss' = 'https://securetoken.google.com/mad-auth-lab-03'
      then nullif((select auth.jwt()) ->> 'sub', '')
    else null
  end;
$$;

-- -----------------------------------------------------------------------------
-- Audit trail
-- -----------------------------------------------------------------------------
create table if not exists public.audit_events (
  id          bigint generated always as identity primary key,
  owner_uid   text        not null default public.firebase_uid(),
  action      text        not null check (action in ('create', 'update', 'delete')),
  collection  text        not null check (char_length(collection) between 1 and 60),
  record_id   text        check (char_length(record_id) <= 120),
  payload     jsonb       not null default '{}'::jsonb
                          check (pg_column_size(payload) <= 65536),
  created_at  timestamptz not null default now()
);

create index if not exists audit_events_owner_created_idx
  on public.audit_events (owner_uid, created_at desc);

alter table public.audit_events enable row level security;

-- Firebase tokens may arrive as `anon` (no role claim) or `authenticated`;
-- the UID check is what grants access.
drop policy if exists "audit: owner reads" on public.audit_events;
create policy "audit: owner reads" on public.audit_events
  for select to anon, authenticated
  using (owner_uid = (select public.firebase_uid()));

drop policy if exists "audit: owner appends" on public.audit_events;
create policy "audit: owner appends" on public.audit_events
  for insert to anon, authenticated
  with check (owner_uid = (select public.firebase_uid()));

-- Only used by in-app account deletion. No UPDATE policy: history is append-only.
drop policy if exists "audit: owner erases account" on public.audit_events;
create policy "audit: owner erases account" on public.audit_events
  for delete to anon, authenticated
  using (owner_uid = (select public.firebase_uid()));

-- -----------------------------------------------------------------------------
-- Reference data (maintained by admins with the service role)
-- -----------------------------------------------------------------------------
create table if not exists public.fx_rates (
  code              text primary key check (code ~ '^[A-Z]{3}$'),
  name              text not null,
  rate_to_usd       numeric(14, 6) not null check (rate_to_usd > 0),
  daily_change_pct  numeric(6, 2) not null default 0,
  sparkline         numeric[] not null default '{}',
  updated_at        timestamptz not null default now()
);

create table if not exists public.hs_codes (
  hs_code              text primary key check (hs_code ~ '^[0-9]{4}(\.[0-9]{2,4})?$'),
  description          text not null,
  customs_duty_pct     numeric(5, 2) not null default 0,
  sales_tax_pct        numeric(5, 2) not null default 0,
  additional_duty_pct  numeric(5, 2) not null default 0,
  withholding_tax_pct  numeric(5, 2) not null default 0
);

alter table public.fx_rates enable row level security;
alter table public.hs_codes enable row level security;

drop policy if exists "fx: public read" on public.fx_rates;
create policy "fx: public read" on public.fx_rates for select to anon, authenticated using (true);

drop policy if exists "hs: public read" on public.hs_codes;
create policy "hs: public read" on public.hs_codes for select to anon, authenticated using (true);

insert into public.fx_rates (code, name, rate_to_usd, daily_change_pct, sparkline) values
  ('PKR', 'Pakistani Rupee', 278.45, 0.12, '{277.8,278.0,278.2,278.1,278.3,278.45}'),
  ('AED', 'UAE Dirham', 3.6730, 0.00, '{3.673,3.673,3.673,3.673,3.673,3.673}'),
  ('EUR', 'Euro', 0.9210, -0.34, '{0.925,0.924,0.922,0.923,0.921,0.921}'),
  ('GBP', 'British Pound', 0.7880, 0.08, '{0.785,0.786,0.787,0.786,0.787,0.788}'),
  ('CNY', 'Chinese Yuan', 7.2410, -0.15, '{7.255,7.250,7.248,7.245,7.242,7.241}'),
  ('SAR', 'Saudi Riyal', 3.7500, 0.00, '{3.750,3.750,3.750,3.750,3.750,3.750}')
on conflict (code) do nothing;

insert into public.hs_codes values
  ('9405.42', 'LED lamps and lighting fittings', 11, 18, 2, 5.5),
  ('1006.30', 'Semi-milled or wholly milled rice', 0, 0, 0, 1),
  ('5208.12', 'Woven cotton fabrics, plain weave, unbleached', 11, 18, 2, 5.5),
  ('6109.10', 'T-shirts and vests of cotton, knitted', 20, 18, 4, 5.5),
  ('7208.51', 'Flat-rolled iron or steel, hot-rolled, > 10 mm', 16, 18, 2, 5.5),
  ('8517.13', 'Smartphones', 11, 18, 2, 6),
  ('8471.30', 'Portable computers (laptops)', 0, 18, 0, 5.5),
  ('3004.90', 'Medicaments, packaged for retail sale', 3, 1, 0, 1)
on conflict (hs_code) do nothing;

-- -----------------------------------------------------------------------------
-- Storage: private bucket, files under `<firebase uid>/...`
-- -----------------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'trade-documents', 'trade-documents', false, 10485760,
  array[
    'application/pdf', 'image/png', 'image/jpeg', 'application/msword',
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'application/vnd.ms-excel',
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'application/octet-stream'
  ]
)
on conflict (id) do nothing;

drop policy if exists "docs: owner reads" on storage.objects;
create policy "docs: owner reads" on storage.objects
  for select to anon, authenticated
  using (bucket_id = 'trade-documents' and (storage.foldername(name))[1] = (select public.firebase_uid()));

drop policy if exists "docs: owner uploads" on storage.objects;
create policy "docs: owner uploads" on storage.objects
  for insert to anon, authenticated
  with check (bucket_id = 'trade-documents' and (storage.foldername(name))[1] = (select public.firebase_uid()));

drop policy if exists "docs: owner deletes" on storage.objects;
create policy "docs: owner deletes" on storage.objects
  for delete to anon, authenticated
  using (bucket_id = 'trade-documents' and (storage.foldername(name))[1] = (select public.firebase_uid()));
