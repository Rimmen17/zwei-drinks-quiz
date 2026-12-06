select json_build_object(
  'drinks', (select count(*) from public.drinks),
  'typical', (select count(*) from public.drinks where typical),
  'policies', (select count(*) from pg_policies where schemaname = 'public'),
  'members', (select json_agg(json_build_object('name', name, 'admin', is_admin)) from public.members)
)::text as result;
