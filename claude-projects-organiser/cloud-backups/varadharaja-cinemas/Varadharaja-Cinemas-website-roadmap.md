# Varadharaja Cinemas website roadmap

Dec 18, 2026 · @Ganesh

## Summary

Varadharaja can’t beat PVR or TicketNew on booking scale. It can beat them on being **faster, more local and more personal** for people near Chitlapakkam.

Start with three quick wins that need no backend: a schedule for the next several days, a page for each film, and booking links that open the chosen show directly. Bigger items such as booking on our own site and a loyalty programme depend on the cinema’s ticketing system, so we should ask about it now.

## Where the site stands today

The site went live with the December 2026 redesign. It is a static site on Vercel, and today’s showtimes refresh every 30 minutes from the cinema’s TicketNew page.

- **Has:** today’s films grouped across languages, language and time filters, hiding of past shows, a next-show countdown, a timeline per audi, now playing and up next on each screen card, Abinta, reviews, map and directions.
- **Missing:** shows after today, film details (trailer, synopsis, runtime), a booking link for each show, any way to sell food or take enquiries, and an admin panel. All booking happens on TicketNew.

## Phase 1: quick wins (no backend)

Each item takes a few days and works on the current static setup.

1. **Schedule for the next several days.** Extend the showtime updater to fetch 3 to 7 days and add a date strip (Today, Sat, Sun…) above the films. People planning a weekend can’t do that today.
2. **A page for each film**, for example `/movie/dune-part-three`. Each page shows the trailer, synopsis, runtime, genre and cast from the free TMDB API, plus our showtimes. These pages can rank for searches like “Dune showtimes Chitlapakkam”.
3. **Booking links for each show.** If TicketNew’s page gives each show its own link, tapping 8:20 PM can open that show’s seat selection rather than the cinema’s general page.
4. **Installable app.** Let phones add the site to the home screen and view the schedule offline.
5. **Share and remind.** A Share on WhatsApp button for a film and show, and Add to calendar for a chosen showtime.
6. **Tamil and English toggle** across the whole site.
7. **Coming Soon section** with Notify me, and clear labels for what each show runs in (3D, Dolby Atmos, which audi).

## Phase 2: small backend

These need a database and a staff login. The README already plans Supabase for this.

- **Admin panel.** Staff post offers, announcements, special screenings and the Abinta menu and prices without code changes.
- **Abinta pre-order.** Order online and collect at the counter or have it delivered to your seat, with movie-and-meal combos. This brings in money and is something TicketNew can’t offer.
- **Private screenings and events.** Enquiry forms for birthdays, office shows, school trips and fan shows.
- **WhatsApp channel or newsletter** for Friday release alerts and first-day-first-show announcements.
- **Live Google rating and reviews** in place of the hard-coded 4.3, plus a gallery of the halls, seats and lobby.
- **Visitor info:** parking, accessibility, ticket prices by class, and an FAQ (outside food, kids’ tickets).

## Phase 3: depends on the ticketing system

These bring the biggest gains but need a connection to the cinema’s ticketing system. Which system it is, and whether it can connect to a website, decides what is possible.

- **Booking on our own site.** Seat map and payment here, with no TicketNew fee per ticket. Only possible if the ticketing system offers a booking connection.
- **Loyalty and membership.** Points per ticket, a free ticket on your birthday and member prices on weekday shows. This gives people a reason to choose us over a chain.
- **Analytics.** Which films and times visitors look at, to help plan shows and promotions.

## Reliability and monitoring

Showtimes come from reading TicketNew’s page through a third-party service (Jina). If either changes, the schedule silently stops updating.

- Send an alert (email or WhatsApp) when the schedule is more than 2 hours old or the updater fails.
- Show a clear “schedule may be out of date” note on the site when the data is old, instead of stale times.
- If the ticketing system has a data feed (Phase 3), read showtimes from it instead of scraping TicketNew.

## Priorities

Rows run in the suggested order of work. Effort is a rough estimate for one developer.

| Item | Phase | Effort | Impact | Depends on | Status |
| --- | --- | --- | --- | --- | --- |
| Schedule for the next several days | 1 | 2–3 days | High | Updater can read future dates on TicketNew | Not started |
| A page for each film | 1 | 3–4 days | High | TMDB API key (free) | Not started |
| Booking links for each show | 1 | 1–2 days | High | TicketNew page exposing show links | Not started |
| Schedule-out-of-date alert | 1 | 1 day | Medium | None | Not started |
| Share on WhatsApp and Add to calendar | 1 | 1 day | Medium | None | Not started |
| Installable app | 1 | 1–2 days | Medium | None | Not started |
| Tamil and English toggle | 1 | 3–5 days | Medium | Tamil text from the cinema | Not started |
| Coming Soon with Notify me | 1–2 | 2 days | Medium | Signup storage for Notify me | Not started |
| Admin panel | 2 | 1–2 weeks | High | Supabase, staff logins | Not started |
| Abinta pre-order | 2 | 2–3 weeks | High | Payment gateway, kitchen workflow | Not started |
| Private screenings and events enquiries | 2 | 3–4 days | Medium | Who handles enquiries | Not started |
| Booking on our own site | 3 | Weeks to months | Very high | Ticketing system with a booking connection | Not started |
| Loyalty and membership | 3 | 3–4 weeks | High | Booking on our own site or box-office link | Not started |

## Open questions for the cinema

- [ ] Which ticketing system does the box office use, and can it connect to a website for booking?
- [ ] What does TicketNew charge per ticket, and what is our contract with them?
- [ ] Who on staff would update offers, events and the Abinta menu through an admin panel?
- [ ] Can Abinta handle seat delivery during shows, or only counter pickup?
- [ ] Who will translate and check the Tamil text?
- [ ] Ticket prices by class, parking details and the outside food policy, for the visitor info page.
