-- เพิ่มประเภทอาหารให้ร้าน และจัดหมวดข้อมูลเดิม
alter table public.shops add column if not exists category text not null default 'อื่นๆ';
update public.shops set category = case
  when name ilike '%ก๋วยเตี๋ยว%' then 'ก๋วยเตี๋ยว'
  when name ilike '%ข้าวแกง%' then 'ข้าวแกง'
  when name ilike '%หมูปิ้ง%' or name ilike '%ปิ้งย่าง%' then 'ปิ้งย่าง'
  else category
end;