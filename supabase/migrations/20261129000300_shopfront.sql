alter table public.shops
  add column if not exists logo_url text,
  add column if not exists banner_url text,
  add column if not exists theme_color text not null default '#137c82';

grant select on table public.shops to anon;

do $$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public' and tablename = 'shops' and policyname = 'shops_public_read'
  ) then
    create policy shops_public_read on public.shops
      for select to anon, authenticated using (true);
  end if;
end
$$;
