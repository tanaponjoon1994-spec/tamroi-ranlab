# เปิดแชร์หมุดร้านแบบเรียลไทม์

สร้างโปรเจ็กต์ Supabase `tamroi-ranlab` แล้วและใส่ Project URL กับ Publishable key ใน `supabase-config.js` เรียบร้อย ตาราง `shops`, RLS policies, ระยะห่างขั้นต่ำ 50 เมตร, ร้านตัวอย่าง และ Realtime ถูกสร้างในฐานข้อมูลแล้ว

## ตั้งค่า Supabase

1. เปิด **Authentication → Sign In / Providers → Allow anonymous sign-ins** แล้ว และเปิดรับผู้ใช้ใหม่สำหรับบัญชีทดลอง.
2. Project URL และ Publishable key ถูกบันทึกไว้แล้วใน `supabase-config.js`.
3. เปิดเว็บผ่านโฮสต์ HTTPS หรือ localhost แล้วรีเฟรช สถานะบนหน้าแผนที่ควรขึ้น “แชร์เรียลไทม์แล้ว”. ส่ง URL เดียวกันให้เพื่อนใช้.

คีย์ Publishable ใช้ในหน้าเว็บได้เมื่อเปิด RLS ตาม SQL นี้แล้ว ห้ามใช้ `service_role` key ในเบราว์เซอร์

## ขอบเขตข้อมูลตอนนี้

- บัญชีทดลองใช้ Supabase anonymous auth เพื่อให้แต่ละเครื่องมีตัวตนและบันทึกเจ้าของหมุดได้ ชื่อเล่นกับเบอร์โทรยังเป็นข้อมูลจำลองในเครื่อง และ **เบอร์โทรยังไม่ได้ยืนยัน**.
- หมุดร้านแชร์ผ่านฐานข้อมูลและ Realtime. ออเดอร์กับกระเป๋าเงินยังอยู่ใน LocalStorage จึงยังไม่แชร์ข้ามอุปกรณ์.
- รูปหน้าร้านเก็บใน Supabase Storage bucket แบบ private (JPEG ไม่เกิน 2 MB/รูป) และแอปโหลดรูปผ่าน authenticated session. บัญชีที่เข้าใช้แอปได้ดูรูปได้; อัปโหลด/ลบได้เฉพาะโฟลเดอร์ของเจ้าของบัญชี. SQL migration อยู่ใน `supabase-photo-storage.sql`.
- Anonymous sign-in เปิดให้สร้างบัญชีได้โดยไม่ยืนยันตัวตน ควรใช้กับกลุ่มทดลองก่อน และตั้ง CAPTCHA/rate limits ก่อนเปิดสาธารณะ.
