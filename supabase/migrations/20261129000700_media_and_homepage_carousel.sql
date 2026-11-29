alter table public.products
  add column if not exists video_url text not null default '';

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'product-images',
  'product-images',
  true,
  52428800,
  array[
    'image/jpeg',
    'image/png',
    'image/webp',
    'image/gif',
    'video/mp4',
    'video/webm'
  ]
)
on conflict (id) do update
set public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

create table if not exists public.homepage_banners (
  id uuid primary key default gen_random_uuid(),
  title text not null default '',
  subtitle text not null default '',
  image_url text not null,
  button_label text not null default '',
  target_url text not null default '',
  sort_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.homepage_banners enable row level security;
grant select on table public.homepage_banners to anon, authenticated;
grant insert, update, delete on table public.homepage_banners to authenticated;

drop policy if exists homepage_banners_public_read on public.homepage_banners;
create policy homepage_banners_public_read on public.homepage_banners
  for select to anon, authenticated
  using (
    is_active
    or coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin'
  );

drop policy if exists homepage_banners_admin_insert on public.homepage_banners;
create policy homepage_banners_admin_insert on public.homepage_banners
  for insert to authenticated
  with check (coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin');

drop policy if exists homepage_banners_admin_update on public.homepage_banners;
create policy homepage_banners_admin_update on public.homepage_banners
  for update to authenticated
  using (coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin')
  with check (coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin');

drop policy if exists homepage_banners_admin_delete on public.homepage_banners;
create policy homepage_banners_admin_delete on public.homepage_banners
  for delete to authenticated
  using (coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin');

create index if not exists homepage_banners_active_order_idx
  on public.homepage_banners (is_active, sort_order, created_at);
