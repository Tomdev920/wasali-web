-- ============================================================
-- Wasali (وصلي) — schema, roles, RLS.  Run once in the SQL editor.
-- ============================================================
create extension if not exists pgcrypto;

-- ---------- profiles ----------
create table if not exists public.profiles (
  id          uuid primary key references auth.users(id) on delete cascade,
  full_name   text,
  phone       text,
  role        text not null default 'customer' check (role in ('customer','driver')),
  created_at  timestamptz not null default now()
);

-- ---------- orders ----------
create table if not exists public.orders (
  id                uuid primary key default gen_random_uuid(),
  customer_id       uuid not null references public.profiles(id) on delete cascade,
  pickup_address    text not null,
  dropoff_address   text not null,
  item_description  text,
  notes             text,
  payment_method    text,
  status            text not null default 'pending'
                    check (status in ('pending','accepted','picked_up','on_the_way','delivered','cancelled')),
  driver_id         uuid references public.profiles(id) on delete set null,
  created_at        timestamptz not null default now()
);
create index if not exists orders_customer_idx on public.orders (customer_id, created_at desc);
create index if not exists orders_driver_idx   on public.orders (driver_id, created_at desc);
create index if not exists orders_pending_idx  on public.orders (status) where status = 'pending';

-- ---------- drivers (temporary test driver codes) ----------
create table if not exists public.drivers (
  profile_id   uuid primary key references public.profiles(id) on delete cascade,
  driver_code  text not null unique,
  active       boolean not null default true,
  created_at   timestamptz not null default now()
);

-- ---------- new auth user -> profile row ----------
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  insert into public.profiles (id, full_name, phone, role)
  values (
    new.id,
    nullif(btrim(coalesce(new.raw_user_meta_data->>'full_name','')), ''),
    nullif(btrim(coalesce(new.raw_user_meta_data->>'phone','')), ''),
    case when coalesce(new.raw_user_meta_data->>'role','') = 'driver' then 'driver' else 'customer' end
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------- helper: is the caller a driver? ----------
create or replace function public.is_driver()
returns boolean
language sql
stable
security definer set search_path = public
as $$
  select exists (select 1 from public.drivers d where d.profile_id = auth.uid() and d.active);
$$;

-- ---------- row level security ----------
alter table public.profiles enable row level security;
alter table public.orders   enable row level security;
alter table public.drivers  enable row level security;

-- profiles: read/update your own row only
drop policy if exists profiles_select_own on public.profiles;
create policy profiles_select_own on public.profiles
  for select to authenticated using (id = auth.uid());

drop policy if exists profiles_insert_own on public.profiles;
create policy profiles_insert_own on public.profiles
  for insert to authenticated with check (id = auth.uid());

drop policy if exists profiles_update_own on public.profiles;
create policy profiles_update_own on public.profiles
  for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

-- orders: a customer sees and creates their own; a driver sees the open pool
-- and the orders assigned to them
drop policy if exists orders_insert_own on public.orders;
create policy orders_insert_own on public.orders
  for insert to authenticated with check (customer_id = auth.uid());

drop policy if exists orders_select_own on public.orders;
create policy orders_select_own on public.orders
  for select to authenticated
  using (
    customer_id = auth.uid()
    or driver_id = auth.uid()
    or (public.is_driver() and status = 'pending')
  );

drop policy if exists orders_update_own on public.orders;
create policy orders_update_own on public.orders
  for update to authenticated
  using (customer_id = auth.uid() or driver_id = auth.uid() or (public.is_driver() and status = 'pending'))
  with check (customer_id = auth.uid() or driver_id = auth.uid());

-- drivers: a driver can read only their own driver row (to check their code)
drop policy if exists drivers_select_own on public.drivers;
create policy drivers_select_own on public.drivers
  for select to authenticated using (profile_id = auth.uid());

-- ---------- temporary test driver (password is set through the app, not here) ----------
-- See the report: sign up the driver email on the login page, then run the UPDATE below.
-- update public.profiles set role = 'driver' where id = (select id from auth.users where email = '<driver email>');
-- insert into public.drivers (profile_id, driver_code)
--   select id, 'WSL-DRV-2026' from auth.users where email = '<driver email>';
