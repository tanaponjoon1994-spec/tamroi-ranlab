-- ตามรอยร้านลับ: รันทั้งหมดใน Supabase Dashboard > SQL Editor
create extension if not exists pgcrypto;

create table if not exists public.shops (
  id text primary key,
  name text not null,
  category text not null default 'อื่นๆ',
  landmark text not null,
  menu text not null,
  lat double precision not null check (lat between -90 and 90),
  lng double precision not null check (lng between -180 and 180),
  first text not null,
  status text not null default 'open' check (status in ('open','closed')),
  orders integer not null default 0 check (orders >= 0),
  img text,
  photos text[] not null default '{}',
  owner text,
  created_at timestamptz not null default now()
);

alter table public.shops enable row level security;
grant select, insert to authenticated;
revoke update on public.shops from authenticated;
grant update (name,category,landmark,menu,lat,lng,status,img,photos) on public.shops to authenticated;
drop policy if exists "Signed-in neighbors can see shops" on public.shops;
drop policy if exists "Users can pin shops as themselves" on public.shops;
drop policy if exists "Owners can update their shop" on public.shops;
create policy "Signed-in neighbors can see shops" on public.shops for select to authenticated using (true);
create policy "Users can pin shops as themselves" on public.shops for insert to authenticated with check (owner = (select auth.uid())::text);
create policy "Owners can update their shop" on public.shops for update to authenticated using (owner = (select auth.uid())::text) with check (owner = (select auth.uid())::text);

-- บังคับระยะห่าง 50 เมตรที่ฐานข้อมูลด้วย ป้องกันการข้ามการตรวจในหน้าเว็บ
create or replace function public.reject_nearby_shop_pin() returns trigger language plpgsql as $$
begin
  if exists (
    select 1 from public.shops s
    where 2 * 6371000 * asin(sqrt(least(1,
      sin(radians((s.lat-new.lat)/2))^2 + cos(radians(new.lat))*cos(radians(s.lat))*sin(radians((s.lng-new.lng)/2))^2
    ))) < 50
  ) then raise exception 'SHOP_TOO_CLOSE'; end if;
  return new;
end $$;
drop trigger if exists shops_minimum_distance on public.shops;
create trigger shops_minimum_distance before insert on public.shops for each row execute function public.reject_nearby_shop_pin();


do $$ begin
  alter publication supabase_realtime add table public.shops;
exception when duplicate_object then null;
end $$;
