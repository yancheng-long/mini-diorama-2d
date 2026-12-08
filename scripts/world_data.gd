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
const TEX_CARS := [
	preload("res://assets/sprites/car_0.png"),
	preload("res://assets/sprites/car_1.png"),
	preload("res://assets/sprites/car_2.png"),
	preload("res://assets/sprites/car_3.png"),
	preload("res://assets/sprites/car_4.png"),
	preload("res://assets/sprites/car_5.png"),
]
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
const TEX_RV_EXTERIOR := preload("res://assets/sprites/prop_rv_exterior.png")
const TEX_RV_FLOOR := preload("res://assets/sprites/rv_interior_floor.png")
const TEX_RV_BED := preload("res://assets/sprites/rv_prop_bed.png")
const TEX_RV_BENCH := preload("res://assets/sprites/rv_prop_bench.png")
const TEX_RV_CRATES := preload("res://assets/sprites/rv_prop_crates.png")
const TEX_RV_KITCHEN := preload("res://assets/sprites/rv_prop_kitchen.png")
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
const TEX_COUNTER := preload("res://assets/sprites/prop_counter.png")
const TEX_REVOLVER := preload("res://assets/sprites/prop_revolver.png")
const TEX_GIB_ARM := preload("res://assets/sprites/prop_gib_arm.png")
const TEX_GIB_LEG := preload("res://assets/sprites/prop_gib_leg.png")
const TEX_BLDG_TALL := preload("res://assets/sprites/building_tall.png")
const TEX_BLDG_MID := preload("res://assets/sprites/building_mid.png")
const TEX_BLDG_WARM := preload("res://assets/sprites/building_warm.png")
const TEX_TREE := preload("res://assets/sprites/tree.png")
const TEX_LAMP := preload("res://assets/sprites/lamp.png")
const TEX_BOTTLE := preload("res://assets/sprites/water_bottle.png")

const WORLD_LIMIT := 440.0
const SPEEDS := [28.0, 48.0, 74.0, 102.0, 130.0]
const SHOP_POS := Vector2(132.0, -134.0)
const SHOP_INTERIOR_RECT := Rect2(86.0, -168.0, 92.0, 72.0)
const DOOR_POS := Vector2(132.0, -103.0)

# [hour, cool_ambient_hex, warm_sun_hex, bg_hex, night_mix]
# Rich warm/cool split-toned realistic lighting across 24 hours!
const LIGHTING := [
	[0.0,  "162238", "0a1020", "0e1422", 1.0],
	[5.5,  "2a344c", "a8603c", "1a1e2a", 0.65],
	[7.5,  "3c4a60", "e4aa72", "2c323c", 0.08],
	[12.5, "445264", "ebe4d4", "383e46", 0.0],
	[16.5, "32425c", "f29a52", "262c38", 0.14],
	[18.5, "24304a", "c25a38", "1a202e", 0.62],
	[20.5, "18243c", "0e1628", "101624", 0.96],
	[24.0, "162238", "0a1020", "0e1422", 1.0],
]

var static_props: Array[Dictionary] = []
var colliders: Array[Rect2] = []
var lamps: Array[Vector2] = []
var bottles: Array[Dictionary] = []
var ammo_pickups: Array[Dictionary] = []
var battery_pickups: Array[Dictionary] = []
var glass_panels: Array[Dictionary] = []
var searchable_containers: Array[Dictionary] = []
var revolver_pickup: Dictionary = {}
var flashlight_pickup: Dictionary = {}
var door_open: bool = false
var door_broken: bool = false


func build_district() -> void:
	static_props.clear()
	colliders.clear()
	lamps.clear()
	bottles.clear()
	glass_panels.clear()
	door_open = false
	door_broken = false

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
	searchable_containers.clear()
	_add_searchable_container("fridge_left", "fridge", Vector2(114, -158), Vector2(26, 8), TEX_FRIDGE, TEX_FRIDGE_OPENED, TEX_UI_FRIDGE_HD)
	_add_searchable_container("fridge_right", "fridge", Vector2(150, -158), Vector2(26, 8), TEX_FRIDGE, TEX_FRIDGE_OPENED, TEX_UI_FRIDGE_HD)
	_add_prop_box(TEX_SHELF, 22, Vector2(152, -134), Vector2(26, 6))
	_add_prop_box(TEX_SHELF, 22, Vector2(152, -118), Vector2(26, 6))
	_add_prop_box(TEX_COUNTER, 15, Vector2(106, -124), Vector2(22, 8))

	# Revolver, Flashlight, Batteries & .38 ammo boxes inside the convenience store!
	revolver_pickup = {"pos": Vector2(107, -124), "z_offset": 10.5, "collected": false}
	flashlight_pickup = {"pos": Vector2(114, -124), "z_offset": 10.5, "collected": false}
	ammo_pickups = [
		{"pos": Vector2(100, -124), "z_offset": 10.5, "count": 6, "collected": false},
		{"pos": Vector2(138, -142), "z_offset": 0.0,  "count": 6, "collected": false},
	]
	battery_pickups = [
		{"pos": Vector2(130, -132), "z_offset": 0.0, "collected": false},
		{"pos": Vector2(146, -126), "z_offset": 0.0, "collected": false},
	]

	# Surrounding weathered city blocks (spaced cleanly around the larger 96x72 convenience store)
	_add_building(TEX_BLDG_TALL, 44, Vector2(-126, -126), Vector2(40, 32))
	_add_building(TEX_BLDG_WARM, 40, Vector2(-190, -124), Vector2(38, 30))
	_add_building(TEX_BLDG_MID, 36, Vector2(-124, -192), Vector2(36, 28))
	_add_building(TEX_BLDG_TALL, 44, Vector2(-264, -126), Vector2(40, 32))

	_add_building(TEX_BLDG_MID, 36, Vector2(222, -124), Vector2(36, 28))
	_add_building(TEX_BLDG_TALL, 44, Vector2(132, -214), Vector2(40, 32))
	_add_building(TEX_BLDG_WARM, 40, Vector2(282, -126), Vector2(38, 30))

	_add_building(TEX_BLDG_WARM, 40, Vector2(126, 126), Vector2(38, 30))
	_add_building(TEX_BLDG_TALL, 44, Vector2(194, 126), Vector2(40, 32))
	_add_building(TEX_BLDG_MID, 36, Vector2(126, 194), Vector2(36, 28))
	_add_building(TEX_BLDG_WARM, 40, Vector2(262, 126), Vector2(38, 30))

	_add_building(TEX_BLDG_TALL, 44, Vector2(-126, 268), Vector2(40, 32))
	_add_building(TEX_BLDG_MID, 36, Vector2(-280, 126), Vector2(36, 28))

	# Overgrown autumn trees
	var tree_pts: Array[Vector2] = [
		Vector2(-118, 118), Vector2(-186, 124), Vector2(-124, 192),
		Vector2(-228, 212), Vector2(-168, 240), Vector2(-248, 152),
		Vector2(96, 98), Vector2(-96, -96), Vector2(218, 96), Vector2(-226, -96),
	]
	for i in tree_pts.size():
		static_props.append(_make_item(TEX_TREE, 22, 1, 0, tree_pts[i], float(i) * 0.9, 8))
		colliders.append(Rect2(tree_pts[i] - Vector2(4, 4), Vector2(8, 8)))

	# 4 Corner streetlights
	var lamp_pts: Array[Vector2] = [
		Vector2(76, 76), Vector2(-76, 76), Vector2(76, -76), Vector2(-76, -76),
	]
	for i in lamp_pts.size():
		lamps.append(lamp_pts[i])
		static_props.append(_make_item(TEX_LAMP, 28, 1, 0, lamp_pts[i], atan2(-lamp_pts[i].y, -lamp_pts[i].x), 2))

	# 3 Collectible mineral water bottles inside the convenience store!
	# (1 on the checkout counter, 1 in front of the cold drink fridge, 1 by the grocery aisle)
	bottles.append({"id": 0, "pos": Vector2(102, -124), "z_offset": 10.5, "collected": false})
	bottles.append({"id": 1, "pos": Vector2(128, -148), "z_offset": 0.0, "collected": false})
	bottles.append({"id": 2, "pos": Vector2(134, -126), "z_offset": 0.0, "collected": false})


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


func collides(pos: Vector2, radius: float) -> bool:
	if absf(pos.x) > WORLD_LIMIT or absf(pos.y) > WORLD_LIMIT:
		return true
	for r in colliders:
		if r.grow(radius).has_point(pos):
			return true
	if not door_open:
		if Rect2(DOOR_POS - Vector2(10, 3), Vector2(20, 6)).grow(radius).has_point(pos):
			return true
	return false


func sample_lighting(hour: float) -> Dictionary:
	var seg := 0
	for i in LIGHTING.size() - 1:
		if hour >= float(LIGHTING[i][0]) and hour <= float(LIGHTING[i + 1][0]):
			seg = i
			break
	var a: Array = LIGHTING[seg]
	var b: Array = LIGHTING[seg + 1]
	var t := clampf((hour - float(a[0])) / maxf(0.01, float(b[0]) - float(a[0])), 0.0, 1.0)
	# True 3D sun arc: rises East (+X) at 6:00, high South (+Y,+Z) at 12:00, sets West (-X) at 18:00
	var day_angle := ((hour - 6.0) / 12.0) * PI
	var sun_elev := clampf(sin(day_angle), 0.18, 0.92)
	var sun_vec := Vector3(cos(day_angle) * 0.85, 0.42, sun_elev).normalized()
	return {
		"ambient": Color(a[1]).lerp(Color(b[1]), t),
		"sun": Color(a[2]).lerp(Color(b[2]), t),
		"bg": Color(a[3]).lerp(Color(b[3]), t),
		"night_mix": lerpf(float(a[4]), float(b[4]), t),
		"sun_dir": sun_vec,
	}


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
	colliders.append(Rect2(pos - col_size * 0.5, col_size))
