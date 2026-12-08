-- D-142: the app's "Update required" and "Quick maintenance" screens.
-- Two optional settings on the one site_settings row. Only the mobile app
-- reads them; the website ignores them (it reads its own columns by name).
--   app_min_build:   app builds below this number must update (null = off)
--   app_maintenance: a short message; while set, the app shows the
--                    maintenance screen with "Open my saved tickets" (null = off)

alter table public.site_settings
  add column if not exists app_min_build integer,
  add column if not exists app_maintenance text;

alter table public.site_settings
  add constraint site_settings_app_min_build check (app_min_build is null or app_min_build >= 0),
  add constraint site_settings_app_maintenance_len check (app_maintenance is null or char_length(app_maintenance) <= 300);

create or replace function public.admin_save_app_gate(p_min_build integer, p_maintenance text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_text text := nullif(trim(coalesce(p_maintenance, '')), '');
begin
  if not public.is_admin() then
    raise exception using message = 'TL:FORBIDDEN', detail = 'Admins only.';
  end if;
  if p_min_build is not null and p_min_build < 0 then
    raise exception using message = 'TL:INVALID_STATE', detail = 'Enter a build number of 0 or more.';
  end if;
  update public.site_settings
  set app_min_build = p_min_build, app_maintenance = left(v_text, 300),
      updated_at = now(), updated_by = auth.uid()
  where id = 1;
  perform public.audit('site.app_gate', 'site', 'settings', jsonb_build_object('min_build', p_min_build, 'maintenance', v_text));
end;
$$;

revoke all on function public.admin_save_app_gate(integer, text) from public, anon;
grant execute on function public.admin_save_app_gate(integer, text) to authenticated, service_role;
