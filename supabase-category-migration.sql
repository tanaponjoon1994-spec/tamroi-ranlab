-- เพิ่มประเภทอาหารให้ร้าน และกำหนดข้อมูลร้านเดิมเป็น 'อื่นๆ'
alter table public.shops add column if not exists category text not null default 'อื่นๆ';
update public.shops set category = case id
  when 's1' then 'ก๋วยเตี๋ยว'
  when 's2' then 'ข้าวแกง'
  when 's3' then 'ปิ้งย่าง'
  else category
end;