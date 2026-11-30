-- =============================================================================
-- TickLO – CNIC field type in registration and ticket forms (D-095)
--
-- A form field of type 'cnic' takes a Pakistani CNIC: 13 digits, typed plain or as
-- XXXXX-XXXXXXX-X, stored as XXXXX-XXXXXXX-X (first digit 1-9). The type lists in set_session_form
-- and check_ticket_fields get 'cnic'; validate_form_answers checks and formats it.
-- =============================================================================

create or replace function public.validate_form_answers(p_fields jsonb, p_answers jsonb, p_context text)
returns jsonb
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_f jsonb;
  v_id text;
  v_type text;
  v_raw jsonb;
  v_val text;
  v_arr jsonb;
  v_out jsonb := '{}'::jsonb;
  v_answers jsonb := case when jsonb_typeof(p_answers) = 'object' then p_answers else '{}'::jsonb end;
  v_cond jsonb;
  v_cond_val jsonb;
  v_max int;
  v_min numeric;
  v_maxn numeric;
  v_num numeric;
  v_label text;
  v_shown boolean;
  v_date date;
begin
  for v_f in select * from jsonb_array_elements(coalesce(p_fields, '[]'::jsonb)) loop
    v_id := v_f ->> 'id';
    v_type := v_f ->> 'type';
    v_label := coalesce(v_f ->> 'label', v_id);
    if coalesce((v_f ->> 'hidden')::boolean, false) then
      continue;
    end if;
    -- condition: show only when an earlier field has this answer
    v_cond := v_f -> 'show_if';
    v_shown := true;
    if v_cond is not null and jsonb_typeof(v_cond) = 'object' then
      v_cond_val := v_out -> (v_cond ->> 'field');
      v_shown := case
        when v_cond_val is null then false
        when jsonb_typeof(v_cond_val) = 'array' then v_cond_val ? (v_cond ->> 'equals')
        else v_cond_val #>> '{}' = v_cond ->> 'equals'
      end;
    end if;
    if not v_shown then
      continue;
    end if;

    v_raw := v_answers -> v_id;
    if v_type = 'multi' then
      v_arr := case when jsonb_typeof(v_raw) = 'array' then v_raw else '[]'::jsonb end;
      select coalesce(jsonb_agg(distinct btrim(x)), '[]'::jsonb) into v_arr
      from jsonb_array_elements_text(v_arr) x where btrim(x) <> '';
      if jsonb_array_length(v_arr) = 0 then
        if coalesce((v_f ->> 'required')::boolean, false) then
          raise exception using message = 'TL:ANSWERS_REQUIRED', detail = format('%s: please answer "%s".', p_context, v_label);
        end if;
        continue;
      end if;
      if exists (select 1 from jsonb_array_elements_text(v_arr) x where not (coalesce(v_f -> 'options', '[]'::jsonb) ? x)) then
        raise exception using message = 'TL:ANSWERS_REQUIRED', detail = format('%s: choose from the list for "%s".', p_context, v_label);
      end if;
      v_out := v_out || jsonb_build_object(v_id, v_arr);
      continue;
    end if;

    v_val := btrim(coalesce(case when jsonb_typeof(v_raw) in ('string', 'number', 'boolean') then v_raw #>> '{}' end, ''));
    if v_val = '' then
      if coalesce((v_f ->> 'required')::boolean, false) then
        raise exception using message = 'TL:ANSWERS_REQUIRED', detail = format('%s: please answer "%s".', p_context, v_label);
      end if;
      continue;
    end if;

    v_max := case
      when v_id = 'name' then 80 when v_id = 'roll_no' then 40 when v_id = 'university' then 120
      when v_type = 'long_text' then least(coalesce(nullif(v_f ->> 'max', '')::int, 2000), 2000)
      when v_type in ('short_text') then least(coalesce(nullif(v_f ->> 'max', '')::int, 200), 300)
      else 300
    end;
    if v_type in ('short_text', 'long_text') then
      if char_length(v_val) > v_max then
        raise exception using message = 'TL:ANSWERS_REQUIRED', detail = format('%s: "%s" can be at most %s characters.', p_context, v_label, v_max);
      end if;
      if v_id = 'name' and char_length(v_val) < 2 then
        raise exception using message = 'TL:INVALID_ITEMS', detail = 'Every member needs a name.';
      end if;
      if nullif(v_f ->> 'min', '') is not null and char_length(v_val) < (v_f ->> 'min')::int then
        raise exception using message = 'TL:ANSWERS_REQUIRED', detail = format('%s: "%s" needs at least %s characters.', p_context, v_label, v_f ->> 'min');
      end if;
    elsif v_type = 'number' then
      if v_val !~ '^-?[0-9]{1,12}(\.[0-9]{1,4})?$' then
        raise exception using message = 'TL:ANSWERS_REQUIRED', detail = format('%s: "%s" must be a number.', p_context, v_label);
      end if;
      v_num := v_val::numeric;
      v_min := nullif(v_f ->> 'min', '')::numeric;
      v_maxn := nullif(v_f ->> 'max', '')::numeric;
      if (v_min is not null and v_num < v_min) or (v_maxn is not null and v_num > v_maxn) then
        raise exception using message = 'TL:ANSWERS_REQUIRED',
          detail = format('%s: "%s" must be between %s and %s.', p_context, v_label, coalesce(v_min::text, '…'), coalesce(v_maxn::text, '…'));
      end if;
    elsif v_type = 'select' then
      if not (coalesce(v_f -> 'options', '[]'::jsonb) ? v_val) then
        raise exception using message = 'TL:ANSWERS_REQUIRED', detail = format('%s: choose from the list for "%s".', p_context, v_label);
      end if;
    elsif v_type = 'yes_no' then
      if v_val not in ('yes', 'no') then
        raise exception using message = 'TL:ANSWERS_REQUIRED', detail = format('%s: answer yes or no for "%s".', p_context, v_label);
      end if;
    elsif v_type = 'email' then
      v_val := lower(v_val);
      if char_length(v_val) > 120 or v_val !~ '^[a-z0-9_''+.-]*[a-z0-9_+-]@([a-z0-9][a-z0-9-]*\.)+[a-z]{2,}$' or v_val ~ '^\.' or v_val ~ '\.\.' then
        raise exception using message = 'TL:INVALID_ITEMS', detail = format('%s: check the email for "%s".', p_context, v_label);
      end if;
    elsif v_type = 'phone' then
      if v_val !~ '^\+923[0-9]{9}$' then
        raise exception using message = 'TL:INVALID_ITEMS', detail = format('%s: "%s" must be a Pakistani mobile number (+92 3XX XXXXXXX).', p_context, v_label);
      end if;
    elsif v_type = 'cnic' then
      -- typed with or without dashes; stored as XXXXX-XXXXXXX-X
      v_val := regexp_replace(v_val, '[[:space:]]', '', 'g');
      if v_val !~ '^[1-9][0-9]{12}$' and v_val !~ '^[1-9][0-9]{4}-[0-9]{7}-[0-9]$' then
        raise exception using message = 'TL:INVALID_ITEMS', detail = format('%s: "%s" must be a CNIC number (XXXXX-XXXXXXX-X).', p_context, v_label);
      end if;
      v_val := replace(v_val, '-', '');
      v_val := substr(v_val, 1, 5) || '-' || substr(v_val, 6, 7) || '-' || substr(v_val, 13, 1);
    elsif v_type = 'url' then
      if char_length(v_val) > 300 or v_val !~* '^https?://([a-z0-9]([a-z0-9-]*[a-z0-9])?\.)+[a-z]{2,}(:[0-9]{1,5})?([/?#][^[:space:]]*)?$' then
        raise exception using message = 'TL:ANSWERS_REQUIRED', detail = format('%s: "%s" must be a full link starting with https://.', p_context, v_label);
      end if;
    elsif v_type = 'date' then
      begin
        v_date := v_val::date;
      exception when others then
        v_date := null;
      end;
      if v_date is null or v_val !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' or v_date not between date '1900-01-01' and date '2100-12-31' then
        raise exception using message = 'TL:ANSWERS_REQUIRED', detail = format('%s: "%s" must be a date.', p_context, v_label);
      end if;
    elsif v_type = 'file' then
      if v_val !~ '^[0-9a-f-]{36}/[A-Za-z0-9._-]{1,120}$' then
        raise exception using message = 'TL:ANSWERS_REQUIRED', detail = format('%s: upload the file again for "%s".', p_context, v_label);
      end if;
    end if;
    v_out := v_out || jsonb_build_object(v_id, v_val);
  end loop;
  return v_out;
end;
$$;

create or replace function public.set_session_form(p_session_id uuid, p_form jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_session public.event_sessions;
  v_org uuid;
  v_old jsonb;
  v_scope text;
  v_f jsonb;
  v_old_f jsonb;
  v_ids text[] := '{}';
  v_scope_ids text[];
  v_types text[] := array['short_text', 'long_text', 'number', 'select', 'multi', 'yes_no', 'email', 'phone', 'url', 'date', 'file', 'cnic'];
  v_builtin_types jsonb := '{"name": "short_text", "phone": "phone", "email": "email", "roll_no": "short_text", "university": "short_text"}'::jsonb;
  v_total int := 0;
  v_has_regs boolean;
  v_opt text;
  v_cond jsonb;
  v_target jsonb;
begin
  select * into v_session from public.event_sessions where id = p_session_id for update;
  if not found then
    raise exception using message = 'TL:NOT_FOUND', detail = 'Session not found.';
  end if;
  select e.org_id into v_org from public.events e where e.id = v_session.event_id;
  if not public.is_org_staff(v_org) then
    raise exception using message = 'TL:FORBIDDEN', detail = 'Only organizers of this society can change this.';
  end if;
  if v_session.kind <> 'competition' then
    raise exception using message = 'TL:INVALID_STATE', detail = 'Registration forms are for competitions.';
  end if;
  if jsonb_typeof(p_form) <> 'object' or jsonb_typeof(p_form -> 'member') <> 'array' or jsonb_typeof(p_form -> 'team') <> 'array' then
    raise exception using message = 'TL:INVALID_FORM', detail = 'The form is not valid.';
  end if;

  foreach v_scope in array array['member', 'team'] loop
    v_scope_ids := '{}';
    for v_f in select * from jsonb_array_elements(p_form -> v_scope) loop
      v_total := v_total + 1;
      if coalesce(v_f ->> 'id', '') !~ '^[a-z0-9_]{1,40}$' or (v_f ->> 'id') = any (v_ids) then
        raise exception using message = 'TL:INVALID_FORM', detail = 'Every field needs its own id.';
      end if;
      if not ((v_f ->> 'type') = any (v_types)) then
        raise exception using message = 'TL:INVALID_FORM', detail = format('"%s" has an unknown type.', v_f ->> 'label');
      end if;
      if char_length(btrim(coalesce(v_f ->> 'label', ''))) not between 1 and 120 or char_length(coalesce(v_f ->> 'help', '')) > 300 then
        raise exception using message = 'TL:INVALID_FORM', detail = 'Every field needs a label (up to 120 characters) and a short help text (up to 300).';
      end if;
      if v_builtin_types ? (v_f ->> 'id') and (v_scope <> 'member' or v_builtin_types ->> (v_f ->> 'id') <> v_f ->> 'type') then
        raise exception using message = 'TL:INVALID_FORM', detail = format('"%s" is a built-in member detail and keeps its type.', v_f ->> 'label');
      end if;
      if (v_f ->> 'type') in ('select', 'multi') then
        if jsonb_typeof(v_f -> 'options') <> 'array' or jsonb_array_length(v_f -> 'options') not between 1 and 20 then
          raise exception using message = 'TL:INVALID_FORM', detail = format('"%s" needs 1 to 20 options.', v_f ->> 'label');
        end if;
        for v_opt in select * from jsonb_array_elements_text(v_f -> 'options') loop
          if char_length(btrim(v_opt)) not between 1 and 100 then
            raise exception using message = 'TL:INVALID_FORM', detail = format('Options of "%s" must be 1 to 100 characters.', v_f ->> 'label');
          end if;
        end loop;
      end if;
      v_cond := v_f -> 'show_if';
      if v_cond is not null and jsonb_typeof(v_cond) <> 'null' then
        select f into v_target from jsonb_array_elements(p_form -> v_scope) f where f ->> 'id' = v_cond ->> 'field';
        if not ((v_cond ->> 'field') = any (v_scope_ids)) or (v_target ->> 'type') not in ('select', 'multi', 'yes_no')
           or coalesce(v_cond ->> 'equals', '') = '' then
          raise exception using message = 'TL:INVALID_FORM',
            detail = format('"%s" can only depend on an earlier choice question in the same part.', v_f ->> 'label');
        end if;
      end if;
      v_ids := v_ids || (v_f ->> 'id');
      v_scope_ids := v_scope_ids || (v_f ->> 'id');
    end loop;
  end loop;
  if v_total > 25 then
    raise exception using message = 'TL:INVALID_FORM', detail = 'A form can have at most 25 fields.';
  end if;
  if not exists (
    select 1 from jsonb_array_elements(p_form -> 'member') f
    where f ->> 'id' = 'name' and coalesce((f ->> 'required')::boolean, false) and not coalesce((f ->> 'hidden')::boolean, false)
  ) then
    raise exception using message = 'TL:INVALID_FORM', detail = 'Full name is always asked and required.';
  end if;

  -- once people registered: keep their answers meaningful
  v_has_regs := exists (select 1 from public.team_registrations r where r.session_id = p_session_id and r.status in ('pending', 'approved'));
  if v_has_regs then
    v_old := public.session_form(v_session);
    foreach v_scope in array array['member', 'team'] loop
      for v_old_f in select * from jsonb_array_elements(v_old -> v_scope) loop
        select f into v_f from jsonb_array_elements(p_form -> v_scope) f where f ->> 'id' = v_old_f ->> 'id';
        if v_f is null then
          raise exception using message = 'TL:FORM_LOCKED',
            detail = format('People have registered, so "%s" cannot be removed. Hide it instead.', v_old_f ->> 'label');
        end if;
        if v_f ->> 'type' <> v_old_f ->> 'type' then
          raise exception using message = 'TL:FORM_LOCKED',
            detail = format('People have registered, so the type of "%s" cannot change.', v_old_f ->> 'label');
        end if;
        if coalesce((v_f ->> 'required')::boolean, false) and not coalesce((v_f ->> 'hidden')::boolean, false)
           and (not coalesce((v_old_f ->> 'required')::boolean, false) or coalesce((v_old_f ->> 'hidden')::boolean, false)) then
          raise exception using message = 'TL:FORM_LOCKED',
            detail = format('People have registered, so "%s" cannot become required now.', v_f ->> 'label');
        end if;
        v_f := null;
      end loop;
      for v_f in select * from jsonb_array_elements(p_form -> v_scope) loop
        if not exists (select 1 from jsonb_array_elements(v_old -> v_scope) o where o ->> 'id' = v_f ->> 'id')
           and coalesce((v_f ->> 'required')::boolean, false) and not coalesce((v_f ->> 'hidden')::boolean, false) then
          raise exception using message = 'TL:FORM_LOCKED',
            detail = format('People have registered, so the new field "%s" must be optional.', v_f ->> 'label');
        end if;
      end loop;
    end loop;
  end if;

  update public.event_sessions
  set form = jsonb_build_object('member', p_form -> 'member', 'team', p_form -> 'team'),
      member_required = coalesce((
        select array_agg(f ->> 'id' order by f ->> 'id') from jsonb_array_elements(p_form -> 'member') f
        where f ->> 'id' in ('phone', 'email', 'roll_no', 'university')
          and coalesce((f ->> 'required')::boolean, false) and not coalesce((f ->> 'hidden')::boolean, false)
      ), '{}')
  where id = p_session_id;
end;
$$;

create or replace function public.check_ticket_fields(p_fields jsonb)
returns void
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_f jsonb;
  v_ids text[] := '{}';
  v_types text[] := array['short_text', 'long_text', 'number', 'select', 'multi', 'yes_no', 'email', 'phone', 'url', 'date', 'file', 'cnic'];
  v_builtin_types jsonb := '{"name": "short_text", "phone": "phone", "email": "email", "roll_no": "short_text", "university": "short_text"}'::jsonb;
  v_opt text;
  v_target jsonb;
begin
  if jsonb_typeof(p_fields) <> 'array' then
    raise exception using message = 'TL:INVALID_FORM', detail = 'The form is not valid.';
  end if;
  if jsonb_array_length(p_fields) > 25 then
    raise exception using message = 'TL:INVALID_FORM', detail = 'A form can have at most 25 fields.';
  end if;
  for v_f in select * from jsonb_array_elements(p_fields) loop
    if coalesce(v_f ->> 'id', '') !~ '^[a-z0-9_]{1,40}$' or (v_f ->> 'id') = any (v_ids) then
      raise exception using message = 'TL:INVALID_FORM', detail = 'Every field needs its own id.';
    end if;
    if not ((v_f ->> 'type') = any (v_types)) then
      raise exception using message = 'TL:INVALID_FORM', detail = format('"%s" has an unknown type.', v_f ->> 'label');
    end if;
    if char_length(btrim(coalesce(v_f ->> 'label', ''))) not between 1 and 120 or char_length(coalesce(v_f ->> 'help', '')) > 300 then
      raise exception using message = 'TL:INVALID_FORM', detail = 'Every field needs a label (up to 120 characters) and a short help text (up to 300).';
    end if;
    if v_builtin_types ? (v_f ->> 'id') and v_builtin_types ->> (v_f ->> 'id') <> v_f ->> 'type' then
      raise exception using message = 'TL:INVALID_FORM', detail = format('"%s" is a built-in detail and keeps its type.', v_f ->> 'label');
    end if;
    if (v_f ->> 'type') in ('select', 'multi') then
      if jsonb_typeof(v_f -> 'options') <> 'array' or jsonb_array_length(v_f -> 'options') not between 1 and 20 then
        raise exception using message = 'TL:INVALID_FORM', detail = format('"%s" needs 1 to 20 options.', v_f ->> 'label');
      end if;
      for v_opt in select * from jsonb_array_elements_text(v_f -> 'options') loop
        if char_length(btrim(v_opt)) not between 1 and 100 then
          raise exception using message = 'TL:INVALID_FORM', detail = format('Options of "%s" must be 1 to 100 characters.', v_f ->> 'label');
        end if;
      end loop;
    end if;
    if v_f -> 'show_if' is not null and jsonb_typeof(v_f -> 'show_if') = 'object' then
      select f into v_target from jsonb_array_elements(p_fields) f where f ->> 'id' = v_f -> 'show_if' ->> 'field';
      if not ((v_f -> 'show_if' ->> 'field') = any (v_ids)) or (v_target ->> 'type') not in ('select', 'multi', 'yes_no')
         or coalesce(v_f -> 'show_if' ->> 'equals', '') = '' then
        raise exception using message = 'TL:INVALID_FORM', detail = format('"%s" can only depend on an earlier choice question.', v_f ->> 'label');
      end if;
    end if;
    v_ids := v_ids || (v_f ->> 'id');
  end loop;
end;
$$;
