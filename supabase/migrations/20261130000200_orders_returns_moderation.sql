create table if not exists public.customer_orders (
  id uuid primary key default gen_random_uuid(),
  order_group_id uuid not null,
  seller_id uuid not null references auth.users (id) on delete cascade,
  buyer_id uuid not null references auth.users (id) on delete restrict,
  customer_name text not null,
  customer_phone text not null default '',
  customer_address text not null,
  payment_method text not null default 'COD',
  total_amount numeric not null check (total_amount >= 0),
  items jsonb not null default '[]'::jsonb,
  status text not null default 'Chờ xác nhận'
    check (status in ('Chờ xác nhận', 'Đang đóng gói', 'Chờ lấy hàng', 'Đang giao', 'Đã giao', 'Hoàn thành', 'Đã hủy')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists customer_orders_seller_created_idx
  on public.customer_orders (seller_id, created_at desc);
create index if not exists customer_orders_buyer_created_idx
  on public.customer_orders (buyer_id, created_at desc);
create index if not exists customer_orders_group_idx
  on public.customer_orders (order_group_id);

alter table public.customer_orders enable row level security;
grant select, insert, update on public.customer_orders to authenticated;

drop policy if exists customer_orders_buyer_insert on public.customer_orders;
create policy customer_orders_buyer_insert on public.customer_orders
  for insert to authenticated
  with check (buyer_id = auth.uid());

drop policy if exists customer_orders_participant_select on public.customer_orders;
create policy customer_orders_participant_select on public.customer_orders
  for select to authenticated
  using (
    buyer_id = auth.uid()
    or seller_id = auth.uid()
    or coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin'
  );

drop policy if exists customer_orders_seller_update on public.customer_orders;
create policy customer_orders_seller_update on public.customer_orders
  for update to authenticated
  using (seller_id = auth.uid() or coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin')
  with check (seller_id = auth.uid() or coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin');

create table if not exists public.return_requests (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null unique references public.customer_orders (id) on delete cascade,
  buyer_id uuid not null references auth.users (id) on delete cascade,
  seller_id uuid not null references auth.users (id) on delete cascade,
  reason text not null,
  details text not null default '',
  status text not null default 'Mới tiếp nhận'
    check (status in ('Mới tiếp nhận', 'Đang xem xét', 'Chấp nhận trả hàng', 'Đã hoàn tiền', 'Từ chối')),
  admin_note text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists return_requests_status_created_idx
  on public.return_requests (status, created_at desc);

alter table public.return_requests enable row level security;
grant select, insert, update on public.return_requests to authenticated;

drop policy if exists return_requests_buyer_insert on public.return_requests;
create policy return_requests_buyer_insert on public.return_requests
  for insert to authenticated
  with check (
    buyer_id = auth.uid()
    and exists (
      select 1 from public.customer_orders orders
      where orders.id = order_id
        and orders.buyer_id = auth.uid()
        and orders.status in ('Đã giao', 'Hoàn thành')
        and orders.seller_id = seller_id
    )
  );

drop policy if exists return_requests_participant_select on public.return_requests;
create policy return_requests_participant_select on public.return_requests
  for select to authenticated
  using (
    buyer_id = auth.uid()
    or seller_id = auth.uid()
    or coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin'
  );

drop policy if exists return_requests_admin_update on public.return_requests;
create policy return_requests_admin_update on public.return_requests
  for update to authenticated
  using (coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin')
  with check (coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin');

create table if not exists public.product_reports (
  id uuid primary key default gen_random_uuid(),
  product_id bigint not null references public.products (id) on delete cascade,
  seller_id uuid references auth.users (id) on delete set null,
  reporter_id uuid not null references auth.users (id) on delete cascade,
  reason text not null,
  details text not null default '',
  status text not null default 'Mới tiếp nhận'
    check (status in ('Mới tiếp nhận', 'Đang xem xét', 'Đã xử lý', 'Từ chối')),
  admin_note text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists product_reports_status_created_idx
  on public.product_reports (status, created_at desc);

alter table public.product_reports enable row level security;
grant select, insert, update on public.product_reports to authenticated;

drop policy if exists product_reports_reporter_insert on public.product_reports;
create policy product_reports_reporter_insert on public.product_reports
  for insert to authenticated
  with check (
    reporter_id = auth.uid()
    and exists (
      select 1 from public.products product
      where product.id = product_id
        and product.seller_id is not distinct from seller_id
    )
  );

drop policy if exists product_reports_participant_select on public.product_reports;
create policy product_reports_participant_select on public.product_reports
  for select to authenticated
  using (
    reporter_id = auth.uid()
    or seller_id = auth.uid()
    or coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin'
  );

drop policy if exists product_reports_admin_update on public.product_reports;
create policy product_reports_admin_update on public.product_reports
  for update to authenticated
  using (coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin')
  with check (coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin');

alter table public.products
  add column if not exists is_active boolean not null default true;

drop policy if exists products_public_read on public.products;
create policy products_public_read on public.products
  for select to anon, authenticated
  using (
    is_active
    or seller_id = auth.uid()
    or coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin'
  );

drop policy if exists products_admin_update on public.products;
create policy products_admin_update on public.products
  for update to authenticated
  using (coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin')
  with check (coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin');
