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
grant select, insert, update to authenticated;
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

-- ตัวอย่างร้านกลาง: ให้ผู้ใช้ทุกคนเห็นชุดเดียวกัน
insert into public.shops (id,name,category,landmark,menu,lat,lng,first,status,orders,img,owner) values
('s1','ก๋วยเตี๋ยวเรือป้าจันทร์','ก๋วยเตี๋ยว','เพิงไม้สีเขียว หน้าวัดป่าเลไลยก์','ก๋วยเตี๋ยวเรือน้ำตก · กากหมูเจียว',14.4779,100.1134,'พี่แป้ง','open',24,'https://images.unsplash.com/photo-1569718212165-3a8278d5f624?w=500&auto=format&fit=crop&q=80','seed'),
('s2','ข้าวแกงบ้านสวนยายอ้อย','ข้าวแกง','บ้านไม้ใต้ต้นมะขาม ปากซอยสวนแตง','แกงคั่วหอยขม · หมูหวาน',14.4694,100.1228,'น้องบีม','open',108,'https://images.unsplash.com/photo-1547592180-85f173990554?w=500&auto=format&fit=crop&q=80','seed'),
('s3','หมูปิ้งเตาถ่านลุงดำ','ปิ้งย่าง','รถเข็นหน้าตลาดเก่า ใกล้หอนาฬิกา','หมูปิ้งนมสด · ข้าวเหนียวร้อนๆ',14.4811,100.1261,'พี่อาร์ต','open',57,'https://images.unsplash.com/photo-1529042410759-befb1204b468?w=500&auto=format&fit=crop&q=80','seed')
on conflict (id) do nothing;

do $$ begin
  alter publication supabase_realtime add table public.shops;
exception when duplicate_object then null;
end $$;
