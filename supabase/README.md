# وصلي / Wasali — database (Supabase)

Everything the app needs on the database side lives in this folder, so the schema is never only inside the Supabase dashboard.

## Project

- Project: **wasali** (organisation `masar`, Free plan)
- Project ref: `ujqfrnwrjytbzgaufjmj`
- API URL: `https://ujqfrnwrjytbzgaufjmj.supabase.co`
- Browser key: the **publishable** key (`sb_publishable_...`) from Project Settings → API Keys. That is the only key that belongs in the pages. The `service_role` / secret key never goes into `index.html`, `home.html` or `order.html`.

## Files

| File | What it does |
| --- | --- |
| `01_schema.sql` | Tables `profiles`, `orders`, `drivers`; the `handle_new_user()` trigger that copies the name and phone from sign-up into `profiles`; `is_driver()`; row level security and every policy. Run once. |
| `02_seed_test_driver.sql` | Turns the temporary test driver account into a driver and gives it the code. Run after that account has signed up. Safe to re-run. |

## How to apply

1. Open the project → **SQL Editor** → **New query**.
2. Paste `01_schema.sql`, press **Run**. "Success. No rows returned" is the expected result.
3. Sign up the driver account on the login page (email + password).
4. Paste `02_seed_test_driver.sql`, press **Run**, and check the row it prints.

## Auth settings the pages depend on

- **Confirm email: OFF** (Authentication → Sign In / Providers → User Signups). With it off, any email works immediately, with no confirmation link. That is deliberate for testing.
- Email + password only. No Google, no other provider, no SMS OTP.
- Phone numbers are stored in `profiles.phone`; they are not verified. Signing in with a phone number uses a local address of the form `<digits>@phone.wasali.app`, because Supabase Auth needs an email or a phone-with-OTP identifier and we are not sending SMS.

## Tables at a glance

- `profiles` — one row per auth user: `full_name`, `phone`, `role` (`customer` | `driver`), `created_at`.
- `orders` — `customer_id`, `pickup_address`, `dropoff_address`, `item_description`, `notes`, `payment_method`, `status`, `driver_id`, `created_at`.
- `drivers` — `profile_id`, `driver_code`, `active`. Temporary test data.

RLS: a customer reads and writes their own orders; a driver reads the open pool (`status = 'pending'`) and the orders assigned to them; `profiles` and `drivers` are readable only by their owner.

## Free plan note — one project slot

The Free plan allows **2 active projects per owner**. Both slots are in use:

- `doyouni` — **paused on 2026-12-23** to free the slot for `wasali` (his instruction: «اوقف ديوني مؤقتا»). Its data is safe.
- `masar` — untouched, still running.

So all three cannot run at once. To bring `doyouni` back you have to pause `wasali` first (Project Settings → General → Pause project), or move to a paid plan.
