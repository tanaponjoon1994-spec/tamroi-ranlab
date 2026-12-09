# ตามรอยร้านลับ (TamRoi RanLab)

เว็บรุ่นทดลองสำหรับปักหมุดร้านอาหารบ้าน ๆ ในสุพรรณบุรีและฝากซื้อ

**ลิงก์ทดลอง:** https://tanaponjoon1994-spec.github.io/tamroi-ranlab/

## การเผยแพร่

GitHub Pages เผยแพร่จาก branch `main` ที่ root ของ repository ทุกครั้งที่อัปโหลดการแก้ไขขึ้น `main` ระบบจะสร้างเว็บเวอร์ชันใหม่ โดยใช้ลิงก์เดิม

## ขอบเขตข้อมูลรุ่นทดลอง

- หมุดร้านอ่านและอัปเดตผ่าน Supabase Realtime
- เข้าระบบด้วย Anonymous Sign-In; ชื่อเล่นและเบอร์โทรยังไม่ได้ยืนยันตัวตน
- ออเดอร์ กระเป๋าเงิน และรูปที่เลือกในฟอร์มยังเป็นข้อมูลจำลองที่เก็บในเบราว์เซอร์
- `supabase-config.js` มีเฉพาะ Publishable key ซึ่งออกแบบให้ใช้ในหน้าเว็บได้; ห้ามใส่ `service_role` หรือ Secret key ใน repository นี้

ดูขั้นตอนและรายละเอียดฐานข้อมูลใน [README-REALTIME.md](README-REALTIME.md)
