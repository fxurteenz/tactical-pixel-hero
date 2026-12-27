# Tactical Hero (Roblox 2D Pixel Art Roguelite)

เกม **2D Pixel Art Roguelite Auto-Battler** มุมสูงบน Roblox (ใช้ GUI 100% ทั้งเกม แนวนอนเท่านั้น) ผู้เล่นจัดทีมผู้กล้าต่างโลก (5 เผ่า × 5 คลาส) ลงตาราง `7×7` และเลือกสกิลติดตัวเพื่อลุย 4 แมพ 50 ด่าน

---

## เอกสาร Contract กลางของทีม (เริ่มอ่านที่นี่ก่อนทำงาน)

| เอกสาร | สำหรับใคร | เนื้อหาหลัก |
| :--- | :--- | :--- |
| [docs/DESIGN_CONTRACT.md](docs/DESIGN_CONTRACT.md) | Designer, Pixel Artist, UI/UX, Frontend | สเปกขนาดภาพ `480×224` (`288×200` safe zone), ตาราง `18×18`, มาตรฐาน Spritesheet 6 แถว, พาเลตสี, Wireframe หน้า 0→3, กฎ Roblox Compliance |
| [docs/ARCHITECTURE_CONTRACT.md](docs/ARCHITECTURE_CONTRACT.md) | Client / Server Programmers | โครงสร้าง `src/` (1:1 กับ Roblox Studio), Fusion 0.3 + Imperative 2D Engine, `DisplayOrder`, Luau Type Contracts (`Types.luau`), API Client↔Server, Git Workflow |

---

## เอกสารออกแบบต้นฉบับในโปรเจกต์

- [docs/สรุประบบเกม/สรุประบบเกม.md](docs/สรุประบบเกม/สรุประบบเกม.md) — กติกาหลัก วงจรการเล่น ระบบสกิล การเซฟ และเศรษฐกิจเกม
- [docs/MoodBoard.md](docs/MoodBoard.md) — ธีม แมพ 4 โซน มอนสเตอร์ บอส จอมมาร และพาเลตสี
- [docs/README.md](docs/README.md) — รายละเอียดไฟล์ฉากแมพ 1 (27 ไฟล์), พิกัดตารางสนามสู้ และสูตรการย่อขยาย
- [docs/HEROES_HUMAN.md](docs/HEROES_HUMAN.md) — ภาพ ค่าสถานะ แพทเทิร์น และเอฟเฟกต์ของฮีโร่มนุษย์ 5 คลาส
- [docs/MONSTERS_MAP01.md](docs/MONSTERS_MAP01.md) — ภาพ ค่าสถานะ ด่าน และเอฟเฟกต์ของมอนสเตอร์แมพ 1
- [docs/ชีตนับด่าน แมพ บอส และภาพแมพ.xlsx](docs/ชีตนับด่าน%20แมพ%20บอส%20และภาพแมพ.xlsx) — ตารางนับด่าน บอส และรายการภาพฉาก
- [docs/ลิสต์สกิลติดตัว.xlsx](docs/ลิสต์สกิลติดตัว.xlsx) — รายการสกิลติดตัว 36 ชิ้น (MVP 13 ชิ้น) กติกา และคอมโบ

---

## โครงสร้างโปรเจกต์

```text
tactical hero/
├── docs/       # เอกสารออกแบบ, MoodBoard, ตารางข้อมูล และ Contract กลาง
└── src/        # (Milestone 1+) โค้ด Luau แยกตาม Service ของ Roblox Studio (ไม่ใช้ Rojo)
    ├── ReplicatedStorage/
    ├── StarterPlayerScripts/
    └── ServerScriptService/
```

## ข้อตกลงเร็วสำหรับทุกคนที่ Clone โปรเจกต์

1. อ่าน [docs/DESIGN_CONTRACT.md](docs/DESIGN_CONTRACT.md) และ [docs/ARCHITECTURE_CONTRACT.md](docs/ARCHITECTURE_CONTRACT.md) ก่อนเริ่มสร้างไฟล์หรือวาด Asset
2. **ห้ามฮาร์ดโค้ด** `rbxassetid://...`, ข้อความบนหน้าจอ, หรือสีหลักลงในสคริปต์หน้าจอ — ให้เก็บผ่าน `AssetRegistry.luau`, `Localization.luau`, และ `Theme.luau`
3. ทุกไฟล์ภาพ PNG ที่อัปโหลดขึ้น Roblox ต้องไม่เกิน **`1024×1024 px`** และตั้ง `ResampleMode = Pixelated`
4. หากมีการแก้สเปกหรือโครงสร้างข้อมูลกลาง ต้องอัปเดตเอกสาร Contract ใน `docs/` ไปพร้อมกับโค้ดใน PR เดียวกัน
