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

# Rule 29: Single-Source 25 Standard Item Tags (12 common + 13 uncommon).
# All current & future items in SPECS MUST ONLY use tags from this whitelist (enforced by verify.gd!).
const STANDARD_TAGS := {
	# ── 常见 Tag (12) ──
	"消耗品": {"tier": "common", "group": "use"},
	"食物":   {"tier": "common", "group": "use"},
	"材料":   {"tier": "common", "group": "use"},
	"工具":   {"tier": "common", "group": "use"},
	"衣物":   {"tier": "common", "group": "use"},
	"武器":   {"tier": "common", "group": "use"},
	"能源":   {"tier": "common", "group": "use"},
	"日用":   {"tier": "common", "group": "value"},
	"娱乐":   {"tier": "common", "group": "value"},
	"二手":   {"tier": "common", "group": "condition"},
	"破旧":   {"tier": "common", "group": "condition"},
	"大件":   {"tier": "common", "group": "special"},
	# ── 不常见 Tag (13) ──
	"医疗":   {"tier": "uncommon", "group": "use"},
	"枪":     {"tier": "uncommon", "group": "use"},
	"电子":   {"tier": "uncommon", "group": "use"},
	"图纸":   {"tier": "uncommon", "group": "use"},
	"酒":     {"tier": "uncommon", "group": "value"},
	"收藏品": {"tier": "uncommon", "group": "value"},
	"硬通货": {"tier": "uncommon", "group": "value"},
	"可改装": {"tier": "uncommon", "group": "value"},
	"违禁":   {"tier": "uncommon", "group": "value"},
	"全新":   {"tier": "uncommon", "group": "condition"},
	"易碎":   {"tier": "uncommon", "group": "special"},
	"需鉴定": {"tier": "uncommon", "group": "special"},
	"订单":   {"tier": "uncommon", "group": "special"},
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
const TEX_WORLD_CASSETTE_HOME := preload("res://assets/sprites/cassette_tape_home_world.png")
const TEX_WORLD_CASSETTE_ASH := preload("res://assets/sprites/cassette_tape_ash_world.png")
const TEX_WORLD_CASSETTE_ELEGY := preload("res://assets/sprites/cassette_tape_elegy_world.png")
const TEX_WORLD_CASSETTE_NEON := preload("res://assets/sprites/cassette_tape_neon_world.png")
const TEX_WORLD_CASSETTE_ALLEY := preload("res://assets/sprites/cassette_tape_alley_world.png")
const TEX_WORLD_CASSETTE_MIST := preload("res://assets/sprites/cassette_tape_mist_world.png")
const TEX_WORLD_CASSETTE_FERRY := preload("res://assets/sprites/cassette_tape_ferry_world.png")
const TEX_WORLD_CASSETTE_REQUIEM := preload("res://assets/sprites/cassette_tape_requiem_world.png")
const TEX_WORLD_CASSETTE_GUOFENG := preload("res://assets/sprites/cassette_tape_guofeng_world.png")
const TEX_WORLD_CASSETTE_MANDOPOP := preload("res://assets/sprites/cassette_tape_mandopop_world.png")
const TEX_WORLD_CASSETTE_COUNTRY := preload("res://assets/sprites/cassette_tape_country_world.png")
const TEX_WORLD_CASSETTE_BLUES := preload("res://assets/sprites/cassette_tape_blues_world.png")
const TEX_WORLD_CASSETTE_JPOP := preload("res://assets/sprites/cassette_tape_jpop_world.png")
const TEX_WORLD_CASSETTE_ANIME := preload("res://assets/sprites/cassette_tape_anime_world.png")
const TEX_WORLD_TURNTABLE := preload("res://assets/sprites/prop_turntable.png")
const TEX_WORLD_VINYL_WARM := preload("res://assets/sprites/prop_vinyl_warm.png")
const TEX_WORLD_VINYL_CREAM := preload("res://assets/sprites/prop_vinyl_cream.png")
const TEX_WORLD_VINYL_SODA := preload("res://assets/sprites/prop_vinyl_soda.png")
const TEX_WORLD_VINYL_JADE := preload("res://assets/sprites/prop_vinyl_jade.png")
const TEX_WORLD_VINYL_DISCO := preload("res://assets/sprites/prop_vinyl_disco.png")
const TEX_WORLD_VINYL_COFFEE := preload("res://assets/sprites/prop_vinyl_coffee.png")
const TEX_WORLD_VINYL_SUNSET := preload("res://assets/sprites/prop_vinyl_sunset.png")
const TEX_WORLD_VINYL_KPOP := preload("res://assets/sprites/prop_vinyl_kpop.png")
const TEX_WORLD_VINYL_RAP := preload("res://assets/sprites/prop_vinyl_rap.png")
const TEX_WORLD_CAP_BLACK := preload("res://assets/sprites/prop_cap_black.png")
const TEX_WORLD_SHIRT_RED := preload("res://assets/sprites/prop_shirt_red.png")
const TEX_WORLD_PANTS_DENIM := preload("res://assets/sprites/prop_pants_denim.png")
const TEX_WORLD_SHOES_SNEAKER := preload("res://assets/sprites/prop_shoes_sneaker.png")
const TEX_WORLD_BACKPACK := preload("res://assets/sprites/prop_wear_backpack.png")
const TEX_WORLD_BACKPACK_OLIVE := preload("res://assets/sprites/prop_backpack_olive.png")
const TEX_WORLD_GOLD_NUGGET_1 := preload("res://assets/sprites/prop_gold_nugget_1.png")
const TEX_WORLD_GOLD_NUGGET_3 := preload("res://assets/sprites/prop_gold_nugget_3.png")
const TEX_WORLD_GOLD_NUGGET_5 := preload("res://assets/sprites/prop_gold_nugget_5.png")
const TEX_WORLD_FIRE_AXE := preload("res://assets/sprites/prop_fire_axe.png")
const TEX_WORLD_FIRE_AXE_WORN := preload("res://assets/sprites/prop_fire_axe_worn.png")
const TEX_WORLD_FIRE_AXE_BROKEN := preload("res://assets/sprites/prop_fire_axe_broken.png")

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
const TEX_UI_CASSETTE_HOME := preload("res://assets/sprites/cassette_tape_home_inventory.png")
const TEX_UI_CASSETTE_ASH := preload("res://assets/sprites/cassette_tape_ash_inventory.png")
const TEX_UI_CASSETTE_ELEGY := preload("res://assets/sprites/cassette_tape_elegy_inventory.png")
const TEX_UI_CASSETTE_NEON := preload("res://assets/sprites/cassette_tape_neon_inventory.png")
const TEX_UI_CASSETTE_ALLEY := preload("res://assets/sprites/cassette_tape_alley_inventory.png")
const TEX_UI_CASSETTE_MIST := preload("res://assets/sprites/cassette_tape_mist_inventory.png")
const TEX_UI_CASSETTE_FERRY := preload("res://assets/sprites/cassette_tape_ferry_inventory.png")
const TEX_UI_CASSETTE_REQUIEM := preload("res://assets/sprites/cassette_tape_requiem_inventory.png")
const TEX_UI_CASSETTE_GUOFENG := preload("res://assets/sprites/cassette_tape_guofeng_inventory.png")
const TEX_UI_CASSETTE_MANDOPOP := preload("res://assets/sprites/cassette_tape_mandopop_inventory.png")
const TEX_UI_CASSETTE_COUNTRY := preload("res://assets/sprites/cassette_tape_country_inventory.png")
const TEX_UI_CASSETTE_BLUES := preload("res://assets/sprites/cassette_tape_blues_inventory.png")
const TEX_UI_CASSETTE_JPOP := preload("res://assets/sprites/cassette_tape_jpop_inventory.png")
const TEX_UI_CASSETTE_ANIME := preload("res://assets/sprites/cassette_tape_anime_inventory.png")
const TEX_UI_TURNTABLE := preload("res://assets/sprites/turntable_inventory.png")
const TEX_UI_VINYL_WARM := preload("res://assets/sprites/vinyl_warm_inventory.png")
const TEX_UI_VINYL_CREAM := preload("res://assets/sprites/vinyl_cream_inventory.png")
const TEX_UI_VINYL_SODA := preload("res://assets/sprites/vinyl_soda_inventory.png")
const TEX_UI_VINYL_JADE := preload("res://assets/sprites/vinyl_jade_inventory.png")
const TEX_UI_VINYL_DISCO := preload("res://assets/sprites/vinyl_disco_inventory.png")
const TEX_UI_VINYL_COFFEE := preload("res://assets/sprites/vinyl_coffee_inventory.png")
const TEX_UI_VINYL_SUNSET := preload("res://assets/sprites/vinyl_sunset_inventory.png")
const TEX_UI_VINYL_KPOP := preload("res://assets/sprites/vinyl_kpop_inventory.png")
const TEX_UI_VINYL_RAP := preload("res://assets/sprites/vinyl_rap_inventory.png")
const TEX_UI_CAP_BLACK_HD := preload("res://assets/sprites/ui_item_cap_black_hd.png")
const TEX_UI_SHIRT_RED_HD := preload("res://assets/sprites/ui_item_shirt_red_hd.png")
const TEX_UI_PANTS_DENIM_HD := preload("res://assets/sprites/ui_item_pants_denim_hd.png")
const TEX_UI_SHOES_SNEAKER_HD := preload("res://assets/sprites/ui_item_shoes_sneaker_hd.png")
const TEX_UI_FRONT_BACKPACK := preload("res://assets/sprites/ui_front_backpack.png")
const TEX_UI_BACKPACK_CANVAS_HD := preload("res://assets/sprites/ui_backpack_canvas_hd.png")
const TEX_UI_BACKPACK_LID_HD := preload("res://assets/sprites/ui_backpack_lid_hd.png")
const TEX_UI_BACKPACK_OLIVE_HD := preload("res://assets/sprites/ui_backpack_olive_hd.png")
const TEX_UI_BACKPACK_OLIVE_LID_HD := preload("res://assets/sprites/ui_backpack_olive_lid_hd.png")
const TEX_UI_ITEM_BACKPACK_HD := preload("res://assets/sprites/ui_item_backpack_hd.png")
const TEX_UI_ITEM_BACKPACK_OLIVE_HD := preload("res://assets/sprites/ui_item_backpack_olive_hd.png")
const TEX_UI_GOLD_NUGGET_1_HD := preload("res://assets/sprites/ui_item_gold_nugget_1_hd.png")
const TEX_UI_GOLD_NUGGET_3_HD := preload("res://assets/sprites/ui_item_gold_nugget_3_hd.png")
const TEX_UI_GOLD_NUGGET_5_HD := preload("res://assets/sprites/ui_item_gold_nugget_5_hd.png")
const TEX_UI_FIRE_AXE_HD := preload("res://assets/sprites/ui_item_fire_axe_hd.png")
const TEX_UI_FIRE_AXE_WORN_HD := preload("res://assets/sprites/ui_item_fire_axe_worn_hd.png")
const TEX_UI_FIRE_AXE_BROKEN_HD := preload("res://assets/sprites/ui_item_fire_axe_broken_hd.png")

const SPECS := {
	"cassette_player": {
		"vol": 1, "radius": 18.0, "hd_slices": 4, "hd_scale": 2.45,
		"world_slices": 2, "hd_tex": TEX_UI_CASSETTE_PLAYER, "world_tex": TEX_WORLD_CASSETTE_PLAYER,
		"rarity": "gold", "usable": false, "name": "银灰磁带随身听",
		"base_value": 60, "weight_g": 260, "vol_label": "1格",
		"tags": ["娱乐", "电子", "二手"],
		"desc": "装入磁带即可在静夜里听旧歌。",
		"load_readout": LoadReadout.ICON, "accepted_ids": ["cassette_red", "cassette_blue", "cassette_home", "cassette_ash", "cassette_elegy", "cassette_neon", "cassette_alley", "cassette_mist", "cassette_ferry", "cassette_requiem", "cassette_guofeng", "cassette_mandopop", "cassette_country", "cassette_blues", "cassette_jpop", "cassette_anime"],
	},
	"cassette_red": {
		"vol": 0, "radius": 13.0, "hd_slices": 3, "hd_scale": 2.45,
		"world_slices": 1, "hd_tex": TEX_UI_CASSETTE_RED, "world_tex": TEX_WORLD_CASSETTE_RED,
		"rarity": "purple", "inspectable": true, "name": "磁带 · 弄堂晚班",
		"base_value": 19, "weight_g": 65, "vol_label": "0.3格",
		"tags": ["娱乐", "收藏品", "二手"],
		"desc": "录着停电前某个雨夜的街角电台。",
	},
	"cassette_blue": {
		"vol": 0, "radius": 13.0, "hd_slices": 3, "hd_scale": 2.45,
		"world_slices": 1, "hd_tex": TEX_UI_CASSETTE_BLUE, "world_tex": TEX_WORLD_CASSETTE_BLUE,
		"rarity": "purple", "inspectable": true, "name": "磁带 · 雨后末班车",
		"base_value": 19, "weight_g": 65, "vol_label": "0.3格",
		"tags": ["娱乐", "收藏品", "二手"],
		"desc": "旋律温柔得让人忘了门外的世界。",
	},
	"cassette_home": {
		"vol": 0, "radius": 13.0, "hd_slices": 3, "hd_scale": 2.45,
		"world_slices": 1, "hd_tex": TEX_UI_CASSETTE_HOME, "world_tex": TEX_WORLD_CASSETTE_HOME,
		"rarity": "purple", "inspectable": true, "name": "磁带 · 回家以前",
		"base_value": 19, "weight_g": 65, "vol_label": "0.3格",
		"tags": ["娱乐", "收藏品", "二手"],
		"desc": "标签上画着落日下的公路，背面写着「等我回家」。",
	},
	"cassette_ash": {
		"vol": 0, "radius": 13.0, "hd_slices": 3, "hd_scale": 2.45,
		"world_slices": 1, "hd_tex": TEX_UI_CASSETTE_ASH, "world_tex": TEX_WORLD_CASSETTE_ASH,
		"rarity": "purple", "inspectable": true, "name": "磁带 · 无人归来",
		"base_value": 19, "weight_g": 65, "vol_label": "0.3格",
		"tags": ["娱乐", "收藏品", "二手"],
		"desc": "灰绿的标签上，最后一轮红日悬在空城上方。",
	},
	"cassette_elegy": {
		"vol": 0, "radius": 13.0, "hd_slices": 3, "hd_scale": 2.45,
		"world_slices": 1, "hd_tex": TEX_UI_CASSETTE_ELEGY, "world_tex": TEX_WORLD_CASSETTE_ELEGY,
		"rarity": "gold", "inspectable": true, "name": "磁带 · 余烬挽歌",
		"base_value": 24, "weight_g": 65, "vol_label": "0.3格",
		"tags": ["娱乐", "收藏品", "二手"],
		"desc": "暗金焦土标签，录着在废墟与黑夜间回荡的悲壮挽歌。",
	},
	"cassette_neon": {
		"vol": 0, "radius": 13.0, "hd_slices": 3, "hd_scale": 2.45,
		"world_slices": 1, "hd_tex": TEX_UI_CASSETTE_NEON, "world_tex": TEX_WORLD_CASSETTE_NEON,
		"rarity": "gold", "inspectable": true, "name": "磁带 · 霓虹停电夜",
		"base_value": 24, "weight_g": 65, "vol_label": "0.3格",
		"tags": ["娱乐", "收藏品", "二手"],
		"desc": "紫黑霓虹封面，录着雨夜上海高架与便利店微光里的模拟合成器。",
	},
	"cassette_alley": {
		"vol": 0, "radius": 13.0, "hd_slices": 3, "hd_scale": 2.45,
		"world_slices": 1, "hd_tex": TEX_UI_CASSETTE_ALLEY, "world_tex": TEX_WORLD_CASSETTE_ALLEY,
		"rarity": "gold", "inspectable": true, "name": "磁带 · 旧弄堂的夏天",
		"base_value": 24, "weight_g": 65, "vol_label": "0.3格",
		"tags": ["娱乐", "收藏品", "二手"],
		"desc": "淡青白瓷标签，竖琴与长笛映出物是人非的梧桐老弄堂。",
	},
	"cassette_mist": {
		"vol": 0, "radius": 13.0, "hd_slices": 3, "hd_scale": 2.45,
		"world_slices": 1, "hd_tex": TEX_UI_CASSETTE_MIST, "world_tex": TEX_WORLD_CASSETTE_MIST,
		"rarity": "gold", "inspectable": true, "name": "磁带 · 铁轨尽头的雾",
		"base_value": 24, "weight_g": 65, "vol_label": "0.3格",
		"tags": ["娱乐", "收藏品", "二手"],
		"desc": "雾蓝铁灰外壳，冷峻的金属回声与脆弱八音盒交织在浓雾之中。",
	},
	"cassette_ferry": {
		"vol": 0, "radius": 13.0, "hd_slices": 3, "hd_scale": 2.45,
		"world_slices": 1, "hd_tex": TEX_UI_CASSETTE_FERRY, "world_tex": TEX_WORLD_CASSETTE_FERRY,
		"rarity": "gold", "inspectable": true, "name": "磁带 · 末班渡轮",
		"base_value": 24, "weight_g": 65, "vol_label": "0.3格",
		"tags": ["娱乐", "收藏品", "二手"],
		"desc": "深海靛蓝铜标，弱音小号与拨弦贝斯保留了末世里的最后体面。",
	},
	"cassette_requiem": {
		"vol": 0, "radius": 13.0, "hd_slices": 3, "hd_scale": 2.45,
		"world_slices": 1, "hd_tex": TEX_UI_CASSETTE_REQUIEM, "world_tex": TEX_WORLD_CASSETTE_REQUIEM,
		"rarity": "gold", "inspectable": true, "name": "磁带 · 焚城史诗",
		"base_value": 28, "weight_g": 65, "vol_label": "0.3格",
		"tags": ["娱乐", "收藏品", "二手"],
		"desc": "焦红黑金封面，全编制弦乐、圆号与定音鼓奏响人类最后的尊严。",
	},
	"cassette_guofeng": {
		"vol": 0, "radius": 13.0, "hd_slices": 3, "hd_scale": 2.45,
		"world_slices": 1, "hd_tex": TEX_UI_CASSETTE_GUOFENG, "world_tex": TEX_WORLD_CASSETTE_GUOFENG,
		"rarity": "gold", "inspectable": true, "name": "磁带 · 山河月明",
		"base_value": 26, "weight_g": 65, "vol_label": "0.3格",
		"tags": ["娱乐", "收藏品", "二手"],
		"desc": "水墨青碧外壳，古筝竖琴、竹笛与战鼓勾勒苍茫东方山河。",
	},
	"cassette_mandopop": {
		"vol": 0, "radius": 13.0, "hd_slices": 3, "hd_scale": 2.45,
		"world_slices": 1, "hd_tex": TEX_UI_CASSETTE_MANDOPOP, "world_tex": TEX_WORLD_CASSETTE_MANDOPOP,
		"rarity": "gold", "inspectable": true, "name": "磁带 · 风吹老磁带",
		"base_value": 26, "weight_g": 65, "vol_label": "0.3格",
		"tags": ["娱乐", "收藏品", "二手"],
		"desc": "泛黄老流行封面，致敬70-00年代华语摇滚与经典老歌的洒脱沧桑。",
	},
	"cassette_country": {
		"vol": 0, "radius": 13.0, "hd_slices": 3, "hd_scale": 2.45,
		"world_slices": 1, "hd_tex": TEX_UI_CASSETTE_COUNTRY, "world_tex": TEX_WORLD_CASSETTE_COUNTRY,
		"rarity": "gold", "inspectable": true, "name": "磁带 · 尘土公路",
		"base_value": 26, "weight_g": 65, "vol_label": "0.3格",
		"tags": ["娱乐", "收藏品", "二手"],
		"desc": "大漠暖棕外壳，乡村木吉他、提琴与列车节拍伴你穿行废土州际公路。",
	},
	"cassette_blues": {
		"vol": 0, "radius": 13.0, "hd_slices": 3, "hd_scale": 2.45,
		"world_slices": 1, "hd_tex": TEX_UI_CASSETTE_BLUES, "world_tex": TEX_WORLD_CASSETTE_BLUES,
		"rarity": "gold", "inspectable": true, "name": "磁带 · 锈铁酒馆",
		"base_value": 26, "weight_g": 65, "vol_label": "0.3格",
		"tags": ["娱乐", "收藏品", "二手"],
		"desc": "午夜靛蓝外壳，纯正12小节三连音慢蓝调、风琴与弱音小号微醺低语。",
	},
	"cassette_jpop": {
		"vol": 0, "radius": 13.0, "hd_slices": 3, "hd_scale": 2.45,
		"world_slices": 1, "hd_tex": TEX_UI_CASSETTE_JPOP, "world_tex": TEX_WORLD_CASSETTE_JPOP,
		"rarity": "gold", "inspectable": true, "name": "磁带 · 东京末班电车",
		"base_value": 26, "weight_g": 65, "vol_label": "0.3格",
		"tags": ["娱乐", "收藏品", "二手"],
		"desc": "粉霞白瓷壳，日系 City Pop 王道和弦与灵动电钢点亮静谧夜色。",
	},
	"cassette_anime": {
		"vol": 0, "radius": 13.0, "hd_slices": 3, "hd_scale": 2.45,
		"world_slices": 1, "hd_tex": TEX_UI_CASSETTE_ANIME, "world_tex": TEX_WORLD_CASSETTE_ANIME,
		"rarity": "gold", "inspectable": true, "name": "磁带 · 破晓之翼",
		"base_value": 28, "weight_g": 65, "vol_label": "0.3格",
		"tags": ["娱乐", "收藏品", "二手"],
		"desc": "破晓天蓝外壳，132 BPM 高燃动漫钢琴分解、史诗弦乐与疾走摇滚。",
	},
	"turntable": {
		"vol": 6, "radius": 46.0, "hd_slices": 10, "hd_scale": 2.35,
		"world_slices": 3, "hd_tex": TEX_UI_TURNTABLE, "world_tex": TEX_WORLD_TURNTABLE,
		"rarity": "gold", "inspectable": true, "usable": false, "name": "胡桃木唱片机",
		"base_value": 160, "weight_g": 5400, "vol_label": "6格",
		"tags": ["娱乐", "电子", "可改装", "大件", "二手"],
		"desc": "可放房车播歌，声响会引来丧尸。",
		"load_readout": LoadReadout.ICON, "accepted_ids": ["vinyl_warm", "vinyl_cream", "vinyl_soda", "vinyl_jade", "vinyl_disco", "vinyl_coffee", "vinyl_sunset", "vinyl_kpop", "vinyl_rap"],
	},
	"vinyl_warm": {
		"vol": 1, "radius": 33.0, "hd_slices": 3, "hd_scale": 2.35,
		"world_slices": 1, "hd_tex": TEX_UI_VINYL_WARM, "world_tex": TEX_WORLD_VINYL_WARM,
		"rarity": "purple", "inspectable": true, "name": "黑胶 · 暖夜电台",
		"base_value": 26, "weight_g": 180, "vol_label": "1格",
		"tags": ["娱乐", "收藏品", "易碎", "二手"],
		"desc": "暖橙色调的十二寸老黑胶唱片。",
	},
	"vinyl_cream": {
		"vol": 1, "radius": 33.0, "hd_slices": 3, "hd_scale": 2.35,
		"world_slices": 1, "hd_tex": TEX_UI_VINYL_CREAM, "world_tex": TEX_WORLD_VINYL_CREAM,
		"rarity": "purple", "inspectable": true, "name": "黑胶 · 午后旧唱",
		"base_value": 26, "weight_g": 180, "vol_label": "1格",
		"tags": ["娱乐", "收藏品", "易碎", "二手"],
		"desc": "品相完好的奶油盘标老唱盘。",
	},
	"vinyl_soda": {
		"vol": 1, "radius": 33.0, "hd_slices": 3, "hd_scale": 2.35,
		"world_slices": 1, "hd_tex": TEX_UI_VINYL_SODA, "world_tex": TEX_WORLD_VINYL_SODA,
		"rarity": "gold", "inspectable": true, "name": "黑胶 · 橘子汽水与海风",
		"base_value": 34, "weight_g": 180, "vol_label": "1格",
		"tags": ["娱乐", "收藏品", "易碎", "二手"],
		"desc": "80s 复古 City Pop 彩胶，弹性贝斯、电钢与升调副歌带来夏日海风。",
	},
	"vinyl_jade": {
		"vol": 1, "radius": 33.0, "hd_slices": 3, "hd_scale": 2.35,
		"world_slices": 1, "hd_tex": TEX_UI_VINYL_JADE, "world_tex": TEX_WORLD_VINYL_JADE,
		"rarity": "gold", "inspectable": true, "name": "黑胶 · 雨落青石板",
		"base_value": 34, "weight_g": 180, "vol_label": "1格",
		"tags": ["娱乐", "收藏品", "易碎", "二手"],
		"desc": "翡翠绿心黑胶，丝滑华语 R&B 律动与古筝竖琴、竹笛交织。",
	},
	"vinyl_disco": {
		"vol": 1, "radius": 33.0, "hd_slices": 3, "hd_scale": 2.35,
		"world_slices": 1, "hd_tex": TEX_UI_VINYL_DISCO, "world_tex": TEX_WORLD_VINYL_DISCO,
		"rarity": "gold", "inspectable": true, "name": "黑胶 · 午夜霓虹迪斯科",
		"base_value": 34, "weight_g": 180, "vol_label": "1格",
		"tags": ["娱乐", "收藏品", "易碎", "二手"],
		"desc": "暗紫镭射彩胶，魔性 Synth-Pop 合成器 Riff 与四拍舞曲脉冲。",
	},
	"vinyl_coffee": {
		"vol": 1, "radius": 33.0, "hd_slices": 3, "hd_scale": 2.35,
		"world_slices": 1, "hd_tex": TEX_UI_VINYL_COFFEE, "world_tex": TEX_WORLD_VINYL_COFFEE,
		"rarity": "gold", "inspectable": true, "name": "黑胶 · 旧毛衣与咖啡店",
		"base_value": 34, "weight_g": 180, "vol_label": "1格",
		"tags": ["娱乐", "收藏品", "易碎", "二手"],
		"desc": "焦糖奶白黑胶，慵懒微醺的独立灵魂流行、电钢九和弦与弱音小号。",
	},
	"vinyl_sunset": {
		"vol": 1, "radius": 33.0, "hd_slices": 3, "hd_scale": 2.35,
		"world_slices": 1, "hd_tex": TEX_UI_VINYL_SUNSET, "world_tex": TEX_WORLD_VINYL_SUNSET,
		"rarity": "gold", "inspectable": true, "name": "黑胶 · 落日私奔计划",
		"base_value": 34, "weight_g": 180, "vol_label": "1格",
		"tags": ["娱乐", "收藏品", "易碎", "二手"],
		"desc": "晚霞红橙彩胶，万人合唱级治愈流行摇滚与宽广弦乐群。",
	},
	"vinyl_kpop": {
		"vol": 1, "radius": 33.0, "hd_slices": 3, "hd_scale": 2.35,
		"world_slices": 1, "hd_tex": TEX_UI_VINYL_KPOP, "world_tex": TEX_WORLD_VINYL_KPOP,
		"rarity": "gold", "inspectable": true, "name": "黑胶 · 首尔午夜节拍",
		"base_value": 36, "weight_g": 180, "vol_label": "1格",
		"tags": ["娱乐", "收藏品", "易碎", "二手"],
		"desc": "樱粉电光蓝彩胶，韩国 K-Hip-Hop 弹性鼓点、808 滑音与清亮洗脑 Hook。",
	},
	"vinyl_rap": {
		"vol": 1, "radius": 33.0, "hd_slices": 3, "hd_scale": 2.35,
		"world_slices": 1, "hd_tex": TEX_UI_VINYL_RAP, "world_tex": TEX_WORLD_VINYL_RAP,
		"rarity": "gold", "inspectable": true, "name": "黑胶 · 街头黄金时代",
		"base_value": 36, "weight_g": 180, "vol_label": "1格",
		"tags": ["娱乐", "收藏品", "易碎", "二手"],
		"desc": "黑金涂鸦彩胶，黄金年代 Boom-Bap 重底鼓、清脆断奏钢琴与西海岸滑音合成器。",
	},
	"revolver": {
		"vol": 2, "radius": 26.0, "hd_slices": 5, "hd_scale": 2.45,
		"world_slices": 2, "hd_tex": TEX_UI_REVOLVER_HD, "world_tex": TEX_WORLD_REVOLVER,
		"usable": false, "rarity": "purple", "caliber": ".38", "name": ".38 左轮手枪",
		"base_value": 92, "weight_g": 980, "vol_label": "2格",
		"tags": ["武器", "枪", "二手"],
		"desc": "皮实可靠的转轮手枪，枪声极大。",
		"load_readout": LoadReadout.COUNT, "accepted_ids": ["ammo"],
	},
	"water": {
		"vol": 1, "radius": 24.0, "hd_slices": 15, "hd_scale": 2.45,
		"world_slices": 5, "hd_tex": TEX_UI_WATER_HD, "world_tex": TEX_WORLD_BOTTLE,
		"usable": true, "use_label": "饮用", "stackable": true, "caliber": "", "name": "矿泉水",
		"base_value": 2, "weight_g": 520, "vol_label": "1格",
		"tags": ["食物", "消耗品", "日用", "全新"],
		"desc": "未开封的干净瓶装饮用水。",
	},
	"ammo_box": {
		"vol": 1, "radius": 20.0, "hd_slices": 4, "hd_scale": 2.45,
		"world_slices": 2, "hd_tex": TEX_UI_AMMO_BOX_HD, "world_tex": TEX_WORLD_AMMO_BOX,
		"usable": false, "stackable": true, "caliber": ".38", "name": ".38 六发弹夹",
		"base_value": 14, "weight_g": 108, "vol_label": "1格",
		"tags": ["枪", "消耗品", "全新"],
		"desc": "装有六发 .38 实弹的快装卡条。",
	},
	"ammo": {
		"vol": 0, "radius": 15.0, "hd_slices": 10, "hd_scale": 2.10,
		"world_slices": 1, "hd_tex": TEX_UI_AMMO_HD, "world_tex": TEX_WORLD_AMMO,
		"usable": false, "stackable": true, "caliber": ".38", "name": ".38 子弹",
		"base_value": 2, "weight_g": 16, "vol_label": "0.1格",
		"tags": ["枪", "消耗品", "全新"],
		"desc": "大威力手枪弹，通常一发毙命。",
	},
	"flashlight": {
		"vol": 1, "radius": 20.0, "hd_slices": 5, "hd_scale": 2.45,
		"world_slices": 2, "hd_tex": TEX_UI_FLASHLIGHT_HD, "world_tex": TEX_WORLD_FLASHLIGHT,
		"usable": false, "rarity": "green", "caliber": "", "name": "手电筒",
		"base_value": 8, "weight_g": 210, "vol_label": "1格",
		"tags": ["工具", "电子", "二手"],
		"desc": "可装电池照明，光束会暴露位置。",
		# Recognition can narrow physical light coverage, never extend it.
		"reveal": {
			"reveal_loot": true, "categories": ["loot"], "include": [], "exclude": [],
			"min_rarity": "", "outline_mode": "fixed", "outline_color": Color("fff1c9"),
			"range": 176.0, "angle": 360.0, "rise": 0.08, "hold": 0.15, "fade": 0.35,
		},
		"load_readout": LoadReadout.CHARGE, "accepted_ids": ["battery"],
	},
	"battery": {
		"vol": 0, "radius": 12.0, "hd_slices": 4, "hd_scale": 2.45,
		"world_slices": 2, "hd_tex": TEX_UI_BATTERY_HD, "world_tex": TEX_WORLD_BATTERY,
		"usable": false, "stackable": true, "caliber": "", "name": "干电池",
		"base_value": 2, "weight_g": 46, "vol_label": "0.2格",
		"tags": ["能源", "消耗品", "电子", "全新"],
		"desc": "用于给手电筒补充电量。",
	},
	"blueprint_rain": {
		"vol": 1, "radius": 24.0, "hd_slices": 10, "hd_scale": 2.25,
		"world_slices": 1, "hd_tex": TEX_UI_BLUEPRINT_HD, "world_tex": TEX_WORLD_BLUEPRINT,
		"usable": true, "use_label": "使用蓝图", "caliber": "", "name": "雨水收集蓝图",
		"base_value": 22, "weight_g": 40, "vol_label": "1格",
		"tags": ["图纸", "可改装"],
		"desc": "可在房车车顶搭建雨水收集器。",
	},
	"scrap": {
		"vol": 1, "radius": 17.0, "hd_slices": 4, "hd_scale": 2.45,
		"world_slices": 2, "hd_tex": TEX_UI_SCRAP_HD, "world_tex": TEX_WORLD_SCRAP,
		"usable": false, "caliber": "", "name": "废料",
		"base_value": 1, "weight_g": 420, "vol_label": "1格",
		"tags": ["材料", "破旧"],
		"desc": "修补与改造房车的基础金属件。",
	},
	"pcb": {
		"vol": 1, "radius": 17.0, "hd_slices": 3, "hd_scale": 2.45,
		"world_slices": 1, "hd_tex": TEX_UI_PCB_HD, "world_tex": TEX_WORLD_PCB,
		"usable": false, "rarity": "gold", "caliber": "", "name": "电路板",
		"base_value": 32, "weight_g": 85, "vol_label": "1格",
		"tags": ["材料", "电子", "二手"],
		"desc": "完好的控制主板，稀缺维修件。",
	},
	"sponge": {
		"vol": 1, "radius": 16.0, "hd_slices": 4, "hd_scale": 2.45,
		"world_slices": 2, "hd_tex": TEX_UI_SPONGE_HD, "world_tex": TEX_WORLD_SPONGE,
		"usable": false, "rarity": "blue", "caliber": "", "name": "过滤海绵",
		"base_value": 7, "weight_g": 55, "vol_label": "1格",
		"tags": ["材料", "消耗品", "日用", "全新"],
		"desc": "用于过滤雨水，会随使用变脏。",
	},
	"manual_water": {
		"vol": 0, "radius": 22.0, "hd_slices": 10, "hd_scale": 2.15,
		"world_slices": 2, "hd_tex": TEX_UI_MANUAL_HD, "world_tex": TEX_WORLD_MANUAL,
		"usable": true, "use_label": "查阅", "undroppable": true, "caliber": "", "name": "生存笔记本",
		"base_value": 0, "weight_g": 310, "vol_label": "随身",
		"tags": ["图纸", "日用", "二手"],
		"desc": "记录求生要点与改装图纸。",
	},
	"moutai": {
		"vol": 1, "radius": 24.0, "hd_slices": 15, "hd_scale": 2.48,
		"world_slices": 5, "hd_tex": TEX_UI_MOUTAI_HD, "world_tex": TEX_WORLD_MOUTAI,
		"usable": false, "category": "collectible", "rarity": "red", "has_fake": true, "base_value": 140, "caliber": "", "name": "飞天陈酿",
		"weight_g": 960, "vol_label": "1格",
		"tags": ["酒", "收藏品", "易碎", "需鉴定", "全新"],
		"desc": "高价陈酒，注意翻底辨别真假。",
	},
	"gold_bar": {
		"vol": 1, "radius": 23.0, "hd_slices": 12, "hd_scale": 2.48,
		"world_slices": 2, "hd_tex": TEX_UI_GOLD_BAR_HD, "world_tex": TEX_WORLD_GOLD_BAR,
		"usable": false, "category": "collectible", "rarity": "red", "has_fake": false, "base_value": 225, "caliber": "", "name": "足金金条",
		"weight_g": 1000, "vol_label": "1格",
		"tags": ["硬通货", "收藏品", "全新"],
		"desc": "一公斤足金锭，最硬的硬通货。",
	},
	"lockpick": {
		"vol": 1, "radius": 14.0, "hd_slices": 3, "hd_scale": 2.45,
		"world_slices": 1, "hd_tex": TEX_UI_LOCKPICK_HD, "world_tex": TEX_WORLD_LOCKPICK,
		"usable": false, "rarity": "green", "caliber": "", "name": "开锁器",
		"base_value": 5, "weight_g": 38, "vol_label": "0.5格",
		"tags": ["工具", "违禁", "二手"],
		"desc": "静音撬锁，比撞门安全得多。",
	},
	# ── Wearable Clothing & Accessories (cosmetic now, `equip_effects` reserved!) ──
	"cap_black": {
		"vol": 1, "radius": 18.0, "hd_slices": 10, "hd_scale": 2.15,
		"world_slices": 2, "hd_tex": TEX_UI_CAP_BLACK_HD, "world_tex": TEX_WORLD_CAP_BLACK,
		"usable": false, "rarity": "green", "name": "黑色鸭舌帽",
		"equip_slot": "hat", "equip_effects": {}, "wear_color": Color("2a2e34"),
		"base_value": 3, "weight_g": 95, "vol_label": "1格",
		"tags": ["衣物", "日用", "二手"],
		"desc": "低调百搭的纯棉旧鸭舌帽。",
	},
	"shirt_red": {
		"vol": 1, "radius": 22.0, "hd_slices": 9, "hd_scale": 1.85,
		"world_slices": 2, "hd_tex": TEX_UI_SHIRT_RED_HD, "world_tex": TEX_WORLD_SHIRT_RED,
		"usable": false, "rarity": "green", "name": "暗红格子衬衫",
		"equip_slot": "top", "equip_effects": {}, "wear_color": Color("8a2b28"),
		"base_value": 4, "weight_g": 340, "vol_label": "1格",
		"tags": ["衣物", "日用", "全新"],
		"desc": "柔软耐穿的法兰绒格子衫。",
	},
	"pants_denim": {
		"vol": 1, "radius": 21.0, "hd_slices": 9, "hd_scale": 1.85,
		"world_slices": 2, "hd_tex": TEX_UI_PANTS_DENIM_HD, "world_tex": TEX_WORLD_PANTS_DENIM,
		"usable": false, "rarity": "green", "name": "深蓝磨损牛仔裤",
		"equip_slot": "pants", "equip_effects": {}, "wear_color": Color("364e6c"),
		"base_value": 6, "weight_g": 560, "vol_label": "1格",
		"tags": ["衣物", "日用", "全新"],
		"desc": "微微褪色的经典靛蓝牛仔裤。",
	},
	"shoes_sneaker": {
		"vol": 1, "radius": 19.0, "hd_slices": 9, "hd_scale": 2.15,
		"world_slices": 2, "hd_tex": TEX_UI_SHOES_SNEAKER_HD, "world_tex": TEX_WORLD_SHOES_SNEAKER,
		"usable": false, "rarity": "purple", "name": "软底运动跑鞋",
		"equip_slot": "shoes", "equip_effects": {}, "wear_color": Color("58606e"),
		"base_value": 12, "weight_g": 480, "vol_label": "1格",
		"tags": ["衣物", "日用", "二手"],
		"desc": "轻便贴脚的复古软底跑鞋。",
	},
	"order_supply": {
		"name": "补给订单·林姨", "issuer": "order_vendor_supply", "issuer_name": "订单商人·林姨",
		"order_needs": {"water": 2, "sponge": 1}, "order_gold": 18,
		"desc": "交给林姨：本单、饮用水 ×2、海绵 ×1。报酬：碎金 ×18。",
		"vol": 1, "weight_g": 5, "vol_label": "1格", "radius": 19.0,
		"hd_tex": preload("res://assets/sprites/order_supply_scroll.res"),
		"hd_done_tex": preload("res://assets/sprites/order_supply_done_scroll.res"),
		"hd_slices": 4, "hd_scale": 1.55,
		"world_tex": preload("res://assets/sprites/order_supply_scroll_world.res"), "world_slices": 2,
		"usable": false, "rarity": "green", "base_value": 0, "tags": ["订单"],
	},
	"order_repair": {
		"name": "维修订单·老周", "issuer": "order_vendor_repair", "issuer_name": "订单商人·老周",
		"order_needs": {"scrap": 2, "water": 1}, "order_reward": "pcb",
		"desc": "交给老周：本单、废料 ×2、饮用水 ×1。报酬：电路板 ×1。",
		"vol": 1, "weight_g": 5, "vol_label": "1格", "radius": 19.0,
		"hd_tex": preload("res://assets/sprites/order_repair_scroll.res"),
		"hd_done_tex": preload("res://assets/sprites/order_repair_done_scroll.res"),
		"hd_slices": 4, "hd_scale": 1.55,
		"world_tex": preload("res://assets/sprites/order_repair_scroll_world.res"), "world_slices": 2,
		"usable": false, "rarity": "green", "base_value": 0, "tags": ["订单"],
	},
	"backpack": {
		"vol": 1, "bag_cap": 10, "radius": 64.0, "hd_slices": 16, "hd_scale": 2.25,
		"world_slices": 6, "hd_tex": TEX_UI_ITEM_BACKPACK_HD, "world_tex": TEX_WORLD_BACKPACK,
		"ui_open_tex": TEX_UI_BACKPACK_CANVAS_HD, "ui_lid_tex": TEX_UI_BACKPACK_LID_HD,
		"usable": false, "rarity": "green", "name": "帆布背包",
		"equip_slot": "backpack", "equip_effects": {}, "wear_color": Color("525c66"),
		"base_value": 9, "weight_g": 680, "vol_label": "11格",
		"tags": ["衣物", "日用", "二手"],
		"desc": "结实的军用帆布双肩背包。",
	},
	"backpack_olive": {
		"vol": 1, "bag_cap": 14, "radius": 64.0, "hd_slices": 16, "hd_scale": 2.25,
		"world_slices": 6, "hd_tex": TEX_UI_ITEM_BACKPACK_OLIVE_HD, "world_tex": TEX_WORLD_BACKPACK_OLIVE,
		"ui_open_tex": TEX_UI_BACKPACK_OLIVE_HD, "ui_lid_tex": TEX_UI_BACKPACK_OLIVE_LID_HD,
		"usable": false, "rarity": "blue", "name": "军绿战术背包",
		"equip_slot": "backpack", "equip_effects": {}, "wear_color": Color("3a4e3c"),
		"base_value": 16, "weight_g": 820, "vol_label": "15格",
		"tags": ["衣物", "日用", "二手"],
		"desc": "深绿帆布大号双肩战术包。",
	},
	# ── Currency: Irregular hammered gold nuggets (Common, zero detail card, magnetic hover-collect!) ──
	"gold_nugget_1": {
		"vol": 0, "radius": 11.0, "hd_slices": 6, "hd_scale": 1.65,
		"world_slices": 2, "hd_tex": TEX_UI_GOLD_NUGGET_1_HD, "world_tex": TEX_WORLD_GOLD_NUGGET_1,
		"usable": false, "name": "碎金", "currency_value": 1, "no_detail_tag": true,
		"base_value": 1, "weight_g": 8, "vol_label": "货币",
		"tags": ["硬通货"], "desc": "废土通用碎金。",
	},
	"gold_nugget_3": {
		"vol": 0, "radius": 13.0, "hd_slices": 8, "hd_scale": 1.75,
		"world_slices": 3, "hd_tex": TEX_UI_GOLD_NUGGET_3_HD, "world_tex": TEX_WORLD_GOLD_NUGGET_3,
		"usable": false, "name": "碎金", "currency_value": 3, "no_detail_tag": true,
		"base_value": 3, "weight_g": 24, "vol_label": "货币",
		"tags": ["硬通货"], "desc": "废土通用碎金。",
	},
	"gold_nugget_5": {
		"vol": 0, "radius": 15.0, "hd_slices": 10, "hd_scale": 1.85,
		"world_slices": 4, "hd_tex": TEX_UI_GOLD_NUGGET_5_HD, "world_tex": TEX_WORLD_GOLD_NUGGET_5,
		"usable": false, "name": "碎金", "currency_value": 5, "no_detail_tag": true,
		"base_value": 5, "weight_g": 40, "vol_label": "货币",
		"tags": ["硬通货"], "desc": "废土通用碎金。",
	},
	"fire_axe": {
		"vol": 3, "radius": 42.0, "hd_slices": 6, "hd_scale": 2.45,
		"world_slices": 2, "hd_tex": TEX_UI_FIRE_AXE_HD, "world_tex": TEX_WORLD_FIRE_AXE,
		"usable": false, "rarity": "purple", "name": "消防斧",
		"base_value": 72, "weight_g": 1800, "vol_label": "3格",
		"tags": ["武器", "工具", "二手"],
		"desc": "右键蓄力挥击前方120度，一击可斩杀丧尸，也能破拆门与家具。",
		"is_axe": true, "melee_damage": 4, "structure_damage": 18.0,
		"max_durability": 12, "min_charge": 0.35, "degrades_to": "fire_axe_worn",
	},
	"fire_axe_worn": {
		"vol": 3, "radius": 42.0, "hd_slices": 6, "hd_scale": 2.45,
		"world_slices": 2, "hd_tex": TEX_UI_FIRE_AXE_WORN_HD, "world_tex": TEX_WORLD_FIRE_AXE_WORN,
		"usable": false, "rarity": "purple", "name": "磨损严重的斧子",
		"base_value": 34, "weight_g": 1800, "vol_label": "3格",
		"tags": ["武器", "工具", "破旧"],
		"desc": "刃口已卷，蓄力时间翻倍且伤害减半。耐久耗尽后将彻底损坏。",
		"is_axe": true, "melee_damage": 2, "structure_damage": 9.0,
		"max_durability": 8, "min_charge": 0.70, "degrades_to": "fire_axe_broken",
	},
	"fire_axe_broken": {
		"vol": 3, "radius": 42.0, "hd_slices": 6, "hd_scale": 2.45,
		"world_slices": 2, "hd_tex": TEX_UI_FIRE_AXE_BROKEN_HD, "world_tex": TEX_WORLD_FIRE_AXE_BROKEN,
		"usable": false, "rarity": "purple", "name": "损坏的斧子",
		"base_value": 8, "weight_g": 1800, "vol_label": "3格",
		"tags": ["武器", "工具", "破旧"],
		"desc": "柄已断裂，无法继续使用。",
		"is_axe": true, "melee_damage": 0, "structure_damage": 0.0,
		"max_durability": 0, "min_charge": 0.0, "degrades_to": "",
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


static func is_valid_tag(tag: String) -> bool:
	return STANDARD_TAGS.has(tag)


static func is_uncommon_tag(tag: String) -> bool:
	return String(STANDARD_TAGS.get(tag, {}).get("tier", "common")) == "uncommon"


static func effective_volume(item_id: String) -> int:
	# Backpack effective volume = self vol + its internal capacity, so a bag can NEVER hold an equal/larger bag!
	var spec: Dictionary = SPECS.get(item_id, {"vol": 1})
	return int(spec.get("vol", 1)) + int(spec.get("bag_cap", 0))
