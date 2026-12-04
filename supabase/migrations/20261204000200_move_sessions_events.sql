-- =============================================================================
-- TickLO – move a festival session out as its own event, and move a single
-- event into a festival as a session (D-128)
--
-- Both moves are only allowed before anything was booked for what moves: no
-- order (other than expired holds), no printed ticket, no team registration
-- and no check-in. Then nothing a buyer paid for changes.
--
-- * move_session_to_event: a festival session becomes a new draft event of the
--   same society. A workshop / talk / night becomes a "single" event: its own
--   ticket types become the event's tickets, its ticket form becomes the
--   event's form. A competition becomes a "competition" event and the session
--   itself moves (with its registration form, managers and entry fee).
-- * move_event_to_festival: a single (or competition) event becomes a session
--   of a festival of the same society. A single event becomes one session with
--   its tickets as session tickets; an event that already has sessions moves
--   them all. The old event is deleted.
--
-- Ticket types cannot change event (ticket_types_guard), so they are copied and
-- the old ones deleted. Expired holds that point at them are deleted first.
-- =============================================================================

-- Ticket types that open a session (own tickets, multi-session tickets, passes, competition entry)
create or replace function public.session_ticket_type_ids(p_session_id uuid)
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select tt.id
  from public.ticket_types tt
  join public.event_sessions s on s.id = p_session_id and s.event_id = tt.event_id
  where tt.registration_session_id = s.id
     or exists (select 1 from public.ticket_type_sessions x where x.ticket_type_id = tt.id and x.session_id = s.id)
     or (tt.all_sessions and s.pass_access and tt.registration_session_id is null);
$$;
revoke all on function public.session_ticket_type_ids(uuid) from public, anon, authenticated;

-- Has anything been booked for these ticket types? (expired holds do not count)
create or replace function public.ticket_types_booked(p_type_ids uuid[])
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.order_items oi join public.orders o on o.id = oi.order_id
    where oi.ticket_type_id = any (p_type_ids) and o.status <> 'expired'
  ) or exists (
    select 1 from public.tickets t where t.ticket_type_id = any (p_type_ids)
  );
$$;
revoke all on function public.ticket_types_booked(uuid[]) from public, anon, authenticated;

-- Copy a ticket type to another event; returns the new id
create or replace function public.copy_ticket_type(p_type_id uuid, p_event_id uuid, p_all_sessions boolean)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid;
begin
  insert into public.ticket_types (
    event_id, name, description, price_paisa, quantity, sale_starts_at, sale_ends_at, requires_student_card,
    sort_order, all_sessions, early_price_paisa, early_until
  )
  select p_event_id, t.name, t.description, t.price_paisa, t.quantity, t.sale_starts_at, t.sale_ends_at, t.requires_student_card,
    t.sort_order, p_all_sessions, t.early_price_paisa, t.early_until
  from public.ticket_types t where t.id = p_type_id
  returning id into v_id;
  -- waitlist entries follow the ticket
  update public.waitlist_entries set ticket_type_id = v_id, event_id = p_event_id where ticket_type_id = p_type_id;
  return v_id;
end;
$$;
revoke all on function public.copy_ticket_type(uuid, uuid, boolean) from public, anon, authenticated;

-- A free event link for a society (base from the app, made unique here)
create or replace function public.free_event_slug(p_org_id uuid, p_base text)
returns text
language plpgsql
stable
set search_path = ''
as $$
declare
  v_base text := left(coalesce(nullif(btrim(regexp_replace(lower(coalesce(p_base, '')), '[^a-z0-9]+', '-', 'g'), '-'), ''), 'event'), 70);
  v_slug text;
  n int := 1;
begin
  if char_length(v_base) < 2 then
    v_base := v_base || '-event';
  end if;
  v_slug := v_base;
  while exists (select 1 from public.events e where e.org_id = p_org_id and e.slug = v_slug) loop
    n := n + 1;
    v_slug := v_base || '-' || n;
  end loop;
  return v_slug;
end;
$$;
revoke all on function public.free_event_slug(uuid, text) from public, anon, authenticated;

-- A free session link inside an event
create or replace function public.free_session_slug(p_event_id uuid, p_slug text, p_except uuid)
returns text
language plpgsql
stable
set search_path = ''
as $$
declare
  v_base text := left(coalesce(nullif(p_slug, ''), 'session'), 55);
  v_slug text := coalesce(nullif(p_slug, ''), 'session');
  n int := 1;
begin
  while exists (select 1 from public.event_sessions s where s.event_id = p_event_id and s.slug = v_slug and s.id <> p_except) loop
    n := n + 1;
    v_slug := v_base || '-' || n;
  end loop;
  return v_slug;
end;
$$;
revoke all on function public.free_session_slug(uuid, text, uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Festival session → its own event
-- ---------------------------------------------------------------------------
create or replace function public.move_session_to_event(p_session_id uuid, p_slug text default null)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_session public.event_sessions;
  v_festival public.events;
  v_event_id uuid;
  v_slug text;
  v_name text;
  v_competition boolean;
  v_types uuid[];
  v_own uuid[];
  v_qty int;
  v_new_type uuid;
  v_row record;
begin
  select * into v_session from public.event_sessions where id = p_session_id for update;
  if not found then
    raise exception using message = 'TL:NOT_FOUND', detail = 'Session not found.';
  end if;
  select * into v_festival from public.events where id = v_session.event_id for update;
  if not public.is_org_staff(v_festival.org_id) then
    raise exception using message = 'TL:FORBIDDEN', detail = 'Only organizers of this society can change the schedule.';
  end if;
  if v_festival.status = 'cancelled' then
    raise exception using message = 'TL:EVENT_CANCELLED', detail = 'This event has been cancelled.';
  end if;
  if v_festival.format <> 'festival' then
    raise exception using message = 'TL:INVALID_STATE', detail = 'Only sessions of a festival can become their own event.';
  end if;

  v_competition := v_session.kind = 'competition';
  select coalesce(array_agg(x), '{}') into v_types from public.session_ticket_type_ids(p_session_id) x;
  if public.ticket_types_booked(v_types)
     or exists (select 1 from public.session_checkins c where c.session_id = p_session_id)
     or exists (select 1 from public.team_registrations r where r.session_id = p_session_id and r.status in ('pending', 'approved')) then
    raise exception using message = 'TL:INVALID_STATE',
      detail = 'Tickets, passes or team registrations for this session already exist, so it has to stay in the festival.';
  end if;

  -- The session's own tickets (open only this session) go with it
  select coalesce(array_agg(tt.id order by tt.sort_order, tt.created_at), '{}') into v_own
  from public.ticket_types tt
  where tt.event_id = v_festival.id
    and (tt.registration_session_id = p_session_id
      or (not tt.all_sessions and tt.registration_session_id is null
        and exists (select 1 from public.ticket_type_sessions x where x.ticket_type_id = tt.id and x.session_id = p_session_id)
        and not exists (select 1 from public.ticket_type_sessions x where x.ticket_type_id = tt.id and x.session_id <> p_session_id)));

  -- Expired holds that point at what moves
  delete from public.orders o
  where o.status = 'expired'
    and exists (select 1 from public.order_items oi where oi.order_id = o.id and oi.ticket_type_id = any (v_own));

  v_name := v_session.name;
  if char_length(v_name) < 3 then
    v_name := left(v_festival.name || ': ' || v_name, 150);
  end if;
  select coalesce(sum(quantity), 0) into v_qty from public.ticket_types where id = any (v_own);
  v_slug := public.free_event_slug(v_festival.org_id, coalesce(nullif(p_slug, ''), v_session.slug));

  insert into public.events (
    org_id, slug, name, description, poster_url, venue, starts_at, ends_at, capacity, visibility,
    max_tickets_per_order, status, format, attendee_names, attendee_university, ticket_form, created_by
  )
  values (
    v_festival.org_id, v_slug, v_name, coalesce(v_session.description, v_festival.description),
    coalesce(v_session.poster_url, v_festival.poster_url), coalesce(v_session.venue, v_festival.venue),
    v_session.starts_at, v_session.ends_at,
    least(100000, greatest(coalesce(v_session.capacity, 0), v_qty, 1)),
    v_festival.visibility,
    case when v_competition then v_festival.max_tickets_per_order else least(v_festival.max_tickets_per_order, 10) end,
    'draft', case when v_competition then 'competition' else 'single' end,
    case when v_competition then 'off' else v_session.attendee_names end,
    case when v_competition then 'off' else v_session.attendee_university end,
    case when v_competition or jsonb_typeof(v_session.form -> 'member') <> 'array' then '[]'::jsonb else v_session.form -> 'member' end,
    auth.uid()
  )
  returning id into v_event_id;

  insert into public.event_payment_accounts (event_id, payment_account_id)
  select v_event_id, a.payment_account_id from public.event_payment_accounts a where a.event_id = v_festival.id;

  if v_competition then
    -- The competition itself moves: registrations history, managers, form, results
    update public.event_sessions set event_id = v_event_id, sort_order = 1 where id = p_session_id;
    update public.team_registrations set event_id = v_event_id where session_id = p_session_id;
    update public.waitlist_entries set event_id = v_event_id where session_id = p_session_id;
    for v_row in select id from public.ticket_types where id = any (v_own) loop
      v_new_type := public.copy_ticket_type(v_row.id, v_event_id, false);
      delete from public.ticket_types where id = v_row.id;
      update public.ticket_types set registration_session_id = p_session_id where id = v_new_type;
      insert into public.ticket_type_sessions (ticket_type_id, session_id) values (v_new_type, p_session_id) on conflict do nothing;
    end loop;
  else
    for v_row in select id from public.ticket_types where id = any (v_own) loop
      perform public.copy_ticket_type(v_row.id, v_event_id, true);
      delete from public.ticket_types where id = v_row.id;
    end loop;
    delete from public.event_sessions where id = p_session_id;
  end if;

  perform public.audit('session.move_out', 'event', v_festival.id::text,
    jsonb_build_object('session_id', p_session_id, 'name', v_session.name, 'new_event_id', v_event_id, 'new_event_slug', v_slug));
  perform public.audit('event.create_from_session', 'event', v_event_id::text,
    jsonb_build_object('from_event_id', v_festival.id, 'session', v_session.name));
  return v_slug;
end;
$$;
revoke all on function public.move_session_to_event(uuid, text) from public, anon;
grant execute on function public.move_session_to_event(uuid, text) to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Single (or competition) event → session(s) of a festival
-- ---------------------------------------------------------------------------
create or replace function public.move_event_to_festival(p_event_id uuid, p_festival_id uuid, p_kind text default 'other')
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_event public.events;
  v_festival public.events;
  v_kind text := coalesce(nullif(p_kind, ''), 'other');
  v_sort int;
  v_session_id uuid;
  v_first uuid;
  v_pass_sessions uuid[];
  v_new_type uuid;
  v_has_sessions boolean;
  v_row record;
begin
  if p_event_id = p_festival_id then
    raise exception using message = 'TL:INVALID_STATE', detail = 'Choose another festival.';
  end if;
  -- lock both in a fixed order
  perform 1 from public.events where id in (p_event_id, p_festival_id) order by id for update;
  select * into v_event from public.events where id = p_event_id;
  select * into v_festival from public.events where id = p_festival_id;
  if v_event.id is null or v_festival.id is null then
    raise exception using message = 'TL:NOT_FOUND', detail = 'Event not found.';
  end if;
  if v_event.org_id <> v_festival.org_id or not public.is_org_staff(v_event.org_id) then
    raise exception using message = 'TL:FORBIDDEN', detail = 'Only organizers of this society can move its events.';
  end if;
  if v_event.status = 'cancelled' or v_festival.status = 'cancelled' then
    raise exception using message = 'TL:EVENT_CANCELLED', detail = 'A cancelled event cannot be moved.';
  end if;
  if v_event.format = 'festival' then
    raise exception using message = 'TL:INVALID_STATE', detail = 'A festival cannot become a session of another festival.';
  end if;
  if v_festival.format <> 'festival' then
    raise exception using message = 'TL:INVALID_STATE', detail = 'Choose a festival to move this event into.';
  end if;
  if v_kind not in ('workshop', 'concert', 'talk', 'other') then
    raise exception using message = 'TL:INVALID_ITEMS', detail = 'Choose what kind of session this becomes.';
  end if;

  if exists (select 1 from public.orders o where o.event_id = p_event_id and o.status <> 'expired')
     or exists (select 1 from public.tickets t where t.event_id = p_event_id)
     or exists (select 1 from public.print_batches b where b.event_id = p_event_id)
     or exists (select 1 from public.team_registrations r where r.event_id = p_event_id and r.status in ('pending', 'approved')) then
    raise exception using message = 'TL:INVALID_STATE',
      detail = 'This event already has bookings, printed tickets or team registrations, so it cannot move into a festival.';
  end if;

  v_has_sessions := exists (select 1 from public.event_sessions s where s.event_id = p_event_id);
  if (not v_has_sessions and (v_event.starts_at < v_festival.starts_at or v_event.ends_at > v_festival.ends_at))
     or exists (
       select 1 from public.event_sessions s
       where s.event_id = p_event_id and (s.starts_at < v_festival.starts_at or s.ends_at > v_festival.ends_at)
     ) then
    raise exception using message = 'TL:INVALID_ITEMS',
      detail = 'This event is outside the festival''s dates. Change the festival start/end (or this event''s time) first.';
  end if;
  if v_has_sessions then
    select coalesce(array_agg(s.id), '{}') into v_pass_sessions
    from public.event_sessions s where s.event_id = p_event_id and s.kind <> 'competition' and s.pass_access;
    if exists (
      select 1 from public.ticket_types tt
      where tt.event_id = p_event_id and tt.all_sessions and tt.registration_session_id is null
    ) and cardinality(v_pass_sessions) = 0 then
      raise exception using message = 'TL:INVALID_STATE',
        detail = 'This event has a main entry ticket that opens no session. Delete it on the tickets tab first.';
    end if;
  end if;

  delete from public.orders o where o.event_id = p_event_id and o.status = 'expired';
  select coalesce(max(sort_order), 0) into v_sort from public.event_sessions where event_id = p_festival_id;

  if not v_has_sessions then
    insert into public.event_sessions (
      event_id, name, kind, description, venue, starts_at, ends_at, capacity, pass_access, sort_order,
      created_by, poster_url, listed, form, attendee_names, attendee_university
    )
    values (
      p_festival_id, left(v_event.name, 120), v_kind, left(v_event.description, 2000),
      nullif(v_event.venue, v_festival.venue), v_event.starts_at, v_event.ends_at, v_event.capacity,
      not exists (select 1 from public.ticket_types tt where tt.event_id = p_event_id),
      v_sort + 1, auth.uid(), v_event.poster_url, v_kind in ('workshop', 'concert'),
      jsonb_build_object('member', v_event.ticket_form, 'team', '[]'::jsonb),
      v_event.attendee_names, v_event.attendee_university
    )
    returning id into v_session_id;
    v_first := v_session_id;
    for v_row in select id from public.ticket_types where event_id = p_event_id order by sort_order, created_at loop
      v_new_type := public.copy_ticket_type(v_row.id, p_festival_id, false);
      insert into public.ticket_type_sessions (ticket_type_id, session_id) values (v_new_type, v_session_id);
      delete from public.ticket_types where id = v_row.id;
    end loop;
  else
    -- every session moves; their links stay unique inside the festival
    for v_row in select id, slug from public.event_sessions where event_id = p_event_id order by sort_order, starts_at loop
      v_sort := v_sort + 1;
      update public.event_sessions
      set event_id = p_festival_id, sort_order = v_sort, slug = public.free_session_slug(p_festival_id, v_row.slug, v_row.id)
      where id = v_row.id;
      v_first := coalesce(v_first, v_row.id);
    end loop;
    update public.team_registrations set event_id = p_festival_id where event_id = p_event_id;
    update public.waitlist_entries set event_id = p_festival_id where event_id = p_event_id and session_id is not null;
    for v_row in select * from public.ticket_types where event_id = p_event_id order by sort_order, created_at loop
      v_new_type := public.copy_ticket_type(v_row.id, p_festival_id, false);
      insert into public.ticket_type_sessions (ticket_type_id, session_id)
      select v_new_type, x.session_id from public.ticket_type_sessions x where x.ticket_type_id = v_row.id;
      if v_row.all_sessions and v_row.registration_session_id is null then
        -- the old event's main ticket opens the sessions it used to open, not the whole festival
        insert into public.ticket_type_sessions (ticket_type_id, session_id)
        select v_new_type, x from unnest(v_pass_sessions) x
        on conflict do nothing;
      end if;
      delete from public.ticket_types where id = v_row.id;
      if v_row.registration_session_id is not null then
        update public.ticket_types set registration_session_id = v_row.registration_session_id where id = v_new_type;
      end if;
    end loop;
  end if;

  perform public.audit('event.move_into_festival', 'event', p_festival_id::text,
    jsonb_build_object('from_event_id', p_event_id, 'name', v_event.name, 'slug', v_event.slug, 'session_id', v_first));
  delete from public.events where id = p_event_id;
  return v_first;
end;
$$;
revoke all on function public.move_event_to_festival(uuid, uuid, text) from public, anon;
grant execute on function public.move_event_to_festival(uuid, uuid, text) to authenticated, service_role;
