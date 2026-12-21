-- Marketplace data for the TamRoi RanLab pilot.
-- Run once in Supabase Dashboard > SQL Editor. No payment provider is used.

create table if not exists public.orders (
  id text primary key,
  shop_id text not null references public.shops(id) on delete restrict,
  shop text not null,
  items text not null,
  budget numeric(10,2) not null default 0 check (budget >= 0),
  destination text not null,
  lat double precision not null check (lat between -90 and 90),
  lng double precision not null check (lng between -180 and 180),
  shop_lat double precision not null,
  shop_lng double precision not null,
  carry integer not null check (carry >= 0),
  tip integer not null check (tip in (1,2)),
  status text not null default 'รอคนรับหิ้ว' check (status in ('รอคนรับหิ้ว','กำลังไปซื้อ','กำลังนำส่ง','ส่งสำเร็จ','ร้านปิด')),
  buyer uuid not null references auth.users(id),
  runner uuid references auth.users(id),
  compensation integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists orders_status_created_idx on public.orders(status, created_at desc);
create index if not exists orders_buyer_idx on public.orders(buyer, created_at desc);
create index if not exists orders_runner_idx on public.orders(runner, created_at desc);
alter table public.orders enable row level security;
grant select on public.orders to authenticated;
revoke update on public.shops from authenticated;
grant update (name,category,landmark,menu,lat,lng,status,img,photos) on public.shops to authenticated;
revoke insert, update, delete on public.orders from anon, authenticated;
drop policy if exists "Authenticated neighbors can view pilot orders" on public.orders;
create policy "Neighbors can view open or related orders" on public.orders for select to authenticated using (status='รอคนรับหิ้ว' or buyer=(select auth.uid()) or runner=(select auth.uid()));


-- Public change notices carry no address or customer details. They let neighbors
-- refresh the RLS-filtered order list when a runner claims or completes a job.
create table if not exists public.order_events (
  id bigint generated always as identity primary key,
  order_id text not null,
  status text not null,
  created_at timestamptz not null default now()
);
alter table public.order_events enable row level security;
grant select on public.order_events to authenticated;
drop policy if exists "Neighbors can read order status notices" on public.order_events;
create policy "Neighbors can read order status notices" on public.order_events for select to authenticated using (true);
create or replace function public.publish_order_status_notice() returns trigger language plpgsql security definer set search_path=public as $$
begin
  if tg_op='INSERT' then
    insert into public.order_events(order_id,status) values(new.id,new.status);
  elsif new.status is distinct from old.status then
    insert into public.order_events(order_id,status) values(new.id,new.status);
  end if;
  return new;
end $$;
drop trigger if exists orders_publish_status_notice on public.orders;
create trigger orders_publish_status_notice after insert or update of status on public.orders for each row execute function public.publish_order_status_notice();
create table if not exists public.wallet_accounts (
  user_id uuid primary key references auth.users(id) on delete cascade,
  balance numeric(10,2) not null default 0 check (balance >= 0),
  updated_at timestamptz not null default now()
);
create table if not exists public.wallet_entries (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  order_id text references public.orders(id) on delete set null,
  kind text not null check (kind in ('referral','runner_compensation')),
  amount numeric(10,2) not null check (amount > 0),
  created_at timestamptz not null default now(),
  unique(order_id, user_id, kind)
);
alter table public.wallet_accounts enable row level security;
alter table public.wallet_entries enable row level security;
grant select on public.wallet_accounts, public.wallet_entries to authenticated;
drop policy if exists "Users can read own wallet" on public.wallet_accounts;
create policy "Users can read own wallet" on public.wallet_accounts for select to authenticated using (user_id = (select auth.uid()));
drop policy if exists "Users can read own wallet entries" on public.wallet_entries;
create policy "Users can read own wallet entries" on public.wallet_entries for select to authenticated using (user_id = (select auth.uid()));

create or replace function public.create_market_order(
  p_id text, p_shop_id text, p_items text, p_budget numeric,
  p_destination text, p_lat double precision, p_lng double precision, p_carry integer
) returns public.orders language plpgsql security definer set search_path = public, auth as $$
declare s public.shops%rowtype; result public.orders%rowtype; rate integer;
begin
  if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
  if length(trim(coalesce(p_items,'')))=0 or length(trim(coalesce(p_destination,'')))=0 or p_budget<0 or p_carry<0 then raise exception 'INVALID_ORDER'; end if;
  select * into s from public.shops where id=p_shop_id and status='open' for update;
  if not found then raise exception 'SHOP_UNAVAILABLE'; end if;
  rate := case when s.orders >= 100 then 2 else 1 end;
  insert into public.orders(id,shop_id,shop,items,budget,destination,lat,lng,shop_lat,shop_lng,carry,tip,status,buyer)
  values(p_id,s.id,s.name,trim(p_items),p_budget,trim(p_destination),p_lat,p_lng,s.lat,s.lng,p_carry,rate,'รอคนรับหิ้ว',auth.uid()) returning * into result;
  update public.shops set orders=orders+1 where id=s.id;
  return result;
end $$;

create or replace function public.claim_market_order(p_order_id text) returns public.orders language plpgsql security definer set search_path = public, auth as $$
declare result public.orders%rowtype;
begin
  if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
  update public.orders set runner=auth.uid(), status='กำลังไปซื้อ', updated_at=now()
  where id=p_order_id and status='รอคนรับหิ้ว' and runner is null and buyer<>auth.uid() returning * into result;
  if not found then raise exception 'ORDER_ALREADY_CLAIMED'; end if;
  return result;
end $$;

create or replace function public.advance_market_order(p_order_id text) returns public.orders language plpgsql security definer set search_path = public, auth as $$
declare result public.orders%rowtype; shop_owner text; amount integer;
begin
  if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
  select * into result from public.orders where id=p_order_id and runner=auth.uid() for update;
  if not found then raise exception 'NOT_ASSIGNED_TO_YOU'; end if;
  if result.status='กำลังไปซื้อ' then
    update public.orders set status='กำลังนำส่ง',updated_at=now() where id=p_order_id returning * into result;
  elsif result.status='กำลังนำส่ง' then
    update public.orders set status='ส่งสำเร็จ',updated_at=now() where id=p_order_id returning * into result;
    select owner into shop_owner from public.shops where id=result.shop_id;
    amount:=result.tip;
    if shop_owner ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
      insert into public.wallet_accounts(user_id,balance) values(shop_owner::uuid,amount)
      on conflict(user_id) do update set balance=public.wallet_accounts.balance+excluded.balance,updated_at=now();
      insert into public.wallet_entries(user_id,order_id,kind,amount) values(shop_owner::uuid,p_order_id,'referral',amount) on conflict do nothing;
    end if;
  else raise exception 'INVALID_ORDER_STATUS'; end if;
  return result;
end $$;

create or replace function public.close_market_order(p_order_id text) returns public.orders language plpgsql security definer set search_path = public, auth as $$
declare result public.orders%rowtype;
begin
  if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
  select * into result from public.orders where id=p_order_id and runner=auth.uid() and status='กำลังไปซื้อ' for update;
  if not found then raise exception 'NOT_ASSIGNED_OR_INVALID_STATUS'; end if;
  update public.shops set status='closed' where id=result.shop_id;
  update public.orders set status='ร้านปิด',compensation=15,updated_at=now() where id=p_order_id returning * into result;
  insert into public.wallet_accounts(user_id,balance) values(auth.uid(),15)
  on conflict(user_id) do update set balance=public.wallet_accounts.balance+15,updated_at=now();
  insert into public.wallet_entries(user_id,order_id,kind,amount) values(auth.uid(),p_order_id,'runner_compensation',15) on conflict do nothing;
  return result;
end $$;

revoke all on function public.create_market_order(text,text,text,numeric,text,double precision,double precision,integer) from public;
revoke all on function public.claim_market_order(text) from public;
revoke all on function public.advance_market_order(text) from public;
revoke all on function public.close_market_order(text) from public;
grant execute on function public.create_market_order(text,text,text,numeric,text,double precision,double precision,integer) to authenticated;
grant execute on function public.claim_market_order(text) to authenticated;
grant execute on function public.advance_market_order(text) to authenticated;
grant execute on function public.close_market_order(text) to authenticated;

do $$ begin
  alter publication supabase_realtime add table public.order_events;
exception when duplicate_object then null;
end $$;
do $$ begin
  alter publication supabase_realtime add table public.wallet_accounts;
exception when duplicate_object then null;
end $$;
