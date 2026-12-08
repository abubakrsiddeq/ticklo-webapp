create or replace function public.my_print_balance(p_event_id uuid)
returns bigint
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_seller_id uuid;
  v_expected bigint;
  v_received bigint;
begin
  if not public.can_sell_printed(p_event_id, auth.uid()) then
    raise exception using message = 'TL:FORBIDDEN', detail = 'You are not a seller for this event.';
  end if;

  select s.id into v_seller_id
  from public.print_sellers s
  where s.event_id = p_event_id and s.user_id = auth.uid();

  if v_seller_id is null then
    return null;
  end if;

  select coalesce(sum(coalesce(t.sale_price_paisa, tt.price_paisa)), 0)
  into v_expected
  from public.tickets t
  join public.ticket_types tt on tt.id = t.ticket_type_id
  where t.event_id = p_event_id
    and t.source = 'printed'
    and t.seller_id = v_seller_id
    and t.sale_status = 'sold';

  select coalesce(sum(c.amount_paisa), 0)
  into v_received
  from public.print_cash_entries c
  where c.event_id = p_event_id and c.seller_id = v_seller_id;

  return v_expected - v_received;
end;
$$;

revoke execute on function public.my_print_balance(uuid) from public, anon;
grant execute on function public.my_print_balance(uuid) to authenticated, service_role;
