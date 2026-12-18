-- =====================================================================
-- KVN v3 admin migration
--   * Team roles & permissions (owner / admin / manager / staff)
--   * Team invites for OTP (one-time code) login
--   * Append-only activity log (who did what, when, and why)
--   * Booking records: reference no., amounts, created by
--   * Atomic save_date / move_booking / set_enquiry_status RPCs
--     that require a reason for every cancellation
--
-- Run once in the Supabase SQL Editor AFTER supabase_schema.sql and
-- KVN_BOOKING_WORKFLOW_FIX.sql. Safe to re-run.
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. ROLES & PERMISSIONS
-- ---------------------------------------------------------------------
alter table public.manager_profiles add column if not exists email text;
alter table public.manager_profiles add column if not exists phone text;
alter table public.manager_profiles add column if not exists last_seen_at timestamptz;
alter table public.manager_profiles add column if not exists updated_at timestamptz not null default now();
alter table public.manager_profiles drop constraint if exists manager_profiles_role_check;
alter table public.manager_profiles add constraint manager_profiles_role_check
  check (role in ('owner','admin','manager','staff'));

-- Existing admins become owners (only if no owner exists yet).
update public.manager_profiles set role = 'owner'
 where role = 'admin' and not exists (select 1 from public.manager_profiles where role = 'owner');

update public.manager_profiles p set email = u.email, phone = coalesce(p.phone, u.phone)
  from auth.users u where u.id = p.user_id and p.email is null;

-- What each role may do. Change here to adjust rights for everyone with that role.
create or replace function public.role_permissions(p_role text)
returns text[] language sql immutable as $$
  select case p_role
    when 'owner'   then array['view','edit_bookings','cancel_bookings','manage_enquiries','edit_muhurtham','view_log','export','manage_team']
    when 'admin'   then array['view','edit_bookings','cancel_bookings','manage_enquiries','edit_muhurtham','view_log','export','manage_team']
    when 'manager' then array['view','edit_bookings','cancel_bookings','manage_enquiries','view_log','export']
    when 'staff'   then array['view','manage_enquiries']
    else array[]::text[]
  end;
$$;

create or replace function public.has_perm(p text)
returns boolean language sql security definer set search_path = public stable as $$
  select exists(select 1 from public.manager_profiles
                 where user_id = auth.uid() and active and p = any(public.role_permissions(role)));
$$;

create or replace function public.actor_name()
returns text language sql security definer set search_path = public stable as $$
  select coalesce((select display_name from public.manager_profiles where user_id = auth.uid()),
                  case when auth.uid() is null then 'Website' else 'Unknown user' end);
$$;

-- ---------------------------------------------------------------------
-- 2. ACTIVITY LOG (append-only)
-- ---------------------------------------------------------------------
create table if not exists public.activity_log(
  id          bigint generated always as identity primary key,
  created_at  timestamptz not null default now(),
  actor_id    uuid,
  actor_name  text,
  category    text not null,          -- booking | enquiry | calendar | muhurtham | team | auth
  action      text not null,          -- e.g. booking_created, booking_cancelled
  event_date  date,
  slot        text,
  entity_id   text,
  summary     text not null,
  reason      text,
  before      jsonb,
  after       jsonb
);
create index if not exists activity_log_created_idx on public.activity_log(created_at desc);
create index if not exists activity_log_date_idx on public.activity_log(event_date);
create index if not exists activity_log_cat_idx on public.activity_log(category, action);
alter table public.activity_log enable row level security;
drop policy if exists activity_log_read on public.activity_log;
create policy activity_log_read on public.activity_log for select to authenticated using (public.has_perm('view_log'));
-- No insert/update/delete policies: rows are written only by the functions below and can never be edited.

create or replace function public.write_log(p_category text, p_action text, p_summary text,
  p_event_date date default null, p_slot text default null, p_entity_id text default null,
  p_reason text default null, p_before jsonb default null, p_after jsonb default null)
returns void language plpgsql security definer set search_path = public as $$
begin
  if coalesce(current_setting('kvn.suppress_log', true), '') = 'on' then return; end if;
  insert into public.activity_log(actor_id, actor_name, category, action, event_date, slot, entity_id, summary, reason, before, after)
  values (auth.uid(), public.actor_name(), p_category, p_action, p_event_date, p_slot, p_entity_id, p_summary,
          coalesce(nullif(p_reason, ''), nullif(current_setting('kvn.reason', true), '')), p_before, p_after);
end;
$$;
revoke all on function public.write_log(text,text,text,date,text,text,text,jsonb,jsonb) from public, anon, authenticated;

-- Small events the app reports itself (sign in, exports).
create or replace function public.log_event(p_action text, p_summary text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.has_perm('view') then raise exception 'Not authorized'; end if;
  if p_action not in ('login','logout','export') then raise exception 'Unsupported event'; end if;
  update public.manager_profiles set last_seen_at = now() where user_id = auth.uid();
  perform public.write_log('auth', p_action, left(p_summary, 300));
end;
$$;

-- ---------------------------------------------------------------------
-- 3. BOOKING RECORDS
-- ---------------------------------------------------------------------
create sequence if not exists public.booking_ref_seq;
alter table public.booking_details add column if not exists booking_ref text;
alter table public.booking_details add column if not exists advance_amount numeric(12,2);
alter table public.booking_details add column if not exists total_amount numeric(12,2);
alter table public.booking_details add column if not exists created_at timestamptz not null default now();
alter table public.booking_details add column if not exists created_by uuid;
alter table public.booking_details add column if not exists guest_count integer;
alter table public.booking_details add column if not exists booking_source text;
alter table public.booking_details add column if not exists enquiry_id uuid;
update public.booking_details set booking_ref = 'KVN-' || lpad(nextval('public.booking_ref_seq')::text, 4, '0') where booking_ref is null;

create or replace function public.booking_before_insert()
returns trigger language plpgsql as $$
begin
  if new.booking_ref is null then
    new.booking_ref := 'KVN-' || lpad(nextval('public.booking_ref_seq')::text, 4, '0');
  end if;
  new.created_by := coalesce(new.created_by, auth.uid());
  return new;
end;
$$;
drop trigger if exists booking_details_before_insert on public.booking_details;
create trigger booking_details_before_insert before insert on public.booking_details
  for each row execute function public.booking_before_insert();

create or replace function public.booking_audit()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  label text;
  o jsonb; n jsonb; changed text[];
begin
  if tg_op = 'INSERT' then
    label := coalesce(new.event_name, new.customer_name, 'Booking');
    perform public.write_log('booking', 'booking_created',
      format('%s booked: %s%s', initcap(new.slot), label, coalesce(' (' || new.customer_name || ')', '')),
      new.date, new.slot, new.booking_ref, null, null, to_jsonb(new));
    return new;
  elsif tg_op = 'UPDATE' then
    o := to_jsonb(old) - 'updated_at' - 'updated_by';
    n := to_jsonb(new) - 'updated_at' - 'updated_by';
    if o = n then return new; end if;
    select array_agg(k order by k) into changed from jsonb_object_keys(n) k where o->k is distinct from n->k;
    perform public.write_log('booking', 'booking_updated',
      format('%s booking updated: %s', initcap(new.slot), array_to_string(changed, ', ')),
      new.date, new.slot, new.booking_ref, null, to_jsonb(old), to_jsonb(new));
    return new;
  else
    label := coalesce(old.event_name, old.customer_name, 'Booking');
    perform public.write_log('booking', 'booking_cancelled',
      format('%s booking cancelled: %s%s', initcap(old.slot), label, coalesce(' (' || old.customer_name || ')', '')),
      old.date, old.slot, old.booking_ref, null, to_jsonb(old), null);
    return old;
  end if;
end;
$$;
drop trigger if exists booking_details_audit on public.booking_details;
create trigger booking_details_audit after insert or update or delete on public.booking_details
  for each row execute function public.booking_audit();

-- ---------------------------------------------------------------------
-- 4. ENQUIRIES: cancelled status, reasons, audit
-- ---------------------------------------------------------------------
alter table public.enquiries add column if not exists status_reason text;
alter table public.enquiries add column if not exists handled_by uuid;
alter table public.enquiries drop constraint if exists enquiries_status_check;
alter table public.enquiries add constraint enquiries_status_check
  check (status in ('new','contacted','advance_paid','confirmed','declined','cancelled'));

create or replace function public.enquiry_audit()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    perform public.write_log('enquiry', 'enquiry_received',
      format('New enquiry from %s: %s, %s', new.name, new.event_type, new.slot),
      new.event_date, new.slot, new.id::text, null, null, to_jsonb(new));
  elsif new.status is distinct from old.status then
    perform public.write_log('enquiry', 'enquiry_status',
      format('%s: %s → %s', new.name, replace(old.status, '_', ' '), replace(new.status, '_', ' ')),
      new.event_date, new.slot, new.id::text, new.status_reason,
      jsonb_build_object('status', old.status), jsonb_build_object('status', new.status));
  end if;
  return new;
end;
$$;
drop trigger if exists enquiries_audit on public.enquiries;
create trigger enquiries_audit after insert or update on public.enquiries
  for each row execute function public.enquiry_audit();

-- Replaces the earlier version: adds 'cancelled', role checks, and keeps the calendar in sync.
create or replace function public.update_enquiry_status(p_enquiry_id uuid, p_status text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  e public.enquiries%rowtype;
  b record;
begin
  if not public.has_perm('manage_enquiries') then raise exception 'Not authorized'; end if;
  if p_status not in ('new','contacted','advance_paid','declined','confirmed','cancelled') then raise exception 'Invalid enquiry status'; end if;
  select * into e from public.enquiries where id = p_enquiry_id for update;
  if not found then raise exception 'Enquiry not found'; end if;
  if (p_status = 'confirmed' or e.status = 'confirmed') and p_status <> e.status and not public.has_perm('edit_bookings') then
    raise exception 'Your role cannot confirm or cancel bookings';
  end if;
  update public.enquiries set handled_by = auth.uid() where id = e.id;
  if p_status = 'confirmed' then return public.confirm_enquiry(p_enquiry_id); end if;

  if e.status = 'confirmed' then
    for b in select date, slot from public.booking_details where enquiry_id = e.id loop
      delete from public.booking_details where date = b.date and slot = b.slot and enquiry_id = e.id;
      if b.slot = 'morning' then
        update public.calendar_dates set morning_status = 'available', updated_at = now(), updated_by = auth.uid() where date = b.date;
      else
        update public.calendar_dates set evening_status = 'available', updated_at = now(), updated_by = auth.uid() where date = b.date;
      end if;
    end loop;
  end if;

  update public.enquiries set status = p_status, updated_at = now() where id = e.id;
  return jsonb_build_object('ok', true, 'enquiry_id', e.id, 'status', p_status);
end;
$$;

-- confirm_enquiry is called by update_enquiry_status; require booking rights for direct calls too.
create or replace function public.confirm_enquiry(p_enquiry_id uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  e public.enquiries%rowtype;
  c public.calendar_dates%rowtype;
  required_slots text[];
  slot_name text;
begin
  if not public.has_perm('edit_bookings') then raise exception 'Not authorized'; end if;
  select * into e from public.enquiries where id = p_enquiry_id for update;
  if not found then raise exception 'Enquiry not found'; end if;
  if e.status in ('declined','cancelled') then raise exception 'A % enquiry cannot be confirmed. Set it back to New first.', e.status; end if;
  required_slots := case e.slot when 'Morning' then array['morning'] when 'Evening' then array['evening'] else array['morning','evening'] end;

  insert into public.calendar_dates(date) values (e.event_date) on conflict (date) do nothing;
  select * into c from public.calendar_dates where date = e.event_date for update;
  foreach slot_name in array required_slots loop
    if ((slot_name = 'morning' and c.morning_status = 'booked') or (slot_name = 'evening' and c.evening_status = 'booked'))
       and not exists (select 1 from public.booking_details where date = e.event_date and slot = slot_name and enquiry_id = e.id) then
      raise exception '% slot is already booked for %', initcap(slot_name), to_char(e.event_date, 'DD Mon YYYY');
    end if;
  end loop;

  update public.calendar_dates set
    morning_status = case when 'morning' = any(required_slots) then 'booked' else morning_status end,
    evening_status = case when 'evening' = any(required_slots) then 'booked' else evening_status end,
    updated_at = now(), updated_by = auth.uid()
  where date = e.event_date;

  foreach slot_name in array required_slots loop
    insert into public.booking_details(date, slot, event_name, customer_name, customer_phone, guest_count, booking_source, manager_notes, enquiry_id, updated_by, updated_at)
    values (e.event_date, slot_name, e.event_type, e.name, e.phone, e.guest_count, 'Website enquiry', e.message, e.id, auth.uid(), now())
    on conflict (date, slot) do update set
      event_name = excluded.event_name, customer_name = excluded.customer_name, customer_phone = excluded.customer_phone,
      guest_count = excluded.guest_count, booking_source = excluded.booking_source, manager_notes = excluded.manager_notes,
      enquiry_id = excluded.enquiry_id, updated_by = auth.uid(), updated_at = now();
  end loop;

  update public.enquiries set status = 'confirmed', updated_at = now() where id = e.id;
  return jsonb_build_object('ok', true, 'enquiry_id', e.id, 'date', e.event_date, 'slot', e.slot);
end;
$$;

-- Status change with a reason (used by the v3 app). Reason is stored on the enquiry and in the log.
create or replace function public.set_enquiry_status(p_enquiry_id uuid, p_status text, p_reason text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if p_status in ('declined','cancelled') and coalesce(trim(p_reason), '') = '' then
    raise exception 'Please give a reason';
  end if;
  perform set_config('kvn.reason', coalesce(p_reason, ''), true);
  update public.enquiries set status_reason = nullif(trim(coalesce(p_reason, '')), '') where id = p_enquiry_id;
  return public.update_enquiry_status(p_enquiry_id, p_status);
end;
$$;

-- ---------------------------------------------------------------------
-- 5. MUHURTHAM AUDIT
-- ---------------------------------------------------------------------
create or replace function public.muhurtham_audit()
returns trigger language plpgsql security definer set search_path = public as $$
declare was boolean; now_is boolean;
begin
  if auth.uid() is null then return new; end if; -- ignore seed/data loads
  now_is := coalesce(new.admin_override, new.is_muhurtham);
  was := case when tg_op = 'INSERT' then false else coalesce(old.admin_override, old.is_muhurtham) end;
  if now_is is distinct from was then
    perform public.write_log('muhurtham', case when now_is then 'muhurtham_added' else 'muhurtham_removed' end,
      case when now_is then 'Marked as muhurtham date' else 'Removed muhurtham mark' end, new.date);
  end if;
  return new;
end;
$$;
drop trigger if exists muhurtham_dates_audit on public.muhurtham_dates;
create trigger muhurtham_dates_audit after insert or update on public.muhurtham_dates
  for each row execute function public.muhurtham_audit();

-- ---------------------------------------------------------------------
-- 6. SAVE A DATE IN ONE TRANSACTION
--   p_data = {
--     morning_status, evening_status, manager_note, muhurtham (bool|null),
--     morning: {event_name, customer_name, customer_phone, guest_count, booking_source,
--               manager_notes, advance_amount, total_amount},
--     evening: {...}, morning_reason, evening_reason }
-- ---------------------------------------------------------------------
create or replace function public.save_date(p_date date, p_data jsonb)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  c public.calendar_dates%rowtype;
  slot_name text; st text; b jsonb; existing public.booking_details%rowtype; reason text;
  mu public.muhurtham_dates%rowtype; want_mu boolean; is_mu boolean;
  new_note text;
begin
  if not public.has_perm('edit_bookings') then raise exception 'Your role cannot change bookings'; end if;
  insert into public.calendar_dates(date) values (p_date) on conflict (date) do nothing;
  select * into c from public.calendar_dates where date = p_date for update;

  foreach slot_name in array array['morning','evening'] loop
    st := coalesce(p_data->>(slot_name || '_status'), 'available');
    if st not in ('available','booked') then raise exception 'Invalid status'; end if;
    select * into existing from public.booking_details where date = p_date and slot = slot_name;
    if st = 'booked' then
      b := coalesce(p_data->slot_name, '{}'::jsonb);
      insert into public.booking_details(date, slot, event_name, customer_name, customer_phone, guest_count, booking_source,
                                         manager_notes, advance_amount, total_amount, updated_by, updated_at)
      values (p_date, slot_name, nullif(trim(b->>'event_name'), ''), nullif(trim(b->>'customer_name'), ''), nullif(trim(b->>'customer_phone'), ''),
              nullif(b->>'guest_count', '')::int, nullif(b->>'booking_source', ''), nullif(trim(b->>'manager_notes'), ''),
              nullif(b->>'advance_amount', '')::numeric, nullif(b->>'total_amount', '')::numeric, auth.uid(), now())
      on conflict (date, slot) do update set
        event_name = excluded.event_name, customer_name = excluded.customer_name, customer_phone = excluded.customer_phone,
        guest_count = excluded.guest_count, booking_source = excluded.booking_source, manager_notes = excluded.manager_notes,
        advance_amount = excluded.advance_amount, total_amount = excluded.total_amount, updated_by = auth.uid(), updated_at = now();
    elsif existing.id is not null then
      if not public.has_perm('cancel_bookings') then raise exception 'Your role cannot cancel bookings'; end if;
      reason := nullif(trim(p_data->>(slot_name || '_reason')), '');
      if reason is null then raise exception 'Please give a reason for cancelling the % booking', slot_name; end if;
      perform set_config('kvn.reason', reason, true);
      delete from public.booking_details where id = existing.id;
      if existing.enquiry_id is not null then
        update public.enquiries set status = 'cancelled', status_reason = reason, updated_at = now()
         where id = existing.enquiry_id and status = 'confirmed';
      end if;
      perform set_config('kvn.reason', '', true);
    end if;
  end loop;

  new_note := nullif(trim(coalesce(p_data->>'manager_note', '')), '');
  update public.calendar_dates set
    morning_status = coalesce(p_data->>'morning_status', 'available'),
    evening_status = coalesce(p_data->>'evening_status', 'available'),
    manager_note = new_note, updated_at = now(), updated_by = auth.uid()
  where date = p_date;
  if new_note is distinct from c.manager_note then
    perform public.write_log('calendar', 'note_updated',
      case when new_note is null then 'Day note removed' else 'Day note: ' || left(new_note, 140) end, p_date);
  end if;

  if p_data ? 'muhurtham' and jsonb_typeof(p_data->'muhurtham') = 'boolean' then
    want_mu := (p_data->>'muhurtham')::boolean;
    select * into mu from public.muhurtham_dates where date = p_date;
    is_mu := case when mu.date is null then false else coalesce(mu.admin_override, mu.is_muhurtham) end;
    if want_mu is distinct from is_mu then
      if not public.has_perm('edit_muhurtham') then raise exception 'Your role cannot change muhurtham dates'; end if;
      insert into public.muhurtham_dates(date, is_muhurtham, source, admin_override, admin_note, updated_by, updated_at)
      values (p_date, want_mu, 'Manager', want_mu, case when want_mu then 'Marked by manager' else 'Removed by manager' end, auth.uid(), now())
      on conflict (date) do update set admin_override = excluded.admin_override, admin_note = excluded.admin_note,
        updated_by = auth.uid(), updated_at = now();
    end if;
  end if;
  return jsonb_build_object('ok', true, 'date', p_date);
end;
$$;

-- Move a booking to another date/slot (reschedule) as one logged action.
create or replace function public.move_booking(p_date date, p_slot text, p_new_date date, p_new_slot text, p_reason text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare b public.booking_details%rowtype; t public.calendar_dates%rowtype;
begin
  if not public.has_perm('edit_bookings') then raise exception 'Your role cannot change bookings'; end if;
  if coalesce(trim(p_reason), '') = '' then raise exception 'Please give a reason for moving the booking'; end if;
  if p_new_slot not in ('morning','evening') then raise exception 'Invalid slot'; end if;
  if p_date = p_new_date and p_slot = p_new_slot then raise exception 'Choose a different date or slot'; end if;
  select * into b from public.booking_details where date = p_date and slot = p_slot for update;
  if not found then raise exception 'Booking not found'; end if;
  insert into public.calendar_dates(date) values (p_new_date) on conflict (date) do nothing;
  select * into t from public.calendar_dates where date = p_new_date for update;
  if (p_new_slot = 'morning' and t.morning_status = 'booked') or (p_new_slot = 'evening' and t.evening_status = 'booked')
     or exists (select 1 from public.booking_details where date = p_new_date and slot = p_new_slot) then
    raise exception 'The % slot on % is already booked', p_new_slot, to_char(p_new_date, 'DD Mon YYYY');
  end if;

  perform set_config('kvn.suppress_log', 'on', true);
  update public.booking_details set date = p_new_date, slot = p_new_slot, updated_by = auth.uid(), updated_at = now() where id = b.id;
  perform set_config('kvn.suppress_log', '', true);
  if p_slot = 'morning' then update public.calendar_dates set morning_status = 'available', updated_at = now(), updated_by = auth.uid() where date = p_date;
  else update public.calendar_dates set evening_status = 'available', updated_at = now(), updated_by = auth.uid() where date = p_date; end if;
  if p_new_slot = 'morning' then update public.calendar_dates set morning_status = 'booked', updated_at = now(), updated_by = auth.uid() where date = p_new_date;
  else update public.calendar_dates set evening_status = 'booked', updated_at = now(), updated_by = auth.uid() where date = p_new_date; end if;
  if b.enquiry_id is not null then
    update public.enquiries set event_date = p_new_date where id = b.enquiry_id;
  end if;

  perform public.write_log('booking', 'booking_moved',
    format('%s moved from %s %s to %s %s', coalesce(b.event_name, b.customer_name, 'Booking'),
           to_char(p_date, 'DD Mon YYYY'), p_slot, to_char(p_new_date, 'DD Mon YYYY'), p_new_slot),
    p_new_date, p_new_slot, b.booking_ref, p_reason, to_jsonb(b),
    jsonb_build_object('date', p_new_date, 'slot', p_new_slot));
  return jsonb_build_object('ok', true);
end;
$$;

-- ---------------------------------------------------------------------
-- 7. TEAM: invites for OTP login + management
-- ---------------------------------------------------------------------
create table if not exists public.manager_invites(
  id           uuid primary key default gen_random_uuid(),
  email        text,
  phone        text,
  display_name text not null,
  role         text not null check (role in ('owner','admin','manager','staff')),
  invited_by   uuid,
  created_at   timestamptz not null default now(),
  claimed_by   uuid,
  claimed_at   timestamptz,
  revoked_at   timestamptz,
  check (email is not null or phone is not null)
);
alter table public.manager_invites enable row level security;
drop policy if exists manager_invites_read on public.manager_invites;
create policy manager_invites_read on public.manager_invites for select to authenticated using (public.has_perm('manage_team'));

create or replace function public.norm_phone(p text)
returns text language sql immutable as $$ select right(regexp_replace(coalesce(p, ''), '\D', '', 'g'), 10) $$;

-- Current user's profile + rights. Claims a pending invite on first sign-in.
create or replace function public.my_profile()
returns jsonb language plpgsql security definer set search_path = public as $$
declare p public.manager_profiles%rowtype; i public.manager_invites%rowtype; u record;
begin
  if auth.uid() is null then return null; end if;
  select * into p from public.manager_profiles where user_id = auth.uid();
  if not found or not p.active then
    select email, phone into u from auth.users where id = auth.uid();
    select * into i from public.manager_invites
     where claimed_at is null and revoked_at is null
       and ((email is not null and lower(email) = lower(u.email))
         or (phone is not null and norm_phone(phone) <> '' and norm_phone(phone) = norm_phone(u.phone)))
     order by created_at desc limit 1;
    if i.id is not null and p.user_id is null then
      insert into public.manager_profiles(user_id, display_name, role, active, email, phone)
      values (auth.uid(), i.display_name, i.role, true, coalesce(u.email, i.email), coalesce(u.phone, i.phone))
      returning * into p;
      update public.manager_invites set claimed_by = auth.uid(), claimed_at = now() where id = i.id;
      perform public.write_log('team', 'member_joined', format('%s joined as %s', i.display_name, i.role));
    end if;
  end if;
  if p.user_id is null then return null; end if;
  return jsonb_build_object('user_id', p.user_id, 'display_name', p.display_name, 'role', p.role, 'active', p.active,
                            'email', p.email, 'phone', p.phone,
                            'permissions', case when p.active then to_jsonb(public.role_permissions(p.role)) else '[]'::jsonb end);
end;
$$;

create or replace function public.invite_member(p_name text, p_email text, p_phone text, p_role text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me public.manager_profiles%rowtype; new_id uuid;
begin
  if not public.has_perm('manage_team') then raise exception 'Not authorized'; end if;
  select * into me from public.manager_profiles where user_id = auth.uid();
  if p_role = 'owner' and me.role <> 'owner' then raise exception 'Only an owner can add another owner'; end if;
  if coalesce(trim(p_name), '') = '' then raise exception 'Name is required'; end if;
  if coalesce(trim(p_email), '') = '' and coalesce(trim(p_phone), '') = '' then raise exception 'Email or phone is required'; end if;
  update public.manager_invites set revoked_at = now()
   where claimed_at is null and revoked_at is null
     and ((nullif(trim(p_email), '') is not null and lower(email) = lower(trim(p_email)))
       or (nullif(trim(p_phone), '') is not null and norm_phone(phone) = norm_phone(p_phone)));
  insert into public.manager_invites(email, phone, display_name, role, invited_by)
  values (nullif(lower(trim(p_email)), ''), nullif(trim(p_phone), ''), trim(p_name), p_role, auth.uid())
  returning id into new_id;
  perform public.write_log('team', 'member_invited', format('Invited %s as %s', trim(p_name), p_role), null, null, new_id::text);
  return jsonb_build_object('ok', true, 'id', new_id);
end;
$$;

create or replace function public.revoke_invite(p_id uuid)
returns void language plpgsql security definer set search_path = public as $$
declare i public.manager_invites%rowtype;
begin
  if not public.has_perm('manage_team') then raise exception 'Not authorized'; end if;
  update public.manager_invites set revoked_at = now() where id = p_id and claimed_at is null returning * into i;
  if i.id is not null then perform public.write_log('team', 'invite_revoked', format('Invite for %s withdrawn', i.display_name)); end if;
end;
$$;

create or replace function public.update_member(p_user_id uuid, p_role text, p_active boolean)
returns void language plpgsql security definer set search_path = public as $$
declare me public.manager_profiles%rowtype; t public.manager_profiles%rowtype;
begin
  if not public.has_perm('manage_team') then raise exception 'Not authorized'; end if;
  select * into me from public.manager_profiles where user_id = auth.uid();
  select * into t from public.manager_profiles where user_id = p_user_id for update;
  if not found then raise exception 'Member not found'; end if;
  if p_user_id = auth.uid() and (p_active is false or p_role is distinct from t.role) then raise exception 'You cannot change your own access'; end if;
  if (t.role = 'owner' or p_role = 'owner') and me.role <> 'owner' then raise exception 'Only an owner can change owners'; end if;
  if t.role = 'owner' and (p_role <> 'owner' or not p_active)
     and (select count(*) from public.manager_profiles where role = 'owner' and active) <= 1 then
    raise exception 'There must always be at least one active owner';
  end if;
  update public.manager_profiles set role = p_role, active = p_active, updated_at = now() where user_id = p_user_id;
  if t.role is distinct from p_role then
    perform public.write_log('team', 'role_changed', format('%s: %s → %s', t.display_name, t.role, p_role));
  end if;
  if t.active is distinct from p_active then
    perform public.write_log('team', case when p_active then 'member_enabled' else 'member_disabled' end,
      format('%s %s', t.display_name, case when p_active then 'access restored' else 'access removed' end));
  end if;
end;
$$;

-- ---------------------------------------------------------------------
-- 8. ROW LEVEL SECURITY by permission
-- ---------------------------------------------------------------------
drop policy if exists manager_calendar_insert on public.calendar_dates;
create policy manager_calendar_insert on public.calendar_dates for insert to authenticated with check (public.has_perm('edit_bookings'));
drop policy if exists manager_calendar_update on public.calendar_dates;
create policy manager_calendar_update on public.calendar_dates for update to authenticated using (public.has_perm('edit_bookings')) with check (public.has_perm('edit_bookings'));
drop policy if exists manager_booking_insert on public.booking_details;
create policy manager_booking_insert on public.booking_details for insert to authenticated with check (public.has_perm('edit_bookings'));
drop policy if exists manager_booking_update on public.booking_details;
create policy manager_booking_update on public.booking_details for update to authenticated using (public.has_perm('edit_bookings')) with check (public.has_perm('edit_bookings'));
drop policy if exists manager_booking_delete on public.booking_details;
create policy manager_booking_delete on public.booking_details for delete to authenticated using (public.has_perm('cancel_bookings'));
drop policy if exists manager_enquiry_update on public.enquiries;
create policy manager_enquiry_update on public.enquiries for update to authenticated using (public.has_perm('manage_enquiries')) with check (public.has_perm('manage_enquiries'));
drop policy if exists manager_muhurtham_update on public.muhurtham_dates;
create policy manager_muhurtham_update on public.muhurtham_dates for update to authenticated using (public.has_perm('edit_muhurtham')) with check (public.has_perm('edit_muhurtham'));
drop policy if exists manager_muhurtham_insert on public.muhurtham_dates;
create policy manager_muhurtham_insert on public.muhurtham_dates for insert to authenticated with check (public.has_perm('edit_muhurtham'));

-- ---------------------------------------------------------------------
-- 9. GRANTS & REALTIME
-- ---------------------------------------------------------------------
revoke all on function public.save_date(date, jsonb) from public, anon;
revoke all on function public.move_booking(date, text, date, text, text) from public, anon;
revoke all on function public.set_enquiry_status(uuid, text, text) from public, anon;
revoke all on function public.update_enquiry_status(uuid, text) from public, anon;
revoke all on function public.confirm_enquiry(uuid) from public, anon;
revoke all on function public.my_profile() from public, anon;
revoke all on function public.invite_member(text, text, text, text) from public, anon;
revoke all on function public.revoke_invite(uuid) from public, anon;
revoke all on function public.update_member(uuid, text, boolean) from public, anon;
revoke all on function public.log_event(text, text) from public, anon;
grant execute on function public.save_date(date, jsonb) to authenticated;
grant execute on function public.move_booking(date, text, date, text, text) to authenticated;
grant execute on function public.set_enquiry_status(uuid, text, text) to authenticated;
grant execute on function public.update_enquiry_status(uuid, text) to authenticated;
grant execute on function public.confirm_enquiry(uuid) to authenticated;
grant execute on function public.my_profile() to authenticated;
grant execute on function public.invite_member(text, text, text, text) to authenticated;
grant execute on function public.revoke_invite(uuid) to authenticated;
grant execute on function public.update_member(uuid, text, boolean) to authenticated;
grant execute on function public.log_event(text, text) to authenticated;
grant select on public.activity_log, public.manager_invites to authenticated;

do $$ begin alter publication supabase_realtime add table public.booking_details; exception when duplicate_object then null; end $$;
do $$ begin alter publication supabase_realtime add table public.activity_log; exception when duplicate_object then null; end $$;
