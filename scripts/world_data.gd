class_name WorldData
extends RefCounted

# Centralized asset preloads, tuning constants, district layout & collision queries.

const TEX_GROUND := preload("res://assets/sprites/ground_district.png")
const TEX_OUTFITS := [
	preload("res://assets/sprites/outfit_0.png"),
	preload("res://assets/sprites/outfit_1.png"),
	preload("res://assets/sprites/outfit_2.png"),
	preload("res://assets/sprites/outfit_3.png"),
	preload("res://assets/sprites/outfit_4.png"),
	preload("res://assets/sprites/outfit_5.png"),
]
const TEX_ZOMBIES := [
	preload("res://assets/sprites/zombie_0.png"),
	preload("res://assets/sprites/zombie_1.png"),
	preload("res://assets/sprites/zombie_2.png"),
]
const TEX_ZOMBIE_BURN_1 := preload("res://assets/sprites/zombie_burn_1.png")
const TEX_ZOMBIE_BURN_2 := preload("res://assets/sprites/zombie_burn_2.png")
const TEX_ZOMBIE_SKELETON := preload("res://assets/sprites/zombie_skeleton.png")
const TEX_SHOP_FLOOR := preload("res://assets/sprites/shop_2020_floor.png")
const TEX_SHOP_WALL_BACK := preload("res://assets/sprites/shop_wall_back.png")
const TEX_SHOP_WALL_FRONT := preload("res://assets/sprites/shop_wall_front.png")
const TEX_SHOP_WALL_FRONT_BROKEN := preload("res://assets/sprites/shop_wall_front_broken.png")
const TEX_SHOP_WALL_LEFT := preload("res://assets/sprites/shop_wall_left.png")
const TEX_SHOP_WALL_LEFT_BROKEN := preload("res://assets/sprites/shop_wall_left_broken.png")
const TEX_SHOP_WALL_RIGHT := preload("res://assets/sprites/shop_wall_right.png")
const TEX_SHOP_WALL_RIGHT_BROKEN := preload("res://assets/sprites/shop_wall_right_broken.png")
const TEX_UI_REVOLVER_HD := preload("res://assets/sprites/ui_item_revolver_hd.png")
const TEX_UI_WATER_HD := preload("res://assets/sprites/ui_item_water_hd.png")
const TEX_UI_OPEN_BACKPACK := preload("res://assets/sprites/ui_open_backpack_stack.png")
const TEX_UI_FRONT_BACKPACK := preload("res://assets/sprites/ui_front_backpack.png")
const TEX_UI_SMARTWATCH := preload("res://assets/sprites/ui_smartwatch_stack.png")
const TEX_UI_DAY_NIGHT_DIAL := preload("res://assets/sprites/ui_day_night_dial.png")
const TEX_AMMO_BOX := preload("res://assets/sprites/prop_ammo_box.png")
const TEX_UI_AMMO_BOX_HD := preload("res://assets/sprites/ui_item_ammo_box_hd.png")
const TEX_UI_AMMO_HD := preload("res://assets/sprites/ui_item_ammo_hd.png")
const TEX_UI_REVOLVER_CYLINDER := preload("res://assets/sprites/ui_revolver_cylinder.png")
const TEX_FLASHLIGHT := preload("res://assets/sprites/prop_flashlight.png")
const TEX_UI_FLASHLIGHT_HD := preload("res://assets/sprites/ui_item_flashlight_hd.png")
const TEX_BATTERY := preload("res://assets/sprites/prop_battery.png")
const TEX_UI_BATTERY_HD := preload("res://assets/sprites/ui_item_battery_hd.png")
const TEX_UI_HAND_FP := preload("res://assets/sprites/ui_hand_fp_stack.png")
const TEX_UI_HAND_SCOOP := preload("res://assets/sprites/ui_hand_scoop_stack.png")
const TEX_RV_FLOOR := preload("res://assets/sprites/rv_floor.png")
const TEX_RV_BODY_BAKED := preload("res://assets/sprites/rv_body_baked.png")
const TEX_RV_DOOR := preload("res://assets/sprites/rv_door.png")
const TEX_RV_ROOF := preload("res://assets/sprites/rv_roof.png")
const TEX_RV_SEAT := preload("res://assets/sprites/rv_prop_seat.png")
const TEX_RV_FRIDGE := preload("res://assets/sprites/rv_prop_fridge.png")
const TEX_RV_CABINET := preload("res://assets/sprites/rv_prop_cabinet.png")
const TEX_BLUEPRINT := preload("res://assets/sprites/prop_blueprint.png")
const TEX_UI_BLUEPRINT_HD := preload("res://assets/sprites/ui_item_blueprint_hd.png")
const TEX_RV_MOD_RAIN_ROOF := preload("res://assets/sprites/rv_mod_rain_roof.png")
const TEX_RV_MOD_WATER_TANK := preload("res://assets/sprites/rv_mod_water_tank.png")
const TEX_UI_WATER_TANK_HD := preload("res://assets/sprites/ui_water_tank_hd_stack.png")
const TEX_UI_MECH_BTN := preload("res://assets/sprites/ui_mech_btn_stack.png")
const TEX_SCRAP := preload("res://assets/sprites/prop_scrap.png")
const TEX_UI_SCRAP_HD := preload("res://assets/sprites/ui_item_scrap_hd.png")
const TEX_PCB := preload("res://assets/sprites/prop_pcb.png")
const TEX_UI_PCB_HD := preload("res://assets/sprites/ui_item_pcb_hd.png")
const TEX_SPONGE := preload("res://assets/sprites/prop_sponge.png")
const TEX_UI_SPONGE_HD := preload("res://assets/sprites/ui_item_sponge_hd.png")
const TEX_MANUAL := preload("res://assets/sprites/prop_manual.png")
const TEX_UI_MANUAL_HD := preload("res://assets/sprites/ui_item_manual_hd.png")
const TEX_UI_MANUAL_PAPER := preload("res://assets/sprites/ui_manual_paper_stack.png")
const TEX_UI_NOTEBOOK_TABS := preload("res://assets/sprites/ui_notebook_tabs_stack.png")
const TEX_MOUTAI := preload("res://assets/sprites/prop_moutai.png")
const TEX_UI_MOUTAI_HD := preload("res://assets/sprites/ui_item_moutai_hd.png")
const TEX_GOLD_BAR := preload("res://assets/sprites/prop_gold_bar.png")
const TEX_UI_GOLD_BAR_HD := preload("res://assets/sprites/ui_item_gold_bar_hd.png")
const TEX_LOCKPICK := preload("res://assets/sprites/prop_lockpick.png")
const TEX_UI_LOCKPICK_HD := preload("res://assets/sprites/ui_item_lockpick_hd.png")
const TEX_UI_LOCK_KEYHOLE_HD := preload("res://assets/sprites/ui_lock_keyhole_hd.png")
const TEX_UI_LOCK_BODY_HD := preload("res://assets/sprites/ui_lock_body_hd.png")
const TEX_UI_LOCK_BOLTS_HD := preload("res://assets/sprites/ui_lock_bolts_hd.png")
const TEX_UI_INSPECT_MOUTAI_REAL := preload("res://assets/sprites/ui_inspect_moutai_real.png")
const TEX_UI_INSPECT_MOUTAI_FAKE := preload("res://assets/sprites/ui_inspect_moutai_fake.png")

# Extraction-shooter (搜打撤) Collectible Rarity Tiers
const RARITY_DEFS := {
	"green":  {"label": "精良", "col": Color(0.30, 0.88, 0.46), "glow": Color(0.24, 0.86, 0.42)},
	"blue":   {"label": "稀有", "col": Color(0.32, 0.68, 0.98), "glow": Color(0.24, 0.62, 0.98)},
	"purple": {"label": "史诗", "col": Color(0.76, 0.42, 0.98), "glow": Color(0.72, 0.34, 0.98)},
	"gold":   {"label": "传说", "col": Color(0.98, 0.78, 0.24), "glow": Color(0.98, 0.74, 0.18)},
	"red":    {"label": "绝密", "col": Color(0.98, 0.26, 0.26), "glow": Color(0.98, 0.20, 0.20)},
}
const TEX_WEAR_BACKPACK := preload("res://assets/sprites/prop_wear_backpack.png")
const TEX_UI_CHARS_HD := [
	preload("res://assets/sprites/ui_char_hd_0.png"),
	preload("res://assets/sprites/ui_char_hd_1.png"),
	preload("res://assets/sprites/ui_char_hd_2.png"),
	preload("res://assets/sprites/ui_char_hd_3.png"),
	preload("res://assets/sprites/ui_char_hd_4.png"),
	preload("res://assets/sprites/ui_char_hd_5.png"),
]
const TEX_SHOP_ROOF := preload("res://assets/sprites/shop_2020_roof.png")
const TEX_DOOR := preload("res://assets/sprites/shop_2020_door.png")
const TEX_DOOR_BROKEN := preload("res://assets/sprites/shop_2020_door_broken.png")
const TEX_SHELF := preload("res://assets/sprites/prop_shelf.png")
const TEX_FRIDGE := preload("res://assets/sprites/prop_fridge.png")
const TEX_FRIDGE_OPENED := preload("res://assets/sprites/prop_fridge_opened.png")
const TEX_UI_FRIDGE_HD := preload("res://assets/sprites/ui_fridge_hd_stack.png")
const TEX_DISPLAY_CABINET := preload("res://assets/sprites/barber_cabinet.png")
const TEX_DISPLAY_CABINET_OPEN := preload("res://assets/sprites/barber_cabinet_open.png")
const TEX_UI_DISPLAY_CABINET := preload("res://assets/sprites/barber_cabinet_ui.png")
const TEX_UI_RV_FRIDGE_HD := preload("res://assets/sprites/ui_rv_fridge_hd_stack.png")
const TEX_UI_RV_CABINET_HD := preload("res://assets/sprites/ui_rv_cabinet_hd_stack.png")
const TEX_UI_NAV_BTN := preload("res://assets/sprites/ui_nav_btn_stack.png")
const TEX_COUNTER := preload("res://assets/sprites/prop_counter.png")
const TEX_REVOLVER := preload("res://assets/sprites/prop_revolver.png")
const TEX_GIB_ARM := preload("res://assets/sprites/prop_gib_arm.png")
const TEX_GIB_LEG := preload("res://assets/sprites/prop_gib_leg.png")
const TEX_BLDG_TALL := preload("res://assets/sprites/building_tall.png")
const TEX_BLDG_MID := preload("res://assets/sprites/building_mid.png")
const TEX_BLDG_WARM := preload("res://assets/sprites/building_warm.png")
const Buildings := preload("res://scripts/building_catalog.gd")
const TEX_BLDG_YJ_LOBBY_GLASS_FRONT := preload("res://assets/sprites/bldg_yj_lobby_glass_front.png")
const TEX_PROP_TRAPPED_ZOMBIES_4F := preload("res://assets/sprites/prop_trapped_zombies_4f.png")
const TEX_PHARMACY_FLOOR := preload("res://assets/sprites/pharmacy_floor.png")
const TEX_PHARMACY_SHELL := preload("res://assets/sprites/pharmacy_shell.png")
const TEX_PHARMACY_ROOF := preload("res://assets/sprites/pharmacy_roof.png")
const TEX_PHARMACY_DOOR := preload("res://assets/sprites/pharmacy_door.png")
const TEX_PHARMACY_OCC := preload("res://assets/sprites/pharmacy_occ.png")
const TEX_PHARMACY_OCC_OPEN := preload("res://assets/sprites/pharmacy_occ_open.png")
const TEX_PHARMACY_CABINET_HOVER := preload("res://assets/sprites/pharmacy_cabinet_hover.png")
const TEX_NOODLE_FLOOR := preload("res://assets/sprites/noodle_floor.png")
const TEX_NOODLE_SHELL := preload("res://assets/sprites/noodle_shell.png")
const TEX_NOODLE_ROOF := preload("res://assets/sprites/noodle_roof.png")
const TEX_NOODLE_DOOR := preload("res://assets/sprites/noodle_door.png")
const TEX_NOODLE_OCC := preload("res://assets/sprites/noodle_occ.png")
const TEX_NOODLE_OCC_OPEN := preload("res://assets/sprites/noodle_occ_open.png")
const TEX_NOODLE_FREEZER_HOVER := preload("res://assets/sprites/noodle_freezer_hover.png")
const TEX_CLINIC_FLOOR := preload("res://assets/sprites/clinic_floor.png")
const TEX_CLINIC_SHELL := preload("res://assets/sprites/clinic_shell.png")
const TEX_CLINIC_ROOF := preload("res://assets/sprites/clinic_roof.png")
const TEX_CLINIC_DOOR := preload("res://assets/sprites/clinic_door.png")
const TEX_CLINIC_OCC := preload("res://assets/sprites/clinic_occ.png")
const TEX_CLINIC_OCC_OPEN := preload("res://assets/sprites/clinic_occ_open.png")
const TEX_CLINIC_CABINET_HOVER := preload("res://assets/sprites/clinic_cabinet_hover.png")
const TEX_APT_BASE_W := preload("res://assets/sprites/apt_base_wing_w.png")
const CityPlan := preload("res://scripts/city_plan.gd")
const StreetPlan := preload("res://scripts/street_plan.gd")
const MarketPlan := preload("res://scripts/market_plan.gd")
const SlabPlan := preload("res://scripts/slab_plan.gd")
const TEX_APT_BASE_E := preload("res://assets/sprites/apt_base_wing_e.png")
const TEX_APT_STAIR_GROUND := preload("res://assets/sprites/apt_stairwell_ground.png")
const TEX_APT_STAIR_LOWER := preload("res://assets/sprites/apt_stairwell_lower.png")
const TEX_APT_STAIR_UPPER := preload("res://assets/sprites/apt_stairwell_upper.png")
const TEX_APT_STAIR_TOP := preload("res://assets/sprites/apt_stairwell_top.png")
const TEX_APT_LANDING_NORTH := preload("res://assets/sprites/apt_landing_slab_north.png")
const TEX_APT_LANDING_SOUTH := preload("res://assets/sprites/apt_landing_slab_south.png")
const TEX_APT_WING_EXT_W := preload("res://assets/sprites/apt_wing_ext_w.png")
const TEX_APT_WING_EXT_E := preload("res://assets/sprites/apt_wing_ext_e.png")
const TEX_APT_ROOF := preload("res://assets/sprites/apt_roof.png")
const TEX_APT_DOOR := preload("res://assets/sprites/apt_door.png")
const TEX_APT_ROOM_DOOR := preload("res://assets/sprites/apt_room_door.png")
const TEX_APT_ROOF_DOOR := preload("res://assets/sprites/apt_roof_door.png")
const TEX_APT_DINING_TABLE := preload("res://assets/sprites/apt_dining_table.png")
const TEX_APT_BOX_HOVER := preload("res://assets/sprites/apt_box_hover.png")
const TEX_APT_HOVER_FRIDGE := preload("res://assets/sprites/apt_hover_fridge.png")
const TEX_APT_HOVER_WARDROBE := preload("res://assets/sprites/apt_hover_wardrobe.png")
const TEX_APT_HOVER_CABINET := preload("res://assets/sprites/apt_hover_cabinet.png")
const TEX_APT_OCC_W := preload("res://assets/sprites/apt_occ_w.png")
const TEX_APT_OCC_E := preload("res://assets/sprites/apt_occ_e.png")
const TEX_APT_FULL_OCC := preload("res://assets/sprites/apt_full_occ.png")
const TEX_APT_OCC_STAIR := preload("res://assets/sprites/apt_occ_stair.png")
const TEX_RV_OCC := preload("res://assets/sprites/rv_occ.png")
const TEX_DISTRICT_OCC := preload("res://assets/sprites/district_occ.png")
const TEX_APT_ROOM_CAPS_W := {
	"living": preload("res://assets/sprites/apt_cap_living_w.png"),
	"kitchen": preload("res://assets/sprites/apt_cap_kitchen_w.png"),
	"master_bed": preload("res://assets/sprites/apt_cap_master_bed_w.png"),
	"bath": preload("res://assets/sprites/apt_cap_bath_w.png"),
	"second_bed": preload("res://assets/sprites/apt_cap_second_bed_w.png"),
}
const TEX_APT_ROOM_CAPS_E := {
	"living": preload("res://assets/sprites/apt_cap_living_e.png"),
	"kitchen": preload("res://assets/sprites/apt_cap_kitchen_e.png"),
	"master_bed": preload("res://assets/sprites/apt_cap_master_bed_e.png"),
	"bath": preload("res://assets/sprites/apt_cap_bath_e.png"),
	"second_bed": preload("res://assets/sprites/apt_cap_second_bed_e.png"),
}
const TEX_APT_UNITS := {
	101: preload("res://assets/sprites/apt_unit_101.png"),
	102: preload("res://assets/sprites/apt_unit_102.png"),
	201: preload("res://assets/sprites/apt_unit_201.png"),
	202: preload("res://assets/sprites/apt_unit_202.png"),
	301: preload("res://assets/sprites/apt_unit_301.png"),
	302: preload("res://assets/sprites/apt_unit_302.png"),
	401: preload("res://assets/sprites/apt_unit_401.png"),
	402: preload("res://assets/sprites/apt_unit_402.png"),
	501: preload("res://assets/sprites/apt_unit_501.png"),
	502: preload("res://assets/sprites/apt_unit_502.png"),
}
const TEX_TREE := preload("res://assets/sprites/tree.png")
const TEX_TREE_REAL := [
	preload("res://assets/sprites/tree_real_0.png"),
	preload("res://assets/sprites/tree_real_1.png"),
	preload("res://assets/sprites/tree_real_2.png"),
	preload("res://assets/sprites/tree_real_3.png"),
	preload("res://assets/sprites/tree_real_4.png"),
	preload("res://assets/sprites/tree_real_5.png"),
]
const TEX_LAMP := preload("res://assets/sprites/lamp.png")
const TEX_YJ_GUARDRAIL := preload("res://assets/sprites/prop_yj_guardrail.png")
const TEX_YJ_PHONE_BOOTH := preload("res://assets/sprites/prop_yj_phone_booth.png")
const TEX_YJ_UTILITY_POLE := preload("res://assets/sprites/prop_yj_utility_pole.png")
const TEX_YJ_VEHICLE_SIGNAL := preload("res://assets/sprites/prop_yj_vehicle_signal.png")
const TEX_YJ_PED_SIGNAL := preload("res://assets/sprites/prop_yj_ped_signal.png")
const TEX_YJ_STREET_SIGN := preload("res://assets/sprites/prop_yj_street_sign.png")
const TEX_YJ_HYDRANT := preload("res://assets/sprites/prop_yj_hydrant.png")
const TEX_OVERPASS_PIER := preload("res://assets/sprites/env_overpass_pier_hd.png")
const TEX_OVERPASS_DECK := preload("res://assets/sprites/env_overpass_deck_hd.png")
const TEX_OVERPASS_RAMP_LOW := preload("res://assets/sprites/env_overpass_ramp_low.png")
const TEX_OVERPASS_RAMP_MID := preload("res://assets/sprites/env_overpass_ramp_mid.png")
const TEX_OVERPASS_RAMP_HIGH := preload("res://assets/sprites/env_overpass_ramp_high.png")
const TEX_BOTTLE := preload("res://assets/sprites/water_bottle.png")

const WORLD_LIMIT := 472.0
const SPEEDS := [28.0, 48.0, 74.0, 102.0, 130.0]
const SHOP_POS := Vector2(132.0, -134.0)
const SHOP_INTERIOR_RECT := Rect2(88.0, -165.0, 88.0, 60.0)
const DOOR_POS := Vector2(132.0, -103.0)

# [hour, cool_ambient_hex, warm_sun_hex, bg_hex, night_mix, atmo_tint_hex]
# Silky 24h Atmospheric Keyframes (C1-smoothstepped across 夜晚 / 黎明 / 日出 / 清晨 / 正午 / 下午 / 傍晚 / 入夜)
const LIGHTING := [
	[0.0,  "121e36", "223862", "0a101d", 1.00, "8aa4d0"],  # 夜晚 (Midnight)
	[4.5,  "15213c", "283e68", "0c1322", 0.96, "8fa6d2"],  # 深夜 (Pre-dawn)
	[5.4,  "2d2c52", "c87664", "1a1b32", 0.62, "cba0b8"],  # 黎明 (Dawn: violet shadow + soft rose)
	[6.3,  "3e4c6c", "f2a878", "242e42", 0.28, "e2c6c2"],  # 日出 (Sunrise: warm peach-gold low sun)
	[7.8,  "4c6682", "fae0a8", "2e3e50", 0.06, "e2eef8"],  # 清晨 (Morning: crisp cool blue + soft gold)
	[10.2, "5a6e82", "fff5e0", "3e4956", 0.00, "fafcff"],  # 上午
	[12.2, "687a8c", "fffcf0", "4a5562", 0.00, "ffffff"],  # 正午 (Noon: peak blazing sun, shortest shadows)
	[14.8, "506076", "fce0a6", "36404e", 0.02, "f8ecd8"],  # 午后
	[16.5, "3e4662", "f6a85c", "292e3e", 0.16, "f2cfa8"],  # 下午 (Golden Hour: rich honey-amber)
	[17.8, "2c284c", "e86434", "1c192e", 0.52, "e69278"],  # 傍晚 (Sunset: deep copper-orange low sun)
	[18.8, "1e2444", "5c4a68", "13172c", 0.82, "a89ec6"],  # 暮色 (Twilight: cool violet-indigo)
	[19.8, "14203a", "263a64", "0c1220", 0.97, "8fa6d2"],  # 入夜 (Nightfall)
	[24.0, "121e36", "223862", "0a101d", 1.00, "8aa4d0"],  # 夜晚
]

# Track shadow-casting building/tree footprints for real-time zombie sunlight/shadow detection
var shadow_casters: Array[Dictionary] = []

var authored := false
var ready_districts: Array[Rect2] = []
var world_half_w: float = WORLD_LIMIT
var world_half_h: float = WORLD_LIMIT
var terrain := TerrainSystem.new()
var chunks := WorldChunkManager.new()

const Court := preload("res://scripts/residential_court.gd")
const COURT_GROUND := preload("res://assets/sprites/lane_court_drive.png")
const GUARD := preload("res://assets/sprites/lane_court_guard.png")
const GUARD_ROOF := preload("res://assets/sprites/lane_court_guard_roof.png")
const REFUSE := preload("res://assets/sprites/lane_court_bins.png")
const HEDGE := preload("res://assets/sprites/lane_court_bed.png")
const FENCES := {
	8:preload("res://assets/sprites/lane_court_fence8.png"),
	72:preload("res://assets/sprites/lane_court_fence72.png"),
	120:preload("res://assets/sprites/lane_court_fence120.png"),
	336:preload("res://assets/sprites/lane_court_fence336.png"),
}
var court := {}
var guard_cover := {}
var static_props: Array[Dictionary] = []
var trapped_lobbies: Array[Dictionary] = []
var locked_doors: Array[Dictionary] = []
var barber := BarberShop.new()
var enterable_shops: Array[EnterableShop] = []
var apartments: Array[ApartmentBuildingSystem] = []
var overpass_deck_visuals: Array[Dictionary] = []
var overpass_ramp_visuals: Array[Dictionary] = []
var colliders: Array[Rect2] = []
var lamps: Array[Vector2] = []
var lamp_angles := {}
var lamp_heads := {} # Local horizontal offset and layer number by post position.
var west_street := {}
var south_block := {}
var south_street := {}
var power_wire_spans: Array[Array] = []  # Pairs of [Vector2(a), Vector2(b), z_height] connecting real utility poles!
var bottles: Array[Dictionary] = []
var ammo_pickups: Array[Dictionary] = []
var battery_pickups: Array[Dictionary] = []
var misc_pickups: Array[Dictionary] = []
var glass_panels: Array[Dictionary] = []
var searchable_containers: Array[Dictionary] = []
var revolver_pickup: Dictionary = {}
var flashlight_pickup: Dictionary = {}
var door_open: bool = false
var door_broken: bool = false
var shop_door: Dictionary = {}


static func apply_destructible_hit(obj: Dictionary, raw_dmg: float, hit_dir: Vector2, nearby_objs: Array) -> Dictionary:
	# Unified Destructible & Barricade Damage Formula:
	# - If another unbroken destructible is adjacent/bracing (within 5.5px of AABB), damage is reduced by (obj.weight + other.weight)!
	# - Doors have weight = 0.0; movable props have configurable weight (e.g., dining table = 6.0).
	if bool(obj.get("broken", false)):
		return {"damaged": false, "eff_dmg": 0.0, "braced": false, "broken_now": false}
	var pos := Vector2(obj.get("pos", obj.get("door_pos", Vector2.ZERO)))
	var half := Vector2(obj.get("half", Vector2(4.0, 7.5)))
	var my_rect := Rect2(pos - half, half * 2.0).grow(5.5)
	var my_w := float(obj.get("weight", 0.0))
	var brace_red := 0.0
	for other in nearby_objs:
		if other == obj or bool(other.get("broken", false)):
			continue
		if other.has("door_open") and bool(other.door_open):
			continue
		var opos := Vector2(other.get("pos", other.get("door_pos", Vector2.ZERO)))
		var ohalf := Vector2(other.get("half", Vector2(4.0, 7.5)))
		if my_rect.intersects(Rect2(opos - ohalf, ohalf * 2.0)):
			brace_red += my_w + float(other.get("weight", 0.0))
	var eff_dmg := maxf(1.0, raw_dmg - brace_red)
	obj["hp"] = maxf(0.0, float(obj.get("hp", 60.0)) - eff_dmg)
	obj["hit_t"] = 0.42
	obj["hit_dir"] = hit_dir.normalized() if hit_dir.length_squared() > 0.001 else Vector2.RIGHT
	var hp_ratio := float(obj.hp) / maxf(1.0, float(obj.get("max_hp", 60.0)))
	obj["crack_stage"] = 2 if hp_ratio <= 0.36 else (1 if hp_ratio <= 0.72 else 0)
	var broken_now := float(obj.hp) <= 0.0
	if broken_now:
		obj["broken"] = true
	return {"damaged": true, "eff_dmg": eff_dmg, "braced": brace_red > 0.01, "broken_now": broken_now}


static func destructible_spring_fx(obj: Dictionary) -> Dictionary:
	# Juicy Q-bouncy elastic impact tension (recoil squash + damped harmonic wobble + subtle rotational jolt!)
	var ht := float(obj.get("hit_t", 0.0))
	if ht <= 0.001:
		return {"scale": Vector2.ONE, "lean": Vector2.ZERO, "rot_jolt": 0.0, "flash": 0.0}
	var k := clampf(ht / 0.42, 0.0, 1.0)
	var env := k * k
	var osc := sin((1.0 - k) * TAU * 2.75) * env
	var hdir := Vector2(obj.get("hit_dir", Vector2.RIGHT))
	return {
		"scale": Vector2(1.0 + osc * 0.24, 1.0 - osc * 0.18),
		"lean": hdir * (osc * 2.6 + env * 1.1),
		"rot_jolt": osc * 0.22,
		"flash": env * 0.22,
	}


func build_district(store: WorldChunkStore = null) -> void:
	if store == null:
		store = WorldChunkStore.new()
	apartments.clear()
	static_props.clear()
	trapped_lobbies.clear()
	locked_doors.clear()
	chunks.clear()
	colliders.clear()
	shadow_casters.clear()
	lamps.clear()
	lamp_angles.clear()
	lamp_heads.clear()
	west_street = {}
	power_wire_spans.clear()
	bottles.clear()
	misc_pickups.clear()
	glass_panels.clear()
	door_open = false
	door_broken = false
	shop_door = {
		"name": "门", "pos": DOOR_POS, "door_pos": DOOR_POS, "half": Vector2(10.0, 3.0),
		"hp": 45.0, "max_hp": 45.0, "weight": 0.0, "broken": false,
		"hit_t": 0.0, "hit_dir": Vector2.ZERO, "crack_stage": 0, "is_shop_door": true,
	}

	# Convenience store shadow caster (roof + walls height ~36)
	shadow_casters.append({"rect": Rect2(84, -169, 96, 70), "height": 36.0, "view_height": 30.0})

	# --- Enterable 2020s Chinese Corner Convenience Store (NE quadrant, realistic 96x72 footprint) ---
	for seg in 5:
		var sx := float(seg) * 18.0
		var off_x := -36.0 + sx
		var b_item := _make_item(TEX_SHOP_WALL_BACK, 32, 1, 0, SHOP_POS + Vector2(off_x, -31), 0.0, 2)
		b_item["sub_rect"] = Rect2(sx, 0, 18, 4)
		static_props.append(b_item)

		var f_pos := SHOP_POS + Vector2(off_x, 31)
		var f_item := _make_item(TEX_SHOP_WALL_FRONT, 32, 1, 0, f_pos, 0.0, 2)
		f_item["sub_rect"] = Rect2(sx, 0, 18, 4)
		static_props.append(f_item)
		# Front storefront glass windows live in segments 0, 1 (left) and 3, 4 (right)
		if seg != 2:
			glass_panels.append({
				"rect": Rect2(f_pos - Vector2(9, 4), Vector2(18, 8)),
				"pos": f_pos, "broken": false, "item": f_item,
				"broken_tex": TEX_SHOP_WALL_FRONT_BROKEN, "is_door": false,
			})

	var side_cuts := [[0.0, 19.0], [19.0, 20.0], [39.0, 19.0]]
	for c_idx in side_cuts.size():
		var sy: float = side_cuts[c_idx][0]
		var sh_c: float = side_cuts[c_idx][1]
		var off_y := -29.0 + sy + sh_c * 0.5
		var l_pos := SHOP_POS + Vector2(-43, off_y)
		var l_item := _make_item(TEX_SHOP_WALL_LEFT, 32, 1, 0, l_pos, 0.0, 2)
		l_item["sub_rect"] = Rect2(0, sy, 4, sh_c)
		static_props.append(l_item)

		var r_pos := SHOP_POS + Vector2(43, off_y)
		var r_item := _make_item(TEX_SHOP_WALL_RIGHT, 32, 1, 0, r_pos, 0.0, 2)
		r_item["sub_rect"] = Rect2(0, sy, 4, sh_c)
		static_props.append(r_item)

		# Side glass windows live in segments 1 & 2
		if c_idx >= 1:
			glass_panels.append({
				"rect": Rect2(l_pos - Vector2(4, sh_c * 0.5), Vector2(8, sh_c)),
				"pos": l_pos, "broken": false, "item": l_item,
				"broken_tex": TEX_SHOP_WALL_LEFT_BROKEN, "is_door": false,
			})
			glass_panels.append({
				"rect": Rect2(r_pos - Vector2(4, sh_c * 0.5), Vector2(8, sh_c)),
				"pos": r_pos, "broken": false, "item": r_item,
				"broken_tex": TEX_SHOP_WALL_RIGHT_BROKEN, "is_door": false,
			})

	# Glass entrance door panel (shatterable when closed!)
	glass_panels.append({
		"rect": Rect2(DOOR_POS - Vector2(10, 4), Vector2(20, 8)),
		"pos": DOOR_POS, "broken": false, "item": {},
		"broken_tex": TEX_DOOR_BROKEN, "is_door": true,
	})

	# Hollow wall colliders (tightened slightly so characters/zombies never poke through wall edges!)
	colliders.append(Rect2(84, -169, 96, 8))   # Back wall
	colliders.append(Rect2(84, -167, 8, 66))   # Left wall
	colliders.append(Rect2(172, -167, 8, 66))  # Right wall
	colliders.append(Rect2(84, -107, 38, 8))   # Front-left glass wall
	colliders.append(Rect2(142, -107, 38, 8))  # Front-right glass wall

	# Realistic interior furniture (searchable refrigerators, shelves, checkout counter)
	var fixture_start := colliders.size()
	searchable_containers.clear()
	_add_searchable_container("fridge_left", "fridge", Vector2(114, -158), Vector2(26, 8), TEX_FRIDGE, TEX_FRIDGE_OPENED, TEX_UI_FRIDGE_HD)
	_add_searchable_container("fridge_right", "fridge", Vector2(150, -158), Vector2(26, 8), TEX_FRIDGE, TEX_FRIDGE_OPENED, TEX_UI_FRIDGE_HD)
	_add_prop_box(TEX_SHELF, 22, Vector2(152, -134), Vector2(26, 6))
	_add_prop_box(TEX_SHELF, 22, Vector2(152, -118), Vector2(26, 6))
	_add_prop_box(TEX_COUNTER, 15, Vector2(106, -124), Vector2(22, 8))

	var fixture_end := colliders.size()

	# Revolver, Flashlight, Batteries & .38 ammo boxes inside the convenience store!
	revolver_pickup = {"pos": Vector2(107, -124), "z_offset": 12.8, "collected": false}
	flashlight_pickup = {"pos": Vector2(114, -124), "z_offset": 12.8, "collected": false}
	ammo_pickups = [
		{"pos": Vector2(100, -124), "z_offset": 12.8, "count": 6, "collected": false},
		{"pos": Vector2(138, -142), "z_offset": 0.0,  "count": 6, "collected": false},
	]
	battery_pickups = [
		{"pos": Vector2(130, -132), "z_offset": 0.0, "collected": false},
		{"pos": Vector2(146, -126), "z_offset": 0.0, "collected": false},
	]

	var original := ApartmentBuildingSystem.new()
	original.setup()
	_add_apartment(original, 171.0)
	var residences := {}
	for site in SlabPlan.district(store, "--random-residence" in OS.get_cmdline_user_args()):
		var block := LaneResidence.new()
		block.build(site)
		residences[site.id] = block
		_add_apartment(block, block.roof_deck_z() / .85)

	# Step B2-1 (v2): True 1:1 Wall-to-Wall Yongjia Rd Street-Canyon Clusters (36-slice 1F + 32-slice upper floors!)
	# NE Yongjia Rd North Terrace (wall-to-wall right beside Convenience Store x=180, facing South rot=0.0!)
	_add_yj_modular_building(store, 0, "shophouse", Vector2(238, -142), 0.0, 1)    # 2.5F (94 slices) flush next to Convenience Store
	_add_yj_modular_building(store, 0, "lobby_glass", Vector2(354, -148), 0.0, 2)  # 3.5F (118 slices) wall-to-wall glass lobby w/ 8 trapped zombies
	_add_yj_modular_building(store, 0, "villa", Vector2(472, -146), 0.0, 2)        # 3.5F (128 slices) lane-house villa

	# SE Yongjia Rd South Terrace (wall-to-wall facing North rot=PI -> forms 1:1 Yongjia Rd Street Canyon!)
	_add_yj_modular_building(store, 0, "lobby_glass", Vector2(162, 156), PI, 3)    # 4.5F (150 slices) hero glass-lobby trapped-zombie block
	_add_yj_modular_building(store, 1, "shophouse", Vector2(278, 152), PI, 2)      # 3.5F (126 slices) wall-to-wall shophouse w/ awning & signage
	_add_yj_modular_building(store, 1, "villa", Vector2(392, 154), PI, 1)          # 2.5F (96 slices) wall-to-wall villa

	# SW Quadrant (tight lane alley south of BarberShop, facing East rot=-PI*0.5)
	_add_yj_modular_building(store, 2, "villa", Vector2(-368, 226), -PI * 0.5, 2)

	# Realistic muted 1:1 residential courtyard & street trees with procedural variety (shape, size, height & rotation!)
	var tree_pts: Array[Vector2] = [
		Vector2(-118, 200), Vector2(-186, 212), Vector2(-124, 246),
		Vector2(-228, 232), Vector2(-168, 256), Vector2(-254, 220),
		Vector2(88, 86), Vector2(-74, -84), Vector2(232, 86),
		Vector2(-444, -247), Vector2(-72, -238), Vector2(68, -118),
	]
	var tree_key := store.building_seed(Vector2i.ZERO,"centre/tree")
	var t_rng := RandomNumberGenerator.new()
	t_rng.seed = 19880917
	for i in tree_pts.size():
		# Preserve the remaining district variants after retiring the old west street tree.
		if i==9:
			t_rng.randi()
			t_rng.randf()
			t_rng.randf()
			t_rng.randf()
		var t_tex: Texture2D = TEX_TREE_REAL[t_rng.randi() % TEX_TREE_REAL.size()]
		var t_sc := t_rng.randf_range(0.82, 1.24)
		var t_h_mul := t_rng.randf_range(0.82, 1.24)
		var t_rot := t_rng.randf_range(0.0, TAU)
		var art:=StreetPlan.variant(StreetPlan.TREE,tree_pts[i],tree_key,"old" if i>=6 else "garden")
		if art!=StreetPlan.TREE:
			var tree:=WorldPropCatalog.make_prop_bundle(art,tree_pts[i],t_rot)
			var trunk:=Vector2.ONE*3.4*t_sc
			tree.collider=Rect2(tree_pts[i]-trunk,trunk*2.)
			_append_bundle(tree)
			continue
		var t_item := _make_item(t_tex, 44, 1, 0, tree_pts[i], t_rot, 2)
		t_item["scale"] = Vector2(t_sc, t_sc)
		t_item["spacing_mul"] = t_h_mul
		t_item["wind_sway"] = 1.0
		t_item["wind_trunk_frac"] = 0.44
		static_props.append(t_item)
		var trunk_r := 3.4 * t_sc
		colliders.append(Rect2(tree_pts[i] - Vector2(trunk_r, trunk_r), Vector2(trunk_r * 2.0, trunk_r * 2.0)))
		var crown_r := 18.0 * t_sc
		shadow_casters.append({"rect": Rect2(tree_pts[i] - Vector2(crown_r, crown_r), Vector2(crown_r * 2.0, crown_r * 2.0)), "height": 37.0 * t_h_mul, "crown_height": 43.0 * t_h_mul * t_sc})

	# 4 Corner streetlights
	var lamp_pts: Array[Vector2] = [
		Vector2(76, 76), Vector2(-76, 76), Vector2(76, -76), Vector2(-76, -76),
	]
	var lamp_key:=store.building_seed(Vector2i.ZERO,"centre/lighting")
	var light_id:=StreetPlan.choose(["city_walklamp","lamp"],lamp_key)
	for point in lamp_pts:
		var angle:=(-point).angle()
		_register_lamp(light_id,point,angle)
		# Keep the authored crossing and its original walkable footprint.
		static_props.append(WorldPropCatalog.make_prop_bundle(light_id,point,angle).item)

	# Step B1: Bespoke 1:1 Yongjia Rd Streetscape Prop Kit (grey 2-rail guardrails, red double-bay phone booths,
	# yellow-black concrete utility poles with transformers, and red cast-iron fire hydrants!)
	# 1. Curbside grey 2-rail pedestrian guardrails (leaving clean openings at crosswalks, shop, 5F apt & RV!)
	var curb:=CityPlan.R.MAIN_HALF+3
	var rail_specs := [
		# East-West road north & south curbs
		[Vector2(-152, -curb), 0.0], [Vector2(-186, -curb), 0.0], [Vector2(-356, -curb), 0.0], [Vector2(-390, -curb), 0.0],
		[Vector2(-114,  curb), 0.0], [Vector2(-148,  curb), 0.0], [Vector2(-240,  curb), 0.0], [Vector2(-274,  curb), 0.0],
		[Vector2( 114,  curb), 0.0], [Vector2( 148,  curb), 0.0], [Vector2( 224,  curb), 0.0], [Vector2( 258,  curb), 0.0],
		[Vector2( 212, -curb), 0.0], [Vector2( 246, -curb), 0.0],
		# North-South road west & east curbs
		[Vector2(-curb,  114), PI * 0.5], [Vector2(-curb,  148), PI * 0.5], [Vector2(-curb,  218), PI * 0.5],
		[Vector2( curb,  148), PI * 0.5], [Vector2( curb,  218), PI * 0.5],
		[Vector2(-curb, -118), PI * 0.5], [Vector2(-curb, -152), PI * 0.5], [Vector2(-curb, -220), PI * 0.5],
		[Vector2( curb, -186), PI * 0.5], [Vector2( curb, -220), PI * 0.5],
	]
	for rs in rail_specs:
		var rp: Vector2 = rs[0]
		var rang: float = float(rs[1])
		var fence:=StreetPlan.variant(StreetPlan.RAIL,rp,lamp_key+int(rang),"old")
		static_props.append(WorldPropCatalog.make_prop_bundle(fence,rp,rang).item)
		var rsz := Vector2(30.0, 4.0) if absf(rang) < 0.2 else Vector2(4.0, 30.0)
		colliders.append(Rect2(rp - rsz * 0.5, rsz))

	# 2. Iconic Shanghai Yongjia Rd red double-bay telephone booths (tucked neatly on sidewalk setback, clear of shops!)
	var booth_specs := [
		[Vector2(76, 114), PI * 0.5],
		[Vector2(-76, 174), PI * 0.5],
	]
	for bs in booth_specs:
		var bp: Vector2 = bs[0]
		var bang: float = float(bs[1])
		static_props.append(_make_item(TEX_YJ_PHONE_BOOTH, 27, 1, 0, bp, bang, 1))
		var bsz := Vector2(18.0, 10.0) if absf(bang) < 0.2 else Vector2(10.0, 18.0)
		colliders.append(Rect2(bp - bsz * 0.5, bsz))
		shadow_casters.append({"rect": Rect2(bp - bsz * 0.5, bsz), "height": 23.0})

	# 3. Concrete utility poles with yellow-black diagonal hazard base & pole-mounted CDM transformer!
	# Realistic 1990s Shanghai municipal layout:
	# - Main E-W overhead corridor runs straight along the NORTH sidewalk edge (y = -65), serving both the 5F apartment & corner shop.
	# - One perpendicular N-S street crossing branch at x = -202 feeds the SOUTH sidewalk residential block.
	# - Thin low-voltage service drops run from pole crossarms into building eaves/facades (zero diagonal intersection webs!).
	var pole_nw_out := Vector2(-336, -65)
	var pole_nw_mid := Vector2(-202, -65)
	var pole_nw_cor := Vector2(-106, -65)
	var pole_ne_cor := Vector2(98, -65)
	var pole_ne_mid := Vector2(232, -65)
	var pole_ne_out := Vector2(366, -65)
	var pole_sw_mid := Vector2(-202, 65)
	var pole_sw_out := Vector2(-336, 65)
	var pole_pts: Array[Vector2] = [
		pole_nw_out, pole_nw_mid, pole_nw_cor,
		pole_ne_cor, pole_ne_mid, pole_ne_out,
		pole_sw_mid, pole_sw_out,
	]
	for pp in pole_pts:
		static_props.append(_make_item(TEX_YJ_UTILITY_POLE, 46, 1, 0, pp, 0.0, 1))
		colliders.append(Rect2(pp - Vector2(3.0, 3.0), Vector2(6.0, 6.0)))
		shadow_casters.append({"rect": Rect2(pp - Vector2(3.5, 3.5), Vector2(7.0, 7.0)), "height": 38.0})
	# Each span: [pos_a, z_a, pos_b, z_b, kind] where kind 0 = main 3-strand trunk, 1 = thin building service drop
	var wire_z := 42.0 * 0.85
	var drop_z := 31.5
	var eave_z := 25.0
	power_wire_spans = [
		# Main straight East-West trunk along North sidewalk (90-degree straight crossing above north crosswalk)
		[pole_nw_out, wire_z, pole_nw_mid, wire_z, 0],
		[pole_nw_mid, wire_z, pole_nw_cor, wire_z, 0],
		[pole_nw_cor, wire_z, pole_ne_cor, wire_z, 0],
		[pole_ne_cor, wire_z, pole_ne_mid, wire_z, 0],
		[pole_ne_mid, wire_z, pole_ne_out, wire_z, 0],
		# Perpendicular road crossing branch to South sidewalk (west of intersection, clear of RV)
		[pole_nw_mid, wire_z - 1.5, pole_sw_mid, wire_z - 1.5, 0],
		[pole_sw_mid, wire_z - 1.5, pole_sw_out, wire_z - 1.5, 0],
		# Realistic low-voltage service drops into nearby building facades/eaves
		[pole_nw_mid, drop_z, Vector2(-190, -90), eave_z + 6.0, 1],
		[pole_nw_cor, drop_z, Vector2(-118, -90), eave_z + 6.0, 1],
		[pole_ne_cor, drop_z, Vector2(114, -101), eave_z, 1],
		[pole_sw_mid, drop_z, Vector2(-218, 108), eave_z, 1],
	]

	# 4. Red cast-iron sidewalk fire hydrants right beside the granite curb!
	var hyd_pts: Array[Vector2] = [
		Vector2(64, 92), Vector2(-64, -92), Vector2(188, -64),
	]
	for hp in hyd_pts:
		static_props.append(_make_item(TEX_YJ_HYDRANT, 11, 1, 0, hp, 0.0, 1))
		colliders.append(Rect2(hp - Vector2(2.8, 2.8), Vector2(5.6, 5.6)))

	# The signal faces point toward the controlled approaches. Pole bases stay outside the zebra crossings.
	for placement in [
		["yj_vehicle_signal", Vector2(-65, -68), 0.0],
		["yj_vehicle_signal", Vector2(65, 68), PI],
		["yj_ped_signal", Vector2(-82, 64), PI],
		["yj_ped_signal", Vector2(82, -64), 0.0],
		["yj_street_sign", Vector2(-89, -69), 0.0],
	]:
		var prop := WorldPropCatalog.make_prop_bundle(String(placement[0]), placement[1], float(placement[2]))
		static_props.append(prop.item)
		colliders.append(prop.collider)
		shadow_casters.append(prop.shadow_caster)

	# Step A3: Bespoke 1:1 Yan'an-Style Elevated Overpass Viaduct Sample (spanning cleanly over the N-S Avenue!)
	# - Match the central avenue plus two retaining barriers.
	# - Ultra-gentle HALF-SLOPE 4.9-degree ramps (5 segments x 96u = 480u run for 43.5 Z rise!)
	world_half_w = 708.0
	world_half_h = WORLD_LIMIT
	terrain.clear()
	overpass_deck_visuals.clear()
	overpass_ramp_visuals.clear()
	var ov_y := float(CityPlan.R.BRIDGE_Y)
	var ov_half_w := float(CityPlan.R.BRIDGE_HALF)
	var clear_half := ov_half_w - 5.0
	terrain.add_ramp(Rect2(-576.0, ov_y - clear_half, 480.0, 2*clear_half), "x", 0.0, TerrainSystem.OVERPASS_Z, true)
	terrain.add_ramp(Rect2(  96.0, ov_y - clear_half, 480.0, 2*clear_half), "x", TerrainSystem.OVERPASS_Z, 0.0, true)
	terrain.add_overpass_deck(Rect2(-96.0, ov_y - ov_half_w, 192.0, 2*ov_half_w), TerrainSystem.OVERPASS_Z, "overpass")
	# Layer 1 side crash barriers along deck & ramps (prevents driving off the side!)
	terrain.layer1_colliders.append(Rect2(-576.0, ov_y - ov_half_w - 1.0, 1152.0, 5.0))
	terrain.layer1_colliders.append(Rect2(-576.0, ov_y + ov_half_w - 4.0, 1152.0, 5.0))
	# Layer 0 concrete ramp retaining side walls (enter ramps cleanly from west/east mouths, never sideways!)
	terrain.layer0_colliders.append(Rect2(-576.0, ov_y - ov_half_w, 480.0, 5.0))
	terrain.layer0_colliders.append(Rect2(-576.0, ov_y + ov_half_w - 5.0, 480.0, 5.0))
	terrain.layer0_colliders.append(Rect2(  96.0, ov_y - ov_half_w, 480.0, 5.0))
	terrain.layer0_colliders.append(Rect2(  96.0, ov_y + ov_half_w - 5.0, 480.0, 5.0))
	# 4 Sculptural Raw-Concrete Y-Piers safely outside the N-S road & sidewalks (x = -86, +86)
	for px0 in [-86.0, 86.0]:
		for py0 in [ov_y - 30.0, ov_y + 30.0]:
			var pp := Vector2(px0, py0)
			static_props.append(_make_item(TEX_OVERPASS_PIER, 45, 1, 0, pp, 0.0, 1))
			terrain.layer0_colliders.append(Rect2(pp - Vector2(7.5, 7.5), Vector2(15.0, 15.0)))
	# Rendering and terrain share the ramp extents and elevation profile.
	for ramp in terrain.ramps:
		var rect: Rect2 = ramp.rect
		var strip_count := ceili(rect.size.x / 48.0)
		var strip_length := rect.size.x / float(strip_count)
		for k in strip_count:
			var start := Vector2(rect.position.x + k * strip_length, rect.get_center().y)
			var end := start + Vector2(strip_length, 0.0)
			var z0 := terrain.sample_ramp_z(ramp, start)
			var z1 := terrain.sample_ramp_z(ramp, end)
			overpass_ramp_visuals.append({
				"pos": (start + end) * 0.5, "surface_z": (z0 + z1) * 0.5,
				"grade": (z1 - z0) / strip_length,
				"source": Rect2(float(k % 2) * 48.0, 0.0, 48.0, 118.0),
				"scale_x": strip_length / 48.0,
			})
	for deck in terrain.overpass_decks:
		var rect: Rect2 = deck.rect
		var tile_count := ceili(rect.size.x / 96.0)
		var tile_length := rect.size.x / float(tile_count)
		for k in tile_count:
			var center := Vector2(rect.position.x + (k + 0.5) * tile_length, rect.get_center().y)
			overpass_deck_visuals.append({
				"id": deck.id, "pos": center, "surface_z": deck.z, "scale_x": tile_length / 96.0,
			})

	barber.setup(colliders)
	_add_searchable_container(
		"barber_display", "glass_display_cabinet", BarberShop.CORNER + Vector2(89, 29),
		Vector2(26, 9), TEX_DISPLAY_CABINET, TEX_DISPLAY_CABINET_OPEN, TEX_UI_DISPLAY_CABINET
	)
	searchable_containers[searchable_containers.size() - 1]["baked_in_shell"] = true
	# Like the fridges, the cabinet blocks movement but must not occlude its own interaction point.
	chunks.register_collider(colliders.pop_back())
	shadow_casters.append({"rect": Rect2(BarberShop.CORNER + Vector2(2, 4), BarberShop.SIZE - Vector2(4, 7)), "height": 29.75, "view_height": 29.75})

	# Step B2-2: Enterable Yongjia Pharmacy & Old Noodle Shop (wall-to-wall with BarberShop along SW Yongjia Rd!)
	enterable_shops.clear()
	var pharmacy := EnterableShop.new()
	pharmacy.setup({
		"id": "pharmacy", "corner": Vector2(-310, 76), "size": Vector2(112, 86),
		"door_hinge_local": Vector2(16, 5), "depth_bias": 0.2,
		"floor_tex": TEX_PHARMACY_FLOOR, "shell_tex": TEX_PHARMACY_SHELL,
		"roof_tex": TEX_PHARMACY_ROOF, "door_tex": TEX_PHARMACY_DOOR,
		"occ_closed": TEX_PHARMACY_OCC, "occ_open": TEX_PHARMACY_OCC_OPEN,
		"local_colliders": [
			Rect2(2, 4, 3, 79), Rect2(107, 4, 3, 79), Rect2(5, 80, 102, 3),
			Rect2(5, 4, 11, 3), Rect2(34, 4, 73, 3),
			Rect2(36, 46, 61, 9), Rect2(36, 55, 8, 12), Rect2(7, 38, 8, 31),
		],
	}, colliders)
	enterable_shops.append(pharmacy)
	chunks.register_shop(pharmacy)
	_add_searchable_container(
		"pharmacy_baizi", "glass_display_cabinet", pharmacy.corner + Vector2(68.5, 75.5),
		Vector2(61, 9), TEX_PHARMACY_CABINET_HOVER, TEX_PHARMACY_CABINET_HOVER, TEX_UI_DISPLAY_CABINET
	)
	var p_cont := searchable_containers[searchable_containers.size() - 1]
	p_cont["baked_in_shell"] = true
	p_cont["world_slices"] = 29
	chunks.register_collider(colliders.pop_back())
	shadow_casters.append({"rect": Rect2(pharmacy.corner + Vector2(2, 4), pharmacy.size - Vector2(4, 7)), "height": 29.75, "view_height": 29.75})

	var noodle := EnterableShop.new()
	noodle.setup({
		"id": "noodle_shop", "corner": Vector2(-196, 76), "size": Vector2(112, 86),
		"door_hinge_local": Vector2(76, 5), "depth_bias": 0.3,
		"floor_tex": TEX_NOODLE_FLOOR, "shell_tex": TEX_NOODLE_SHELL,
		"roof_tex": TEX_NOODLE_ROOF, "door_tex": TEX_NOODLE_DOOR,
		"occ_closed": TEX_NOODLE_OCC, "occ_open": TEX_NOODLE_OCC_OPEN,
		"local_colliders": [
			Rect2(2, 4, 3, 79), Rect2(107, 4, 3, 79), Rect2(5, 80, 102, 3),
			Rect2(5, 4, 71, 3), Rect2(94, 4, 13, 3),
			Rect2(68, 54, 38, 9), Rect2(68, 63, 9, 16), Rect2(54, 12, 13, 9),
			Rect2(10, 21, 16, 14), Rect2(40, 21, 16, 14), Rect2(10, 53, 16, 14),
		],
	}, colliders)
	enterable_shops.append(noodle)
	chunks.register_shop(noodle)
	_add_searchable_container(
		"noodle_freezer", "fridge", noodle.corner + Vector2(94.0, 74.5),
		Vector2(24, 11), TEX_NOODLE_FREEZER_HOVER, TEX_NOODLE_FREEZER_HOVER, TEX_UI_FRIDGE_HD
	)
	var n_cont := searchable_containers[searchable_containers.size() - 1]
	n_cont["baked_in_shell"] = true
	n_cont["world_slices"] = 23
	chunks.register_collider(colliders.pop_back())
	shadow_casters.append({"rect": Rect2(noodle.corner + Vector2(2, 4), noodle.size - Vector2(4, 7)), "height": 29.75, "view_height": 29.75})

	# Step B2-3: 2-Story Enterable Landmark — 圣恩社区门诊部 (north of Convenience Store along N-S Ave!)
	var clinic := EnterableShop.new()
	clinic.setup({
		"id": "clinic", "corner": Vector2(84, -286), "size": Vector2(104, 112),
		"door_hinge_local": Vector2(5, 46), "door_vertical": true,
		"roof_slices": 54, "depth_bias": 0.4,
		"floor_tex": TEX_CLINIC_FLOOR, "shell_tex": TEX_CLINIC_SHELL,
		"roof_tex": TEX_CLINIC_ROOF, "door_tex": TEX_CLINIC_DOOR,
		"occ_closed": TEX_CLINIC_OCC, "occ_open": TEX_CLINIC_OCC_OPEN,
		"local_colliders": [
			Rect2(4, 2, 98, 3), Rect2(4, 107, 98, 3), Rect2(99, 5, 3, 102),
			Rect2(4, 5, 3, 41), Rect2(4, 64, 3, 43),
			Rect2(26, 16, 11, 27), Rect2(22, 97, 33, 8),
			Rect2(66, 14, 28, 15), Rect2(66, 44, 28, 15),
		],
	}, colliders)
	enterable_shops.append(clinic)
	chunks.register_shop(clinic)
	_add_searchable_container(
		"clinic_med_cabinet", "glass_display_cabinet", clinic.corner + Vector2(92.5, 86.5),
		Vector2(13, 29), TEX_CLINIC_CABINET_HOVER, TEX_CLINIC_CABINET_HOVER, TEX_UI_DISPLAY_CABINET
	)
	var c_cont := searchable_containers[searchable_containers.size() - 1]
	c_cont["baked_in_shell"] = true
	c_cont["world_slices"] = 27
	chunks.register_collider(colliders.pop_back())
	shadow_casters.append({"rect": Rect2(clinic.corner + Vector2(4, 2), clinic.size - Vector2(6, 4)), "height": 76.0, "view_height": (clinic.SHELL_SLICES + clinic.roof_slices - 6) * 0.85})

	var approaches := []
	for plan in MarketPlan.district(store):
		if plan.mixed:
			var residence := LaneResidence.new()
			residence.build(plan.upper)
			approaches.append(residence.street_entry)
			for tenant in plan.get("tenants",[plan]):
				_add_market(tenant,residence)
				approaches.append(enterable_shops.back().door_center)
			_add_apartment(residence,residence.roof_deck_z()/.85)
		else:
			_add_market(plan)
			approaches.append(enterable_shops.back().door_center)

	# 3 Collectible mineral water bottles inside the convenience store!
	# (1 on the checkout counter, 1 in front of the cold drink fridge, 1 by the grocery aisle)
	bottles.append({"id": 0, "pos": Vector2(102, -124), "z_offset": 12.8, "collected": false})
	bottles.append({"id": 1, "pos": Vector2(128, -148), "z_offset": 0.0, "collected": false})
	bottles.append({"id": 2, "pos": Vector2(134, -126), "z_offset": 0.0, "collected": false})

	for block: LaneResidence in residences.values():
		if block.has_court:
			_add_lane_court(block, store, tree_pts)
	_add_residential_court(residences[SlabPlan.LANE_ID],store,tree_pts)
	var existing := {"street_lamp":lamps,"tree_real":tree_pts,"yj_hydrant":hyd_pts,"yj_guardrail":[]}
	for rail in rail_specs:
		existing.yj_guardrail.append(rail[0])
	west_street = StreetPlan.west_market(store,approaches,colliders,existing)
	StreetPlan.display(west_street,enterable_shops,colliders)
	_add_street(west_street)
	for door in locked_doors:
		if door.get("finish","") != "":
			var key := store.building_seed(Vector2i.ZERO,"apron/"+str(door.pos))
			_add_street(StreetPlan.apron(door,key,colliders))
	_build_south(store,existing)
	for rect in terrain.layer0_colliders:
		chunks.register_collider(rect, 0)
	for rect in terrain.layer1_colliders:
		chunks.register_collider(rect, 1)
	for prop in static_props:
		chunks.register_prop(prop)
	for i in colliders.size():
		chunks.register_wall(colliders[i], i < fixture_start or i >= fixture_end)
	for i in searchable_containers.size():
		chunks.register_container(i, searchable_containers[i].pos)
	for caster in shadow_casters:
		chunks.register_shade(caster, float(caster.height) * 0.85 * MAX_SHADOW_PROJECTION)


func _build_south(store:WorldChunkStore,existing:Dictionary) -> void:
	south_block = CityPlan.south(store)
	south_street = {}
	var road:Dictionary = south_block.roads[2]
	var doors := []
	var previous := -1
	for site in south_block.lots:
		for unit in CityPlan.populate(store,site,previous):
			_add_market(unit)
			doors.append(enterable_shops.back().door_center)
			previous = unit.trade
	var nearby := existing.duplicate(true)
	for prop in west_street.props:
		if prop.id!=StreetPlan.LAMP:
			if not nearby.has(prop.id): nearby[prop.id]=[]
			nearby[prop.id].append(prop.pos)
	var delta := Vector2i(road.half,0)
	var key := store.building_seed(WorldChunkStore.chunk_coord_for(Vector2(road.a)),south_block.id+"/curb")
	south_street = StreetPlan.plan(road.a+delta,road.b-delta,road.half,-1,doors,[],colliders,nearby,key)
	_add_street(south_street)


func _add_street(street:Dictionary) -> void:
	if street.is_empty():
		return
	var rng := WorldChunkStore.make_rng(street.seed ^ 0x127)
	var zone:String = street.get("zone","garden")
	var registry:=WorldPropCatalog.get_catalog()
	for placement in street.props:
		var id:String = placement.id
		var pos:Vector2 = placement.pos
		var art:String = placement.art if placement.has("art") else StreetPlan.variant(id,pos,street.seed,zone)
		var angle:float = street.axis.angle()
		if id==StreetPlan.LAMP or art=="city_signal":
			angle = (-street.normal).angle()
		elif id==StreetPlan.TREE:
			angle = rng.randf()*TAU
		elif registry[art].get("role","") in ["seat","trade","stop","utility","cycle","plant"]:
			angle = Vector2(street.normal).angle()-PI*.5
		var bundle:=WorldPropCatalog.make_prop_bundle(art,pos,angle,rng)
		if id==StreetPlan.LAMP:
			_register_lamp(art,pos,angle)
		if art==StreetPlan.TREE:
			_tree_crown(bundle)
		placement.art = art
		_append_bundle(bundle)


func _register_lamp(id:String, pos:Vector2, angle:float) -> void:
	lamps.append(pos)
	lamp_angles[pos]=angle
	var spec:Dictionary=WorldPropCatalog.get_catalog()[id]
	if spec.has("bulb"):
		lamp_heads[pos]=spec.bulb


func _append_bundle(bundle:Dictionary) -> void:
	static_props.append(bundle.item)
	# Tall atlas rows share one foundation, collider and shadow.
	for i in range(1, int(bundle.item.get("tiers",1))):
		var top:Dictionary=bundle.item.duplicate()
		top.row=i
		top.z_offset=i*top.slices*.85
		static_props.append(top)
	colliders.append(bundle.collider)
	if not bundle.shadow_caster.is_empty():
		shadow_casters.append(bundle.shadow_caster)


static func _tree_crown(bundle:Dictionary) -> void:
	var item:Dictionary=bundle.item
	var radius:=Vector2.ONE*18.*float(item.scale.x)
	bundle.shadow_caster.rect=Rect2(item.pos-radius,radius*2)
	bundle.shadow_caster.crown_height=43.*item.spacing_mul*item.scale.y
	bundle.shadow_caster.height*=item.spacing_mul


func _add_market(plan: Dictionary, block:LaneResidence=null) -> void:
	var shop := EnterableShop.new()
	var fixtures: Array[Rect2] = []
	shop.setup_market(plan,fixtures)
	enterable_shops.append(shop)
	chunks.register_shop(shop)
	if plan.mixed:
		block.attach_storefront(shop,fixtures)
	else:
		for r in fixtures:
			if r==fixtures.back():
				chunks.register_collider(r)
			else:
				colliders.append(r)
		for part in shop.footprint:
			shadow_casters.append({"rect":part,"height":41.0,"view_height":34.85})
	var trade: Dictionary = MarketPlan.TRADES[shop.trade]
	var rng := WorldChunkStore.make_rng(plan.seed ^ 0x570c) if not plan.has("supply") else null
	var proxy := preload("res://assets/sprites/lane_market_cash.png")
	var desk := SearchableContainer.create_instance(shop.id+"_cash","rv_cabinet",
		fixtures.back().get_center(),fixtures.back().size*.5,proxy,proxy,TEX_UI_RV_CABINET_HD,rng,plan.get("supply"))
	desk.merge({"name":trade.name+" · 收银柜","world_slices":14,"baked_in_shell":true,
		"market_interior":shop},true)
	if plan.has("supply"):
		searchable_containers.append(desk)
		return
	for zone in desk.zones:
		if zone.index==1 and rng.randf()<.42:
			continue
		var stock: Array = trade.stock
		zone.items.append({"id":stock[rng.randi_range(0,stock.size()-1)],"count":1,
			"pos":Vector2.ZERO,"vel":Vector2.ZERO,"rot":0.0,"lift":0.0,"vrot":0.0,"z_order":1})
	searchable_containers.append(desk)


func _court_part(tex: Texture2D, layers: int, rect: Rect2i, rows := 1, row := 0) -> void:
	var area := Rect2(rect)
	static_props.append(_make_item(tex,layers,rows,row,area.get_center(),0.0,1))
	shadow_casters.append({"rect":area,"height":float(layers)})


func _add_residential_court(block: LaneResidence, store: WorldChunkStore, trees: Array[Vector2]) -> void:
	var seed_value := store.building_seed(WorldChunkStore.chunk_coord_for(block.origin),block.building_id+"/drive")
	var origin := Vector2i(block.origin)+Court.LANE_OFFSET
	court = Court.beside_lane(Vector2i(block.origin),block.wings[2].profile,seed_value)
	guard_cover = {}
	if court.is_empty():
		return
	for obstacle in court.obstacles:
		colliders.append(Rect2(obstacle))
	for wall: Rect2i in court.walls:
		var tex: Texture2D = FENCES[maxi(wall.size.x,wall.size.y)]
		_court_part(tex,20,Rect2i(origin+wall.position,wall.size))
	for bed in court.beds:
		_court_part(HEDGE,19,bed.rect,2,bed.row)
	_court_part(REFUSE,22,Rect2i(origin+Court.BIN_PAD.position,Court.BIN_PAD.size),2,court.bins)
	var booth := Rect2i(origin+Court.BOOTH.position,Court.BOOTH.size)
	_court_part(GUARD,32,booth)
	guard_cover = _make_item(GUARD_ROOF,7,1,0,Rect2(booth).get_center(),0.0,0)
	guard_cover.no_shadow = true
	for car in court.parked:
		VehicleVisuals.append_traffic_car(static_props,car,.85)
		shadow_casters.append({"rect":Rect2(car.bounds),"height":20.0 if car.model==0 else 26.0})
	for p: Vector2i in court.lights:
		var pos := Vector2(p+origin)
		var lamp_id:=StreetPlan.variant(StreetPlan.LAMP,pos,seed_value,"garden")
		var lamp := WorldPropCatalog.make_prop_bundle(lamp_id,pos,(-pos).angle())
		_register_lamp(lamp_id,pos,(-pos).angle())
		static_props.append(lamp.item)
		shadow_casters.append(lamp.shadow_caster)
	if not court.extra:
		var pos := Vector2(origin)+Vector2(40,80)
		var clear: Array[Rect2] = [block.bounds]
		if WorldPropCatalog.can_place_safely("tree_real",pos,colliders,clear,trees,world_half_w,world_half_h):
			var tree := WorldPropCatalog.make_prop_bundle("tree_real",pos,0.0,WorldChunkStore.make_rng(seed_value))
			static_props.append(tree.item)
			colliders.append(tree.collider)
			trees.append(pos)
			var radius := 18.0*float(tree.item.scale.x)
			tree.shadow_caster.rect = Rect2(pos-Vector2.ONE*radius,Vector2.ONE*radius*2)
			tree.shadow_caster.crown_height = 43.0*tree.item.spacing_mul*tree.item.scale.y
			tree.shadow_caster.height *= tree.item.spacing_mul
			shadow_casters.append(tree.shadow_caster)


func _add_lane_court(block: LaneResidence, store: WorldChunkStore, trees: Array[Vector2]) -> void:
	var key := WorldChunkStore.chunk_coord_for(block.origin)
	var rng := WorldChunkStore.make_rng(store.building_seed(key, block.building_id + "/court"))
	var entrance := block.street_entry
	var clear: Array[Rect2] = [block.bounds, Rect2(entrance - Vector2(22, 0), Vector2(44, 70))]
	# Keep a straight footpath from the north-south road behind the clinic.
	var porch_lamp := Vector2(46, 30)
	var offsets := [porch_lamp, Vector2(-88, 30), Vector2(111, 30),
			Vector2(-205, -87)]
	if block.garden:
		offsets = [porch_lamp, Vector2(-105, 38), Vector2(117, 26), Vector2(-148, 10),
			Vector2(-149, -64), Vector2(215, -45), Vector2(288, 21), Vector2(379, 16)]
	for offset: Vector2 in offsets:
		var lamp := offset == porch_lamp
		var id := "street_lamp" if lamp else "tree_real"
		var pos := entrance + offset
		var placed := lamps if lamp else trees
		if not WorldPropCatalog.can_place_safely(id, pos, colliders, clear, placed, world_half_w, world_half_h):
			continue
		var rot := (-pos).angle() if lamp else rng.randf() * TAU
		var art:=StreetPlan.variant(id,pos,store.building_seed(key,block.building_id+"/trees"),"garden")
		# Preserve the old court RNG sequence for the authored rack and plaque.
		var bundle := WorldPropCatalog.make_prop_bundle(id, pos, rot, rng)
		if art != id:
			bundle = WorldPropCatalog.make_prop_bundle(art, pos, rot)
		if lamp:
			_register_lamp(art,pos,rot)
		else:
			placed.append(pos)
		static_props.append(bundle.item)
		colliders.append(bundle.collider)
		if art==StreetPlan.TREE:
			var crown := Vector2.ONE * 18.0 * float(bundle.item.scale.x)
			bundle.shadow_caster.rect = Rect2(pos - crown, crown * 2.0)
			bundle.shadow_caster.height *= bundle.item.spacing_mul
			bundle.shadow_caster.crown_height = 43.0 * bundle.item.spacing_mul * bundle.item.scale.y
		shadow_casters.append(bundle.shadow_caster)

	var pieces := {"lane_plaque": SlabPlan.PLAQUE, "lane_bikes": SlabPlan.RACK}
	if block.garden:
		pieces = {"lane_bikes": Rect2i(150, -30, 24, 60)}
	var unplaced: Array[Vector2] = []
	for id in pieces:
		var area: Rect2 = Rect2(pieces[id])
		area.position += block.origin
		var pos := area.get_center()
		if not WorldPropCatalog.can_place_safely(id, pos, colliders, clear, unplaced, world_half_w, world_half_h):
			continue
		var bundle := WorldPropCatalog.make_prop_bundle(id, pos, 0, rng)
		static_props.append(bundle.item)
		colliders.append(bundle.collider)
		shadow_casters.append(bundle.shadow_caster)

	# Brick planter walls, seat backs and the gate use the same measurements as the bake.
	var furniture := SlabPlan.PLANTERS + SlabPlan.SEATS + SlabPlan.GARDEN_WALLS
	if block.garden:
		furniture = SlabPlan.GARDEN_BEDS + SlabPlan.GARDEN_SEATS + SlabPlan.GARDEN_RAILS
	for r: Rect2i in furniture:
		colliders.append(Rect2(block.origin + Vector2(r.position), r.size))


func _add_apartment(block: ApartmentBuildingSystem, height: float) -> void:
	apartments.append(block)
	chunks.register_apartment(block)
	for piece:Rect2 in block.footprint_parts():
		shadow_casters.append({"rect":piece,"height":height,"apartment":block,
			"swept":block is LaneResidence})


func _add_prop_box(tex: Texture2D, slices: int, pos: Vector2, col_size: Vector2) -> void:
	static_props.append(_make_item(tex, slices, 1, 0, pos, 0.0, 1))
	colliders.append(Rect2(pos - col_size * 0.5, col_size))


func _add_searchable_container(
	id: String,
	ctype: String,
	pos: Vector2,
	col_size: Vector2,
	tex_closed: Texture2D,
	tex_opened: Texture2D,
	ui_tex: Texture2D
) -> void:
	var inst := SearchableContainer.create_instance(id, ctype, pos, col_size * 0.5, tex_closed, tex_opened, ui_tex)
	searchable_containers.append(inst)
	colliders.append(Rect2(pos - col_size * 0.5, col_size))


func hit_glass_at(pos: Vector2, radius: float = 4.0) -> Dictionary:
	for panel in glass_panels:
		if panel.broken:
			continue
		if panel.is_door and door_open:
			continue
		if panel.rect.grow(radius).has_point(pos):
			panel.broken = true
			if panel.is_door:
				door_broken = true
			else:
				panel.item.tex = panel.broken_tex
			return panel
	return {}


func collides(pos: Vector2, radius: float, road_layer: int = 0) -> bool:
	if authored or (not ready_districts.is_empty() and (absf(pos.x)>720 or absf(pos.y)>480)):
		var ready := false
		for area in ready_districts:
			if area.has_point(pos):
				ready = true
				break
		if not ready:
			return true
	if absf(pos.x) > world_half_w or absf(pos.y) > world_half_h:
		return true
	if chunks.collides(pos, radius, road_layer):
		return true
	if road_layer == 0:
		if not authored and not barber.door_open and BarberShop.DOOR_RECT.grow(radius).has_point(pos):
			return true
		if chunks.hits_shop_door(pos,radius,enterable_shops):
			return true
		if chunks.hits_wall(pos, radius):
			return true
		if not authored and not door_open and not door_broken:
			if Rect2(DOOR_POS - Vector2(10, 3), Vector2(20, 6)).grow(radius).has_point(pos):
				return true
	return false


func sample_lighting(hour: float, rain: float = 0.0) -> Dictionary:
	hour = fposmod(hour, 24.0)
	var seg := 0
	for i in LIGHTING.size() - 1:
		if hour >= float(LIGHTING[i][0]) and hour <= float(LIGHTING[i + 1][0]):
			seg = i
			break
	var a: Array = LIGHTING[seg]
	var b: Array = LIGHTING[seg + 1]
	var raw_t := clampf((hour - float(a[0])) / maxf(0.01, float(b[0]) - float(a[0])), 0.0, 1.0)
	# C1-continuous smoothstep eliminates color-transition kinks between keyframes!
	var t := raw_t * raw_t * (3.0 - 2.0 * raw_t)
	var sun_active := (hour >= 6.0 and hour < 18.0)

	# Continuous 180° sweeping sun arc (East low -> Noon zenith -> West low) smoothly cross-blended with moonlight
	# Moon arc starts at 18:00 (when day_blend is still high) and cross-blends smoothly across [4.8..6.2] & [18.4..20.2] -> ZERO snap at 19:00-20:00!
	var day_angle := clampf((hour - 5.0) / 14.2, 0.0, 1.0) * PI
	# Smooth horizon velocity, including the clamped ends of the solar arc.
	var altitude := maxf(0.0, sin(day_angle))
	var sun_elev := lerpf(0.20, 0.96, altitude * (1.55 - 0.55 * altitude) * smoothstep(0.0, 0.13, altitude))
	var day_sun_vec := Vector3(cos(day_angle) * 0.94, 0.22 + 0.30 * sin(day_angle), sun_elev).normalized()
	var night_h := fposmod(hour - 18.0, 24.0) / 12.0
	var moon_ang := clampf(night_h, 0.0, 1.0) * PI
	var moon_vec := Vector3(-cos(moon_ang) * 0.52, -0.26, 0.78).normalized()
	var day_blend := smoothstep(4.8, 6.2, hour) * (1.0 - smoothstep(18.4, 20.2, hour))
	var sun_vec := moon_vec.lerp(day_sun_vec, day_blend).normalized()

	# Natural sunlight strength modulation (gentle dawn/dusk, crisp balanced noon without white-out, soft moonlight at night)
	var solar_power := lerpf(0.72, 0.98, sin(day_angle)) * day_blend + 0.85 * (1.0 - day_blend)
	var sun_col := Color(a[2]).lerp(Color(b[2]), t)
	sun_col = Color(sun_col.r * solar_power, sun_col.g * solar_power, sun_col.b * solar_power, 1.0)

	# Cloud cover transfers directional energy into cool diffuse skylight.
	var cloud := smoothstep(0.0, 1.0, rain)
	var ambient := Color(a[1]).lerp(Color(b[1]), t)
	var tint := Color(a[5]).lerp(Color(b[5]), t)
	var sky := Color(0.66, 0.78, 0.92)
	# The low sun still lights vertical walls. Keep open shadow in the street
	# readable as the horizontal projection of sunlight falls away.
	var oblique := (1.0 - smoothstep(0.38, 0.84, day_sun_vec.z)) * day_blend
	ambient = ambient.lerp(ambient * Color(1.23, 1.30, 1.33), oblique)
	sun_col = sun_col.lerp(sun_col * Color(1.27, 1.24, 1.14), oblique)
	var fill := 0.20 * cloud * sun_col.get_luminance()
	ambient = ambient.lerp(ambient * Color(0.84, 0.94, 1.02), cloud) + sky * fill
	ambient.a = 1.0
	sun_col = sun_col.lerp(sun_col * Color(0.30, 0.35, 0.43), cloud)
	tint = tint.lerp(Color(0.76, 0.86, 0.98), cloud * 0.65)

	var phase_name := "夜晚"
	if hour >= 5.0 and hour < 6.5:
		phase_name = "黎明"
	elif hour >= 6.5 and hour < 10.5:
		phase_name = "清晨"
	elif hour >= 10.5 and hour < 14.5:
		phase_name = "正午"
	elif hour >= 14.5 and hour < 17.0:
		phase_name = "下午"
	elif hour >= 17.0 and hour < 19.2:
		phase_name = "傍晚"

	return {
		"ambient": ambient,
		"shadow_gain": (1.0 - 0.76 * cloud) * day_blend,
		"sun": sun_col,
		"bg": Color(a[3]).lerp(Color(b[3]), t),
		"night_mix": lerpf(float(a[4]), float(b[4]), t),
		"atmo_tint": tint,
		"sun_dir": sun_vec,
		"sun_active": sun_active,
		"phase_name": phase_name,
	}


const MAX_SHADOW_PROJECTION := 1.65

static func shadow_proj_vec(sun_dir: Vector3) -> Vector2:
	var proj := Vector2(-sun_dir.x, -sun_dir.y) / maxf(sun_dir.z, 0.36)
	if proj.length() > MAX_SHADOW_PROJECTION:
		proj = proj.normalized() * MAX_SHADOW_PROJECTION
	return proj


func is_in_shadow(p: Vector2, sun_dir: Vector3, rv: RvSystem = null) -> bool:
	# Inside the roofed convenience store is always shaded
	if SHOP_INTERIOR_RECT.has_point(p):
		return true
	var proj := shadow_proj_vec(sun_dir)
	if chunks.in_static_shadow(p, proj):
		return true
	if rv != null:
		var rv_sh := proj * 24.0
		for k in [0.25, 0.6, 1.0]:
			var lp := rv.to_local(p - rv_sh * float(k))
			if absf(lp.x) <= RvSystem.HALF_LEN and absf(lp.y) <= RvSystem.HALF_WID:
				return true
	return false


func find_nearest_shadow_spot(from_pos: Vector2, sun_dir: Vector3, rv: RvSystem = null) -> Vector2:
	var proj := shadow_proj_vec(sun_dir)
	var proj_dir := proj.normalized() if proj.length_squared() > 0.01 else Vector2(-1.0, 0.0)
	var best_p := from_pos + proj_dir * 48.0
	var best_score := INF
	for sc in shadow_casters:
		var r: Rect2 = sc.rect
		var h_val := float(sc.height)
		var sh_vec := proj * (h_val * 0.85)
		# Prefer the DARKEST deep shadow core hugged right against tall shaded walls (away from sunlit edge)!
		var c := r.get_center()
		var half := r.size * 0.5
		var edge_p := c + Vector2(
			signf(proj_dir.x) * (half.x + 7.5) if absf(proj_dir.x) > 0.2 else 0.0,
			signf(proj_dir.y) * (half.y + 7.5) if absf(proj_dir.y) > 0.2 else 0.0
		)
		# Reject only when neither permitted point can beat the incumbent.
		# The second point remains a fallback for a blocked first point.
		var bonus := minf(h_val * 1.15, 85.0)
		var cand := edge_p + sh_vec * 0.22
		var score := from_pos.distance_to(cand) - bonus
		if score >= best_score and from_pos.distance_to(edge_p + sh_vec * 0.52) - bonus >= best_score:
			continue
		if collides(cand, 6.0):
			cand = edge_p + sh_vec * 0.52
			score = from_pos.distance_to(cand) - bonus
			if score >= best_score or collides(cand, 6.0):
				continue
		elif score >= best_score:
			continue
		if rv != null and rv.blocks_npc(cand, 6.0):
			continue
		if not is_in_shadow(cand, sun_dir, rv):
			continue
		if score < best_score:
			best_score = score
			best_p = cand
	return best_p


static func step_shop_door(angle: float, opened: bool, delta: float) -> float:
	return lerpf(angle, -1.45 if opened else 0.0, minf(1.0, delta * 8.0))


static func step_shop_roof(progress: float, inside: bool, delta: float) -> float:
	return move_toward(progress, 0.0 if inside else 1.0, delta * 2.05)


static func shop_roof_opacity(progress: float) -> float:
	return smoothstep(0.0, 1.0, progress)


static func _make_item(tex: Texture2D, slices: int, rows: int, row: int, pos: Vector2, rot: float, sh_slice: int) -> Dictionary:
	return {
		"tex": tex, "slices": slices, "rows": rows, "row": row,
		"pos": pos, "rot": rot, "scale": Vector2.ONE,
		"spacing_mul": 1.0, "flash": 0.0, "outline": 0.0,
		"lean_vec": Vector2.ZERO, "shadow_slice": sh_slice, "lod_step": 1,
		"_depth": 0.0,
	}


func _add_building(tex: Texture2D, slices: int, pos: Vector2, col_size: Vector2) -> void:
	static_props.append(_make_item(tex, slices, 1, 0, pos, 0.0, 2))
	var r := Rect2(pos - col_size * 0.5, col_size)
	colliders.append(r)
	shadow_casters.append({"rect": r, "height": float(slices)})


func _add_yj_modular_building(store: WorldChunkStore, slot: int, kind: String, pos: Vector2, rot: float, mid_floors: int = 1, finish := "") -> void:
	const SLICE_STEP := 0.85
	var spec := Buildings.frontage(kind, store, slot, mid_floors, finish)
	var tex_1f: Texture2D = spec.base
	var tex_mid: Texture2D = spec.mid
	var tex_roof: Texture2D = spec.roof
	var roof_slices: int = spec.slices
	var col_sz: Vector2 = spec.size
	var col_local_off: Vector2 = spec.offset
	var door_local: Vector2 = spec.door
	var is_glass: bool = spec.glass

	# 1F (36 slices = ~3.1m authentic commercial/lobby ceiling)
	var first_layer := static_props.size()
	static_props.append(_make_item(tex_1f, 36, 1, 0, pos, rot, 2))
	var z_slices := 36
	# Upper residential floors (32 slices each = ~2.75m matching 5F apartment 1:1!)
	for _f in range(maxi(1, mid_floors)):
		var layer:Texture2D = spec.get("upper",tex_mid) if _f % 2 else tex_mid
		var mid_item := _make_item(layer, 32, 1, 0, pos, rot, 2)
		mid_item["z_offset"] = float(z_slices) * SLICE_STEP
		static_props.append(mid_item)
		z_slices += 32
	# Roof module
	var roof_item := _make_item(tex_roof, roof_slices, 1, 0, pos, rot, 2)
	roof_item["z_offset"] = float(z_slices) * SLICE_STEP
	if spec.has("style"):
		for i in range(first_layer,static_props.size()):
			static_props[i].frontage = "wall"
		roof_item.frontage = "roof"
	static_props.append(roof_item)
	var total_slices := z_slices + roof_slices

	var swap_axes := absf(sin(rot)) > 0.7
	var world_sz := Vector2(col_sz.y, col_sz.x) if swap_axes else col_sz
	var col_center := pos + col_local_off.rotated(rot)
	var r := Rect2(col_center - world_sz * 0.5, world_sz)
	colliders.append(r)
	var block := {"rect": r, "height": float(total_slices) * 0.92,
		"view_height": (z_slices + (3 if is_glass else roof_slices * .69)) * SLICE_STEP}
	if not is_glass and not spec.get("flat",false):
		# The ridge is narrower than the outline at the eaves, especially
		# looking up the street. Do not extend the peak to the entire facade.
		var ridge := world_sz * (Vector2(.25, 1.0) if swap_axes else Vector2(1.0, .25))
		block.eaves = float(z_slices) * SLICE_STEP
		block.ridge = Rect2(pos - ridge * .5, ridge)
	shadow_casters.append(block)

	var door_pos := pos + door_local.rotated(rot)
	var front_dir := Vector2(0.0, 1.0).rotated(rot)
	var lobby_idx := -1
	if is_glass:
		lobby_idx = trapped_lobbies.size()
		trapped_lobbies.append({
			"pos": pos,
			"glass_pos": pos + Vector2(0.0, 42.0).rotated(rot),
			"zombie_pos": pos + Vector2(0.0, 36.2).rotated(rot),
			"rot": rot,
			"front_dir": front_dir,
			"phase": float(lobby_idx) * 1.7 + 0.4,
			"rattle_t": 0.0,
		})
	locked_doors.append({
		"pos": door_pos,
		"rot": rot,
		"front_dir": front_dir,
		"is_glass": is_glass,
		"lobby_idx": lobby_idx,
		"finish": spec.get("style","") if kind=="shophouse" else "",
		"lights": spec.get("lights",[]),
		"half": Vector2(27.0, 4.0) if is_glass else Vector2(12.0, 4.0),
		"rattle_t": 0.0,
	})
