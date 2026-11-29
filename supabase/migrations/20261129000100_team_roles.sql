-- =============================================================================
-- D-093 Team roles: owner hand-over, leaving a society, members invite gate
-- volunteers, only the owner cancels a published event, gate volunteers undo
-- their own check-in within 2 minutes, phone last 4 digits on the gate list.
-- =============================================================================

-- A check-in that was taken back (logged in checkins like every other attempt)
alter type public.checkin_result add value if not exists 'undone';

-- ---------------------------------------------------------------------------
-- Owner hand-over: the owner picks a Member, the Member accepts within 7 days
-- ---------------------------------------------------------------------------
create table public.org_owner_transfers (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id) on delete cascade,
  from_user uuid not null references public.profiles (id) on delete cascade,
  to_user uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default now() + interval '7 days',
  accepted_at timestamptz,
  declined_at timestamptz,
  cancelled_at timestamptz,
  constraint org_owner_transfers_two_people check (from_user <> to_user)
);
-- At most one open hand-over per society
create unique index org_owner_transfers_one_open on public.org_owner_transfers (org_id)
  where accepted_at is null and declined_at is null and cancelled_at is null;
create index org_owner_transfers_to_idx on public.org_owner_transfers (to_user);

alter table public.org_owner_transfers enable row level security;
create policy org_owner_transfers_read on public.org_owner_transfers
  for select to authenticated
  using (
    from_user = (select auth.uid()) or to_user = (select auth.uid())
    or public.is_org_owner(org_id) or public.is_admin()
  );
grant select on public.org_owner_transfers to authenticated;

-- The open hand-over of a society, with names (owner, members, admins).
-- Hand-overs that can no longer happen (owner changed, person left or became a
-- gate volunteer, expired) are not returned.
create or replace function public.org_owner_transfer(p_org_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not (public.is_org_staff(p_org_id) or public.is_admin()) then
    return null;
  end if;
  return (
    select jsonb_build_object(
      'id', t.id,
      'from_user', t.from_user, 'from_name', pf.full_name, 'from_email', pf.email,
      'to_user', t.to_user, 'to_name', pt.full_name, 'to_email', pt.email,
      'created_at', t.created_at, 'expires_at', t.expires_at
    )
    from public.org_owner_transfers t
    join public.profiles pf on pf.id = t.from_user
    join public.profiles pt on pt.id = t.to_user
    where t.org_id = p_org_id
      and t.accepted_at is null and t.declined_at is null and t.cancelled_at is null
      and t.expires_at > now()
      and exists (select 1 from public.organization_members m where m.org_id = t.org_id and m.user_id = t.from_user and m.role = 'owner')
      and exists (select 1 from public.organization_members m where m.org_id = t.org_id and m.user_id = t.to_user and m.role = 'member')
    limit 1
  );
end;
$$;

create or replace function public.request_owner_transfer(p_org_id uuid, p_user_id uuid, p_confirm_name text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_org public.organizations;
  v_to public.profiles;
  v_id uuid;
begin
  if v_uid is null then
    raise exception using message = 'TL:NOT_AUTHENTICATED', detail = 'Please log in.';
  end if;
  select * into v_org from public.organizations where id = p_org_id and deleted_at is null;
  if not found then
    raise exception using message = 'TL:NOT_FOUND', detail = 'Society not found.';
  end if;
  -- The real owner only (a TickLO admin changes owners from the admin panel)
  if not exists (
    select 1 from public.organization_members m where m.org_id = p_org_id and m.user_id = v_uid and m.role = 'owner'
  ) then
    raise exception using message = 'TL:FORBIDDEN', detail = 'Only the society owner can hand over the society.';
  end if;
  if v_org.status = 'suspended' then
    raise exception using message = 'TL:INVALID_STATE', detail = 'This society is suspended. Contact TickLO support.';
  end if;
  if lower(regexp_replace(trim(coalesce(p_confirm_name, '')), '\s+', ' ', 'g'))
     <> lower(regexp_replace(trim(v_org.name), '\s+', ' ', 'g')) then
    raise exception using message = 'TL:CONFIRM_MISMATCH', detail = 'Type the society name exactly to confirm.';
  end if;
  if p_user_id = v_uid then
    raise exception using message = 'TL:INVALID_STATE', detail = 'You are already the owner.';
  end if;
  if not exists (
    select 1 from public.organization_members m where m.org_id = p_org_id and m.user_id = p_user_id and m.role = 'member'
  ) then
    raise exception using message = 'TL:NOT_A_MEMBER', detail = 'Only a Member (core team) can become the owner. Make them a Member first.';
  end if;
  select * into v_to from public.profiles where id = p_user_id;
  if v_to.is_suspended then
    raise exception using message = 'TL:INVALID_STATE', detail = 'This account is suspended.';
  end if;

  update public.org_owner_transfers set cancelled_at = now()
  where org_id = p_org_id and accepted_at is null and declined_at is null and cancelled_at is null;

  insert into public.org_owner_transfers (org_id, from_user, to_user)
  values (p_org_id, v_uid, p_user_id)
  returning id into v_id;

  perform public.audit('org.owner_transfer_request', 'organization', p_org_id::text,
    jsonb_build_object('transfer_id', v_id, 'to_user', p_user_id));

  return jsonb_build_object(
    'transfer_id', v_id, 'org_name', v_org.name, 'org_slug', v_org.slug,
    'to_email', v_to.email, 'to_name', v_to.full_name,
    'from_name', (select p.full_name from public.profiles p where p.id = v_uid)
  );
end;
$$;

create or replace function public.cancel_owner_transfer(p_transfer_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_t public.org_owner_transfers;
begin
  select * into v_t from public.org_owner_transfers where id = p_transfer_id for update;
  if not found or not (v_t.from_user = auth.uid() or public.is_org_owner(v_t.org_id) or public.is_admin()) then
    raise exception using message = 'TL:FORBIDDEN', detail = 'Not allowed.';
  end if;
  update public.org_owner_transfers set cancelled_at = now()
  where id = p_transfer_id and accepted_at is null and declined_at is null and cancelled_at is null;
  if found then
    perform public.audit('org.owner_transfer_cancel', 'organization', v_t.org_id::text, jsonb_build_object('transfer_id', p_transfer_id));
  end if;
end;
$$;

-- The invited Member accepts (becomes owner, the old owner becomes a Member) or declines
create or replace function public.respond_owner_transfer(p_transfer_id uuid, p_accept boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_t public.org_owner_transfers;
  v_org public.organizations;
begin
  if v_uid is null then
    raise exception using message = 'TL:NOT_AUTHENTICATED', detail = 'Please log in.';
  end if;
  select * into v_t from public.org_owner_transfers where id = p_transfer_id for update;
  if not found or v_t.to_user <> v_uid then
    raise exception using message = 'TL:FORBIDDEN', detail = 'This request is not for you.';
  end if;
  if v_t.accepted_at is not null or v_t.declined_at is not null or v_t.cancelled_at is not null or v_t.expires_at <= now() then
    raise exception using message = 'TL:INVALID_STATE', detail = 'This request is no longer open. Ask the owner to send it again.';
  end if;
  select * into v_org from public.organizations where id = v_t.org_id and deleted_at is null;
  if not found then
    raise exception using message = 'TL:NOT_FOUND', detail = 'Society not found.';
  end if;

  if not p_accept then
    update public.org_owner_transfers set declined_at = now() where id = p_transfer_id;
    perform public.audit('org.owner_transfer_decline', 'organization', v_t.org_id::text, jsonb_build_object('transfer_id', p_transfer_id));
  else
    perform 1 from public.organization_members m where m.org_id = v_t.org_id for update;
    if not exists (select 1 from public.organization_members m where m.org_id = v_t.org_id and m.user_id = v_t.from_user and m.role = 'owner')
       or not exists (select 1 from public.organization_members m where m.org_id = v_t.org_id and m.user_id = v_uid and m.role = 'member') then
      update public.org_owner_transfers set cancelled_at = now() where id = p_transfer_id;
      raise exception using message = 'TL:INVALID_STATE', detail = 'The team changed since this request was sent. Ask the owner to send it again.';
    end if;
    -- Old owner first: a society keeps exactly one owner (unique index)
    update public.organization_members set role = 'member' where org_id = v_t.org_id and user_id = v_t.from_user;
    update public.organization_members set role = 'owner' where org_id = v_t.org_id and user_id = v_uid;
    update public.org_owner_transfers set accepted_at = now() where id = p_transfer_id;
    perform public.audit('org.owner_transfer_accept', 'organization', v_t.org_id::text,
      jsonb_build_object('transfer_id', p_transfer_id, 'from_user', v_t.from_user, 'to_user', v_uid));
  end if;

  return jsonb_build_object(
    'accepted', p_accept, 'org_name', v_org.name, 'org_slug', v_org.slug,
    'from_email', (select p.email from public.profiles p where p.id = v_t.from_user),
    'from_name', (select p.full_name from public.profiles p where p.id = v_t.from_user),
    'to_name', (select p.full_name from public.profiles p where p.id = v_uid)
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- Leaving a society (members and gate volunteers; the owner hands over first)
-- ---------------------------------------------------------------------------
create or replace function public.leave_org(p_org_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_role public.org_role;
begin
  if v_uid is null then
    raise exception using message = 'TL:NOT_AUTHENTICATED', detail = 'Please log in.';
  end if;
  select m.role into v_role from public.organization_members m where m.org_id = p_org_id and m.user_id = v_uid for update;
  if v_role is null then
    raise exception using message = 'TL:NOT_A_MEMBER', detail = 'You are not in this society''s team.';
  end if;
  if v_role = 'owner' then
    raise exception using message = 'TL:OWNER_MUST_TRANSFER', detail = 'Hand over the society to a Member first, then you can leave.';
  end if;
  delete from public.event_staff s
  where s.user_id = v_uid and s.event_id in (select e.id from public.events e where e.org_id = p_org_id);
  delete from public.session_managers sm
  where sm.user_id = v_uid and sm.session_id in (
    select s.id from public.event_sessions s join public.events e on e.id = s.event_id where e.org_id = p_org_id
  );
  delete from public.organization_members where org_id = p_org_id and user_id = v_uid;
  update public.org_owner_transfers set cancelled_at = now()
  where org_id = p_org_id and to_user = v_uid and accepted_at is null and declined_at is null and cancelled_at is null;
  perform public.audit('org.leave', 'organization', p_org_id::text, jsonb_build_object('role', v_role));
end;
$$;

-- Societies I am in (account page: "Your society teams")
create or replace function public.my_org_memberships()
returns table (org_id uuid, org_name text, org_slug text, role public.org_role, joined_at timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select o.id, o.name, o.slug, m.role, m.created_at
  from public.organization_members m
  join public.organizations o on o.id = m.org_id
  where m.user_id = auth.uid() and o.deleted_at is null
  order by case m.role when 'owner' then 0 when 'member' then 1 else 2 end, o.name;
$$;

-- Removing someone also removes them as session manager (they lost access to the society)
create or replace function public.remove_member(p_org_id uuid, p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.is_org_owner(p_org_id) then
    raise exception using message = 'TL:FORBIDDEN', detail = 'Only the society owner can remove people.';
  end if;
  if exists (select 1 from public.organization_members m where m.org_id = p_org_id and m.user_id = p_user_id and m.role = 'owner') then
    raise exception using message = 'TL:CANNOT_CHANGE_OWNER', detail = 'The owner cannot be removed.';
  end if;
  delete from public.event_staff s
  where s.user_id = p_user_id and s.event_id in (select e.id from public.events e where e.org_id = p_org_id);
  delete from public.session_managers sm
  where sm.user_id = p_user_id and sm.session_id in (
    select s.id from public.event_sessions s join public.events e on e.id = s.event_id where e.org_id = p_org_id
  );
  delete from public.organization_members where org_id = p_org_id and user_id = p_user_id;
  update public.org_owner_transfers set cancelled_at = now()
  where org_id = p_org_id and to_user = p_user_id and accepted_at is null and declined_at is null and cancelled_at is null;
end;
$$;

-- ---------------------------------------------------------------------------
-- Members can invite (and revoke invites for) gate volunteers; only the owner
-- invites Members
-- ---------------------------------------------------------------------------
create or replace function public.invite_to_org(p_org_id uuid, p_email text, p_role public.org_role)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_email text := lower(trim(coalesce(p_email, '')));
  v_token text;
  v_invite_id uuid;
begin
  if p_role not in ('member', 'scanner') then
    raise exception using message = 'TL:INVALID_ROLE', detail = 'Role must be member or scanner.';
  end if;
  if p_role = 'member' and not public.is_org_owner(p_org_id) then
    raise exception using message = 'TL:FORBIDDEN', detail = 'Only the society owner can invite Members. You can invite gate volunteers.';
  end if;
  if not public.is_org_staff(p_org_id) then
    raise exception using message = 'TL:FORBIDDEN', detail = 'Only the society team can invite people.';
  end if;
  if v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
    raise exception using message = 'TL:INVALID_EMAIL', detail = 'Please enter a valid email address.';
  end if;
  if exists (
    select 1 from public.organization_members m join public.profiles p on p.id = m.user_id
    where m.org_id = p_org_id and lower(p.email) = v_email
  ) then
    raise exception using message = 'TL:ALREADY_MEMBER', detail = 'This person is already in your team.';
  end if;
  -- A Member cannot replace the owner's pending Member invite with a gate volunteer one
  if not public.is_org_owner(p_org_id) and exists (
    select 1 from public.org_invites i
    where i.org_id = p_org_id and lower(i.email) = v_email and i.role = 'member'
      and i.accepted_at is null and i.revoked_at is null and i.expires_at > now()
  ) then
    raise exception using message = 'TL:ALREADY_INVITED', detail = 'The owner has already invited this person as a Member.';
  end if;

  update public.org_invites set revoked_at = now()
  where org_id = p_org_id and lower(email) = v_email and accepted_at is null and revoked_at is null;

  v_token := replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', '');
  insert into public.org_invites (org_id, email, role, token, invited_by)
  values (p_org_id, v_email, p_role, v_token, auth.uid())
  returning id into v_invite_id;

  return jsonb_build_object('invite_id', v_invite_id, 'token', v_token);
end;
$$;

create or replace function public.revoke_invite(p_invite_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_invite public.org_invites;
begin
  select * into v_invite from public.org_invites where id = p_invite_id;
  if not found or not (
    public.is_org_owner(v_invite.org_id)
    or (v_invite.role = 'scanner' and public.is_org_staff(v_invite.org_id))
  ) then
    raise exception using message = 'TL:FORBIDDEN', detail = 'Only the society owner can revoke this invite.';
  end if;
  update public.org_invites set revoked_at = now() where id = p_invite_id and accepted_at is null;
end;
$$;

drop policy org_invites_read on public.org_invites;
create policy org_invites_read on public.org_invites
  for select to authenticated
  using (
    public.is_org_owner(org_id)
    or (role = 'scanner' and public.is_org_staff(org_id))
    or public.is_admin()
    or lower(email) = lower(coalesce((select auth.jwt()) ->> 'email', ''))
  );

-- ---------------------------------------------------------------------------
-- Only the owner (or a TickLO admin) cancels a published event
-- ---------------------------------------------------------------------------
create or replace function public.cancel_event(p_event_id uuid, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_event public.events;
  v_reason text := nullif(trim(coalesce(p_reason, '')), '');
  v_recipients jsonb;
  v_is_admin boolean := public.is_admin();
begin
  select * into v_event from public.events where id = p_event_id for update;
  if not found then
    raise exception using message = 'TL:NOT_FOUND', detail = 'Event not found.';
  end if;
  if not (public.is_org_owner(v_event.org_id) or v_is_admin) then
    raise exception using message = 'TL:FORBIDDEN', detail = 'Only the society owner can cancel a published event.';
  end if;
  if v_event.status <> 'published' then
    raise exception using message = 'TL:INVALID_STATE', detail = 'Only published events can be cancelled.';
  end if;
  if v_reason is null then
    raise exception using message = 'TL:REASON_REQUIRED', detail = 'Please tell attendees why the event is cancelled.';
  end if;

  select coalesce(jsonb_agg(distinct jsonb_build_object('email', o.buyer_email, 'name', o.buyer_name, 'user_id', o.user_id)), '[]'::jsonb)
  into v_recipients
  from public.orders o
  where o.event_id = p_event_id and o.status in ('approved', 'under_review') and o.buyer_email is not null;

  update public.events
  set status = 'cancelled', cancelled_at = now(), cancel_reason = left(v_reason, 1000)
  where id = p_event_id;

  update public.tickets set status = 'cancelled', cancelled_at = now()
  where event_id = p_event_id and status = 'valid';

  update public.orders set status = 'expired'
  where event_id = p_event_id and status = 'awaiting_payment';

  update public.orders
  set status = 'rejected', reject_reason = 'Event cancelled', decided_at = now(), decided_by = auth.uid()
  where event_id = p_event_id and status = 'under_review';

  update public.payment_proofs set status = 'rejected', reject_reason = 'Event cancelled', reviewed_at = now()
  where event_id = p_event_id and status = 'pending';

  perform public.audit('event.cancel', 'event', p_event_id::text,
    jsonb_build_object('name', v_event.name, 'reason', v_reason, 'by_admin', v_is_admin));

  return jsonb_build_object('event_id', p_event_id, 'event_name', v_event.name, 'recipients', v_recipients);
end;
$$;

-- ---------------------------------------------------------------------------
-- Undo a check-in (main gate, or one festival session).
-- Owner / members / admins / that session's managers: any time while the event
-- is on. Gate volunteers: only their own check-in, within 2 minutes.
-- A paper ticket counted as sold by the scan stays sold.
-- ---------------------------------------------------------------------------
create or replace function public.undo_check_in(p_ticket_id uuid, p_session_id uuid default null, p_device text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_ticket public.tickets;
  v_event public.events;
  v_staff boolean;
  v_at timestamptz;
  v_by uuid;
  v_type text;
begin
  if v_uid is null then
    raise exception using message = 'TL:NOT_AUTHENTICATED', detail = 'Please log in.';
  end if;
  select * into v_ticket from public.tickets where id = p_ticket_id for update;
  if not found then
    raise exception using message = 'TL:NOT_FOUND', detail = 'Ticket not found.';
  end if;
  select * into v_event from public.events where id = v_ticket.event_id;
  v_staff := public.is_org_staff(v_event.org_id) or public.is_admin();

  if p_session_id is null then
    if not (v_staff or public.can_scan_event(v_event.id, v_uid)) then
      raise exception using message = 'TL:FORBIDDEN', detail = 'You cannot scan this event.';
    end if;
    if v_ticket.entry_at is null then
      raise exception using message = 'TL:NOT_CHECKED_IN', detail = 'This ticket has not been let in at the gate.';
    end if;
    v_at := v_ticket.entry_at;
    v_by := v_ticket.checked_in_by;
  else
    if not exists (select 1 from public.event_sessions s where s.id = p_session_id and s.event_id = v_event.id) then
      raise exception using message = 'TL:NOT_FOUND', detail = 'Session not found.';
    end if;
    v_staff := v_staff or public.can_manage_session(p_session_id, v_uid);
    if not (v_staff or public.can_scan_session(p_session_id, v_uid)) then
      raise exception using message = 'TL:FORBIDDEN', detail = 'You cannot scan this session.';
    end if;
    select c.checked_in_at, c.checked_in_by into v_at, v_by
    from public.session_checkins c where c.session_id = p_session_id and c.ticket_id = p_ticket_id for update;
    if v_at is null then
      raise exception using message = 'TL:NOT_CHECKED_IN', detail = 'This ticket has not been let in at this door.';
    end if;
  end if;

  if v_event.status <> 'published' or v_ticket.status = 'cancelled' then
    raise exception using message = 'TL:INVALID_STATE', detail = 'This event or ticket is cancelled.';
  end if;
  if not v_staff then
    if v_by is distinct from v_uid then
      raise exception using message = 'TL:UNDO_NOT_ALLOWED', detail = 'Someone else let this person in. Ask a team member to undo it.';
    end if;
    if v_at < now() - interval '2 minutes' then
      raise exception using message = 'TL:UNDO_NOT_ALLOWED', detail = 'More than 2 minutes have passed. Ask a team member to undo it.';
    end if;
  end if;

  if p_session_id is null then
    update public.tickets set entry_at = null where id = p_ticket_id;
  else
    delete from public.session_checkins where session_id = p_session_id and ticket_id = p_ticket_id;
  end if;

  -- Ticket-level fields: still "checked in" only if it was used at the gate or another door
  update public.tickets t set
    status = case when t.entry_at is not null or exists (select 1 from public.session_checkins c where c.ticket_id = t.id)
                  then 'checked_in'::public.ticket_status else 'valid'::public.ticket_status end,
    checked_in_at = case
      when t.entry_at is not null then least(t.entry_at, coalesce((select min(c.checked_in_at) from public.session_checkins c where c.ticket_id = t.id), t.entry_at))
      else (select min(c.checked_in_at) from public.session_checkins c where c.ticket_id = t.id) end,
    checked_in_by = case
      when t.entry_at is not null then t.checked_in_by
      else (select c.checked_in_by from public.session_checkins c where c.ticket_id = t.id order by c.checked_in_at limit 1) end,
    checkin_method = case
      when t.entry_at is not null then t.checkin_method
      else (select c.method from public.session_checkins c where c.ticket_id = t.id order by c.checked_in_at limit 1) end
  where t.id = p_ticket_id;

  insert into public.checkins (event_id, ticket_id, scanned_by, method, result, device, session_id, detail)
  values (v_event.id, p_ticket_id, v_uid, 'manual', 'undone', left(coalesce(p_device, 'undo'), 200), p_session_id,
          'Check-in undone');
  perform public.audit('checkin.undo', 'event', v_event.id::text,
    jsonb_build_object('ticket_id', p_ticket_id, 'session_id', p_session_id, 'holder', v_ticket.holder_name, 'was_at', v_at));

  select tt.name into v_type from public.ticket_types tt where tt.id = v_ticket.ticket_type_id;
  return jsonb_build_object(
    'result', 'ok', 'ticket_id', p_ticket_id, 'holder_name', v_ticket.holder_name, 'ticket_type', v_type,
    'still_sold', v_ticket.source = 'printed' and v_ticket.sale_source = 'scan'
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- Gate lists: last 4 digits of the phone and the university, to tell two
-- people with the same name apart (never the full number: NFR-07)
-- ---------------------------------------------------------------------------
create or replace function public.phone_last4(p_phone text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case when char_length(regexp_replace(coalesce(p_phone, ''), '\D', '', 'g')) >= 4
              then right(regexp_replace(p_phone, '\D', '', 'g'), 4) end;
$$;

drop function public.scanner_attendees(uuid);
create function public.scanner_attendees(p_event_id uuid)
returns table (
  ticket_id uuid,
  code text,
  holder_name text,
  ticket_type text,
  requires_student_card boolean,
  status public.ticket_status,
  checked_in_at timestamptz,
  serial text,
  phone_last4 text,
  university text
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not (public.can_scan_event(p_event_id, auth.uid()) or public.is_event_staff(p_event_id)) then
    raise exception using message = 'TL:FORBIDDEN', detail = 'You are not a scanner for this event.';
  end if;
  return query
    select t.id, t.code, t.holder_name, tt.name, tt.requires_student_card,
           case when t.status = 'checked_in' and t.entry_at is null then 'valid'::public.ticket_status else t.status end,
           t.entry_at,
           public.print_serial_label(pb.prefix, t.serial_no),
           public.phone_last4(coalesce(t.holder_phone, o.buyer_phone)),
           t.holder_university
    from public.tickets t
    join public.ticket_types tt on tt.id = t.ticket_type_id
    left join public.orders o on o.id = t.order_id
    left join public.print_batches pb on pb.id = t.batch_id
    where t.event_id = p_event_id and t.status <> 'cancelled'
    order by t.holder_name, t.serial_no nulls first, t.code;
end;
$$;

drop function public.scanner_session_attendees(uuid);
create function public.scanner_session_attendees(p_session_id uuid)
returns table (
  ticket_id uuid, code text, holder_name text, ticket_type text, requires_student_card boolean,
  status public.ticket_status, checked_in_at timestamptz, serial text, phone_last4 text, university text
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not (public.can_scan_session(p_session_id, auth.uid()) or public.can_manage_session(p_session_id, auth.uid())) then
    raise exception using message = 'TL:FORBIDDEN', detail = 'You cannot scan this session.';
  end if;
  return query
    select t.id, t.code, t.holder_name, tt.name, tt.requires_student_card, t.status, c.checked_in_at,
           public.print_serial_label(pb.prefix, t.serial_no),
           public.phone_last4(coalesce(t.holder_phone, o.buyer_phone)),
           t.holder_university
    from public.event_sessions s
    join public.tickets t on t.event_id = s.event_id
    join public.ticket_types tt on tt.id = t.ticket_type_id
    left join public.orders o on o.id = t.order_id
    left join public.print_batches pb on pb.id = t.batch_id
    left join public.session_checkins c on c.session_id = s.id and c.ticket_id = t.id
    where s.id = p_session_id and t.status <> 'cancelled' and public.session_grants(t.ticket_type_id, s.id)
      and not (t.source = 'printed' and t.sale_status = 'returned')
    order by t.holder_name, t.code;
end;
$$;

-- ---------------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------------
revoke execute on function
  public.org_owner_transfer(uuid),
  public.request_owner_transfer(uuid, uuid, text),
  public.cancel_owner_transfer(uuid),
  public.respond_owner_transfer(uuid, boolean),
  public.leave_org(uuid),
  public.my_org_memberships(),
  public.undo_check_in(uuid, uuid, text),
  public.phone_last4(text),
  public.scanner_attendees(uuid),
  public.scanner_session_attendees(uuid)
from public, anon;
grant execute on function
  public.org_owner_transfer(uuid),
  public.request_owner_transfer(uuid, uuid, text),
  public.cancel_owner_transfer(uuid),
  public.respond_owner_transfer(uuid, boolean),
  public.leave_org(uuid),
  public.my_org_memberships(),
  public.undo_check_in(uuid, uuid, text),
  public.scanner_attendees(uuid),
  public.scanner_session_attendees(uuid)
to authenticated, service_role;
grant execute on function public.phone_last4(text) to service_role;
