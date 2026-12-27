--!strict
-- Thai (default) and English Localization Dictionary.
-- All visible UI text MUST resolve through Localization.t / Localization.format.

local Types = require(script.Parent.Parent.Types)

type Language = Types.Language

local STRINGS: { [Language]: { [string]: string } } = {
	th = {
		-- Game Title
		game_title = "TACTICAL HERO",
		game_subtitle = "ผู้กล้าต่างโลก · พิกเซลโร้กไลต์",

		-- Boot Screen
		boot_init_env = "กำลังเตรียมหน้าจอ 2D...",
		boot_loading_profile = "กำลังโหลดข้อมูลผู้เล่น...",
		boot_preloading_assets = "กำลังโหลดทรัพยากรภาพ ({done}/{total})...",
		boot_ready = "พร้อมออกเดินทาง!",

		-- TopBar & Main Menu
		topbar_best_stage = "สูงสุด: ด่าน {stage}/50",
		topbar_settings = "ตั้งค่า",
		menu_new_run = "เริ่มเกมใหม่",
		menu_new_run_sub = "เลือกฮีโร่เริ่มต้น 1 ตัว ลุย 50 ด่าน",
		menu_continue_run = "เล่นต่อ",
		menu_continue_summary = "แมพ {map} · ด่าน {stage} · ทีม {team} ตัว",
		menu_abandon_run = "จบรอบเก่า",
		menu_hero_roster = "คลังฮีโร่ ({owned}/{total})",
		menu_back = "← กลับ",
		menu_stage_placeholder = "ฉาก 2D พิกเซล (480×224 Wireframe)",

		-- Hero Browser (Roster & Starter Select)
		hero_screen_title_roster = "คลังฮีโร่ถาวร",
		hero_screen_title_starter = "เลือกฮีโร่เริ่มต้น",
		hero_stat_hp = "เลือด",
		hero_stat_atk = "โจมตี",
		hero_stat_range = "ระยะ",
		hero_stat_range_unit = "{n} ช่อง",
		hero_pattern_title = "แพทเทิร์นการโจมตี (ช่องสีฟ้า = ฮีโร่)",
		hero_race_trait_label = "จุดเด่นเผ่า",
		hero_burst_label = "ระเบิดพลัง (3 วิ)",
		hero_ult_label = "อัลติ",
		hero_status_unlocked = "✓ ปลดล็อกแล้ว",
		hero_status_locked = "ล็อก · ★ {cost}",
		hero_status_coming_soon = "กำลังพัฒนา (Placeholder)",
		hero_btn_unlock = "ปลดล็อกฮีโร่ (★ {cost})",
		hero_btn_need_gold = "ขาดอีก ★ {missing}",
		hero_btn_use_starter = "นำไปเริ่มรอบใหม่",
		hero_btn_start_run = "▶ ออกเดินทาง!",
		hero_run_start_hint = "เริ่มรอบที่ Lv.1 · เงินในรอบ {gold} เหรียญ · เสบียง {supply} หน่วย",
		hero_anim_idle = "Idle",
		hero_anim_walk = "เดิน",
		hero_anim_attack = "โจมตี",
		hero_anim_flip = "กลับด้าน",

		-- Races
		race_human = "มนุษย์",
		race_race_2 = "เผ่า 2",
		race_race_3 = "เผ่า 3",
		race_race_4 = "เผ่า 4",
		race_race_5 = "เผ่า 5",

		-- Classes
		class_warrior = "นักรบ",
		class_mage = "นักเวท",
		class_gunner = "ยิงปืน",
		class_lancer = "หอก",
		class_giant = "ร่างยักษ์",

		-- Human Heroes & Traits
		hero_human_warrior_name = "นักรบผู้กล้า",
		hero_human_mage_name = "นักเวทคริสตัล",
		hero_human_gunner_name = "มือปืนขนนก",
		hero_human_lancer_name = "พลหอกผมเงิน",
		hero_human_giant_name = "ยักษ์หมัดเหล็ก",
		hero_placeholder_name = "{class} ({race})",

		trait_human = "สมดุลทุกด้าน ได้รับ EXP พื้นฐานครบถ้วน",
		trait_placeholder = "ลูกเล่นประจำเผ่าจะเปิดเผยในเวอร์ชันถัดไป",

		burst_warrior = "เร่งพลังป้องกันและตีแรงขึ้น 3 วินาที",
		burst_mage = "เร่งความเร็วร่ายเวทและเพิ่มพลังเวท 3 วินาที",
		burst_gunner = "ยิงรัวความเร็วสูงต่อเนื่อง 3 วินาที",
		burst_lancer = "แทงทะลุเร็วขึ้นและเพิ่มระยะคริติคอล 3 วินาที",
		burst_giant = "เพิ่มเกราะและแรงกวาด 3 ช่องด้านหน้า 3 วินาที",

		ult_warrior = "ฟันหนักใส่เป้าหมายใกล้สุด สร้างดาเมจสูง",
		ult_mage = "ระเบิดเวทใส่เป้าหมายและช่องรอบข้าง",
		ult_gunner = "ยิงกระสุนเจาะเกราะใส่ศัตรูที่อยู่ไกลสุดในระยะ",
		ult_lancer = "พุ่งแทงทะลุศัตรูทุกตัวในแนว 2 ช่องด้านหน้า",
		ult_giant = "ทุบพื้นกวาดศัตรู 3 ช่องด้านหน้าอย่างรุนแรง",

		-- Modals
		modal_close = "ปิด",
		modal_cancel = "ยกเลิก",
		modal_confirm = "ยืนยัน",

		-- Settings Modal
		settings_title = "ตั้งค่าเกม",
		settings_bgm = "เสียงเพลง (BGM)",
		settings_sfx = "เสียงเอฟเฟกต์ (SFX)",
		settings_speed = "ความเร็วไฟต์เริ่มต้น",
		settings_language = "ภาษา (Language)",
		settings_lang_th = "ไทย",
		settings_lang_en = "English",

		-- Currency Shop Modal
		shop_title = "เติมเงินถาวร",
		shop_pack_gold = "★ {gold} เงินถาวร",
		shop_pack_price = "{robux} Robux",
		shop_best_value = "คุ้มค่า",
		shop_compliance_note = "เงินถาวรใช้ซื้อฮีโร่ถาวรที่เลือกเอง และใช้เริ่มด่านเดิมใหม่หลังแพ้เท่านั้น ไม่สามารถแลกเป็นเงินในรอบหรือสุ่มของได้",
		shop_mock_notice = "(โหมดทดสอบใน Studio: กดเพื่อจำลองรับเงินถาวรทันที)",

		-- Confirm Modals
		confirm_buy_hero_title = "ยืนยันปลดล็อกฮีโร่",
		confirm_buy_hero_msg = "ต้องการใช้ ★ {cost} เงินถาวร เพื่อปลดล็อก \"{name}\" ถาวรใช่หรือไม่?",
		confirm_buy_hero_ok = "ซื้อเลย (★ {cost})",
		confirm_abandon_title = "ยืนยันจบรอบเก่า",
		confirm_abandon_msg = "รอบปัจจุบัน (แมพ {map} · ด่าน {stage}) จะถูกรีเซ็ต และคุณจะได้รับเงินถาวร ★ {reward} ตามด่านที่ผ่าน",
		confirm_abandon_ok = "จบรอบและรับ ★ {reward}",

		-- Run Entry Stub (Milestone 1 endpoint)
		stub_title = "พร้อมเข้าสู่หน้าแผนที่ (Milestone 2)",
		stub_mode_new = "สร้างรอบการเล่นใหม่เรียบร้อยแล้ว",
		stub_mode_resume = "โหลดรอบที่เล่นค้างไว้เรียบร้อยแล้ว",
		stub_hero = "ฮีโร่เริ่มต้น: {hero} (Lv.{level})",
		stub_progress = "ตำแหน่งปัจจุบัน: แมพ {map} · ด่าน {stage} · โหนด {node}",
		stub_resources = "เงินในรอบ: {gold} เหรียญ · เสบียง: {supply} หน่วย · ทีม: {team} ตัว",
		stub_next_note = "หน้านี้คือจุดเชื่อมต่อสำหรับ RouteMapScreen (แผนที่ 960×224) ใน Milestone 2",
		stub_back_menu = "กลับหน้าหลัก (เซฟรอบค้างไว้)",

		-- Dev Debug Bar (Studio Only)
		dev_label = "DEV (Studio)",
		dev_add_gold = "+200 ★",
		dev_toggle_run = "สลับรอบค้าง",
		dev_reset = "รีเซ็ตโปรไฟล์",
	},

	en = {
		-- Game Title
		game_title = "TACTICAL HERO",
		game_subtitle = "Isekai Pixel Roguelite",

		-- Boot Screen
		boot_init_env = "Initializing 2D viewport...",
		boot_loading_profile = "Loading player profile...",
		boot_preloading_assets = "Preloading pixel assets ({done}/{total})...",
		boot_ready = "Ready!",

		-- TopBar & Main Menu
		topbar_best_stage = "Best: Stage {stage}/50",
		topbar_settings = "Settings",
		menu_new_run = "New Run",
		menu_new_run_sub = "Pick 1 starter hero · Conquer 50 stages",
		menu_continue_run = "Continue Run",
		menu_continue_summary = "Map {map} · Stage {stage} · Team {team}",
		menu_abandon_run = "Abandon Run",
		menu_hero_roster = "Hero Roster ({owned}/{total})",
		menu_back = "← Back",
		menu_stage_placeholder = "2D Pixel Stage (480×224 Wireframe)",

		-- Hero Browser
		hero_screen_title_roster = "Permanent Hero Roster",
		hero_screen_title_starter = "Choose Starter Hero",
		hero_stat_hp = "HP",
		hero_stat_atk = "ATK",
		hero_stat_range = "Range",
		hero_stat_range_unit = "{n} tiles",
		hero_pattern_title = "Attack Pattern (Blue = Hero)",
		hero_race_trait_label = "Race Trait",
		hero_burst_label = "Power Burst (3s)",
		hero_ult_label = "Ultimate",
		hero_status_unlocked = "✓ Unlocked",
		hero_status_locked = "Locked · ★ {cost}",
		hero_status_coming_soon = "Coming Soon (Placeholder)",
		hero_btn_unlock = "Unlock Hero (★ {cost})",
		hero_btn_need_gold = "Need ★ {missing} more",
		hero_btn_use_starter = "Use as Starter",
		hero_btn_start_run = "▶ Start Run!",
		hero_run_start_hint = "Starts at Lv.1 · {gold} Run Gold · {supply} Supply",
		hero_anim_idle = "Idle",
		hero_anim_walk = "Walk",
		hero_anim_attack = "Attack",
		hero_anim_flip = "Flip",

		-- Races
		race_human = "Human",
		race_race_2 = "Race 2",
		race_race_3 = "Race 3",
		race_race_4 = "Race 4",
		race_race_5 = "Race 5",

		-- Classes
		class_warrior = "Warrior",
		class_mage = "Mage",
		class_gunner = "Gunner",
		class_lancer = "Lancer",
		class_giant = "Giant",

		-- Human Heroes & Traits
		hero_human_warrior_name = "Vanguard Warrior",
		hero_human_mage_name = "Crystal Mage",
		hero_human_gunner_name = "Plumed Gunner",
		hero_human_lancer_name = "Silver Lancer",
		hero_human_giant_name = "Ironfist Giant",
		hero_placeholder_name = "{class} ({race})",

		trait_human = "Well-rounded starter race with steady progression.",
		trait_placeholder = "Race trait will be revealed in a future update.",

		burst_warrior = "Boosts defense and melee damage for 3 seconds.",
		burst_mage = "Boosts cast speed and spell damage for 3 seconds.",
		burst_gunner = "Fires rapid high-velocity shots for 3 seconds.",
		burst_lancer = "Strikes faster with empowered piercing thrusts for 3 seconds.",
		burst_giant = "Hardens armor and empowers 3-tile front cleaves for 3 seconds.",

		ult_warrior = "Heavy cleave against the nearest enemy.",
		ult_mage = "Arcane blast hitting the target and adjacent tiles.",
		ult_gunner = "Armor-piercing snipe targeting the furthest enemy in range.",
		ult_lancer = "Piercing charge hitting all enemies across 2 front tiles.",
		ult_giant = "Earth-shattering slam sweeping all 3 tiles ahead.",

		-- Modals
		modal_close = "Close",
		modal_cancel = "Cancel",
		modal_confirm = "Confirm",

		-- Settings Modal
		settings_title = "Settings",
		settings_bgm = "Music (BGM)",
		settings_sfx = "Sound FX (SFX)",
		settings_speed = "Default Battle Speed",
		settings_language = "Language",
		settings_lang_th = "ไทย",
		settings_lang_en = "English",

		-- Currency Shop Modal
		shop_title = "Permanent Gold Shop",
		shop_pack_gold = "★ {gold} Permanent Gold",
		shop_pack_price = "{robux} Robux",
		shop_best_value = "Best Value",
		shop_compliance_note = "Permanent Gold unlocks specific heroes or retries after defeat only. Cannot be converted to run gold or used for random rolls.",
		shop_mock_notice = "(Studio Mock Mode: Click to simulate receiving Permanent Gold)",

		-- Confirm Modals
		confirm_buy_hero_title = "Confirm Hero Unlock",
		confirm_buy_hero_msg = "Spend ★ {cost} Permanent Gold to permanently unlock \"{name}\"?",
		confirm_buy_hero_ok = "Unlock (★ {cost})",
		confirm_abandon_title = "Abandon Active Run?",
		confirm_abandon_msg = "Your current run (Map {map} · Stage {stage}) will reset and grant ★ {reward} Permanent Gold for stages cleared.",
		confirm_abandon_ok = "Abandon & Claim ★ {reward}",

		-- Run Entry Stub
		stub_title = "Route Map Entry Point (Milestone 2)",
		stub_mode_new = "New run initialized successfully.",
		stub_mode_resume = "Saved run resumed successfully.",
		stub_hero = "Starter Hero: {hero} (Lv.{level})",
		stub_progress = "Current Position: Map {map} · Stage {stage} · Node {node}",
		stub_resources = "Run Gold: {gold} · Supply: {supply} · Team Size: {team}",
		stub_next_note = "This stub connects directly to RouteMapScreen (960×224 map) in Milestone 2.",
		stub_back_menu = "Back to Main Menu (Keep Save)",

		-- Dev Debug Bar
		dev_label = "DEV (Studio)",
		dev_add_gold = "+200 ★",
		dev_toggle_run = "Toggle Save",
		dev_reset = "Reset Profile",
	},
}

local Localization = {}

function Localization.t(lang: Language, key: string): string
	local tableForLang = STRINGS[lang] or STRINGS.th
	return tableForLang[key] or STRINGS.th[key] or key
end

function Localization.format(lang: Language, key: string, params: { [string]: string | number }?): string
	local text = Localization.t(lang, key)
	if not params then
		return text
	end
	local formatted = string.gsub(text, "{([%w_]+)}", function(token: string): string
		local val = params[token]
		if val ~= nil then
			return tostring(val)
		end
		return "{" .. token .. "}"
	end)
	return formatted
end

return Localization
