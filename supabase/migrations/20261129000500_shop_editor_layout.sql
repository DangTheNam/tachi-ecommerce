alter table public.shops
  add column if not exists promo_banner_url text,
  add column if not exists layout_sections jsonb not null default
    '[{"id":"coupon","enabled":true},{"id":"flash","enabled":true},{"id":"recommendations","enabled":true},{"id":"awards","enabled":true},{"id":"banner","enabled":true},{"id":"categories","enabled":true},{"id":"products","enabled":true}]'::jsonb;
