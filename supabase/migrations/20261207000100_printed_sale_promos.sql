-- Apply event promo codes when a printed ticket is sold at the desk.
alter table public.tickets
  add column promo_code_id uuid references public.promo_codes (id),
  add column sale_discount_paisa bigint not null default 0,
  add constraint tickets_sale_discount_nonneg check (sale_discount_paisa >= 0);

create index tickets_printed_promo_idx on public.tickets (promo_code_id)
  where promo_code_id is not null and source = 'printed';

create or replace function public.promo_code_uses(p_promo_id uuid)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select (
    select count(*) from public.orders o
    where o.promo_code_id = p_promo_id
      and (o.status in ('approved', 'under_review') or (o.status = 'awaiting_payment' and o.hold_expires_at > now()))
  )::integer + (
    select count(*) from public.tickets t
    where t.promo_code_id = p_promo_id and t.source = 'printed' and t.sale_status = 'sold'
  )::integer;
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

-- Six-argument version is used by the app and web seller screens. The legacy
-- five-argument signature remains available for existing callers.
create or replace function public.sell_printed_ticket(
  p_ticket_id uuid,
  p_method text,
  p_comp boolean,
  p_buyer_name text,
  p_buyer_phone text,
  p_promo_id uuid
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_ticket public.tickets;
  v_type public.ticket_types;
  v_promo public.promo_codes;
  v_prefix text;
  v_count int;
  v_discount bigint := 0;
  v_price integer;
begin
  select * into v_ticket from public.tickets where id = p_ticket_id for update;
  if not found or v_ticket.source <> 'printed' then
    return jsonb_build_object('result', 'not_found');
  end if;
  if not public.can_sell_printed(v_ticket.event_id, auth.uid()) then
    return jsonb_build_object('result', 'not_allowed');
  end if;
  select * into v_type from public.ticket_types where id = v_ticket.ticket_type_id;
  select pb.prefix into v_prefix from public.print_batches pb where pb.id = v_ticket.batch_id;
  if v_ticket.status = 'cancelled' then
    return jsonb_build_object('result', case when v_ticket.sale_status = 'returned' then 'returned' else 'voided' end,
      'serial', public.print_serial_label(v_prefix, v_ticket.serial_no));
  end if;
  if v_ticket.sale_status in ('sold', 'comp') and coalesce(v_ticket.sale_source, '') <> 'scan' then
    return jsonb_build_object('result', 'already_sold', 'serial', public.print_serial_label(v_prefix, v_ticket.serial_no),
      'sale_status', v_ticket.sale_status, 'sold_at', v_ticket.sold_at);
  end if;
  if coalesce(p_comp, false) and p_promo_id is not null then
    raise exception using message = 'TL:INVALID_ITEMS', detail = 'A free pass cannot use a promo code.';
  end if;

  if p_promo_id is not null then
    if v_ticket.status <> 'valid' or v_ticket.sale_status <> 'in_stock' then
      raise exception using message = 'TL:INVALID_STATE', detail = 'This promo code is no longer available for this ticket.';
    end if;
    select * into v_promo
    from public.promo_codes pc
    where pc.id = p_promo_id and pc.event_id = v_ticket.event_id
    for update;
    if not found or not v_promo.active
      or (v_promo.starts_at is not null and now() < v_promo.starts_at)
      or (v_promo.ends_at is not null and now() >= v_promo.ends_at)
      or v_promo.min_tickets > 1
      or (v_promo.ticket_type_ids is not null and not (v_ticket.ticket_type_id = any (v_promo.ticket_type_ids)))
      or (v_promo.max_uses is not null and public.promo_code_uses(v_promo.id) >= v_promo.max_uses)
    then
      raise exception using message = 'TL:INVALID_STATE', detail = 'This promo code is no longer available for this ticket.';
    end if;
    v_discount := public.discount_for(
      jsonb_build_array(jsonb_build_object('ticket_type_id', v_ticket.ticket_type_id, 'quantity', 1)),
      v_promo.discount_type,
      v_promo.discount_value,
      v_promo.ticket_type_ids
    );
  end if;

  v_count := public.printed_sale_apply(v_ticket.event_id, v_ticket.serial_no, v_ticket.serial_no,
    p_method, p_comp, p_buyer_name, p_buyer_phone);
  if v_count = 0 then
    return jsonb_build_object('result', 'not_yours', 'serial', public.print_serial_label(v_prefix, v_ticket.serial_no));
  end if;

  v_price := case when coalesce(p_comp, false) then 0 else greatest(0, v_type.price_paisa - v_discount)::integer end;
  update public.tickets
  set promo_code_id = p_promo_id,
      sale_discount_paisa = v_discount,
      sale_price_paisa = v_price
  where id = v_ticket.id;

  perform public.audit(
    case when p_promo_id is not null then 'print_tickets.promo' else 'print_tickets.sell' end,
    'event', v_ticket.event_id::text,
    jsonb_build_object('ticket_id', v_ticket.id, 'promo_id', p_promo_id, 'discount_paisa', v_discount)
  );
  return jsonb_build_object(
    'result', 'ok',
    'serial', public.print_serial_label(v_prefix, v_ticket.serial_no),
    'ticket_type', v_type.name,
    'price_paisa', v_price,
    'discount_paisa', v_discount,
    'promo_code', v_promo.code,
    'comp', coalesce(p_comp, false)
  );
end;
$$;

create or replace function public.sell_printed_ticket(
  p_ticket_id uuid,
  p_method text default 'cash',
  p_comp boolean default false,
  p_buyer_name text default null,
  p_buyer_phone text default null
)
returns jsonb
language sql
security definer
set search_path = ''
as $$
  select public.sell_printed_ticket(p_ticket_id, p_method, p_comp, p_buyer_name, p_buyer_phone, null::uuid);
$$;

create or replace function public.undo_printed_sale(p_event_id uuid, p_from integer, p_to integer)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_event public.events := public.print_staff_event(p_event_id);
  v_count int;
begin
  perform public.print_check_range(p_from, p_to);
  if public.print_range_has_settled(p_event_id, p_from, p_to) then
    raise exception using message = 'TL:SETTLED', detail = 'Some of these tickets belong to a seller whose account is closed.';
  end if;
  with undone as (
    update public.tickets
    set sale_status = 'in_stock', sale_method = null, sale_source = null, sold_at = null, sold_by = null,
        sale_price_paisa = null, promo_code_id = null, sale_discount_paisa = 0
    where event_id = p_event_id and source = 'printed' and serial_no between p_from and p_to
      and status = 'valid' and sale_status in ('sold', 'comp')
    returning 1
  )
  select count(*) into v_count from undone;
  perform public.audit('print_tickets.undo_sale', 'event', p_event_id::text,
    jsonb_build_object('from', p_from, 'to', p_to, 'count', v_count));
  return v_count;
end;
$$;

create or replace function public.delete_promo_code(p_promo_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_promo public.promo_codes;
begin
  select * into v_promo from public.promo_codes where id = p_promo_id;
  if not found then
    raise exception using message = 'TL:NOT_FOUND', detail = 'Promo code not found.';
  end if;
  perform public.print_staff_event(v_promo.event_id);
  if exists (select 1 from public.orders o where o.promo_code_id = p_promo_id)
    or exists (select 1 from public.tickets t where t.promo_code_id = p_promo_id)
  then
    raise exception using message = 'TL:INVALID_STATE', detail = 'This code was already used. Turn it off instead of deleting it.';
  end if;
  delete from public.promo_codes where id = p_promo_id;
  perform public.audit('promo_code.delete', 'event', v_promo.event_id::text, jsonb_build_object('code', v_promo.code));
end;
$$;

drop function public.my_print_stock(uuid);
create function public.my_print_stock(p_event_id uuid)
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
begin
  if not public.can_sell_printed(p_event_id, auth.uid()) then
    raise exception using message = 'TL:FORBIDDEN', detail = 'You are not a seller for this event.';
  end if;
  v_staff := public.is_org_staff(public.event_org_id(p_event_id));
  return query
    select public.print_serial_label(pb.prefix, t.serial_no), t.serial_no, tt.name, tt.price_paisa,
           t.sale_status, t.status, t.sale_method, t.sold_at, s.name, t.sale_price_paisa,
           t.sale_discount_paisa, pc.code
    from public.tickets t
    join public.print_batches pb on pb.id = t.batch_id
    join public.ticket_types tt on tt.id = t.ticket_type_id
    left join public.print_sellers s on s.id = t.seller_id
    left join public.promo_codes pc on pc.id = t.promo_code_id
    where t.event_id = p_event_id and t.source = 'printed'
      and (case when v_staff then true else s.user_id = auth.uid() end)
    order by t.serial_no;
end;
$$;

revoke execute on function public.printed_sale_promos(uuid, uuid),
  public.sell_printed_ticket(uuid, text, boolean, text, text, uuid)
from public, anon;
grant execute on function public.printed_sale_promos(uuid, uuid),
  public.sell_printed_ticket(uuid, text, boolean, text, text, uuid)
to authenticated, service_role;
revoke execute on function public.my_print_stock(uuid) from public, anon;
grant execute on function public.my_print_stock(uuid) to authenticated, service_role;
