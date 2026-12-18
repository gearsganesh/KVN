# KVN Weddings & Conventions - Clean Production Package

This package intentionally contains NO Git repository, GitHub Actions, Emergent cron/webhook files, trigger markdown files, or nested duplicate ZIP.

## Deploy
- Vercel: import this folder/ZIP as a static project. `vercel.json` maps `/admin` and `/manager` to `manager.html`.
- Netlify: drag/drop the folder or connect the repo. `netlify.toml` maps `/admin` and `/manager` to `manager.html`.
- Supabase: run `supabase_schema.sql` once in the SQL Editor.

## URLs
- Public website: `/`
- Manager: `/admin` or `/manager`

## Data behavior
- Public calendar loads current data on page open and when the page becomes visible.
- Manager uses Supabase Realtime for enquiry, calendar, booking and history changes, and refreshes when the app comes back into view.
- No 60-second polling timers.
- Enquiries are leads only. Confirming one in the manager books its slot(s).
- From v3, audit triggers write every booking, cancellation, move, enquiry status change, muhurtham change and team change to `activity_log` (see below).

## Important
`config.js` contains a browser-safe Supabase publishable key only. Never put a Supabase service-role key in browser code.

## Images (v2 rework)
- Original photos stay in `assets/*.webp` as full-resolution masters (not loaded by the site).
- The site loads optimised responsive copies from `assets/img/` (`<name>-640/1280/2048.webp`) via `srcset`, so phones download ~40–120 KB per photo instead of 2–6 MB.
- To add a photo: drop the original into `assets/`, then generate the three sizes, e.g.
  `for w in 640 1280 2048; do convert assets/NAME.webp -resize "${w}x${w}>" -strip -quality 80 -define webp:method=6 assets/img/NAME-$w.webp; done`

## Animated background
- `assets/js/kvn-bg.js` (shared by the website and the manager app) replaces three.js + Vanta birds: CSS aurora glows + one canvas with a flock of gold & wine birds (flapping, flocking, shy of the pointer), golden light motes and falling petals. Any element with class `kvn-birds` (the hero and the quote band) gets its own glowing gold flock over the photo. No dependencies; pauses in background tabs and when off screen; respects reduced-motion. The manager loads it with `data-calm` (no birds, fewer motes).

## Manager v3: history log, cancellation reasons, roles and OTP logins
The manager app works on the old database, but shows a banner until this one-time update is run.

1. **Run the migration.** Supabase → SQL Editor → paste `KVN_V3_ADMIN_MIGRATION.sql` → Run. It is safe to run again. It
   - adds roles `owner`, `admin`, `manager`, `staff` (existing admins become **owners** if there is no owner yet),
   - adds the append-only `activity_log` with who / what / when / why for every change,
   - adds booking references (`KVN-0001`…), advance and total amounts to bookings, and a reason for declined/cancelled enquiries,
   - adds `save_date`, `move_booking`, `set_enquiry_status`, `my_profile`, `invite_member`, `update_member`, `revoke_invite` and `log_event`, all checked against the caller's role,
   - turns on Realtime for `booking_details` and `activity_log`.
2. **Turn on one-time codes.** Supabase → Authentication → Providers → Email: enabled. Authentication → Email Templates → *Magic Link*: make sure the template shows the code, e.g. `Your KVN Manager code is {{ .Token }}`. Keep "Allow new users to sign up" on: only invited people get access, everyone else is turned away after the code.
3. **Phone codes (optional).** Authentication → Providers → Phone: enable and connect an SMS provider (Twilio, MessageBird, Vonage or TextLocal). Without one, team members sign in with their email code.
4. **Invite the team.** Sign in as an owner → tap your name → *Team & access* → add the person's name, email or mobile and role. They open `/admin`, enter that email or mobile, type the code, and land in the app with their rights.

| Role | Can do |
|---|---|
| Owner | Everything, including adding or removing owners |
| Admin | Bookings, cancellations, muhurtham dates, history, export, team |
| Manager | Add, change, move and cancel bookings; enquiries; history; export |
| Staff | View calendar and bookings; update enquiries (called / follow-up). Cannot book or cancel |

Cancelling a booking or declining/cancelling an enquiry always asks for a reason; it is stored in the history and shown in Bookings → Cancelled.
