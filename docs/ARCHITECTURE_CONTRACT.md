# System Architecture Contract — Tactical Hero (Roblox 2D)

> **สถานะเอกสาร**: Contract กลางสำหรับทีมโปรแกรมเมอร์ (Client UI, 2D Engine, Combat Simulation, Backend/Persistence) เพื่อให้โครงสร้างโค้ด ชนิดข้อมูล และจุดเชื่อมต่อระหว่างโมดูลตรงกันทั้งทีมเมื่อ Clone จาก GitHub
>
> **เอกสารคู่ขนาน**: [DESIGN_CONTRACT.md](DESIGN_CONTRACT.md)

---

## 1. สถาปัตยกรรมและเทคโนโลยีหลัก (Tech Stack Contract)

| เลเยอร์ | เทคโนโลยีที่บังคับใช้ | เหตุผลและขอบเขต |
| :--- | :--- | :--- |
| **ภาษา** | Luau (`--!strict` ทุกไฟล์) | ตรวจจับ Type ผิดพลาดก่อนรัน และให้ทีมอ่าน Contract ชัดเจน |
| **UI Framework** | **Fusion 0.3 (`scoped` API)** | ใช้สร้าง Screens, HUD, Modals และ State Binding ที่ซับซ้อน (เช่น คลังฮีโร่, จัดสกิล 2+2 ช่อง, ร้านค้า, Localization แบบ Reactive) |
| **2D Stage & Animation Engine** | **Imperative Luau** (`RunService.RenderStepped`) | ใช้ขับ `SpritePlayer`, `StageScaler`, ฉากเดิน, สนามสู้ `15×7`, VFX และ Object Pool เพื่อความลื่น 60 FPS บนมือถือ *(ห้ามใช้ Fusion Value ขับเฟรมแอนิเมชันรายเฟรม)* |
| **Combat Simulation** | **Server-Authoritative Deterministic Luau** | Server คำนวณไฟต์ทั้ง 60 วินาทีเสร็จทันทีที่กดเริ่มสู้และบันทึกผล แล้วส่ง `CombatReplayLog` ให้ Client เล่นภาพ (กันโกงและกันออกเกมรีเซ็ตผล) |
| **Persistence** | Roblox `DataStoreService` (แนะนำผ่าน ProfileStore / Session-Locking) | เก็บ Profile ถาวร + **Active Run Snapshot** เพื่อรองรับการหลุดแล้วกลับมาเล่นต่อจุดเดิม |
| **Workflow & Sync** | **ไม่ใช้ Rojo** — เก็บโค้ดใน `src/` โครงสร้างตรง 1:1 กับ Roblox Studio | ซิงค์เข้า Studio ผ่าน Roblox Studio MCP หรือคัดลอกตรงตามโครงโฟลเดอร์ |

---

## 2. โครงสร้าง Repository และ Mapping เข้า Roblox Studio (1:1 Contract)

ทุกไฟล์ใน `src/` ต้องวางตรงตามตำแหน่ง Service ใน Roblox Studio ดังนี้:

```text
tactical hero/
├── README.md
├── .gitignore
├── assets/
│   ├── map01/                          # ไฟล์ PNG ต้นฉบับฉากแมพ 1 (27 ไฟล์) สำหรับอัปโหลดขึ้น Roblox
│   └── monsters/map01/                 # ภาพมอนสเตอร์แมพ 1 (5 ตัว) และเอฟเฟกต์ (11 ไฟล์)
├── docs/
│   ├── DESIGN_CONTRACT.md              # สเปกศิลป์, Spritesheet, Wireframe, กฎ Roblox
│   ├── ARCHITECTURE_CONTRACT.md        # เอกสารฉบับนี้ (โครงสร้างระบบ, Data/API Contract)
│   ├── README.md                       # สเปกไฟล์ฉากแมพ 1 (480x224, ตาราง 18x18)
│   ├── MoodBoard.md
│   ├── ชีตนับด่าน แมพ บอส และภาพแมพ.xlsx
│   ├── ลิสต์สกิลติดตัว.xlsx
│   └── สรุประบบเกม/
└── src/
    ├── ReplicatedStorage/
    │   ├── Packages/
    │   │   └── Fusion/                 # Fusion 0.3 library (ModuleScript tree)
    │   ├── Remotes/                    # RemoteFunction / RemoteEvent (สร้างอัตโนมัติฝั่ง Server)
    │   └── Shared/
    │       ├── Types.luau              # Type definitions กลางทั้งโปรเจกต์
    │       ├── Config/
    │       │   ├── Theme.luau          # สี, ฟอนต์, ค่า Scale 480x224 / 288x200
    │       │   ├── UiSheet.luau        # ตำแหน่งกรอบ ไอคอน และสมุดสกิลในชีต UI
    │       │   ├── AssetRegistry.luau  # ศูนย์รวม rbxassetid + Spec Spritesheet ทั้งเกม
    │       │   ├── Map01Assets.luau    # ขนาดภาพและพิกัด Atlas ของฉากแมพ 1 (ไม่เก็บ ID)
    │       │   ├── Localization.luau   # พจนานุกรม TH / EN + ฟังก์ชันแปล
    │       │   ├── CombatConfig.luau   # กติกาไฟต์ร่วม: ระเบิดพลัง, คิวอัลติ 1.2 วินาที, ค่าต่อเลเวล
    │       │   └── EconomyConfig.luau  # ค่าคงที่ราคา, เสบียง, รางวัลเงินถาวร, Robux Product IDs
    │       ├── Combat/
    │       │   ├── Targeting.luau      # เลือกเป้าใกล้สุด, นับระยะเฉียง, มุมยิง (ใช้ร่วม Server/Client)
    │       │   └── CombatSimulator.luau # คำนวณทั้งไฟต์แล้วคืน CombatReplayLog (Pure Luau ให้ Server เรียกได้เลย)
    │       └── Data/
    │           ├── HeroData.luau       # ข้อมูลฮีโร่ 25 ตัว (5 เผ่า × 5 คลาส)
    │           ├── SkillData.luau      # ข้อมูลสกิลติดตัว 36 ชิ้น (ติดแท็ก mvp = true 13 ชิ้น)
    │           ├── RunMath.luau        # ค่าที่คำนวณจากรอบเล่น (เลือดสูงสุด เสบียง ช่องสกิล) ใช้ร่วม Server/Client
    │           ├── EnemyData.luau      # ข้อมูลมอนสเตอร์ 25 + บอส 8 + จอมมาร 1 (M2+)
    │           └── StageData.luau      # โครงสร้าง 4 แมพ 50 ด่าน (M2+)
    │
    ├── StarterPlayerScripts/
    │   └── Client/
    │       ├── Main.client.luau        # Entry point เดียวของฝั่ง Client
    │       ├── Services/
    │       │   ├── EnvironmentSetup.luau   # ปิด CoreGui, ล็อกแนวนอน, ล็อกกล้อง
    │       │   ├── AudioService.luau       # จัดการ BGM / SFX ตาม Settings
    │       │   └── GameClientService.luau  # ตัวกลางคุยกับ Server ผ่าน Remotes.GameRequest
    │       ├── Engine2D/
    │       │   ├── StageScaler.luau        # คำนวณ scale = min(W/288, H/200) และพิกัดตาราง 18x18
    │       │   ├── SpritePlayer.luau       # เล่น Spritesheet 60 FPS + Flip + Wireframe Fallback
    │       │   ├── UnitStatusBar.luau      # หลอดเลือด + แสตคอัลติเหนือหัวยูนิตในไฟต์
    │       │   ├── ScreenManager.luau      # State Machine สลับ Screen, Modal Stack, Transition
    │       │   └── ObjectPool.luau         # พูลรีไซเคิล VFX / หยดเลือด / ตัวเลขดาเมจ
    │       │   ├── BattleReplayPlayer.luau # เล่นภาพไฟต์จาก CombatReplayLog
    │       │   ├── CombatVfxData.luau      # จังหวะเข้าเป้า กระสุน และลำดับภาพอัลติของแต่ละตัว
    │       └── UI/
    │           ├── AppState.luau           # ศูนย์รวม Fusion Values ฝั่ง Client
    │           ├── ShortScreen.luau        # สถานะจอเตี้ย (มือถือแนวนอน) ใช้ปรับผังหน้าจอ
    │           ├── Components/
    │           │   ├── PixelPanel.luau
    │           │   ├── PixelButton.luau
    │           │   ├── UiSkin.luau         # วางชิ้นภาพจาก UiSheet ลงบน GuiObject (มีสีสำรองเมื่อยังไม่มีภาพ)
    │           │   ├── PixelDialog.luau    # หน้าต่างกระดาษพร้อมริบบิ้นและปุ่มปิด
    │           │   ├── PixelIcon / PixelText / PixelBar / Ribbon / ResourcePill / SceneBackdrop
    │           │   ├── TopBar.luau
    │           │   ├── PatternGrid.luau
    │           │   ├── SpritePreview.luau  # Wrapper เชื่อม SpritePlayer เข้ากับ Fusion
    │           │   └── DevDebugBar.luau    # แถบทดสอบ (แสดงเฉพาะ RunService:IsStudio())
    │           ├── Modals/
    │           │   ├── SettingsModal.luau
    │           │   ├── CurrencyShopModal.luau
    │           │   ├── ConfirmModal.luau
    │           │   └── HeroDetailModal.luau    # รายละเอียดฮีโร่ลอยขึ้นเมื่อแตะการ์ด
    │           └── Screens/
    │               ├── BootScreen.luau
    │               ├── MainMenuScreen.luau
    │               ├── HeroBrowserScreen.luau
    │               ├── BattleScreen.luau      # Replay ไฟต์ + สรุปผล
    │               └── RunEntryStubScreen.luau # จุดเชื่อมต่อ Milestone 2 (RouteMapScreen)
    │
    └── ServerScriptService/            # เริ่มเชื่อมต่อเต็มรูปแบบใน Milestone 2–4
        └── Server/
            ├── Main.server.luau
            └── Services/
                ├── GameServer.luau         # ประตูเดียวของ Client: ตรวจชื่อเมธอด อาร์กิวเมนต์ และความถี่ แล้วส่งให้ GameRules
                ├── GameRules.luau          # กฎเกมทั้งหมดบน Server (รอบเล่น ร้านค้า อีเวนต์ ไฟต์ ซื้อฮีโร่) ห้าม yield
                ├── ProfileService.luau     # โหลด/เซฟ DataStore + Session Lock
                └── ProfileSchema.luau      # ซ่อมเซฟเก่าหรือเซฟที่มีข้อมูลซึ่งถูกลบออกจากเกมแล้ว
```

### กติกาการตั้งชื่อไฟล์ Script ใน Roblox Studio
- `*.client.luau` → `LocalScript`
- `*.server.luau` → `Script`
- `*.luau` (อื่นๆ ทั้งหมด) → `ModuleScript`

---

## 3. สัญญาด้าน Environment และ GUI Layering (Roblox 2D Contract)

### 3.1 การตั้งค่าฝั่ง Server & Client เมื่อเริ่มเกม
- **Server (`Players`)**: ตั้ง `Players.CharacterAutoLoads = false` (ไม่สร้างตัวละคร 3D ประหยัด RAM/Network และป้องกันปัญหา Respawn)
- **Client (`EnvironmentSetup.luau`)**:
  - `StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)`
  - `PlayerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor`
  - ล็อก `Workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable` หันไปยังพื้นที่ว่าง/สีดำ

### 3.2 `ScreenGui` Layers (`DisplayOrder` ห้ามชนกัน)
สร้าง `ScreenGui` แยก 5 ชั้นใน `PlayerGui` โดยทุกชั้นตั้ง `ResetOnSpawn = false` และ `IgnoreGuiInset = true`:

| DisplayOrder | ชื่อ `ScreenGui` | สิ่งที่อนุญาตให้อยู่ในชั้นนี้ |
| :---: | :--- | :--- |
| `10` | `StageLayer` | ฉากหลัง 2D, `StageRoot` (`480×224` ย่อขยายด้วย `StageScaler`), แผนที่, สนามสู้, ตัวละคร Spritesheet |
| `20` | `ScreenUILayer` | หน้าจอหลักที่กำลังเปิดอยู่ (1 หน้าต่อครั้งผ่าน `ScreenManager`) + แถบ HUD (ใช้ Safe Area Wrapper) |
| `30` | `ModalLayer` | Stack ของ Modal (`Settings`, `CurrencyShop`, `Confirm`, `SkillDrawer`) + แผ่น Dimmer บังคลิก |
| `40` | `OverlayLayer` | Tooltip, ตัวละครที่กำลังลากวาง (Drag Ghost), `DevDebugBar` |
| `50` | `TransitionLayer` | `BootScreen`, Fade Overlay ตอนเปลี่ยนหน้า, หน้าแจ้งเตือนเน็ตหลุด |

### 3.3 ช่วง `ZIndex` ภายใน `StageLayer` (`StageRoot`)
| ช่วง `ZIndex` | ชั้นภาพ |
| :---: | :--- |
| `10–19` | `BattleGround` / `WalkGround` |
| `20–29` | `EdgeBack` |
| `30–39` | `GridCells` & Range/Bonus Highlights |
| `100–199` | ตัวละคร & Props คำนวณด้วย `100 + row * 10 + subOrder` (แถวล่างทับแถวบนเสมอ) |
| `200–299` | Combat VFX (โปรเจกไทล์, หยดเลือด, ตัวเลขดาเมจ, หลอดเลือดเหนือหัว) |
| `300–309` | `EdgeFront` (ขอบฉากด้านล่างบังหน้าตัวละคร) |

---

## 4. สัญญาโครงสร้างข้อมูล (Shared Luau Type Contracts)

ชนิดข้อมูลด้านล่างอยู่ใน `src/ReplicatedStorage/Shared/Types.luau` ทุกโมดูลต้องใช้โครงสร้างนี้ตรงกัน:

### 4.1 `AssetRegistry` & `SpritePlayer` Contract
```lua
export type AnimName = "Idle" | "Walk" | "Attack" | "Burst" | "Ultimate" | "Hit" | "Die"
export type Facing = "right" | "left"

export type AnimClipSpec = {
    row: number,       -- 0-based row index ใน Spritesheet
    startCol: number?, -- ค่าเริ่มต้น 0 (ใช้แยก Hit/Die ในแถวเดียวกันได้)
    frames: number,
    fps: number,
    loop: boolean,
}

export type SpriteSheetSpec = {
    id: string,
    imageId: string,          -- "" = ทำงานในโหมด Wireframe Fallback อัตโนมัติ
    frameSize: Vector2,       -- 32x32 | 48x48 | 64x48 | ฮีโร่มนุษย์ 80x56, แทงค์ 128x72
    bodySize: Vector2?,       -- ขนาดตัวจริงในเฟรม (กลางล่าง); nil = เต็มเฟรม
    defaultFacing: Facing,    -- มาตรฐานคือ "right"
    anchor: Vector2,          -- มาตรฐานคือ Vector2.new(0.5, 1)
    wireframeColor: Color3,   -- สีสำรองตอนยังไม่มีภาพ
    wireframeLabel: string,   -- ตัวย่อบนกล่อง Wireframe เช่น "SWD", "MAG"
    animations: { [AnimName]: AnimClipSpec },
}
```

เอฟเฟกต์แยกไฟล์ใช้ `EffectSheetSpec` (`id`, `imageId`, `frameSize`, `frames`, `anchorPx`) ใน `AssetRegistry.Effects`

**Public Interface ของ `SpritePlayer.luau`**:
- `SpritePlayer.new(parent: GuiObject, spec: SpriteSheetSpec) -> SpritePlayer`
- `:play(animName: AnimName, onComplete: (() -> ())?)`
- `:setFacing(facing: Facing)`
- `:setSpeedMultiplier(mult: number)` *(รองรับปุ่มเร่งความเร็ว `1x` / `2x`)*
- `:getBody() -> GuiObject` *(กล่องขนาดตัวจริง ใช้ติดหลอดเลือด)*
- `:setScale(pixelScale: number)` *(ซิงค์กับ `StageScaler`)*
- `:destroy()` *(ตัดการเชื่อมต่อจาก `RenderStepped` และลบ `ImageLabel` ทันที)*

### 4.2 `HeroData` & `SkillData` Contract
```lua
export type RaceId = "human" | "race_2" | "race_3" | "race_4" | "race_5"
export type ClassId = "sword" | "gunner" | "mage" | "assassin" | "tank"

export type GridOffset = { dx: number, dy: number }

export type HeroDef = {
    id: string,                     -- เช่น "human_sword"
    race: RaceId,
    classId: ClassId,
    nameKey: string,                -- Localization key
    spriteId: string,               -- อ้างอิงใน AssetRegistry
    unlockCost: number,             -- 0 สำหรับตัวเริ่มต้น 4 ตัว, 200 สำหรับตัวที่ต้องซื้อ
    isStarterFree: boolean,
    isImplemented: boolean,         -- true สำหรับ MVP, false สำหรับ Placeholder เผ่า 2-5
    baseStats: {
        maxHp: number,
        atk: number,
        attackInterval: number,     -- วินาทีต่อการโจมตีปกติ 1 ครั้ง
        moveSpeed: number,          -- ช่องต่อวินาที
        range: number,              -- 1, 2, 3, 5
        ultStacks: number,          -- จำนวนแสตคเพื่อใช้อัลติ
        supplyCost: number,         -- ค่าเริ่มต้น 2
    },
    combat: HeroCombatSpec,         -- ตัวคูณของตีปกติ ระเบิดพลัง และอัลติ (ดู Types.luau)
    patternPreview: { GridOffset }, -- ช่องที่จะไฮไลต์ในมินิกริด 6×3
    burstDescKey: string,
    ultDescKey: string,
    raceTraitKey: string,
}

export type SkillRarity = "common" | "rare" | "epic" | "legendary"
export type SkillCategory =
    "position" | "cycle" | "sustain" | "class" | "race_team" | "economy_risk" | "slot_expander"

export type PassiveSkillDef = {
    id: string,
    nameKey: string,
    benefitKey: string,
    tradeoffKey: string?,
    category: SkillCategory,
    rarity: SkillRarity,
    shopPrice: number,              -- 5, 8, 12, 15
    isSlotExpander: boolean,        -- ใส่ในช่องพิเศษ (สูงสุด 2 ชิ้นที่ชื่อต่างกัน)
    requiredClass: ClassId?,        -- nil = ทุกคลาสใส่ได้
    isTeamAuraUnique: boolean,      -- true = นับผลทั้งทีมครั้งเดียวแม้ใส่หลายตัว
    isMvp: boolean,                 -- ตรงกับคอลัมน์ "เวอร์ชันแรก" ใน Excel (13 ชิ้น)
}
```

**กติกาคิวอัลติ (`CombatSimulator` ต้องทำตาม)**: หลังฮีโร่ตัวหนึ่งใช้อัลติ เพื่อนทีมเดียวกันต้องรอ `CombatConfig.UltimateQueueSeconds` จึงใช้ได้ ระหว่างรอให้ตีปกติต่อ และแสตคที่เต็มแล้วไม่หาย

**กติกาเล็งเป้า (`CombatSimulator` ต้องเรียก `Shared/Combat/Targeting.luau`)**: ฮีโร่ทุกคลาสใช้ `pickTarget` เพื่อเลือกศัตรูที่ใกล้ที่สุด ช่องเฉียงนับเป็น 1 ช่อง จึงตีและยิงเฉียงได้ ส่วนการเดินยังเป็นขึ้น ลง ซ้าย ขวา ภาพกระสุนหมุนตาม `getAim`

### 4.3 `PlayerProfile` & `ActiveRunSnapshot` (Persistence Contract)
โครงสร้างนี้ใช้เก็บใน DataStore และส่งให้ Client เมื่อเข้าเกม เพื่อให้รองรับ **หลุดแล้วเล่นต่อจุดเดิมได้ 100%** และ **กันผู้เล่นออกเข้าใหม่เพื่อสุ่มของใหม่**:

```lua
export type RunPhase = "map" | "battle_prep" | "battle_resolved" | "shop" | "event" | "camp"

export type RunHeroInstance = {
    instanceId: string,             -- UUID ประจำตัวในรอบนั้น
    heroId: string,
    level: number,                  -- 1..10
    exp: number,
    currentHp: number,              -- ติดข้ามด่าน
    normalSkills: { string },       -- ความยาวสูงสุด 2 + #expanderSkills (สูงสุด 4), ห้ามชื่อซ้ำ
    expanderSkills: { string },     -- ความยาวสูงสุด 2, ห้ามชื่อซ้ำ
}

export type ShopOffer = {
    offerId: string,
    itemType: "skill" | "team_heal" | "full_heal" | "supply" | "hero_roll",
    refId: string?,                 -- skillId ถ้าเป็นสกิล
    price: number,
    locked: boolean,                -- ผู้เล่นล็อกเก็บไว้รอบหน้าได้
    purchased: boolean,
}

export type ActiveRunSnapshot = {
    runId: string,
    seed: number,                   -- Seed หลักของรอบ (ใช้สุ่มแผนที่/ร้านค้าแบบ Deterministic)
    mapIndex: number,               -- 1..4
    stageNumber: number,            -- 1..50
    phase: RunPhase,
    currentNodeId: string,
    clearedNodeIds: { string },
    standingNodeId: string?,        -- ด่านที่ผ่านแล้วซึ่งทีมยืนอยู่ (nil = ด่านล่าสุดที่ผ่าน)
    runGold: number,                -- เริ่มที่ 10
    supplyCap: number,              -- เริ่มที่ 5
    team: { RunHeroInstance },      -- สูงสุด 8 ตัว
    skillBag: { string },           -- สกิลติดตัวในกระเป๋า (ไม่ได้สวมใส่)
    shopHeroRoll: { string }?,      -- ฮีโร่ที่สุ่มได้และรอผู้เล่นเลือก (จ่ายเงินแล้ว)
    recruitOffer: { nodeId: string, eventId: string, heroId: string }?, -- ผู้กล้าที่รออยู่ในอีเวนต์ปัจจุบัน
    metEventIds: { string }?,
    shopOffers: { ShopOffer }?,     -- เซฟไว้กันออกเกมมาสุ่มใหม่
    pendingBattle: {
        stageSeed: number,
        preBattleHp: { [string]: number }, -- เลือดก่อนเข้าด่าน (ใช้รีเซ็ตเมื่อจ่ายสู้ใหม่)
        placements: { [string]: { col: number, row: number } }?,
        replayLog: CombatReplayLog?,       -- บันทึกผลไฟต์ทันทีที่กดเริ่ม กันออกกลางไฟต์
    }?,
}

export type PlayerSettings = {
    bgmVolume: number,              -- 0..1
    sfxVolume: number,              -- 0..1
    combatSpeed: number,            -- 1 | 2
    language: "th" | "en",
}

export type PlayerProfile = {
    schemaVersion: number,          -- เริ่มที่ 1 สำหรับ Migration ในอนาคต
    permanentGold: number,          -- เริ่มเกมครั้งแรก 30
    unlockedHeroes: { [string]: boolean }, -- มนุษย์ 4 คลาสเริ่มต้น = true
    bestStage: number,              -- 0..50
    totalRuns: number,
    settings: PlayerSettings,
    activeRun: ActiveRunSnapshot?,  -- nil = ไม่มีรอบค้าง
}
```

### 4.4 `CombatInput` & `CombatReplayLog` (Server → Client Replay Contract)
เมื่อผู้เล่นกด "เริ่มสู้" Client ส่งเฉพาะการจัดวาง Server คำนวณทั้งไฟต์ (สูงสุด 60 วินาที, Fixed Timestep `0.05s` = 1200 ticks) แล้วคืน Log กลับให้ Client เล่นแอนิเมชัน:

```lua
export type CombatPlacement = {
    instanceId: string,
    col: number,                    -- 0..6 เท่านั้น (Server ต้องตรวจ!)
    row: number,                    -- 0..6 เท่านั้น
}

export type CombatEvent =
    | { t: number, kind: "Move", unitId: string, toCol: number, toRow: number, duration: number }
    | { t: number, kind: "BurstStart", unitId: string, duration: number }
    | { t: number, kind: "Attack", attackerId: string, targetIds: { string }, isUlt: boolean, interval: number }
    | { t: number, kind: "Damage", sourceId: string, targetId: string, amount: number, hpAfter: number, isUlt: boolean }
    | { t: number, kind: "Heal", sourceId: string, targetId: string, amount: number, hpAfter: number }
    | { t: number, kind: "StackChange", unitId: string, stacks: number, maxStacks: number }
    | { t: number, kind: "UnitDied", unitId: string }

export type UnitCombatSummary = {
    unitId: string,
    damageDealt: number,
    damageTaken: number,
    healingDone: number,
    kills: number,
    survived: boolean,
    hpAfter: number,
    maxHp: number,
}

export type CombatUnitInfo = {      -- ทุกตัวตอนเริ่มไฟต์
    unitId: string, side: "hero" | "enemy", defId: string,
    col: number, row: number, gridSpan: number,
    hp: number, maxHp: number,
    ultStacks: number,              -- 0 = ไม่มีอัลติ
}

export type CombatReplayLog = {
    won: boolean,
    reason: "enemies_defeated" | "team_wiped" | "timeout",
    duration: number,               -- 0..60 วินาที
    events: { CombatEvent },
    summary: { UnitCombatSummary },
    units: { CombatUnitInfo },
    rewards: {
        runGold: number,
        expPerHero: { [string]: number },
    }?,
}
```

**กติกาการเซฟ (`ProfileService`)**
- DataStore `PlayerProfiles` คีย์ `player_<UserId>` เก็บ `{ profile, lock, releasedBy }` ส่วน Studio ใช้ `PlayerProfiles_Studio` แยกกัน ปุ่ม DEV จึงไม่แตะเซฟผู้เล่นจริง
- เซฟเมื่อมีการเปลี่ยนแปลง ห่างกันอย่างน้อย 15 วินาที และเซฟทันทีเมื่อผู้เล่นออกหรือเซิร์ฟเวอร์ปิด เซิร์ฟเวอร์ล่มจึงเสียความคืบหน้าไม่เกินช่วงนั้น
- หนึ่งโปรไฟล์เปิดได้ทีละเซิร์ฟเวอร์ (`lock` ต่ออายุทุกครั้งที่เซฟ หมดอายุใน 180 วินาที) เซิร์ฟเวอร์ที่เสียล็อกหยุดเซฟและเชิญผู้เล่นออก
- โหลดไม่สำเร็จ = ไม่เข้าเมนูและไม่เซฟทับเด็ดขาด
- เปลี่ยนรูปแบบที่เซฟ: เพิ่ม `SCHEMA_VERSION` ใน `GameRules` และเพิ่มขั้นแปลงใน `ProfileSchema` ใน PR เดียวกัน
- Studio ที่ยังไม่เปิด **Game Settings > Security > Enable Studio Access to API Services** เล่นได้แต่ไม่เก็บเซฟ และขึ้นคำเตือนใน Output

---

## 5. สัญญาการสื่อสาร Client ↔ Server (`GameClientService` API Contract)

Client **ห้าม** ยิง RemoteEvent/RemoteFunction กระจายตามไฟล์ UI — ทุกหน้าจอต้องเรียกผ่าน `GameClientService.luau` เท่านั้น กฎทั้งหมดรันบน Server ใน `GameRules.luau`

- ทุกเมธอด yield ระหว่างรอ Server จึงเรียกได้จาก event หรือ `task.spawn` เท่านั้น ห้ามเรียกใน `Computed`
- แตะซ้ำระหว่างที่คำขอเดิมยังไม่กลับ จะได้ `errorCode = "BUSY"` และไม่มีอะไรเปลี่ยน
- `UpdateSettings` มีผลทันทีในเครื่อง แล้วส่งขึ้น Server ภายใน 0.5 วินาที
- เพิ่มเมธอดใหม่: เพิ่มใน `GameRules`, รายชื่อ `METHODS` ของ `GameServer` และ `GameClientService`

### 5.1 เมธอดสำหรับ Milestone 1 (Pre-Game & Meta)
| เมธอด | Input | Output (`Result<T>`) | กฎการตรวจสอบฝั่ง Server |
| :--- | :--- | :--- | :--- |
| `LoadProfile()` | — | `PlayerProfile` | สร้าง Profile เริ่มต้น (`★30`, มนุษย์ 4 คลาส) หากเป็นผู้เล่นใหม่ |
| `PurchasePermanentHero(heroId)` | `heroId: string` | `{ profile: PlayerProfile }` | ตรวจว่ายังไม่ปลดล็อก, `isImplemented == true`, และ `permanentGold >= 200` แล้วหักเงินบน Server |
| `StartNewRun(starterHeroId)` | `starterHeroId: string` | `{ activeRun: ActiveRunSnapshot }` | ตรวจว่าไม่มี `activeRun` ค้างอยู่ และผู้เล่นเป็นเจ้าของ `starterHeroId` จริง |
| `ResumeRun()` | — | `{ activeRun: ActiveRunSnapshot }` | คืนสถานะล่าสุด (รวมถึง `pendingBattle.replayLog` หากหลุดกลางไฟต์) |
| `AbandonRun()` | — | `{ permanentGoldEarned: number, profile: PlayerProfile }` | คำนวณเงินถาวรตามด่าน/บอสที่ผ่าน, เคลียร์ `activeRun = nil`, เซฟลง DataStore |
| `UpdateSettings(patch)` | `Partial<PlayerSettings>` | `{ settings: PlayerSettings }` | ตรวจช่วงค่า `0..1`, ความเร็ว `1 | 2`, ภาษา `"th" | "en"` |
| `PromptTopUp(packId)` | `"pack_100" | "pack_250"` | ผ่าน `MarketplaceService:PromptProductPurchase` | มอบเงินถาวรใน `ProcessReceipt` บน Server เท่านั้น |

### 5.2 เมธอดสำหรับ Milestone 2–4 (Run Loop — จอง Signature ไว้ล่วงหน้า)
- `SelectMapNode(nodeId: string)` — ตรวจว่าโหนดเชื่อมต่อจากตำแหน่งปัจจุบันจริง
- `BuyShopOffer(offerId, targetInstanceId?)`, `PickRolledHero(heroId)`, `ToggleShopLock(offerId)`, `LeaveShop()` — ร้านค้าในรอบ ใช้ได้เมื่อ `phase = "shop"` ของในร้านสุ่มจาก `run.seed` กับจุดบนแผนที่ เข้าใหม่จึงไม่เปลี่ยน
- `ResolveRecruitEvent(accept: boolean)` — จ่ายแล้วรับฮีโร่เข้าทีม หรือเดินผ่าน ทั้งสองทางถือว่าผ่านด่าน
- `WalkToClearedNode(nodeId: string)` — เดินกลับไปยืนที่โหนดที่ผ่านแล้ว ไม่เริ่มไฟต์และไม่ให้รางวัลซ้ำ ใช้ไม่ได้ระหว่างไฟต์ที่ยังไม่จบ
- `EquipSkill(heroInstanceId, skillId, slotType)` / `UnequipSkill(...)` — ตรวจเฉพาะนอกไฟต์, ห้ามชื่อซ้ำ, ถอดสกิลเปิดช่องแล้วคืนสกิลในช่องที่ปิดเข้า `skillBag` อัตโนมัติ
- `SubmitBattlePlacement(placements: { CombatPlacement })` — ตรวจเสบียง (`supplyUsed <= supplyCap`), พิกัด `0..6`, คำนวณไฟต์, เซฟผล, คืน `CombatReplayLog`
- `CompleteBattle()` — เรียกหลังดูไฟต์จบ: ถ้าชนะ บวกเงินและ EXP, เก็บเลือดที่เหลือ, ฮีโร่ที่ล้มกลับมาด้วยเลือด 25% แล้วกลับแผนที่ ระหว่าง phase `battle_resolved` ห้าม `ReturnToMap` / `SelectMapNode` และถ้าออกกลางไฟต์ `ResumeRun` จะเล่น `replayLog` เดิม
- `RetryAfterDefeat(currency: "permanent_gold" | "robux")` — หัก `30 เงินถาวร` หรือเปิดจ่าย `19 Robux`, คืนเลือดฮีโร่กลับเป็น `preBattleHp`, เปลี่ยน phase เป็น `"battle_prep"`
- `BuyShopItem(offerId)` / `ToggleLockShopItem(offerId)` / `ResolveEventChoice(choiceId)`

### 5.3 รูปแบบการคืนค่ามาตรฐาน (`ApiResult`)
```lua
export type ApiResult<T> = {
    ok: boolean,
    data: T?,
    errorCode: string?, -- เช่น "INSUFFICIENT_GOLD", "HERO_ALREADY_OWNED", "ACTIVE_RUN_EXISTS"
}
```

---

## 6. กฎการเขียนโค้ดและขอบเขตความรับผิดชอบ (Coding Guardrails)

1. **แยก Fusion กับ 60 FPS Loop เด็ดขาด**:
   - Fusion ใช้จัดการ Screen/Modal/Button/Text/Spring เท่านั้น
   - `SpritePlayer`, ฉากเดิน, และ Replay สนามสู้ ใช้ Imperative Luau บน `RenderStepped` และห่อด้วย Component (`SpritePreview.luau`) ที่เรียก `spritePlayer:destroy()` ผ่าน `scope` cleanup เมื่อถอดออก
2. **ห้าม Memory Leak**:
   - ทุก Screen และ Modal ที่เปิดผ่าน `ScreenManager` ต้องสร้าง `innerScope = parentScope:innerScope()` ของตัวเอง และเรียก `innerScope:doCleanup()` ทันทีเมื่อปิดหน้า
3. **Single Source of Truth**:
   - ห้ามฮาร์ดโค้ด `rbxassetid://...` ในไฟล์ UI — อ่านจาก `AssetRegistry.luau` เท่านั้น
   - ห้ามฮาร์ดโค้ดข้อความที่ผู้เล่นเห็น — อ่านจาก `Localization.luau` เท่านั้น
   - ห้ามฮาร์ดโค้ดสีหลัก/ราคา — อ่านจาก `Theme.luau` และ `EconomyConfig.luau` เท่านั้น
4. **Dev Debug Bar (`DevDebugBar.luau`)**:
   - ต้องครอบด้วย `if not RunService:IsStudio() then return nil end` เพื่อรับประกันว่าจะไม่แสดงในเกมจริง (Production) เด็ดขาด
5. **Client ห้ามเชื่อตัวเองเรื่องเศรษฐกิจและการสู้**:
   - Logic ตัดสินแพ้-ชนะ, การหักเงิน, การเปิดช่องสกิล และการสุ่มร้านค้า ต้องรันและตรวจสอบบน Server

---

## 7. แนวทางการทำงานร่วมกันบน GitHub (Team Workflow)

- **Branch Strategy**:
  - `main`: โค้ดและเอกสารที่ตรวจสอบแล้ว พร้อมซิงค์ลง Roblox Studio
  - `docs/*`: แก้ไขเอกสารออกแบบ/Contract (เช่น `docs/update-hero-stats`)
  - `feat/*`: พัฒนาฟีเจอร์ตาม Milestone (เช่น `feat/m1-core-gui`, `feat/m1-hero-browser`, `feat/m2-route-map`)
  - `fix/*`: แก้บั๊ก
- **กฎเมื่อแก้ Contract**:
  - หากมีการเปลี่ยน Schema ใน `Types.luau`, พิกัดตาราง, ลำดับแถว Spritesheet หรือ API Signature ต้องอัปเดตเอกสารใน `docs/DESIGN_CONTRACT.md` หรือ `docs/ARCHITECTURE_CONTRACT.md` ใน PR เดียวกันเสมอ
- **แผน Milestone ของทีม**:
  - **Milestone 1 (Pre-Game GUI Wireframe)**: `Core 2D Engine` (`EnvironmentSetup`, `StageScaler`, `SpritePlayer`, `ScreenManager`, `Localization`, `Theme`) + หน้า `0→3` (`Boot`, `MainMenu`, `HeroBrowser`, `Modals`, `RunEntryStub`) + `DevDebugBar`
  - **Milestone 2 (Map, Walk & Battle Prep)**: `RouteMapScreen`, `WalkTransition`, `BattlePrep` (`7×7` drag-drop + range highlight + skill drawer)
  - **Milestone 3 (Combat Sim & Run Loop)**: `CombatSimulator` บน Server + `BattleReplayPlayer` + `Shop / Event / Camp / Summary` (MVP แมพ 1 + สกิล 13 ชิ้น)
  - **Milestone 4 (Persistence, Monetization & Full Content)**: `ProfileService` (DataStore) + Robux `ProcessReceipt` + แมพ 2–4 (50 ด่าน), ฮีโร่ 25 ตัว, สกิลครบ 36 ชิ้น, เปลี่ยน Wireframe เป็น Pixel Art จริง
