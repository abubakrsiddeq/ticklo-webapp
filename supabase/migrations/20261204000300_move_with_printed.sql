-- =============================================================================
-- TickLO – sessions and events can move with their printed tickets (D-130)
--
-- D-129 refused any move once a ticket existed. Printed tickets have no order,
-- payment or email, and their QR holds only the ticket's id, so the same paper
-- keeps working at the gate after a move. Now:
--
-- * Printed tickets of what moves (and their batches, serials, sale status,
--   sellers and printing cost) move with it.
-- * Session → event: sellers of the moved tickets get a copy in the new event.
--   Cash a seller already handed in for the moved sold tickets is moved too:
--   a minus entry in the festival and the same plus entry in the new event, so
--   both sales reports still add up.
-- * Event → festival: all sellers and cash entries move (merged with the same
--   person's seller in the festival). Refused when printed serial numbers clash
--   with the festival's, since the serial is printed on the paper.
-- * Session → event: if the festival is live and printed tickets move, the new
--   event is live too (draft events cannot be scanned). Gate volunteers of the
--   whole festival or of that session are copied to the new event.
-- * Still refused: online bookings, sold festival passes that include the
--   session, printed tickets that also open other sessions, people already let
--   in, teams. The message now says which of these it is.
-- =============================================================================

-- Point a ticket type's printed tickets and batches at its copy in another event
create or replace function public.move_printed_tickets(p_old_type uuid, p_new_type uuid, p_event_id uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_count int;
begin
  update public.print_batches set ticket_type_id = p_new_type, event_id = p_event_id where ticket_type_id = p_old_type;
  update public.tickets set ticket_type_id = p_new_type, event_id = p_event_id
  where ticket_type_id = p_old_type and source = 'printed';
  get diagnostics v_count = row_count;
  return v_count;
end;
$$;
revoke all on function public.move_printed_tickets(uuid, uuid, uuid) from public, anon, authenticated;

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
  v_reasons text[] := '{}';
  v_n int;
  v_map jsonb := '{}'::jsonb;  -- festival seller id → new event seller id
  v_new_seller uuid;
  v_cash bigint;
  v_move bigint;
  v_printed int := 0;
  v_status public.event_status := 'draft';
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

  -- The session's own tickets (open only this session) go with it
  select coalesce(array_agg(tt.id order by tt.sort_order, tt.created_at), '{}') into v_own
  from public.ticket_types tt
  where tt.event_id = v_festival.id
    and (tt.registration_session_id = p_session_id
      or (not tt.all_sessions and tt.registration_session_id is null
        and exists (select 1 from public.ticket_type_sessions x where x.ticket_type_id = tt.id and x.session_id = p_session_id)
        and not exists (select 1 from public.ticket_type_sessions x where x.ticket_type_id = tt.id and x.session_id <> p_session_id)));

  -- What keeps it in the festival
  select count(distinct o.id) into v_n
  from public.order_items oi join public.orders o on o.id = oi.order_id
  where oi.ticket_type_id = any (v_types) and o.status <> 'expired';
  if v_n > 0 then
    v_reasons := v_reasons || format('%s online booking%s', v_n, case when v_n = 1 then '' else 's' end);
  end if;
  if exists (
    select 1 from public.tickets t join public.ticket_types tt on tt.id = t.ticket_type_id
    where tt.id = any (v_types) and tt.all_sessions and tt.registration_session_id is null
  ) then
    v_reasons := v_reasons || 'festival passes that include it are already sold or printed'::text;
  end if;
  select count(*) into v_n
  from public.tickets t join public.ticket_types tt on tt.id = t.ticket_type_id
  where tt.id = any (v_types) and not (tt.id = any (v_own)) and not tt.all_sessions and t.source = 'printed';
  if v_n > 0 then
    v_reasons := v_reasons || format('%s printed ticket%s that also open other sessions', v_n, case when v_n = 1 then '' else 's' end);
  end if;
  if exists (select 1 from public.session_checkins c where c.session_id = p_session_id)
     or exists (select 1 from public.tickets t where t.ticket_type_id = any (v_own) and t.checked_in_at is not null) then
    v_reasons := v_reasons || 'people were already let in'::text;
  end if;
  select count(*) into v_n from public.team_registrations r where r.session_id = p_session_id and r.status in ('pending', 'approved');
  if v_n > 0 then
    v_reasons := v_reasons || format('%s team registration%s', v_n, case when v_n = 1 then '' else 's' end);
  end if;
  if cardinality(v_reasons) > 0 then
    raise exception using message = 'TL:INVALID_STATE',
      detail = 'It has to stay in the festival: ' || array_to_string(v_reasons, '; ') || '.';
  end if;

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
  -- Printed tickets of a live festival are in people's hands: the new event stays live so they
  -- still get in at the gate (its details were already public as part of the approved festival).
  if v_festival.status = 'published'
     and exists (select 1 from public.tickets t where t.ticket_type_id = any (v_own) and t.source = 'printed') then
    v_status := 'published';
  end if;

  insert into public.events (
    org_id, slug, name, description, poster_url, venue, starts_at, ends_at, capacity, visibility,
    max_tickets_per_order, status, published_at, format, attendee_names, attendee_university, ticket_form, created_by
  )
  values (
    v_festival.org_id, v_slug, v_name, coalesce(v_session.description, v_festival.description),
    coalesce(v_session.poster_url, v_festival.poster_url), coalesce(v_session.venue, v_festival.venue),
    v_session.starts_at, v_session.ends_at,
    least(100000, greatest(coalesce(v_session.capacity, 0), v_qty, 1)),
    v_festival.visibility,
    case when v_competition then v_festival.max_tickets_per_order else least(v_festival.max_tickets_per_order, 10) end,
    v_status, case when v_status = 'published' then now() end, case when v_competition then 'competition' else 'single' end,
    case when v_competition then 'off' else v_session.attendee_names end,
    case when v_competition then 'off' else v_session.attendee_university end,
    case when v_competition or jsonb_typeof(v_session.form -> 'member') <> 'array' then '[]'::jsonb else v_session.form -> 'member' end,
    auth.uid()
  )
  returning id into v_event_id;

  insert into public.event_payment_accounts (event_id, payment_account_id)
  select v_event_id, a.payment_account_id from public.event_payment_accounts a where a.event_id = v_festival.id;

  -- Gate volunteers of the whole festival, or of this session, can scan the new event
  insert into public.event_staff (event_id, user_id, role, assigned_by, expires_at, session_ids)
  select v_event_id, s.user_id, s.role, s.assigned_by, s.expires_at, null
  from public.event_staff s
  where s.event_id = v_festival.id and (s.session_ids is null or p_session_id = any (s.session_ids));

  if v_competition then
    -- The competition itself moves: registrations history, managers, form, results
    update public.event_sessions set event_id = v_event_id, sort_order = 1 where id = p_session_id;
    update public.team_registrations set event_id = v_event_id where session_id = p_session_id;
    update public.waitlist_entries set event_id = v_event_id where session_id = p_session_id;
    for v_row in select id from public.ticket_types where id = any (v_own) loop
      v_new_type := public.copy_ticket_type(v_row.id, v_event_id, false);
      v_printed := v_printed + public.move_printed_tickets(v_row.id, v_new_type, v_event_id);
      delete from public.ticket_types where id = v_row.id;
      update public.ticket_types set registration_session_id = p_session_id where id = v_new_type;
      insert into public.ticket_type_sessions (ticket_type_id, session_id) values (v_new_type, p_session_id) on conflict do nothing;
    end loop;
  else
    for v_row in select id from public.ticket_types where id = any (v_own) loop
      v_new_type := public.copy_ticket_type(v_row.id, v_event_id, true);
      v_printed := v_printed + public.move_printed_tickets(v_row.id, v_new_type, v_event_id);
      delete from public.ticket_types where id = v_row.id;
    end loop;
    delete from public.event_sessions where id = p_session_id;
  end if;

  if v_printed > 0 then
    -- Sellers of the moved tickets: a copy in the new event
    for v_row in select distinct t.seller_id from public.tickets t where t.event_id = v_event_id and t.seller_id is not null loop
      insert into public.print_sellers (event_id, user_id, name, phone, settled_at, settled_by, created_by)
      select v_event_id, s.user_id, s.name, s.phone, s.settled_at, s.settled_by, s.created_by
      from public.print_sellers s where s.id = v_row.seller_id
      returning id into v_new_seller;
      v_map := v_map || jsonb_build_object(v_row.seller_id::text, v_new_seller::text);
      update public.tickets set seller_id = v_new_seller where event_id = v_event_id and seller_id = v_row.seller_id;
    end loop;

    -- Cash already handed in for the moved sold tickets moves with them (up to what was handed in)
    for v_row in
      select t.seller_id, sum(coalesce(t.sale_price_paisa, tt.price_paisa))::bigint as value
      from public.tickets t join public.ticket_types tt on tt.id = t.ticket_type_id
      where t.event_id = v_event_id and t.source = 'printed' and t.sale_status = 'sold'
      group by t.seller_id
    loop
      -- v_row.seller_id is already the new event's seller; find the festival's one
      select coalesce(sum(e.amount_paisa), 0) into v_cash
      from public.print_cash_entries e
      where e.event_id = v_festival.id
        and e.seller_id is not distinct from (
          select (k.key)::uuid from jsonb_each_text(v_map) k where k.value = v_row.seller_id::text
        );
      v_move := least(v_row.value, greatest(v_cash, 0));
      if v_move > 0 then
        insert into public.print_cash_entries (event_id, seller_id, amount_paisa, method, note, received_by)
        values
          (v_festival.id, (select (k.key)::uuid from jsonb_each_text(v_map) k where k.value = v_row.seller_id::text),
            -v_move, 'other', left('Moved with "' || v_name || '" to its own event', 200), auth.uid()),
          (v_event_id, v_row.seller_id, v_move, 'other', left('Moved from "' || v_festival.name || '"', 200), auth.uid());
      end if;
    end loop;
  end if;

  perform public.audit('session.move_out', 'event', v_festival.id::text,
    jsonb_build_object('session_id', p_session_id, 'name', v_session.name, 'new_event_id', v_event_id, 'new_event_slug', v_slug,
      'printed_tickets', v_printed));
  perform public.audit('event.create_from_session', 'event', v_event_id::text,
    jsonb_build_object('from_event_id', v_festival.id, 'session', v_session.name, 'status', v_status));
  return v_slug;
end;
$$;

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
  v_reasons text[] := '{}';
  v_n int;
  v_clash int;
  v_target uuid;
  v_printed int := 0;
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

  -- What keeps it out of the festival
  select count(*) into v_n from public.orders o where o.event_id = p_event_id and o.status <> 'expired';
  if v_n > 0 then
    v_reasons := v_reasons || format('%s online booking%s', v_n, case when v_n = 1 then '' else 's' end);
  end if;
  if exists (select 1 from public.tickets t where t.event_id = p_event_id and t.checked_in_at is not null) then
    v_reasons := v_reasons || 'people were already let in'::text;
  end if;
  select count(*) into v_n from public.team_registrations r where r.event_id = p_event_id and r.status in ('pending', 'approved');
  if v_n > 0 then
    v_reasons := v_reasons || format('%s team registration%s', v_n, case when v_n = 1 then '' else 's' end);
  end if;
  select min(t.serial_no) into v_clash
  from public.tickets t
  where t.event_id = p_event_id and t.serial_no is not null
    and exists (select 1 from public.tickets f where f.event_id = p_festival_id and f.serial_no = t.serial_no);
  if v_clash is not null then
    v_reasons := v_reasons || format('its printed serial numbers (e.g. %s) are already used by the festival''s printed tickets', v_clash);
  end if;
  if v_festival.status <> 'published'
     and exists (select 1 from public.tickets t where t.event_id = p_event_id and t.source = 'printed' and t.status <> 'cancelled') then
    v_reasons := v_reasons || 'the festival is not live yet, so its printed tickets could not be scanned at the gate'::text;
  end if;
  if cardinality(v_reasons) > 0 then
    raise exception using message = 'TL:INVALID_STATE',
      detail = 'It cannot move into the festival: ' || array_to_string(v_reasons, '; ') || '.';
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
      v_printed := v_printed + public.move_printed_tickets(v_row.id, v_new_type, p_festival_id);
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
      v_printed := v_printed + public.move_printed_tickets(v_row.id, v_new_type, p_festival_id);
      delete from public.ticket_types where id = v_row.id;
      if v_row.registration_session_id is not null then
        update public.ticket_types set registration_session_id = v_row.registration_session_id where id = v_new_type;
      end if;
    end loop;
  end if;

  -- Sellers and cash entries move too (the same person's seller in the festival is reused)
  for v_row in select * from public.print_sellers where event_id = p_event_id loop
    v_target := null;
    if v_row.user_id is not null then
      select s.id into v_target from public.print_sellers s where s.event_id = p_festival_id and s.user_id = v_row.user_id;
    end if;
    if v_target is null then
      update public.print_sellers set event_id = p_festival_id where id = v_row.id;
    else
      update public.tickets set seller_id = v_target where seller_id = v_row.id;
      update public.print_cash_entries set seller_id = v_target where seller_id = v_row.id;
    end if;
  end loop;
  update public.print_cash_entries set event_id = p_festival_id where event_id = p_event_id;

  perform public.audit('event.move_into_festival', 'event', p_festival_id::text,
    jsonb_build_object('from_event_id', p_event_id, 'name', v_event.name, 'slug', v_event.slug, 'session_id', v_first,
      'printed_tickets', v_printed));
  delete from public.events where id = p_event_id;
  return v_first;
end;
$$;
