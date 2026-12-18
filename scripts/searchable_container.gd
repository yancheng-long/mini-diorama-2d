class_name SearchableContainer
extends RefCounted

# Generic data-driven searchable container registry & instance factory.
# Supports arbitrary container types (fridge, locker, crate, etc.), each with:
# - Configurable initial world search duration (only triggers on first search)
# - Configurable per-zone random search duration range (default 2.0 - 4.0s)
# - Multi-zone layout searched sequentially top-to-bottom, left-to-right
# - Configurable weighted random loot pool per container type

const CONTAINER_SPECS := {
	"fridge": {
		"name": "冷藏冰箱",
		"world_search_time": 1.25,
		"zone_search_min": 2.0,
		"zone_search_max": 4.0,
		"world_slices": 27,
		"ui_slices": 18,
		"ui_back_end": 11,
		"ui_front_start": 12,
		"cover_style": "frosted_glass",
		"zones": [
			{"label": "上层左格", "norm_rect": Rect2(0.118, 0.163, 0.368, 0.337)},
			{"label": "上层右格", "norm_rect": Rect2(0.513, 0.163, 0.368, 0.337)},
			{"label": "下层左格", "norm_rect": Rect2(0.118, 0.533, 0.368, 0.337)},
			{"label": "下层右格", "norm_rect": Rect2(0.513, 0.533, 0.368, 0.337)},
		],
		# Weighted random loot entries for convenience store refrigerator
		"loot_table": [
			{"id": "water", "weight": 34, "min_count": 1, "max_count": 2},
			{"id": "scrap", "weight": 22, "min_count": 1, "max_count": 3},
			{"id": "battery", "weight": 14, "min_count": 1, "max_count": 2},
			{"id": "sponge", "weight": 10, "min_count": 1, "max_count": 1},
			{"id": "pcb", "weight": 8, "min_count": 1, "max_count": 1},
			{"id": "ammo", "weight": 12, "min_count": 1, "max_count": 3},
		],
		"zone_empty_chance": 0.22,
		"max_items_per_zone": 2,
		"min_total_items": 3,
	},
	"glass_display_cabinet": {
		"name": "玻璃展示柜",
		"world_search_time": 1.25,
		"zone_search_min": 2.0,
		"zone_search_max": 4.0,
		"world_slices": 27,
		"ui_slices": 18,
		"ui_w": 336.0,
		"ui_h": 276.0,
		"ui_back_end": 11,
		"ui_front_start": 12,
		"cover_style": "frosted_glass",
		"zones": [
			{"label": "上层左格", "norm_rect": Rect2(0.080, 0.100, 0.393, 0.258)},
			{"label": "上层右格", "norm_rect": Rect2(0.505, 0.100, 0.412, 0.258)},
			{"label": "下层左格", "norm_rect": Rect2(0.080, 0.392, 0.393, 0.302)},
			{"label": "下层右格", "norm_rect": Rect2(0.505, 0.392, 0.412, 0.302)},
		],
		"loot_table": [
			{"id": "sponge", "weight": 30, "min_count": 1, "max_count": 1},
			{"id": "water", "weight": 30, "min_count": 1, "max_count": 2},
			{"id": "battery", "weight": 20, "min_count": 1, "max_count": 1},
			{"id": "scrap", "weight": 20, "min_count": 1, "max_count": 2},
		],
		"zone_empty_chance": 0.22,
		"max_items_per_zone": 2,
		"min_total_items": 3,
	},
	"merchant_suitcase": {
		"name": "商人手提箱",
		"world_search_time": 0.0,
		"zone_search_min": 0.0,
		"zone_search_max": 0.0,
		"world_slices": 12,
		"ui_slices": 12,
		"ui_w": 260.0,
		"ui_h": 195.0,
		"ui_back_end": 11,
		"ui_front_start": 12,
		"cover_style": "none",
		"zones": [
			{"label": "收购箱", "norm_rect": Rect2(0.125, 0.220, 0.750, 0.600)},
		],
		"loot_table": [],
		"zone_empty_chance": 1.0,
		"max_items_per_zone": 0,
		"min_total_items": 0,
	},
	"rv_fridge": {
		"name": "车载小冰箱",
		"world_search_time": 0.90,
		"zone_search_min": 1.2,
		"zone_search_max": 2.0,
		"world_slices": 36,
		"ui_slices": 18,
		"ui_back_end": 11,
		"ui_front_start": 12,
		"use_bag_scale": true,
		"click_to_open": true,
		"cover_style": "rv_cream_door",
		"zones": [
			{"label": "上层冷冻室", "norm_rect": Rect2(0.080, 0.050, 0.840, 0.258)},
			{"label": "下层冷藏室", "norm_rect": Rect2(0.080, 0.355, 0.840, 0.535)},
		],
		"loot_table": [
			{"id": "water", "weight": 54, "min_count": 1, "max_count": 2},
			{"id": "battery", "weight": 26, "min_count": 1, "max_count": 2},
			{"id": "ammo", "weight": 12, "min_count": 1, "max_count": 2},
			{"id": "flashlight", "weight": 8, "min_count": 1, "max_count": 1},
		],
		"zone_empty_chance": 0.15,
		"max_items_per_zone": 2,
		"min_total_items": 2,
	},
	"rv_cabinet": {
		"name": "房车储物橱柜",
		"world_search_time": 0.80,
		"zone_search_min": 1.2,
		"zone_search_max": 2.0,
		"world_slices": 32,
		"ui_slices": 18,
		"ui_back_end": 11,
		"ui_front_start": 12,
		"use_bag_scale": true,
		"click_to_open": true,
		"cover_style": "rv_wood_door",
		"zones": [
			{"label": "上层储物格", "norm_rect": Rect2(0.062, 0.088, 0.876, 0.425)},
			{"label": "下层抽屉", "norm_rect": Rect2(0.062, 0.560, 0.876, 0.376)},
		],
		"loot_table": [
			{"id": "water", "weight": 35, "min_count": 1, "max_count": 2},
			{"id": "battery", "weight": 25, "min_count": 1, "max_count": 2},
			{"id": "ammo", "weight": 25, "min_count": 1, "max_count": 3},
			{"id": "ammo_box", "weight": 15, "min_count": 1, "max_count": 1},
		],
		"zone_empty_chance": 0.25,
		"max_items_per_zone": 2,
		"min_total_items": 0,
	},
}


static func get_spec(ctype: String) -> Dictionary:
	return CONTAINER_SPECS.get(ctype, CONTAINER_SPECS["fridge"])


static func create_instance(
	id: String,
	ctype: String,
	pos: Vector2,
	half_ext: Vector2,
	tex_closed: Texture2D,
	tex_opened: Texture2D,
	ui_tex: Texture2D,
	custom_stock_rng: RandomNumberGenerator = null,
	fixed_contents: Variant = null
) -> Dictionary:
	var spec := get_spec(ctype)
	var zones: Array[Dictionary] = []
	var zone_defs: Array = spec.zones
	var total_items := 0
	var next_z := 1

	for zi in zone_defs.size():
		var zd: Dictionary = zone_defs[zi]
		var z_items: Array[Dictionary] = []
		# A building with its own stock table supplies the zone timing stream
		# too. Do not roll and discard generic loot or perturb global gameplay.
		var dur: float
		if fixed_contents is Array:
			dur = (spec.zone_search_min + spec.zone_search_max) * .5
			if zi < fixed_contents.size() and fixed_contents[zi] != "":
				var key: String = fixed_contents[zi]
				assert(ItemCatalog.SPECS.has(key), "未知物品 "+key)
				z_items.append({"id":key, "count":1, "pos":Vector2.ZERO, "vel":Vector2.ZERO,
					"rot":0., "vrot":0., "z_order":1, "lift":0., "sx":1., "sy":1., "vsx":0., "vsy":0.})
		elif custom_stock_rng:
			dur = custom_stock_rng.randf_range(spec.zone_search_min, spec.zone_search_max)
		else:
			dur = randf_range(spec.zone_search_min, spec.zone_search_max)
		if fixed_contents == null and custom_stock_rng == null and randf() > float(spec.get("zone_empty_chance", 0.2)):
			var roll_cnt := 1 if randf() < 0.62 else mini(int(spec.get("max_items_per_zone", 2)), 2)
			for _k in roll_cnt:
				var entry := _roll_loot_entry(spec.loot_table)
				if not entry.is_empty():
					var cnt := randi_range(int(entry.min_count), int(entry.max_count))
					# Spawn every item as an individual loose physical object (NO stacking, matching BackpackUI!)
					for _u in cnt:
						var offset := Vector2(randf_range(-24.0, 24.0), randf_range(-18.0, 20.0))
						z_items.append({
							"id": String(entry.id),
							"count": 1,
							"pos": offset,
							"vel": Vector2.ZERO,
							"rot": randf_range(-0.28, 0.28),
							"vrot": 0.0,
							"lift": 0.0,
							"z_order": next_z,
						})
						next_z += 1
						total_items += 1
		zones.append({
			"index": zi,
			"label": String(zd.label),
			"norm_rect": zd.norm_rect,
			"state": "covered",  # "covered" | "searching" | "revealed"
			"search_t": 0.0,
			"search_dur": dur,
			"reveal_anim": 0.0,
			"shake": 0.0,
			"items": z_items,
		})

	# Guarantee minimum loot so a fresh fridge is never completely empty
	var min_total := 0 if fixed_contents != null or custom_stock_rng else int(spec.get("min_total_items", 2))
	while total_items < min_total and zones.size() > 0:
		var pick_zi := randi() % zones.size()
		var entry := _roll_loot_entry(spec.loot_table)
		if entry.is_empty():
			break
		var cnt := randi_range(int(entry.min_count), int(entry.max_count))
		for _u in cnt:
			zones[pick_zi].items.append({
				"id": String(entry.id),
				"count": 1,
				"pos": Vector2(randf_range(-22.0, 22.0), randf_range(-16.0, 18.0)),
				"vel": Vector2.ZERO,
				"rot": randf_range(-0.28, 0.28),
				"vrot": 0.0,
				"lift": 0.0,
				"z_order": next_z,
			})
			next_z += 1
			total_items += 1

	return {
		"id": id,
		"type": ctype,
		"name": String(spec.name),
		"pos": pos,
		"half_ext": half_ext,
		"tex_closed": tex_closed,
		"tex_opened": tex_opened,
		"ui_tex": ui_tex,
		"world_slices": int(spec.world_slices),
		"ui_slices": int(spec.ui_slices),
		"ui_back_end": int(spec.ui_back_end),
		"ui_front_start": int(spec.ui_front_start),
		"ui_w": float(spec.get("ui_w", 304.0)),
		"ui_h": float(spec.get("ui_h", 368.0)),
		"use_bag_scale": bool(spec.get("use_bag_scale", false)),
		"click_to_open": bool(spec.get("click_to_open", false)),
		"cover_style": String(spec.get("cover_style", "frosted_glass")),
		"world_search_time": float(spec.world_search_time),
		"searched_world": false,
		"zones": zones,
		"next_z": next_z,
	}


static func _roll_loot_entry(loot_table: Array) -> Dictionary:
	var total_w := 0
	for e in loot_table:
		total_w += int(e.weight)
	if total_w <= 0:
		return {}
	var r := randi() % total_w
	var acc := 0
	for e in loot_table:
		acc += int(e.weight)
		if r < acc:
			return e
	return loot_table[0]


static func ensure_active_zone_searching(container: Dictionary) -> int:
	# Containers with `click_to_open` (e.g. RV upper/lower fridge doors) let the player click each compartment independently!
	if bool(container.get("click_to_open", false)):
		return -1
	# Ensures sequential top-to-bottom, left-to-right zone searching.
	# Returns index of currently searching zone, or -1 if all zones are revealed.
	var zones: Array = container.get("zones", [])
	for i in zones.size():
		if String(zones[i].state) == "searching":
			return i
	for i in zones.size():
		if String(zones[i].state) == "covered":
			zones[i].state = "searching"
			zones[i].search_t = 0.0
			return i
	return -1
