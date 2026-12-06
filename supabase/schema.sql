-- Zwei drinks quiz: tables and access rules. Supabase project jvflejeapjixlmvlefgt.
-- Logins are by name ("alex" signs in as alex@zwei.example). Accounts are made in
-- the dashboard (Authentication, Add user); sign-up is off. Members read the drinks;
-- only admins add, change or delete them.

create table public.members (
  id uuid primary key references auth.users on delete cascade,
  name text not null check (char_length(name) between 1 and 40),
  is_admin boolean not null default false
);

create table public.drinks (
  id uuid primary key default gen_random_uuid(),
  name text not null unique check (char_length(name) between 1 and 80),
  category text not null check (char_length(category) between 1 and 40),
  ingredients text[] not null default '{}' check (cardinality(ingredients) <= 20),
  method text not null default '' check (char_length(method) <= 200),
  garnish text not null default '' check (char_length(garnish) <= 100),
  typical boolean not null default false,
  sort integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  updated_by uuid default auth.uid() references public.members on delete set null
);

create function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.members (id, name)
  values (new.id, coalesce(nullif(new.raw_user_meta_data ->> 'name', ''), initcap(split_part(new.email, '@', 1))));
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

create function public.is_member()
returns boolean language sql stable security definer set search_path = ''
as $$ select exists (select 1 from public.members m where m.id = auth.uid()); $$;

create function public.is_admin()
returns boolean language sql stable security definer set search_path = ''
as $$ select coalesce((select m.is_admin from public.members m where m.id = auth.uid()), false); $$;

create function public.touch_drink()
returns trigger language plpgsql set search_path = ''
as $$
begin
  new.updated_at := now();
  new.updated_by := auth.uid();
  new.created_at := old.created_at;
  return new;
end;
$$;

create trigger drinks_touch
  before update on public.drinks
  for each row execute function public.touch_drink();

alter table public.members enable row level security;
alter table public.drinks enable row level security;

revoke all on public.members, public.drinks from anon, authenticated;
grant select on public.members to authenticated;
grant select, insert, update, delete on public.drinks to authenticated;
revoke execute on function public.is_member(), public.is_admin() from public, anon;
grant execute on function public.is_member(), public.is_admin() to authenticated;
revoke execute on function public.handle_new_user(), public.touch_drink() from public, anon, authenticated;

create policy "members see who is in" on public.members
  for select to authenticated using (public.is_member());

create policy "members read drinks" on public.drinks
  for select to authenticated using (public.is_member());
create policy "admins add drinks" on public.drinks
  for insert to authenticated with check (public.is_admin());
create policy "admins change drinks" on public.drinks
  for update to authenticated using (public.is_admin()) with check (public.is_admin());
create policy "admins delete drinks" on public.drinks
  for delete to authenticated using (public.is_admin());
