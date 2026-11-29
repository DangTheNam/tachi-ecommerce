create table if not exists public.shop_conversations (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null references public.shops (id) on delete cascade,
  buyer_id uuid not null references auth.users (id) on delete cascade,
  buyer_name text not null default '',
  last_message text not null default '',
  last_message_at timestamptz,
  last_sender_id uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  unique (shop_id, buyer_id)
);

create table if not exists public.shop_messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.shop_conversations (id) on delete cascade,
  sender_id uuid not null references auth.users (id) on delete cascade,
  body text not null check (char_length(body) between 1 and 2000),
  created_at timestamptz not null default now()
);

alter table public.shop_conversations enable row level security;
alter table public.shop_messages enable row level security;

grant select, insert on public.shop_conversations to authenticated;
grant select, insert on public.shop_messages to authenticated;

drop policy if exists shops_public_read_authenticated on public.shops;
create policy shops_public_read_authenticated on public.shops
  for select to authenticated using (true);

drop policy if exists shop_conversations_participant_read on public.shop_conversations;
create policy shop_conversations_participant_read on public.shop_conversations
  for select to authenticated
  using (
    buyer_id = auth.uid()
    or exists (
      select 1 from public.shops s
      where s.id = shop_conversations.shop_id and s.owner_id = auth.uid()
    )
  );

drop policy if exists shop_conversations_buyer_insert on public.shop_conversations;
create policy shop_conversations_buyer_insert on public.shop_conversations
  for insert to authenticated
  with check (buyer_id = auth.uid());

drop policy if exists shop_messages_participant_read on public.shop_messages;
create policy shop_messages_participant_read on public.shop_messages
  for select to authenticated
  using (
    exists (
      select 1 from public.shop_conversations c
      where c.id = shop_messages.conversation_id
        and (
          c.buyer_id = auth.uid()
          or exists (
            select 1 from public.shops s
            where s.id = c.shop_id and s.owner_id = auth.uid()
          )
        )
    )
  );

drop policy if exists shop_messages_participant_insert on public.shop_messages;
create policy shop_messages_participant_insert on public.shop_messages
  for insert to authenticated
  with check (
    sender_id = auth.uid()
    and exists (
      select 1 from public.shop_conversations c
      where c.id = shop_messages.conversation_id
        and (
          c.buyer_id = auth.uid()
          or exists (
            select 1 from public.shops s
            where s.id = c.shop_id and s.owner_id = auth.uid()
          )
        )
    )
  );

create index if not exists shop_conversations_shop_activity_idx
  on public.shop_conversations (shop_id, last_message_at desc);
create index if not exists shop_conversations_buyer_activity_idx
  on public.shop_conversations (buyer_id, last_message_at desc);
create index if not exists shop_messages_conversation_created_idx
  on public.shop_messages (conversation_id, created_at);

create or replace function public.update_shop_conversation_last_message()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
begin
  update public.shop_conversations
  set last_message = new.body,
      last_message_at = new.created_at,
      last_sender_id = new.sender_id
  where id = new.conversation_id;
  return new;
end;
$$;

revoke all on function public.update_shop_conversation_last_message() from public;

drop trigger if exists shop_messages_update_conversation on public.shop_messages;
create trigger shop_messages_update_conversation
  after insert on public.shop_messages
  for each row execute function public.update_shop_conversation_last_message();
