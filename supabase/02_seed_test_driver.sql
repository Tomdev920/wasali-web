-- ============================================================
-- وصلي / Wasali - temporary test driver
-- Run AFTER the driver account has signed up on the login page.
-- Safe to re-run.
-- ============================================================

-- 1) make the account a driver
update public.profiles p
   set role = 'driver'
  from auth.users u
 where u.id = p.id
   and lower(u.email) = 'mandoob@wasali.app';

-- 2) give it the test driver code
insert into public.drivers (profile_id, driver_code)
select u.id, 'WSL-DRV-2026'
  from auth.users u
 where lower(u.email) = 'mandoob@wasali.app'
on conflict (profile_id) do update set driver_code = excluded.driver_code;

-- 3) show what landed
select p.id, p.full_name, p.phone, p.role, d.driver_code, d.active, u.email
  from public.profiles p
  join auth.users u on u.id = p.id
  left join public.drivers d on d.profile_id = p.id
 where p.role = 'driver';
