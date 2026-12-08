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
const TEX_SHOP_WALL_LEFT := preload("res://assets/sprites/shop_wall_left.png")
const TEX_SHOP_WALL_RIGHT := preload("res://assets/sprites/shop_wall_right.png")
const TEX_SHOP_ROOF := preload("res://assets/sprites/shop_2020_roof.png")
const TEX_DOOR := preload("res://assets/sprites/shop_2020_door.png")
const TEX_SHELF := preload("res://assets/sprites/prop_shelf.png")
const TEX_FRIDGE := preload("res://assets/sprites/prop_fridge.png")
const TEX_COUNTER := preload("res://assets/sprites/prop_counter.png")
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

# [hour, ambient_hex, sun_hex, bg_hex, night_mix]
const LIGHTING := [
	[0.0,  "1e2636", "0c101a", "12161e", 1.0],
	[5.5,  "36323a", "88563a", "201e24", 0.68],
	[7.5,  "4a4846", "c8a47c", "32302e", 0.10],
	[12.5, "54585c", "dcd6c8", "3e4042", 0.0],
	[16.5, "483f3a", "d8945c", "302824", 0.14],
	[18.5, "342e34", "924e38", "221c1e", 0.62],
	[20.5, "202838", "101624", "141822", 0.96],
	[24.0, "1e2636", "0c101a", "12161e", 1.0],
]

var static_props: Array[Dictionary] = []
var colliders: Array[Rect2] = []
var lamps: Array[Vector2] = []
var bottles: Array[Dictionary] = []
var door_open: bool = false


func build_district() -> void:
	static_props.clear()
	colliders.clear()
	lamps.clear()
	bottles.clear()
	door_open = false

	# --- Enterable 2020s Chinese Corner Convenience Store (NE quadrant, realistic 96x72 footprint) ---
	# Subdivide the 4 long walls into ~18-px tiles so 360-degree depth sorting around corners is 100% accurate!
	for seg in 5:
		var sx := float(seg) * 18.0
		var off_x := -36.0 + sx
		var b_item := _make_item(TEX_SHOP_WALL_BACK, 32, 1, 0, SHOP_POS + Vector2(off_x, -31), 0.0, 2)
		b_item["sub_rect"] = Rect2(sx, 0, 18, 4)
		static_props.append(b_item)
		var f_item := _make_item(TEX_SHOP_WALL_FRONT, 32, 1, 0, SHOP_POS + Vector2(off_x, 31), 0.0, 2)
		f_item["sub_rect"] = Rect2(sx, 0, 18, 4)
		static_props.append(f_item)

	var side_cuts := [[0.0, 19.0], [19.0, 20.0], [39.0, 19.0]]
	for cut in side_cuts:
		var sy: float = cut[0]
		var sh_c: float = cut[1]
		var off_y := -29.0 + sy + sh_c * 0.5
		var l_item := _make_item(TEX_SHOP_WALL_LEFT, 32, 1, 0, SHOP_POS + Vector2(-43, off_y), 0.0, 2)
		l_item["sub_rect"] = Rect2(0, sy, 4, sh_c)
		static_props.append(l_item)
		var r_item := _make_item(TEX_SHOP_WALL_RIGHT, 32, 1, 0, SHOP_POS + Vector2(43, off_y), 0.0, 2)
		r_item["sub_rect"] = Rect2(0, sy, 4, sh_c)
		static_props.append(r_item)

	# Hollow wall colliders (tightened slightly so characters/zombies never poke through wall edges!)
	colliders.append(Rect2(84, -169, 96, 8))   # Back wall
	colliders.append(Rect2(84, -167, 8, 66))   # Left wall
	colliders.append(Rect2(172, -167, 8, 66))  # Right wall
	colliders.append(Rect2(84, -107, 38, 8))   # Front-left glass wall
	colliders.append(Rect2(142, -107, 38, 8))  # Front-right glass wall

	# Realistic interior furniture (refrigerators, shelves, checkout counter)
	_add_prop_box(TEX_FRIDGE, 27, Vector2(114, -158), Vector2(26, 8))
	_add_prop_box(TEX_FRIDGE, 27, Vector2(150, -158), Vector2(26, 8))
	_add_prop_box(TEX_SHELF, 22, Vector2(152, -134), Vector2(26, 6))
	_add_prop_box(TEX_SHELF, 22, Vector2(152, -118), Vector2(26, 6))
	_add_prop_box(TEX_COUNTER, 15, Vector2(106, -124), Vector2(22, 8))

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
