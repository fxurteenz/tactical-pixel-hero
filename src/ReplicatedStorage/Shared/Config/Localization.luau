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
		boot_load_failed = "โหลดเซฟไม่สำเร็จ ออกแล้วเข้าเกมใหม่อีกครั้ง เซฟเดิมยังอยู่",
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
		menu_back = "กลับ",

		-- Hero Browser (Roster & Starter Select)
		hero_screen_title_roster = "คลังฮีโร่ถาวร",
		hero_screen_title_starter = "เลือกฮีโร่เริ่มต้น",
		hero_stat_hp = "เลือด",
		hero_stat_atk = "โจมตี",
		hero_stat_range = "ระยะ",
		hero_stat_range_unit = "{n} ช่อง",
		hero_stats_title = "ค่าสถานะเลเวล 1",
		hero_stat_interval = "ตีทุก",
		hero_stat_interval_unit = "{n} วิ",
		hero_stat_speed = "เดิน",
		hero_stat_speed_unit = "{n} ช่อง/วิ",
		hero_stat_supply = "เสบียง",
		hero_stat_stacks = "อัลติเมื่อตี",
		hero_stat_stacks_unit = "{n} ครั้ง",
		hero_stat_ult = "ดาเมจอัลติ",
		hero_pattern_title = "แพทเทิร์นการโจมตี (ช่องสีฟ้า = ฮีโร่)",
		hero_race_trait_label = "จุดเด่นเผ่า",
		hero_burst_label = "ระเบิดพลัง (3 วิ)",
		hero_ult_label = "อัลติ",
		hero_status_unlocked = "ปลดล็อกแล้ว",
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
		hero_anim_flip = "พลิก",

		-- Races
		race_human = "มนุษย์",
		race_race_2 = "เผ่า 2",
		race_race_3 = "เผ่า 3",
		race_race_4 = "เผ่า 4",
		race_race_5 = "เผ่า 5",

		-- Classes
		class_sword = "นักดาบโล่",
		class_mage = "นักเวท",
		class_gunner = "นักยิงปืน",
		class_assassin = "แอสซาซิน",
		class_tank = "แทงค์ตีหนัก",
		class_short_sword = "ดาบโล่",
		class_short_gunner = "ปืน",
		class_short_mage = "เวท",
		class_short_assassin = "ลอบสังหาร",
		class_short_tank = "แทงค์",

		-- Human Heroes & Traits
		hero_human_sword_name = "นักดาบโล่",
		hero_human_mage_name = "นักเวทคริสตัล",
		hero_human_gunner_name = "มือปืนขนนก",
		hero_human_assassin_name = "แอสซาซิน",
		hero_human_tank_name = "แทงค์ตีหนัก",
		hero_placeholder_name = "{class} ({race})",

		trait_human = "สมดุลทุกด้าน ได้รับ EXP พื้นฐานครบถ้วน",
		trait_placeholder = "ลูกเล่นประจำเผ่าจะเปิดเผยในเวอร์ชันถัดไป",

		burst_sword = "ตีแรงขึ้น 20% และโดนดาเมจน้อยลง 30% นาน 3 วินาที",
		burst_mage = "เวทแรงขึ้น 30% และร่ายถี่ขึ้น นาน 3 วินาที",
		burst_gunner = "ยิงรัวความเร็วสูงต่อเนื่อง 3 วินาที",
		burst_assassin = "ฟันถี่ขึ้นมาก นาน 3 วินาที",
		burst_tank = "ตีแรงขึ้น 30% และโดนดาเมจน้อยลง 30% นาน 3 วินาที",

		ult_sword = "ฟันหนักใส่เป้าหมายใกล้สุด สร้างดาเมจสูง",
		ult_mage = "ระเบิดเวทใส่เป้าหมายและ 8 ช่องรอบตัวมัน",
		ult_gunner = "ยิงกระสุนเจาะเกราะใส่ศัตรูที่ใกล้สุด ยิงเฉียงได้",
		ult_assassin = "รัวดาบใส่เป้าหมาย แรงขึ้นอีกเมื่อมันกำลังสู้กับเพื่อน",
		ult_tank = "ทุบพื้นกวาดศัตรู 3 ช่องด้านหน้าอย่างรุนแรง",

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
		dev_add_skill = "+สกิลสุ่ม",
		dev_add_hero = "+ฮีโร่เข้าทีม",

		-- Milestone 2: Run HUD & Zones
		run_menu_btn = "เมนู",
		run_map_btn = "แผนที่",
		run_stage_label = "แมพ {map} · ด่าน {stage}/15 · {zone}",
		run_team_skill_btn = "ทีม & สกิล",
		zone_m01a_forest = "ป่ารอบเมือง",
		zone_m01b_town = "เมืองเริ่มทรุดโทรม",
		zone_m01c_drought = "เมืองแห้งแล้ง",

		-- RouteMapScreen
		map_legend = "⚔ ต่อสู้  ·  🛒 ร้านค้า  ·  ❓ อีเวนต์  ·  ⛺ ค่ายพัก  ·  💀 บอส (ด่าน 8 & 15)  |  แตะด่านที่ผ่านแล้วเพื่อเดินกลับไปเลือกเส้นทางอื่น",
		map_node_fight = "ต่อสู้",
		map_node_shop = "ร้านค้า",
		map_node_event = "อีเวนต์",
		map_node_camp = "ค่ายพัก",
		map_node_boss = "บอส",
		map_select_hint = "แตะโหนดที่สว่างเพื่อเดินทางต่อ",
		map_stage_short = "ด่าน {n}",
		map_completed_banner = "พิชิตแมพ 1 ครบ 15 ด่านแล้ว! (จบรอบเพื่อรับเงินถาวร)",

		-- WalkTransitionScreen
		walk_entering_stage = "กำลังมุ่งหน้าสู่ ด่าน {stage} · {zone}",
		walk_skip_hint = "แตะหน้าจอเพื่อข้าม >>",

		-- BattlePrepScreen
		prep_header_boss = "เตรียมสู้บอส · ด่าน {stage} ({zone})",
		prep_header_fight = "จัดวางทีม · ด่าน {stage} ({zone})",
		prep_start_battle = "เริ่มสู้!",
		prep_need_hero = "วางฮีโร่อย่างน้อย 1 ตัว",
		prep_remove_hero = "ถอดกลับแถบ",
		prep_tap_hint = "ลากหรือแตะฮีโร่แล้วแตะช่องฝั่งซ้าย (7×7) · แตะศัตรูเพื่อดูข้อมูล",
		prep_deployed_badge = "ลงสนาม",
		prep_bench_badge = "สำรอง",
		prep_supply_full = "เสบียงไม่พอ! (ใช้ {used}/{cap})",
		prep_bonus_exp = "+EXP",
		prep_enemy_info = "{name} · เลือด {hp} · โจมตี {atk} · ระยะ {range}",
		prep_boss_tag = "[บอส 2×2]",

		-- TeamSkillModal (2+2 Slot System)
		skill_normal_slots = "ช่องสกิลปกติ ({used}/{max})",
		skill_expander_slots = "ช่องพิเศษ: สกิลเปิดช่อง ({used}/2)",
		skill_bag_title = "กระเป๋าสกิลติดตัว ({count} ชิ้น)",
		skill_bag_empty = "ยังไม่มีสกิลในกระเป๋า (กดปุ่ม +สกิลสุ่ม ใน DEV BAR เพื่อทดสอบได้)",
		skill_btn_equip = "สวมใส่",
		skill_btn_unequip = "ถอด",
		skill_expander_tag = "เปิดช่อง",
		skill_err_duplicate = "ฮีโร่ตัวนี้ใส่สกิลชื่อนี้อยู่แล้ว",
		skill_err_slots_full = "ช่องสกิลเต็มแล้ว (ใส่สกิลเปิดช่องเพื่อขยายได้ถึง 4 ช่อง)",
		skill_err_class = "สกิลนี้ใช้ได้เฉพาะคลาส {class} เท่านั้น",
		skill_err_expander_full = "ใส่สกิลเปิดช่องได้สูงสุด 2 ชิ้น",
		skill_unequip_notice = "ถอดสกิลเปิดช่องแล้ว สกิลในช่องที่ปิดจะกลับเข้ากระเป๋าอัตโนมัติ",
		skill_page_title = "ทีม & สกิล",
		skill_hero_level = "เลเวล {lv} · เสบียง {supply}",
		rarity_common = "ทั่วไป",
		rarity_rare = "หายาก",
		rarity_epic = "พิเศษ",
		rarity_legendary = "ตำนาน",

		-- RunNodeModal (M2 Camp / Shop / Event / Battle Outcome Mock)
		node_camp_title = "ค่ายพักริมทาง",
		node_camp_desc = "พักฟื้นให้ฮีโร่ทั้งทีมฟื้นเลือด 35% (ไม่เกินเลือดสูงสุด)",
		node_camp_action = "⛺ พักฟื้นทั้งทีม (+35% HP)",
		node_event_title = "ของฝากระหว่างทาง",
		node_event_desc = "แถวนี้ไม่มีผู้กล้าคนใหม่แล้ว แต่ชาวบ้านจำพวกเราได้ และฝากเหรียญไว้ให้เป็นค่าเดินทาง",
		node_event_gold = "เก็บเหรียญ +8 & ไปต่อ",
		-- Run shop
		runshop_title = "ร้านค้าพเนจร",
		runshop_skills = "หนังสือสกิล",
		runshop_lock_hint = "กดแม่กุญแจเพื่อเก็บไว้ซื้อครั้งหน้า",
		runshop_goods = "ของใช้",
		runshop_team_heal = "ยาทีม",
		runshop_team_heal_desc = "ฟื้นเลือดทั้งทีม {pct}%",
		runshop_full_heal = "ยาเข้มข้น",
		runshop_full_heal_desc = "เลือดเต็ม 1 ตัว",
		runshop_supply = "เสบียง +1",
		runshop_supply_desc = "วางฮีโร่ได้มากขึ้น",
		runshop_hero_roll = "สุ่มฮีโร่",
		runshop_hero_roll_desc = "เปิดให้ดูสูงสุด 3 ตัวที่ยังไม่มีในทีม เลือกเข้าทีมได้ 1 ตัว",
		runshop_no_hero = "ในทีมมีครบทุกตัวแล้ว",
		runshop_sold = "ซื้อแล้ว",
		runshop_leave = "เดินทางต่อ",
		runshop_pick_heal = "เลือกฮีโร่ที่จะดื่มยาเข้มข้น",
		runshop_pick_hero = "เลือกผู้กล้าเข้าทีม 1 ตัว",
		runshop_back = "กลับ",
		runshop_hp = "เลือด {hp}/{max}",
		runshop_err_gold = "เหรียญไม่พอ",
		runshop_err_hp = "เลือดเต็มอยู่แล้ว",

		-- Recruit events
		event_cost_gold = "จ่าย {gold} เหรียญ · {hero}เข้าทีม",
		event_cost_poor = "ต้องใช้ {gold} เหรียญ (มี {have})",
		event_cost_hp = "ทั้งทีมเสียเลือด {pct}% · {hero}เข้าทีม",
		event_pass_free = "ไม่เสียอะไร",
		event_stranger = "คนแปลกหน้า",
		event_dine_and_dash_title = "ชักดาบ",
		event_dine_and_dash_desc = "มีคนกำลังชักดาบร้านอาหาร และในมือก็มีดาบจริง ๆ การแต่งตัวดูคุ้นตาอย่างประหลาด บัตรเชิญในกระเป๋าเรากะพริบขึ้นมา",
		event_dine_and_dash_quote = "“กระเป๋าเงินน่าจะตกอยู่ระหว่างมิติ... พูดจริงนะ”",
		event_dine_and_dash_accept = "เข้าไปคุยและจ่ายค่าอาหารให้",
		event_dine_and_dash_pass = "เดินผ่านไปเฉย ๆ",
		event_fair_gunner_title = "มือปืนงานวัด",
		event_fair_gunner_desc = "ร้านปาเป้าในงานวัดเหลือแต่ชั้นเปล่า คนยิงกอดตุ๊กตา 40 ตัว เจ้าของร้านยืนน้ำตาคลอ",
		event_fair_gunner_quote = "“ก็ป้ายเขียนว่ายิงโดนแล้วเอาไปเลย ฉันก็แค่ยิงโดน”",
		event_fair_gunner_accept = "จ่ายค่าตุ๊กตาคืนร้าน",
		event_fair_gunner_pass = "ทำเป็นดูปลาทองแล้วเดินต่อ",
		event_phone_charger_title = "ชาร์จแบตด้วยเวท",
		event_phone_charger_desc = "ไฟดับทั้งซอย แต่มีแผงหนึ่งสว่างจ้า ป้ายเขียนว่า “ชาร์จมือถือ 5 บาท” ไม่มีปลั๊กสักอัน มีแต่ไม้เท้า",
		event_phone_charger_quote = "“เต็มร้อยแล้วค่ะ คิวต่อไปเชิญเลย”",
		event_phone_charger_accept = "จ่ายค่าเช่าแผงที่ค้างไว้ให้",
		event_phone_charger_pass = "เดินต่อในความมืด",
		event_breathing_mannequin_title = "หุ่นลองเสื้อที่หายใจ",
		event_breathing_mannequin_desc = "ร้านเสื้อร้างมีหุ่นเรียงกันห้าตัว ตัวที่สี่กะพริบตา และเพิ่งมีเสียงท้องร้อง",
		event_breathing_mannequin_quote = "“...เสียงเมื่อกี้มาจากตัวที่ห้า”",
		event_breathing_mannequin_accept = "แบ่งอาหารของทีมให้",
		event_breathing_mannequin_pass = "บอกว่า “เสื้อสวยนะ” แล้วเดินออก",
		event_bikeless_rider_title = "วินไม่มีมอเตอร์ไซค์",
		event_bikeless_rider_desc = "คนตัวยักษ์ใส่เสื้อวินทับเกราะ ไม่มีรถ แต่แบกผู้โดยสารวิ่งส่งถึงที่ คิวยาวถึงปากซอย",
		event_bikeless_rider_quote = "“ขึ้นหลังมาเลย ไม่ต้องใส่หมวกกันน็อก ฉันใส่ให้แล้ว”",
		event_bikeless_rider_accept = "จ่ายค่าเสื้อวินที่ค้างไว้ให้",
		event_bikeless_rider_pass = "ต่อคิวไม่ไหว เดินเอง",
		event_monkey_ransom_title = "ค่าไถ่",
		event_monkey_ransom_desc = "ลิงถือปืนมัดคนไว้กับเสา คนถูกมัดบ่นไม่หยุดว่าเชือกผูกผิดวิธี",
		event_monkey_ransom_quote = "“ปมแบบนี้หลุดง่ายจะตาย มา เดี๋ยวสอนมัดใหม่”",
		event_monkey_ransom_accept = "จ่ายค่าไถ่ให้ลิง",
		event_monkey_ransom_pass = "ย่องผ่านตอนลิงเถียงกัน",

		node_battle_title = "จำลองผลด่านบอส",
		node_battle_desc = "วางฮีโร่ {count} ตัวพร้อมสู้ด่าน {stage} แล้ว บอสยังไม่ได้ออกแบบ เลือกผลไฟต์เองไปก่อน",
		node_battle_win = "จำลองชนะ (+{gold} เหรียญ · +{exp} EXP)",
		node_battle_lose = "จำลองแพ้ (กลับไปจัดทีมใหม่)",

		-- BattleScreen (fight replay + result)
		battle_stage_title = "ด่าน {stage} · {zone}",
		battle_exit_menu = "เมนู",
		battle_speed = "ความเร็ว {n}x",
		battle_won_title = "ชนะแล้ว!",
		battle_lost_title = "ทีมล้มหมดแล้ว",
		battle_timeout_title = "หมดเวลา ชนะไม่ทัน",
		battle_reward = "+{gold} เหรียญ · ฮีโร่ในสนามได้ตัวละ +{exp} EXP",
		battle_lost_hint = "สู้ใหม่ได้โดยใช้เงินถาวร จัดทีมใหม่ได้ก่อนเริ่ม",
		battle_col_hero = "ฮีโร่",
		battle_col_damage = "ดาเมจ",
		battle_col_taken = "โดนตี",
		battle_col_kills = "ล้มศัตรู",
		battle_col_hp = "เลือด",
		battle_fallen_hp = "ล้ม · กลับมา {hp}",
		battle_fallen = "ล้ม",
		battle_continue = "ไปต่อ",
		battle_retry = "สู้ใหม่ (★{cost})",
		battle_retry_poor = "เงินถาวรไม่พอ (มี ★{have} ต้องใช้ ★{cost})",
		battle_end_run = "จบรอบ (ได้ ★{reward})",

		-- Map 1 Enemies & Bosses
		enemy_monkey_name = "ลิงบ้ากลายพันธุ์",
		enemy_monkey_desc = "ถือไรเฟิลยิงจากระยะ 4 ช่อง",
		enemy_tani_name = "ผีนางตานี",
		enemy_tani_desc = "ฟาดด้วยเครือกล้วย อัลติเรียกต้นกล้วยผีถล่มรอบเป้าหมาย",
		enemy_pigeon_name = "นกพิราบกลายพันธุ์",
		enemy_pigeon_desc = "อ้วนอึด จิกช้าแต่เจ็บ",
		enemy_mosquito_name = "ยุงยักษ์กลายพันธุ์",
		enemy_mosquito_desc = "บินเร็ว แทงถี่ที่สุด",
		enemy_krahang_name = "กระหัง",
		enemy_krahang_desc = "พัดกระด้งใส่จากระยะ 2 ช่อง อัลติเรียกพายุหมุนใส่เป้าหมาย",
		boss_m01_d8_name = "จ่าฝูงแมงป่องยักษ์",
		boss_m01_d8_desc = "บอสด่าน 8 (2×2 ช่อง) กวาดหางพิษใส่แถวหน้า",
		boss_m01_d15_name = "ควายร้อยตา",
		boss_m01_d15_desc = "บอสด่าน 15 (2×2 ช่อง) ตาขึ้นทั่วทั้งตัว พุ่งชนเป็นแถวตรง",
	},

	en = {
		-- Game Title
		game_title = "TACTICAL HERO",
		game_subtitle = "Isekai Pixel Roguelite",

		-- Boot Screen
		boot_init_env = "Initializing 2D viewport...",
		boot_loading_profile = "Loading player profile...",
		boot_load_failed = "Could not load your save. Please rejoin; your save is still safe.",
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
		menu_back = "Back",

		-- Hero Browser
		hero_screen_title_roster = "Permanent Hero Roster",
		hero_screen_title_starter = "Choose Starter Hero",
		hero_stat_hp = "HP",
		hero_stat_atk = "ATK",
		hero_stat_range = "Range",
		hero_stat_range_unit = "{n} tiles",
		hero_stats_title = "Level 1 Stats",
		hero_stat_interval = "Attack every",
		hero_stat_interval_unit = "{n}s",
		hero_stat_speed = "Speed",
		hero_stat_speed_unit = "{n} tiles/s",
		hero_stat_supply = "Supply",
		hero_stat_stacks = "Ult after",
		hero_stat_stacks_unit = "{n} hits",
		hero_stat_ult = "Ult damage",
		hero_pattern_title = "Attack Pattern (Blue = Hero)",
		hero_race_trait_label = "Race Trait",
		hero_burst_label = "Power Burst (3s)",
		hero_ult_label = "Ultimate",
		hero_status_unlocked = "Unlocked",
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
		class_sword = "Sword & Shield",
		class_mage = "Mage",
		class_gunner = "Gunner",
		class_assassin = "Assassin",
		class_tank = "Heavy Tank",
		class_short_sword = "Sword",
		class_short_gunner = "Gunner",
		class_short_mage = "Mage",
		class_short_assassin = "Assassin",
		class_short_tank = "Tank",

		-- Human Heroes & Traits
		hero_human_sword_name = "Sword & Shield",
		hero_human_mage_name = "Crystal Mage",
		hero_human_gunner_name = "Plumed Gunner",
		hero_human_assassin_name = "Assassin",
		hero_human_tank_name = "Heavy Tank",
		hero_placeholder_name = "{class} ({race})",

		trait_human = "Well-rounded starter race with steady progression.",
		trait_placeholder = "Race trait will be revealed in a future update.",

		burst_sword = "Hits 20% harder and takes 30% less damage for 3 seconds.",
		burst_mage = "Spells hit 30% harder and cast faster for 3 seconds.",
		burst_gunner = "Fires rapid high-velocity shots for 3 seconds.",
		burst_assassin = "Slashes much faster for 3 seconds.",
		burst_tank = "Hits 30% harder and takes 30% less damage for 3 seconds.",

		ult_sword = "Heavy cleave against the nearest enemy.",
		ult_mage = "Arcane blast hitting the target and the 8 tiles around it.",
		ult_gunner = "Armor-piercing shot at the nearest enemy, at any angle.",
		ult_assassin = "Blade flurry on the target, stronger while it fights an ally.",
		ult_tank = "Earth-shattering slam sweeping all 3 tiles ahead.",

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
		dev_add_skill = "+Skill",
		dev_add_hero = "+Hero",

		-- Milestone 2: Run HUD & Zones
		run_menu_btn = "Menu",
		run_map_btn = "Map",
		run_stage_label = "Map {map} · Stage {stage}/15 · {zone}",
		run_team_skill_btn = "Team & Skills",
		zone_m01a_forest = "Forest Outskirts",
		zone_m01b_town = "Decaying Town",
		zone_m01c_drought = "Scorched City",

		-- RouteMapScreen
		map_legend = "⚔ Fight  ·  🛒 Shop  ·  ❓ Event  ·  ⛺ Camp  ·  💀 Boss (Stages 8 & 15)  |  Tap a cleared stage to walk back and take another route",
		map_node_fight = "Fight",
		map_node_shop = "Shop",
		map_node_event = "Event",
		map_node_camp = "Camp",
		map_node_boss = "Boss",
		map_select_hint = "Tap an available glowing node to advance",
		map_stage_short = "Stg {n}",
		map_completed_banner = "Map 1 cleared (15/15)! End run to claim Permanent Gold.",

		-- WalkTransitionScreen
		walk_entering_stage = "Marching to Stage {stage} · {zone}",
		walk_skip_hint = "Tap anywhere to skip >>",

		-- BattlePrepScreen
		prep_header_boss = "Boss Prep · Stage {stage} ({zone})",
		prep_header_fight = "Deploy Team · Stage {stage} ({zone})",
		prep_start_battle = "Fight!",
		prep_need_hero = "Deploy at least 1 hero",
		prep_remove_hero = "Bench Hero",
		prep_tap_hint = "Drag or tap a hero, then tap left 7×7 grid · Tap enemy to inspect",
		prep_deployed_badge = "Field",
		prep_bench_badge = "Bench",
		prep_supply_full = "Not enough supply! ({used}/{cap})",
		prep_bonus_exp = "+EXP",
		prep_enemy_info = "{name} · HP {hp} · ATK {atk} · Range {range}",
		prep_boss_tag = "[BOSS 2×2]",

		-- TeamSkillModal
		skill_normal_slots = "Normal Slots ({used}/{max})",
		skill_expander_slots = "Expander Slots ({used}/2)",
		skill_bag_title = "Skill Bag ({count})",
		skill_bag_empty = "Skill bag is empty (use +Skill in DEV BAR to test)",
		skill_btn_equip = "Equip",
		skill_btn_unequip = "Remove",
		skill_expander_tag = "Expander",
		skill_err_duplicate = "Hero already has this passive equipped",
		skill_err_slots_full = "Normal slots full (equip Slot Expanders up to 4)",
		skill_err_class = "Restricted to {class} class only",
		skill_err_expander_full = "Max 2 different Slot Expanders allowed",
		skill_unequip_notice = "Removing an expander returns overflow skills safely to your bag.",
		skill_page_title = "Team & Skills",
		skill_hero_level = "Level {lv} · Supply {supply}",
		rarity_common = "Common",
		rarity_rare = "Rare",
		rarity_epic = "Epic",
		rarity_legendary = "Legendary",

		-- RunNodeModal
		node_camp_title = "Roadside Camp",
		node_camp_desc = "Rest to restore 35% max HP to every hero in your team.",
		node_camp_action = "⛺ Rest Team (+35% HP)",
		node_event_title = "A Gift on the Road",
		node_event_desc = "No new hero around here, but the villagers recognise us and offer coins for the journey.",
		node_event_gold = "Collect +8 Run Gold & Continue",
		-- Run shop
		runshop_title = "Wandering Shop",
		runshop_skills = "Skill Books",
		runshop_lock_hint = "Tap a lock to keep it for next time",
		runshop_goods = "Supplies",
		runshop_team_heal = "Team Potion",
		runshop_team_heal_desc = "Heals the team {pct}%",
		runshop_full_heal = "Strong Potion",
		runshop_full_heal_desc = "Full HP, 1 hero",
		runshop_supply = "Supply +1",
		runshop_supply_desc = "Deploy more heroes",
		runshop_hero_roll = "Hero Roll",
		runshop_hero_roll_desc = "See up to 3 heroes you do not have yet and pick 1",
		runshop_no_hero = "You already have every hero",
		runshop_sold = "Bought",
		runshop_leave = "Move On",
		runshop_pick_heal = "Who drinks the strong potion?",
		runshop_pick_hero = "Pick 1 hero to join the team",
		runshop_back = "Back",
		runshop_hp = "HP {hp}/{max}",
		runshop_err_gold = "Not enough coins",
		runshop_err_hp = "HP is already full",

		-- Recruit events
		event_cost_gold = "Pay {gold} coins · {hero} joins",
		event_cost_poor = "Needs {gold} coins (you have {have})",
		event_cost_hp = "Team loses {pct}% HP · {hero} joins",
		event_pass_free = "Costs nothing",
		event_stranger = "Stranger",
		event_dine_and_dash_title = "Dine and Dash",
		event_dine_and_dash_desc = "Someone is skipping out on a restaurant bill, sword in hand. Those clothes look oddly familiar. The invitation card in our bag starts to blink.",
		event_dine_and_dash_quote = "“My purse must have dropped between worlds... honest.”",
		event_dine_and_dash_accept = "Talk and pay the bill",
		event_dine_and_dash_pass = "Walk on by",
		event_fair_gunner_title = "Fairground Gunner",
		event_fair_gunner_desc = "The shooting stall has nothing left but empty shelves. The shooter hugs 40 stuffed toys while the owner holds back tears.",
		event_fair_gunner_quote = "“The sign says hit it and keep it. I hit it.”",
		event_fair_gunner_accept = "Pay for the toys",
		event_fair_gunner_pass = "Pretend to watch goldfish",
		event_phone_charger_title = "Charged by Magic",
		event_phone_charger_desc = "The whole street is dark, except for one bright stall: “Phone charging, 5 baht”. Not a socket in sight, only a staff.",
		event_phone_charger_quote = "“One hundred percent. Next, please.”",
		event_phone_charger_accept = "Pay the overdue stall rent",
		event_phone_charger_pass = "Walk on in the dark",
		event_breathing_mannequin_title = "The Breathing Mannequin",
		event_breathing_mannequin_desc = "Five mannequins stand in an empty clothes shop. The fourth one blinks, and its stomach just growled.",
		event_breathing_mannequin_quote = "“...That was number five.”",
		event_breathing_mannequin_accept = "Share the team's food",
		event_breathing_mannequin_pass = "Say “nice shirt” and leave",
		event_bikeless_rider_title = "Taxi Without a Bike",
		event_bikeless_rider_desc = "A giant wears a motorbike taxi vest over armour. No bike, so passengers ride on their back. The queue reaches the corner.",
		event_bikeless_rider_quote = "“Hop on. No helmet needed, I am wearing one.”",
		event_bikeless_rider_accept = "Pay the overdue vest fee",
		event_bikeless_rider_pass = "Skip the queue and walk",
		event_monkey_ransom_title = "Ransom",
		event_monkey_ransom_desc = "Monkeys with rifles have tied someone to a pole. The captive will not stop complaining about the knots.",
		event_monkey_ransom_quote = "“That knot slips in a second. Come here, I will teach you.”",
		event_monkey_ransom_accept = "Pay the monkeys",
		event_monkey_ransom_pass = "Sneak past while they argue",

		node_battle_title = "Boss Battle Mock",
		node_battle_desc = "{count} hero(es) deployed for Stage {stage}. Bosses are not designed yet, so choose the result.",
		node_battle_win = "Simulate Win (+{gold} Gold · +{exp} EXP)",
		node_battle_lose = "Simulate Defeat (Back to Prep)",

		-- BattleScreen (fight replay + result)
		battle_stage_title = "Stage {stage} · {zone}",
		battle_exit_menu = "Menu",
		battle_speed = "Speed {n}x",
		battle_won_title = "Victory!",
		battle_lost_title = "Your team was defeated",
		battle_timeout_title = "Out of time",
		battle_reward = "+{gold} Gold · +{exp} EXP for each deployed hero",
		battle_lost_hint = "Fight again with permanent gold. You can rearrange the team first.",
		battle_col_hero = "Hero",
		battle_col_damage = "Damage",
		battle_col_taken = "Taken",
		battle_col_kills = "Kills",
		battle_col_hp = "HP",
		battle_fallen_hp = "Down · back with {hp}",
		battle_fallen = "Down",
		battle_continue = "Continue",
		battle_retry = "Fight again (★{cost})",
		battle_retry_poor = "Not enough gold (have ★{have}, need ★{cost})",
		battle_end_run = "End run (get ★{reward})",

		-- Map 1 Enemies & Bosses
		enemy_monkey_name = "Mutant Mad Monkey",
		enemy_monkey_desc = "Fires a rifle from 4 tiles away.",
		enemy_tani_name = "Nang Tani",
		enemy_tani_desc = "Swings a banana bunch. Her ultimate drops a haunted banana tree on a 3×3 area.",
		enemy_pigeon_name = "Mutant Pigeon",
		enemy_pigeon_desc = "Tough and slow, but its toxic peck hits hard.",
		enemy_mosquito_name = "Giant Mutant Mosquito",
		enemy_mosquito_desc = "Fast flyer with the quickest stabs.",
		enemy_krahang_name = "Krahang",
		enemy_krahang_desc = "Fans gusts from 2 tiles away. His ultimate traps the target in a whirlwind.",
		boss_m01_d8_name = "Giant Dune Scorpion",
		boss_m01_d8_desc = "Stage 8 Boss (2×2) sweeping venom across the frontline.",
		boss_m01_d15_name = "Hundred-Eyed Buffalo",
		boss_m01_d15_desc = "Stage 15 Boss (2×2) charging straight down the lane.",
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
