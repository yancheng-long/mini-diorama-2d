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
const TEX_SHOP := preload("res://assets/sprites/shop_corner.png")
const TEX_DOOR := preload("res://assets/sprites/shop_door.png")
const TEX_BLDG_TALL := preload("res://assets/sprites/building_tall.png")
const TEX_BLDG_MID := preload("res://assets/sprites/building_mid.png")
const TEX_BLDG_WARM := preload("res://assets/sprites/building_warm.png")
const TEX_TREE := preload("res://assets/sprites/tree.png")
const TEX_LAMP := preload("res://assets/sprites/lamp.png")
const TEX_BOTTLE := preload("res://assets/sprites/water_bottle.png")

const WORLD_LIMIT := 440.0
const SPEEDS := [28.0, 48.0, 74.0, 102.0, 130.0]
const DOOR_POS := Vector2(114.0, -104.0)

# [hour, ambient_hex, bg_hex, night_mix]
const LIGHTING := [
	[0.0, "425068", "181e28", 1.0],
	[5.5, "7a7478", "2a2830", 0.65],
	[7.5, "c8bca8", "3e3b38", 0.08],
	[12.5, "dcd8ce", "484846", 0.0],
	[16.5, "d4b492", "3c332c", 0.12],
	[18.5, "967668", "2b2424", 0.58],
	[20.5, "485670", "1a202c", 0.96],
	[24.0, "425068", "181e28", 1.0],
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

	# Corner convenience store (NE quadrant)
	_add_building(TEX_SHOP, 34, Vector2(114, -124), Vector2(40, 24))

	# Weathered city blocks
	_add_building(TEX_BLDG_TALL, 44, Vector2(-126, -126), Vector2(40, 32))
	_add_building(TEX_BLDG_WARM, 40, Vector2(-190, -124), Vector2(38, 30))
	_add_building(TEX_BLDG_MID, 36, Vector2(-124, -192), Vector2(36, 28))
	_add_building(TEX_BLDG_TALL, 44, Vector2(-264, -126), Vector2(40, 32))

	_add_building(TEX_BLDG_MID, 36, Vector2(182, -124), Vector2(36, 28))
	_add_building(TEX_BLDG_TALL, 44, Vector2(126, -196), Vector2(40, 32))
	_add_building(TEX_BLDG_WARM, 40, Vector2(248, -126), Vector2(38, 30))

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

	# Corner streetlights + shop entrance light
	var lamp_pts: Array[Vector2] = [
		Vector2(76, 76), Vector2(-76, 76), Vector2(76, -76), Vector2(-76, -76),
		Vector2(114, -98),
	]
	for i in lamp_pts.size():
		lamps.append(lamp_pts[i])
		if i < 4:
			static_props.append(_make_item(TEX_LAMP, 28, 1, 0, lamp_pts[i], atan2(-lamp_pts[i].y, -lamp_pts[i].x), 2))

	# 3 Collectible mineral water bottles
	var bottle_pts: Array[Vector2] = [Vector2(94, -92), Vector2(132, -92), Vector2(-98, 102)]
	for i in bottle_pts.size():
		bottles.append({"id": i, "pos": bottle_pts[i], "collected": false})


func collides(pos: Vector2, radius: float) -> bool:
	if absf(pos.x) > WORLD_LIMIT or absf(pos.y) > WORLD_LIMIT:
		return true
	for r in colliders:
		if r.grow(radius).has_point(pos):
			return true
	if not door_open:
		if Rect2(DOOR_POS - Vector2(6, 3), Vector2(12, 6)).grow(radius).has_point(pos):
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
	return {
		"ambient": Color(a[1]).lerp(Color(b[1]), t),
		"bg": Color(a[2]).lerp(Color(b[2]), t),
		"night_mix": lerpf(float(a[3]), float(b[3]), t),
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
