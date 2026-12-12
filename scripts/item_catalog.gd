class_name ItemCatalog
extends RefCounted

## Single source of truth for item specs, dual-scale textures/slices, and loadable metadata.
## Strictly depends only on asset preloads and built-in types (zero cycles with WorldData / BackpackUI / CassetteDeck).

enum LoadReadout {
	NONE,   # Non-loadable item
	ICON,   # Non-consumable loaded payload (e.g. cassette tape) — icon only, no numeric count
	COUNT,  # Consumable discrete payload (e.g. .38 bullets) — physical counter / cylinder
	CHARGE, # Consumable continuous charge (e.g. flashlight battery) — charge capsule
}

const TEX_WORLD_BOTTLE := preload("res://assets/sprites/water_bottle.png")
const TEX_WORLD_REVOLVER := preload("res://assets/sprites/prop_revolver.png")
const TEX_WORLD_AMMO_BOX := preload("res://assets/sprites/prop_ammo_box.png")
const TEX_WORLD_AMMO := preload("res://assets/sprites/prop_ammo.png")
const TEX_WORLD_FLASHLIGHT := preload("res://assets/sprites/prop_flashlight.png")
const TEX_WORLD_BATTERY := preload("res://assets/sprites/prop_battery.png")
const TEX_WORLD_BLUEPRINT := preload("res://assets/sprites/prop_blueprint.png")
const TEX_WORLD_SCRAP := preload("res://assets/sprites/prop_scrap.png")
const TEX_WORLD_PCB := preload("res://assets/sprites/prop_pcb.png")
const TEX_WORLD_SPONGE := preload("res://assets/sprites/prop_sponge.png")
const TEX_WORLD_MANUAL := preload("res://assets/sprites/prop_manual.png")
const TEX_WORLD_MOUTAI := preload("res://assets/sprites/prop_moutai.png")
const TEX_WORLD_GOLD_BAR := preload("res://assets/sprites/prop_gold_bar.png")
const TEX_WORLD_LOCKPICK := preload("res://assets/sprites/prop_lockpick.png")
const TEX_WORLD_CASSETTE_PLAYER := preload("res://assets/sprites/cassette_player_world.png")
const TEX_WORLD_CASSETTE_RED := preload("res://assets/sprites/cassette_tape_red_world.png")
const TEX_WORLD_CASSETTE_BLUE := preload("res://assets/sprites/cassette_tape_blue_world.png")
const TEX_WORLD_TURNTABLE := preload("res://assets/sprites/prop_turntable.png")
const TEX_WORLD_VINYL_WARM := preload("res://assets/sprites/prop_vinyl_warm.png")
const TEX_WORLD_VINYL_CREAM := preload("res://assets/sprites/prop_vinyl_cream.png")

const TEX_UI_WATER_HD := preload("res://assets/sprites/ui_item_water_hd.png")
const TEX_UI_REVOLVER_HD := preload("res://assets/sprites/ui_item_revolver_hd.png")
const TEX_UI_R8_FRAME_HD := preload("res://assets/sprites/ui_r8_frame_hd.png")
const TEX_UI_R8_CYLINDER_HD := preload("res://assets/sprites/ui_r8_cylinder_hd.png")
const TEX_UI_AMMO_BOX_HD := preload("res://assets/sprites/ui_item_ammo_box_hd.png")
const TEX_UI_AMMO_HD := preload("res://assets/sprites/ui_item_ammo_hd.png")
const TEX_UI_FLASHLIGHT_HD := preload("res://assets/sprites/ui_item_flashlight_hd.png")
const TEX_UI_BATTERY_HD := preload("res://assets/sprites/ui_item_battery_hd.png")
const TEX_UI_BLUEPRINT_HD := preload("res://assets/sprites/ui_item_blueprint_hd.png")
const TEX_UI_SCRAP_HD := preload("res://assets/sprites/ui_item_scrap_hd.png")
const TEX_UI_PCB_HD := preload("res://assets/sprites/ui_item_pcb_hd.png")
const TEX_UI_SPONGE_HD := preload("res://assets/sprites/ui_item_sponge_hd.png")
const TEX_UI_MANUAL_HD := preload("res://assets/sprites/ui_item_manual_hd.png")
const TEX_UI_MOUTAI_HD := preload("res://assets/sprites/ui_item_moutai_hd.png")
const TEX_UI_GOLD_BAR_HD := preload("res://assets/sprites/ui_item_gold_bar_hd.png")
const TEX_UI_LOCKPICK_HD := preload("res://assets/sprites/ui_item_lockpick_hd.png")
const TEX_UI_CASSETTE_PLAYER := preload("res://assets/sprites/cassette_player_inventory.png")
const TEX_UI_CASSETTE_RED := preload("res://assets/sprites/cassette_tape_red_inventory.png")
const TEX_UI_CASSETTE_BLUE := preload("res://assets/sprites/cassette_tape_blue_inventory.png")
const TEX_UI_TURNTABLE := preload("res://assets/sprites/turntable_inventory.png")
const TEX_UI_VINYL_WARM := preload("res://assets/sprites/vinyl_warm_inventory.png")
const TEX_UI_VINYL_CREAM := preload("res://assets/sprites/vinyl_cream_inventory.png")

const SPECS := {
	"cassette_player": {
		"vol": 1, "radius": 18.0, "hd_slices": 4, "hd_scale": 2.45,
		"world_slices": 2, "hd_tex": TEX_UI_CASSETTE_PLAYER, "world_tex": TEX_WORLD_CASSETTE_PLAYER,
		"rarity": "gold", "usable": false, "name": "银灰磁带随身听",
		"load_readout": LoadReadout.ICON, "accepted_ids": ["cassette_red", "cassette_blue"],
	},
	"cassette_red": {
		"vol": 0, "radius": 13.0, "hd_slices": 3, "hd_scale": 2.45,
		"world_slices": 1, "hd_tex": TEX_UI_CASSETTE_RED, "world_tex": TEX_WORLD_CASSETTE_RED,
		"rarity": "purple", "inspectable": true, "name": "磁带 · 弄堂晚班",
	},
	"cassette_blue": {
		"vol": 0, "radius": 13.0, "hd_slices": 3, "hd_scale": 2.45,
		"world_slices": 1, "hd_tex": TEX_UI_CASSETTE_BLUE, "world_tex": TEX_WORLD_CASSETTE_BLUE,
		"rarity": "purple", "inspectable": true, "name": "磁带 · 雨后末班车",
	},
	"turntable": {
		"vol": 6, "radius": 46.0, "hd_slices": 10, "hd_scale": 2.35,
		"world_slices": 3, "hd_tex": TEX_UI_TURNTABLE, "world_tex": TEX_WORLD_TURNTABLE,
		"rarity": "gold", "inspectable": true, "usable": false, "name": "胡桃木唱片机",
		"load_readout": LoadReadout.ICON, "accepted_ids": ["vinyl_warm", "vinyl_cream"],
	},
	"vinyl_warm": {
		"vol": 1, "radius": 33.0, "hd_slices": 3, "hd_scale": 2.35,
		"world_slices": 1, "hd_tex": TEX_UI_VINYL_WARM, "world_tex": TEX_WORLD_VINYL_WARM,
		"rarity": "purple", "inspectable": true, "name": "黑胶 · 暖夜电台",
	},
	"vinyl_cream": {
		"vol": 1, "radius": 33.0, "hd_slices": 3, "hd_scale": 2.35,
		"world_slices": 1, "hd_tex": TEX_UI_VINYL_CREAM, "world_tex": TEX_WORLD_VINYL_CREAM,
		"rarity": "purple", "inspectable": true, "name": "黑胶 · 午后旧唱",
	},
	"revolver": {
		"vol": 2, "radius": 26.0, "hd_slices": 5, "hd_scale": 2.45,
		"world_slices": 2, "hd_tex": TEX_UI_REVOLVER_HD, "world_tex": TEX_WORLD_REVOLVER,
		"usable": false, "rarity": "purple", "caliber": ".38", "name": ".38 左轮手枪",
		"load_readout": LoadReadout.COUNT, "accepted_ids": ["ammo"],
	},
	"water": {
		"vol": 1, "radius": 24.0, "hd_slices": 15, "hd_scale": 2.45,
		"world_slices": 5, "hd_tex": TEX_UI_WATER_HD, "world_tex": TEX_WORLD_BOTTLE,
		"usable": true, "use_label": "饮用", "stackable": true, "caliber": "", "name": "矿泉水",
	},
	"ammo_box": {
		"vol": 1, "radius": 20.0, "hd_slices": 4, "hd_scale": 2.45,
		"world_slices": 2, "hd_tex": TEX_UI_AMMO_BOX_HD, "world_tex": TEX_WORLD_AMMO_BOX,
		"usable": false, "stackable": true, "caliber": ".38", "name": ".38 六发弹夹",
	},
	"ammo": {
		"vol": 0, "radius": 15.0, "hd_slices": 10, "hd_scale": 2.10,
		"world_slices": 1, "hd_tex": TEX_UI_AMMO_HD, "world_tex": TEX_WORLD_AMMO,
		"usable": false, "stackable": true, "caliber": ".38", "name": ".38 子弹",
	},
	"flashlight": {
		"vol": 1, "radius": 20.0, "hd_slices": 5, "hd_scale": 2.45,
		"world_slices": 2, "hd_tex": TEX_UI_FLASHLIGHT_HD, "world_tex": TEX_WORLD_FLASHLIGHT,
		"usable": false, "rarity": "green", "caliber": "", "name": "手电筒",
		"load_readout": LoadReadout.CHARGE, "accepted_ids": ["battery"],
	},
	"battery": {
		"vol": 0, "radius": 12.0, "hd_slices": 4, "hd_scale": 2.45,
		"world_slices": 2, "hd_tex": TEX_UI_BATTERY_HD, "world_tex": TEX_WORLD_BATTERY,
		"usable": false, "stackable": true, "caliber": "", "name": "干电池",
	},
	"blueprint_rain": {
		"vol": 1, "radius": 24.0, "hd_slices": 10, "hd_scale": 2.25,
		"world_slices": 1, "hd_tex": TEX_UI_BLUEPRINT_HD, "world_tex": TEX_WORLD_BLUEPRINT,
		"usable": true, "use_label": "使用蓝图", "caliber": "", "name": "雨水收集蓝图",
	},
	"scrap": {
		"vol": 1, "radius": 17.0, "hd_slices": 4, "hd_scale": 2.45,
		"world_slices": 2, "hd_tex": TEX_UI_SCRAP_HD, "world_tex": TEX_WORLD_SCRAP,
		"usable": false, "caliber": "", "name": "废料",
	},
	"pcb": {
		"vol": 1, "radius": 17.0, "hd_slices": 3, "hd_scale": 2.45,
		"world_slices": 1, "hd_tex": TEX_UI_PCB_HD, "world_tex": TEX_WORLD_PCB,
		"usable": false, "rarity": "gold", "caliber": "", "name": "电路板",
	},
	"sponge": {
		"vol": 1, "radius": 16.0, "hd_slices": 4, "hd_scale": 2.45,
		"world_slices": 2, "hd_tex": TEX_UI_SPONGE_HD, "world_tex": TEX_WORLD_SPONGE,
		"usable": false, "rarity": "blue", "caliber": "", "name": "过滤海绵",
	},
	"manual_water": {
		"vol": 0, "radius": 22.0, "hd_slices": 10, "hd_scale": 2.15,
		"world_slices": 2, "hd_tex": TEX_UI_MANUAL_HD, "world_tex": TEX_WORLD_MANUAL,
		"usable": true, "use_label": "查阅", "undroppable": true, "caliber": "", "name": "生存笔记本",
	},
	"moutai": {
		"vol": 1, "radius": 24.0, "hd_slices": 15, "hd_scale": 2.48,
		"world_slices": 5, "hd_tex": TEX_UI_MOUTAI_HD, "world_tex": TEX_WORLD_MOUTAI,
		"usable": false, "category": "collectible", "rarity": "red", "has_fake": true, "base_value": 2800, "caliber": "", "name": "飞天陈酿",
	},
	"gold_bar": {
		"vol": 1, "radius": 23.0, "hd_slices": 12, "hd_scale": 2.48,
		"world_slices": 2, "hd_tex": TEX_UI_GOLD_BAR_HD, "world_tex": TEX_WORLD_GOLD_BAR,
		"usable": false, "category": "collectible", "rarity": "red", "has_fake": false, "base_value": 4500, "caliber": "", "name": "足金金条",
	},
	"lockpick": {
		"vol": 1, "radius": 14.0, "hd_slices": 3, "hd_scale": 2.45,
		"world_slices": 1, "hd_tex": TEX_UI_LOCKPICK_HD, "world_tex": TEX_WORLD_LOCKPICK,
		"usable": false, "rarity": "green", "caliber": "", "name": "开锁器",
	},
}


static func spec(item_id: String) -> Dictionary:
	return SPECS.get(item_id, {})


static func hd_tex(item_id: String, fallback: Texture2D = null) -> Texture2D:
	var row: Dictionary = SPECS.get(item_id, {})
	var tex: Texture2D = row.get("hd_tex", null)
	return tex if tex != null else fallback


static func hd_slices(item_id: String, fallback: int = 4) -> int:
	var row: Dictionary = SPECS.get(item_id, {})
	return int(row.get("hd_slices", fallback))


static func world_tex(item_id: String, fallback: Texture2D = TEX_WORLD_BOTTLE) -> Texture2D:
	var row: Dictionary = SPECS.get(item_id, {})
	var tex: Texture2D = row.get("world_tex", null)
	return tex if tex != null else fallback


static func world_slices(item_id: String, fallback: int = 4) -> int:
	var row: Dictionary = SPECS.get(item_id, {})
	return int(row.get("world_slices", fallback))


static func is_stackable(item_id: String) -> bool:
	var row: Dictionary = SPECS.get(item_id, {})
	return bool(row.get("stackable", false))


static func load_readout(item_id: String) -> int:
	var row: Dictionary = SPECS.get(item_id, {})
	return int(row.get("load_readout", LoadReadout.NONE))


static func is_loadable(item_id: String) -> bool:
	return load_readout(item_id) != LoadReadout.NONE


static func accepts_load(item_id: String, payload_id: String) -> bool:
	var row: Dictionary = SPECS.get(item_id, {})
	var accepted: Array = row.get("accepted_ids", [])
	return payload_id in accepted
