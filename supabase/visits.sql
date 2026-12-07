-- 2026-12-07: visit counter. One number that goes up each time the page loads.
-- Anyone (also not logged in) can add 1; only admins can read the number. Nobody can set it directly.
create table public.visit_counter (
  id boolean primary key default true check (id),
  count bigint not null default 0
);
insert into public.visit_counter default values;

alter table public.visit_counter enable row level security;
revoke all on public.visit_counter from anon, authenticated;

create function public.bump_visits()
returns void language sql security definer set search_path = ''
as $$ update public.visit_counter set count = count + 1 where id; $$;

create function public.get_visits()
returns bigint language plpgsql stable security definer set search_path = ''
as $$
begin
  if not public.is_admin() then raise exception 'Kun for admin'; end if;
  return (select count from public.visit_counter where id);
end;
$$;

revoke execute on function public.bump_visits(), public.get_visits() from public;
grant execute on function public.bump_visits() to anon, authenticated;
grant execute on function public.get_visits() to authenticated;

select (select count from public.visit_counter) as visits;
