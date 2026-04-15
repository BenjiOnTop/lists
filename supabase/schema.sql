-- =====================================================================
-- Product Tracker — Supabase schema
-- Run this in the Supabase SQL editor once, when setting up the project.
-- =====================================================================

-- Enable uuid generation if not already on (Supabase usually has this).
create extension if not exists "pgcrypto";

-- ---------------------------------------------------------------------
-- records: the single table that backs all 4 lists.
-- The `list` column tells us which dashboard card it shows up under.
-- ---------------------------------------------------------------------
create table if not exists public.records (
  id            uuid primary key default gen_random_uuid(),
  owner_id      uuid references auth.users(id) on delete cascade,
  list          text not null check (list in (
                  'fizzy',        -- Fizzy cola
                  'leafs',        -- Leafs
                  'horses',       -- Horses
                  'blocks',       -- Blocks
                  'party'         -- Party twist
                )),
  -- NOTE: if you already ran an older version of this schema, run:
  --   alter table public.records drop constraint records_list_check;
  --   alter table public.records add  constraint records_list_check
  --     check (list in ('fizzy','leafs','horses','blocks','party'));
  person_name   text not null,
  product_name  text not null,
  quantity      numeric not null default 1,
  amount_owed   numeric not null default 0,
  date_given    date   not null default (now() at time zone 'utc')::date,
  notes         text,
  status        text not null default 'open' check (status in ('open','paid','resolved')),
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

create index if not exists records_owner_idx       on public.records (owner_id);
create index if not exists records_list_idx        on public.records (list);
create index if not exists records_status_idx      on public.records (status);
create index if not exists records_person_idx      on public.records (lower(person_name));
create index if not exists records_product_idx     on public.records (lower(product_name));

-- Keep updated_at fresh automatically.
create or replace function public.set_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists records_set_updated_at on public.records;
create trigger records_set_updated_at
  before update on public.records
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------
-- Row level security: every row belongs to exactly one user.
-- The frontend uses the anon key + the user's JWT (after login), so
-- these policies are what actually protect the data.
-- The Telegram bot (serverless function) uses the SERVICE ROLE key,
-- which bypasses RLS — it writes on behalf of TELEGRAM_OWNER_USER_ID.
-- ---------------------------------------------------------------------
alter table public.records enable row level security;

drop policy if exists "records_select_own" on public.records;
create policy "records_select_own"
  on public.records for select
  using (auth.uid() = owner_id);

drop policy if exists "records_insert_own" on public.records;
create policy "records_insert_own"
  on public.records for insert
  with check (auth.uid() = owner_id);

drop policy if exists "records_update_own" on public.records;
create policy "records_update_own"
  on public.records for update
  using (auth.uid() = owner_id)
  with check (auth.uid() = owner_id);

drop policy if exists "records_delete_own" on public.records;
create policy "records_delete_own"
  on public.records for delete
  using (auth.uid() = owner_id);
