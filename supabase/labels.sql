-- 2026-12-06: "Ny" / "Ændret" labels. Adds created_at; the 41 card drinks get a date in the past
-- so they do not all show as new. created_at can never be changed by an update.
alter table public.drinks add column created_at timestamptz not null default now();

create or replace function public.touch_drink()
returns trigger language plpgsql set search_path = ''
as $$
begin
  new.updated_at := now();
  new.updated_by := auth.uid();
  new.created_at := old.created_at;
  return new;
end;
$$;

alter table public.drinks disable trigger drinks_touch;
-- The 41 drinks on the card: dated before the 14-day window (the two junk rows were already deleted).
update public.drinks set created_at = '2026-11-01 00:00+01', updated_at = '2026-11-01 00:00+01' where true;
alter table public.drinks enable trigger drinks_touch;

select json_build_object(
  'total', (select count(*) from public.drinks),
  'new_14d', (select json_agg(name) from public.drinks where created_at > now() - interval '14 days'),
  'changed_14d', (select json_agg(name) from public.drinks where updated_at > created_at + interval '1 minute' and updated_at > now() - interval '14 days'),
  'trigger_enabled', (select tgenabled from pg_trigger where tgname = 'drinks_touch')
)::text as result;
