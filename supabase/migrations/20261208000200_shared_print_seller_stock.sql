alter table public.events
  add column shared_print_stock boolean not null default false;

create or replace function public.set_shared_print_stock(p_event_id uuid, p_shared boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_event public.events := public.print_staff_event(p_event_id);
begin
  update public.events
  set shared_print_stock = coalesce(p_shared, false)
  where id = p_event_id;

  if coalesce(p_shared, false) then
    update public.tickets t
    set seller_id = null
    where t.event_id = p_event_id
      and t.source = 'printed'
      and t.status = 'valid'
      and t.sale_status = 'in_stock'
      and t.seller_id is not null;
  end if;

  perform public.audit(
    'print_tickets.shared_stock',
    'event',
    p_event_id::text,
    jsonb_build_object('shared', coalesce(p_shared, false))
  );
end;
$$;

create or replace function public.assign_printed_tickets(p_event_id uuid, p_seller_id uuid, p_from integer, p_to integer)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_event public.events := public.print_staff_event(p_event_id);
  v_seller public.print_sellers;
  v_count int;
  v_shared boolean;
begin
  perform public.print_check_range(p_from, p_to);
  select e.shared_print_stock into v_shared
  from public.events e
  where e.id = p_event_id
  for share;
  if v_shared then
    raise exception using message = 'TL:INVALID_STATE', detail = 'Turn off shared stock before assigning serial ranges.';
  end if;
  if p_seller_id is not null then
    select * into v_seller from public.print_sellers where id = p_seller_id and event_id = p_event_id;
    if not found then
      raise exception using message = 'TL:NOT_FOUND', detail = 'Seller not found.';
    end if;
    if v_seller.settled_at is not null then
      raise exception using message = 'TL:SETTLED', detail = 'This seller''s account is closed. Reopen it first.';
    end if;
  end if;
  if public.print_range_has_settled(p_event_id, p_from, p_to) then
    raise exception using message = 'TL:SETTLED', detail = 'Some of these tickets belong to a seller whose account is closed.';
  end if;

  with moved as (
    update public.tickets
    set seller_id = p_seller_id
    where event_id = p_event_id and source = 'printed' and serial_no between p_from and p_to
      and status = 'valid' and sale_status = 'in_stock'
    returning 1
  )
  select count(*) into v_count from moved;

  perform public.audit('print_tickets.assign', 'event', p_event_id::text,
    jsonb_build_object('seller_id', p_seller_id, 'from', p_from, 'to', p_to, 'moved', v_count));
  return v_count;
end;
$$;

create or replace function public.printed_sale_apply(
  p_event_id uuid,
  p_from integer,
  p_to integer,
  p_method text,
  p_comp boolean,
  p_buyer_name text,
  p_buyer_phone text
)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_staff boolean;
  v_shared boolean;
  v_seller_id uuid;
  v_method text := case when coalesce(p_comp, false) then null else coalesce(nullif(p_method, ''), 'cash') end;
  v_name text := nullif(btrim(coalesce(p_buyer_name, '')), '');
  v_phone text := nullif(btrim(coalesce(p_buyer_phone, '')), '');
  v_count int;
begin
  if v_uid is null then
    raise exception using message = 'TL:NOT_AUTHENTICATED', detail = 'Please log in.';
  end if;
  if not public.can_sell_printed(p_event_id, v_uid) then
    raise exception using message = 'TL:FORBIDDEN', detail = 'You are not a seller for this event.';
  end if;
  if (select e.status from public.events e where e.id = p_event_id) = 'cancelled' then
    raise exception using message = 'TL:EVENT_CANCELLED', detail = 'This event has been cancelled.';
  end if;
  perform public.print_check_range(p_from, p_to);
  if v_method is not null and v_method not in ('cash', 'jazzcash', 'easypaisa', 'bank', 'card', 'other') then
    raise exception using message = 'TL:INVALID_ITEMS', detail = 'Choose how it was paid.';
  end if;
  if (v_name is not null and char_length(v_name) > 80) or (v_phone is not null and char_length(v_phone) > 20) then
    raise exception using message = 'TL:INVALID_ITEMS', detail = 'Name up to 80 and phone up to 20 characters.';
  end if;

  select e.shared_print_stock into v_shared
  from public.events e
  where e.id = p_event_id
  for share;
  v_staff := public.is_org_staff(public.event_org_id(p_event_id));
  if v_shared and not v_staff then
    select s.id into v_seller_id
    from public.print_sellers s
    where s.event_id = p_event_id and s.user_id = v_uid and s.settled_at is null;
  end if;
  if not v_shared and public.print_range_has_settled(p_event_id, p_from, p_to) then
    raise exception using message = 'TL:SETTLED', detail = 'Some of these tickets belong to a seller whose account is closed.';
  end if;

  with sold as (
    update public.tickets t
    set sale_status = case when coalesce(p_comp, false) then 'comp' else 'sold' end,
        sale_method = v_method,
        sale_source = 'marked',
        sold_at = coalesce(t.sold_at, now()),
        sold_by = v_uid,
        seller_id = case when v_shared and not v_staff then v_seller_id else t.seller_id end,
        sale_price_paisa = case when coalesce(p_comp, false) then 0 else tt.price_paisa end,
        holder_name = coalesce(v_name, t.holder_name),
        holder_phone = coalesce(v_phone, t.holder_phone)
    from public.ticket_types tt
    where tt.id = t.ticket_type_id
      and t.event_id = p_event_id and t.source = 'printed' and t.serial_no between p_from and p_to
      and t.status <> 'cancelled'
      and (t.sale_status = 'in_stock' or (t.sale_status = 'sold' and t.sale_source = 'scan'))
      and (
        v_staff
        or (v_shared and t.sale_status = 'in_stock')
        or t.seller_id in (
          select s.id from public.print_sellers s
          where s.event_id = p_event_id and s.user_id = v_uid
        )
      )
    returning 1
  )
  select count(*) into v_count from sold;

  perform public.audit(case when coalesce(p_comp, false) then 'print_tickets.comp' else 'print_tickets.sell' end, 'event', p_event_id::text,
    jsonb_build_object('from', p_from, 'to', p_to, 'count', v_count, 'method', v_method));
  return v_count;
end;
$$;

create or replace function public.my_print_stock(p_event_id uuid)
returns table (
  serial text,
  serial_no integer,
  ticket_type text,
  price_paisa integer,
  sale_status text,
  status public.ticket_status,
  sale_method text,
  sold_at timestamptz,
  seller_name text,
  sale_price_paisa integer,
  sale_discount_paisa bigint,
  promo_code text
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_staff boolean;
  v_shared boolean;
begin
  if not public.can_sell_printed(p_event_id, auth.uid()) then
    raise exception using message = 'TL:FORBIDDEN', detail = 'You are not a seller for this event.';
  end if;
  v_staff := public.is_org_staff(public.event_org_id(p_event_id));
  select e.shared_print_stock into v_shared from public.events e where e.id = p_event_id;
  return query
    select public.print_serial_label(pb.prefix, t.serial_no), t.serial_no, tt.name, tt.price_paisa,
      t.sale_status, t.status, t.sale_method, t.sold_at,
      case when v_staff or s.user_id = auth.uid() then s.name else null end,
      t.sale_price_paisa, t.sale_discount_paisa, pc.code
    from public.tickets t
    join public.print_batches pb on pb.id = t.batch_id
    join public.ticket_types tt on tt.id = t.ticket_type_id
    left join public.print_sellers s on s.id = t.seller_id
    left join public.promo_codes pc on pc.id = t.promo_code_id
    where t.event_id = p_event_id and t.source = 'printed'
      and (
        v_staff
        or s.user_id = auth.uid()
        or (v_shared and t.sale_status = 'in_stock' and t.status = 'valid')
      )
    order by t.serial_no;
end;
$$;

create or replace function public.printed_sale_promos(p_event_id uuid, p_ticket_id uuid)
returns table (
  id uuid,
  code text,
  discount_type text,
  discount_value integer,
  note text
)
language sql
stable
security definer
set search_path = ''
as $$
  select pc.id, pc.code, pc.discount_type, pc.discount_value, pc.note
  from public.promo_codes pc
  join public.tickets t on t.event_id = pc.event_id and t.id = p_ticket_id
  where pc.event_id = p_event_id
    and t.source = 'printed' and t.status = 'valid' and t.sale_status = 'in_stock'
    and exists (select 1 from public.events e where e.id = p_event_id and e.status <> 'cancelled')
    and public.can_sell_printed(p_event_id, auth.uid())
    and (
      public.is_org_staff(public.event_org_id(p_event_id))
      or exists (
        select 1 from public.events e
        where e.id = p_event_id and e.shared_print_stock
      )
      or exists (
        select 1 from public.print_sellers s
        where s.id = t.seller_id and s.event_id = p_event_id
          and s.user_id = auth.uid() and s.settled_at is null
      )
    )
    and pc.active
    and (pc.starts_at is null or now() >= pc.starts_at)
    and (pc.ends_at is null or now() < pc.ends_at)
    and pc.min_tickets = 1
    and (pc.ticket_type_ids is null or t.ticket_type_id = any (pc.ticket_type_ids))
    and (pc.max_uses is null or public.promo_code_uses(pc.id) < pc.max_uses)
  order by pc.code;
$$;

revoke execute on function public.set_shared_print_stock(uuid, boolean) from public, anon;
grant execute on function public.set_shared_print_stock(uuid, boolean) to authenticated, service_role;

revoke execute on function public.my_print_stock(uuid) from public, anon;
grant execute on function public.my_print_stock(uuid) to authenticated, service_role;
