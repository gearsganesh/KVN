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
- Manager uses Supabase Realtime for enquiry/calendar changes and has a manual Refresh button.
- No 60-second polling timers.
- Enquiries are leads only. They do not create bookings.
- There are no PostgreSQL triggers in the supplied schema.

## Important
`config.js` contains a browser-safe Supabase publishable key only. Never put a Supabase service-role key in browser code.

## Images (v2 rework)
- Original photos stay in `assets/*.webp` as full-resolution masters (not loaded by the site).
- The site loads optimised responsive copies from `assets/img/` (`<name>-640/1280/2048.webp`) via `srcset`, so phones download ~40–120 KB per photo instead of 2–6 MB.
- To add a photo: drop the original into `assets/`, then generate the three sizes, e.g.
  `for w in 640 1280 2048; do convert assets/NAME.webp -resize "${w}x${w}>" -strip -quality 80 -define webp:method=6 assets/img/NAME-$w.webp; done`

## Animated background
- `assets/js/kvn-bg.js` (shared by the website and the manager app) replaces three.js + Vanta birds: CSS aurora glows + a canvas of golden light motes and falling petals. No dependencies; pauses in background tabs; respects reduced-motion.
