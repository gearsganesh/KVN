-- =====================================================================
-- KVN v4: client requests & feedback for confirmed bookings
-- Run once in Supabase → SQL Editor, AFTER KVN_V3_ADMIN_MIGRATION.sql.
-- Safe to run again.
--
-- Clients open /my-booking on the website, enter their booking reference
-- (KVN-0001…) and the phone number on the booking, and can then:
--   * see their date, slot and event,
--   * ask for valet parking, wheelchair help, food changes, decor, sound,
--     or anything else, with a time and number of people,
--   * leave feedback with a 1–5 star rating,
--   * see the status of each request and the venue's reply.
-- The team handles requests in the manager app. Everything is logged in
-- activity_log. Clients never get direct table access: only the two
-- client_* functions, which check reference + phone every time.
-- =====================================================================

create extension if not exists pgcrypto;

create table if not exists public.booking_requests (
  id           uuid primary key default gen_random_uuid(),
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  booking_ref  text not null,
  event_date   date not null,
  slot         text not null,
  contact_name text,
  category     text not null,
  details      text,
  needed_at    text,            -- free text, e.g. "6:30 pm, at the main gate"
  people       int,
  rating       int,
  status       text not null default 'new',
  response     text,            -- reply shown to the client
  handled_by   uuid,
  constraint booking_requests_category_check check (category in ('valet','accessibility','food','decor','av','other','feedback')),
  constraint booking_requests_status_check   check (status in ('new','acknowledged','done','declined')),
  constraint booking_requests_rating_check   check (rating is null or rating between 1 and 5),
  constraint booking_requests_people_check   check (people is null or people between 0 and 10000)
);
create index if not exists booking_requests_ref_idx  on public.booking_requests(booking_ref);
create index if not exists booking_requests_date_idx on public.booking_requests(event_date);

alter table public.booking_requests enable row level security;
drop policy if exists booking_requests_team_read on public.booking_requests;
create policy booking_requests_team_read on public.booking_requests for select to authenticated using (public.has_perm('view'));
revoke all on public.booking_requests from anon, authenticated;
grant select on public.booking_requests to authenticated;

-- Labels used in log summaries.
create or replace function public.request_label(c text)
returns text language sql immutable as $$
  select case c when 'valet' then 'Valet parking' when 'accessibility' then 'Wheelchair / accessibility'
    when 'food' then 'Food & catering' when 'decor' then 'Decoration' when 'av' then 'Sound, lights & AV'
    when 'feedback' then 'Feedback' else 'Other request' end
$$;

-- Bookings (all slots of the same date) that match the reference and phone.
create or replace function public.client_match(p_ref text, p_phone text)
returns setof public.booking_details language sql security definer set search_path = public stable as $$
  with hit as (
    select * from public.booking_details
     where upper(booking_ref) = upper(trim(coalesce(p_ref, '')))
       and length(public.norm_phone(p_phone)) = 10
       and public.norm_phone(customer_phone) = public.norm_phone(p_phone)
     limit 1)
  select b.* from public.booking_details b, hit
   where b.date = hit.date and public.norm_phone(b.customer_phone) = public.norm_phone(hit.customer_phone)
   order by b.slot desc;   -- morning before evening
$$;
revoke all on function public.client_match(text, text) from public, anon, authenticated;

-- What the client sees. Returns null when reference + phone don't match.
create or replace function public.client_booking(p_ref text, p_phone text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare rows jsonb; refs text[];
begin
  select jsonb_agg(jsonb_build_object(
           'booking_ref', booking_ref, 'date', date, 'slot', slot, 'event_name', event_name,
           'customer_name', split_part(coalesce(customer_name, ''), ' ', 1), 'guest_count', guest_count)),
         array_agg(booking_ref)
    into rows, refs
    from public.client_match(p_ref, p_phone);
  if rows is null then return null; end if;
  return jsonb_build_object(
    'bookings', rows,
    'requests', coalesce((select jsonb_agg(jsonb_build_object(
        'id', r.id, 'created_at', r.created_at, 'booking_ref', r.booking_ref, 'category', r.category,
        'details', r.details, 'needed_at', r.needed_at, 'people', r.people, 'rating', r.rating,
        'status', r.status, 'response', r.response) order by r.created_at desc)
      from public.booking_requests r where r.booking_ref = any(refs)), '[]'::jsonb));
end $$;

create or replace function public.client_add_request(p_ref text, p_phone text, p_category text,
  p_details text default null, p_needed_at text default null, p_people int default null,
  p_rating int default null, p_name text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare b public.booking_details%rowtype; n int; new_id uuid; who text;
begin
  select * into b from public.client_match(p_ref, p_phone) m where upper(m.booking_ref) = upper(trim(p_ref));
  if b.booking_ref is null then raise exception 'Booking not found. Check the reference and phone number.'; end if;
  if p_category is null or p_category not in ('valet','accessibility','food','decor','av','other','feedback') then
    raise exception 'Please choose what the request is about.'; end if;
  if p_category = 'feedback' and p_rating is null and nullif(trim(coalesce(p_details, '')), '') is null then
    raise exception 'Please add a rating or a comment.'; end if;
  if p_category <> 'feedback' and nullif(trim(coalesce(p_details, '')), '') is null and p_people is null then
    raise exception 'Please add a few details.'; end if;
  if length(coalesce(p_details, '')) > 1500 or length(coalesce(p_needed_at, '')) > 120 then
    raise exception 'That message is too long.'; end if;
  select count(*) into n from public.booking_requests where booking_ref = b.booking_ref;
  if n >= 40 then raise exception 'Too many requests for this booking. Please call the venue.'; end if;
  select count(*) into n from public.booking_requests where booking_ref = b.booking_ref and created_at > now() - interval '10 minutes';
  if n >= 6 then raise exception 'Please wait a few minutes before sending more.'; end if;

  who := coalesce(nullif(trim(p_name), ''), b.customer_name, 'Client');
  insert into public.booking_requests(booking_ref, event_date, slot, contact_name, category, details, needed_at, people, rating)
  values (b.booking_ref, b.date, b.slot, left(who, 80), p_category, nullif(trim(p_details), ''), nullif(trim(p_needed_at), ''),
          p_people, case when p_category = 'feedback' then p_rating end)
  returning id into new_id;

  insert into public.activity_log(actor_id, actor_name, category, action, event_date, slot, entity_id, summary, after)
  values (null, 'Client · ' || left(who, 60), 'request',
          case when p_category = 'feedback' then 'feedback_received' else 'request_received' end,
          b.date, b.slot, b.booking_ref,
          case when p_category = 'feedback'
               then 'Feedback from ' || who || coalesce(' (' || p_rating || '★)', '') || coalesce(': ' || left(trim(p_details), 120), '')
               else public.request_label(p_category) || ' request from ' || who || coalesce(': ' || left(trim(p_details), 120), '') end,
          jsonb_build_object('request_id', new_id, 'category', p_category, 'needed_at', p_needed_at, 'people', p_people, 'rating', p_rating));
  return jsonb_build_object('id', new_id);
end $$;

-- Team: acknowledge / mark done / decline, with an optional reply the client sees.
create or replace function public.set_request_status(p_id uuid, p_status text, p_response text default null)
returns void language plpgsql security definer set search_path = public as $$
declare r public.booking_requests%rowtype;
begin
  if not public.has_perm('manage_enquiries') then raise exception 'Not authorized'; end if;
  if p_status not in ('new','acknowledged','done','declined') then raise exception 'Invalid status'; end if;
  if p_status = 'declined' and nullif(trim(coalesce(p_response, '')), '') is null then
    raise exception 'Please tell the client why (this reply is shown to them).'; end if;
  select * into r from public.booking_requests where id = p_id for update;
  if not found then raise exception 'Request not found'; end if;
  update public.booking_requests
     set status = p_status, response = coalesce(nullif(trim(p_response), ''), response),
         handled_by = auth.uid(), updated_at = now()
   where id = p_id;
  perform public.write_log('request', 'request_status',
    public.request_label(r.category) || ' (' || coalesce(r.contact_name, 'client') || '): ' || r.status || ' → ' || p_status,
    r.event_date, r.slot, r.booking_ref, nullif(trim(p_response), ''),
    jsonb_build_object('status', r.status, 'response', r.response),
    jsonb_build_object('status', p_status, 'response', coalesce(nullif(trim(p_response), ''), r.response)));
end $$;

revoke all on function public.client_booking(text, text) from public;
revoke all on function public.client_add_request(text, text, text, text, text, int, int, text) from public;
revoke all on function public.set_request_status(uuid, text, text) from public, anon;
grant execute on function public.client_booking(text, text) to anon, authenticated;
grant execute on function public.client_add_request(text, text, text, text, text, int, int, text) to anon, authenticated;
grant execute on function public.set_request_status(uuid, text, text) to authenticated;

do $$ begin alter publication supabase_realtime add table public.booking_requests; exception when duplicate_object then null; end $$;
