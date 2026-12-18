class_name ApartmentBuildingSystem
extends RefCounted

# Native 1:1 residential slab. Constants name the original five-storey lot for legacy callers.
# (中式80年代老小区五层板楼 · 原生1:1高精度像素，错落板楼立面 + 半层分段楼道)
# - Total footprint: 320 x 164 world units (West Wing 136x164 + Central Stairwell 48x164 + East Wing 136x164)
# - Story height: 32 slices * 1.05 * 0.85 = 28.56 Z-units (~2.65m ceiling vs 20.4 Z player = 1.75m!)
# - Half-story stairwell splitting (ground / lower-half / upper-half) guarantees the player is 100% visible
#   on EVERY step from Ground -> 1F -> 1.5F -> 2F -> ... -> 5F with ZERO overhead flight blocking!

const LEGACY_ID := "old_court"
const APT_POS := Vector2(-248.0, -172.0)
const APT_SP_MUL := 1.05
const HALF_SLICES := 16
const STAIR_TEX_SLICES := 24  # HALF_SLICES + 8 headroom slices for unclipped upper handrails!
const GROUND_STAIR_SLICES := 28  # +12 headroom slices so ground entrance doorway & rain awning sit cleanly ABOVE 24-slice player!
const STORY_SLICES := 32
const ROOF_SLICES := 24
const ROOF_DOOR_SLICES := 18
const NUM_FLOORS := 5
const MAX_STAIR_STAGE := NUM_FLOORS * 2
const STAIR_Y_NORTH := -14.0
const STAIR_Y_SOUTH := 34.0
const DOOR_Y_MIN := -34.0
const DOOR_Y_MAX := -18.0
const DOOR_ENTER_X := 25.0   # Hysteresis band [21..25] eliminates doorway seam bouncing & flicker!
const DOOR_EXIT_X := 21.0

const WING_W := 136.0
const WING_H := 164.0
const STAIR_W := 48.0
const WING_OFFSET_X := 92.0  # STAIR_W/2 (24) + WING_W/2 (68) = 92.0 exact 1:1 pixel seam!
const BUILDING_RECT := Rect2(APT_POS - Vector2(320, 164) * .5, Vector2(320, 164))
const ROOF_DOOR_POS := APT_POS + Vector2(-23, 43.5)

const UNIT_NAMES := {
	101: "101室 · 退休老干部红木屋",
	102: "102室 · 90年代新婚小屋",
	201: "201室 · 原木北欧出租屋",
	202: "202室 · 拾荒者安全屋",
	301: "301室 · 书香教师之家",
	302: "302室 · 现代轻奢精装房",
	401: "401室 · 潮湿空置老房",
	402: "402室 · 裁缝阿姨工作室",
	501: "501室 · 顶楼音乐人阁楼",
	502: "502室 · 神秘收藏家密室",
}

var building_id := LEGACY_ID
var building_name := "老小区单元楼"
var pitch := APT_SP_MUL
var origin := APT_POS
var bounds := BUILDING_RECT
var render_bounds := BUILDING_RECT
var floor_count := NUM_FLOORS
var top_stage := MAX_STAIR_STAGE
var north_roof_landing := false
var flight_sign := 1  # Multiply local X by this to normalize mirrored flights.
var flight_north := STAIR_Y_NORTH
var flight_south := STAIR_Y_SOUTH
var roof_door := ROOF_DOOR_POS
var in_building := false
var on_roof := false
var current_floor := 0
var stair_stage := 0  # odd = apartment landing; even = turnaround, ground or roof
var active_unit_id := 0
var active_room := ""
var player_z := 0.0
var roof_alpha := 1.0
var floor_alpha: Array[float] = []
var stair_half_alpha: Array[float] = []
var room_cap_alpha: Dictionary = {
	"living": 1.0, "kitchen": 1.0, "master_bed": 1.0, "bath": 1.0, "second_bed": 1.0,
}

var units: Dictionary = {}
var _stair_colliders: Array[Rect2] = []
var _exterior_colliders: Array[Rect2] = []
var _unit_colliders_cache: Dictionary = {}
var _unit_wall_colliders_cache: Dictionary = {}
var _outside: Array[Dictionary] = []
var _cached_spacing := -1.0


func _reset_state() -> void:
	top_stage = floor_count * 2 + int(north_roof_landing)
	_outside.clear()
	_cached_spacing = -1.0
	units.clear()
	_unit_colliders_cache.clear()
	_unit_wall_colliders_cache.clear()
	in_building = false
	on_roof = false
	current_floor = 0
	stair_stage = 0
	active_unit_id = 0
	active_room = ""
	player_z = 0.0
	roof_alpha = 1.0
	floor_alpha.resize(floor_count)
	floor_alpha.fill(1.0)
	stair_half_alpha.resize(top_stage + 1)
	stair_half_alpha.fill(1.0)
	room_cap_alpha = {"living": 1.0, "kitchen": 1.0, "master_bed": 1.0, "bath": 1.0, "second_bed": 1.0}

func setup() -> void:
	_reset_state()
	# Exterior colliders (wide open south unit doorway x in [-20..+2], y > 56 -> zero snag!)
	_exterior_colliders = [
		Rect2(origin + Vector2(-160.0, -82.0), Vector2(320.0, 16.0)),   # North wall
		Rect2(origin + Vector2(-160.0, -82.0), Vector2(137.0, 164.0)),  # West wing exterior
		Rect2(origin + Vector2(23.0, -82.0), Vector2(137.0, 164.0)),    # East wing exterior
		Rect2(origin + Vector2(3.0, 56.0), Vector2(21.0, 24.0)),        # Right half of ground entrance wall
	]

	# Stairwell interior colliders (canonical stairwell center = origin; x in [-24..+24], y in [-82..+82])
	# Stairs run between y = -14 (image y=68) and y = +34 (image y=116)!
	_stair_colliders = [
		Rect2(origin + Vector2(-24.0, -68.0), Vector2(48.0, 6.0)),      # North stairwell wall (img y=16..18)
		Rect2(origin + Vector2(3.0, 56.0), Vector2(21.0, 10.0)),        # South-right stairwell wall (img y=138..140)
		Rect2(origin + Vector2(-1.5, -13.0), Vector2(3.0, 46.0)),       # Central green iron railing divider!
	]

	# Build all 10 unique apartments (101..502)
	for f in range(1, NUM_FLOORS + 1):
		for side in 2:
			var is_east := (side == 1)
			var uid := f * 100 + (2 if is_east else 1)
			# Door opening is at img y = 48..64 -> local y = 56 - 82 = -26.0!
			var door_x := origin.x + (23.0 if is_east else -23.0)
			var door_y := origin.y - 26.0
			var u := {
				"id": uid,
				"floor": f,
				"is_east": is_east,
				"name": String(UNIT_NAMES.get(uid, "%d室" % uid)),
				"locked": (uid in [102, 201, 302, 401, 502]),
				"door_open": false,
				"door_angle": 0.0,
				"door_pos": Vector2(door_x, door_y),
				"pos": Vector2(door_x, door_y),
				"half": Vector2(3.0, 8.0),
				"hp": 110.0,
				"max_hp": 110.0,
				"weight": 0.0,
				"broken": false,
				"hit_t": 0.0,
				"hit_dir": Vector2.ZERO,
				"crack_stage": 0,
				"room_doors": _build_room_doors(is_east),
				"dining_table": {
					"pos": _wing_local_to_world(is_east, 80.5, 35.5),
					"half": Vector2(8.5, 8.5),
					"unit_id": uid,
					"floor": f,
					"name": "桌子",
					"hp": 90.0,
					"max_hp": 90.0,
					"weight": 6.0,
					"broken": false,
					"hit_t": 0.0,
					"hit_dir": Vector2.ZERO,
					"crack_stage": 0,
				},
				"containers": _build_unit_containers(uid, f, is_east),
			}
			units[uid] = u
			var built := _build_unit_colliders(is_east, uid)
			_unit_colliders_cache[uid] = built.all
			_unit_wall_colliders_cache[uid] = built.walls


func _build_room_doors(is_east: bool) -> Array[Dictionary]:
	# Every interior room (次卧, 卫生间, 主卧, 厨房) gets its own interactive hinged wooden door!
	var specs := [
		{"name": "次卧门", "room": "second_bed", "lx": 61.5, "ly": 47.0},
		{"name": "卫生间门", "room": "bath", "lx": 61.5, "ly": 74.0},
		{"name": "主卧门", "room": "master_bed", "lx": 61.5, "ly": 101.0},
		{"name": "厨房门", "room": "kitchen", "lx": 92.5, "ly": 35.5},
	]
	var out: Array[Dictionary] = []
	for sp in specs:
		var dp := _wing_local_to_world(is_east, float(sp.lx), float(sp.ly))
		out.append({
			"name": String(sp.name),
			"room": String(sp.room),
			"is_east": is_east,
			"is_room_door": true,
			"door_open": false,
			"door_angle": 0.0,
			"door_pos": dp,
			"pos": dp,
			"half": Vector2(2.5, 7.0),
			"hp": 60.0,
			"max_hp": 60.0,
			"weight": 0.0,
			"broken": false,
			"hit_t": 0.0,
			"hit_dir": Vector2.ZERO,
			"crack_stage": 0,
		})
	return out


func _wing_local_to_world(is_east: bool, lx: float, ly: float) -> Vector2:
	# Exact 1:1 pixel-center mapping: pixel index (rx, ly) spans [rx, rx+1] -> center is at (rx + 0.5, ly + 0.5)!
	var rx := (WING_W - 1.0 - lx) if is_east else lx
	var cx := WING_OFFSET_X if is_east else -WING_OFFSET_X
	return origin + Vector2(cx - WING_W * 0.5 + rx + 0.5, -WING_H * 0.5 + ly + 0.5)


func _world_to_wing_local(is_east: bool, wp: Vector2) -> Vector2:
	var cx := WING_OFFSET_X if is_east else -WING_OFFSET_X
	var rx := wp.x - (origin.x + cx - WING_W * 0.5)
	var lx := (WING_W - 1.0 - rx) if is_east else rx
	var ly := wp.y - (origin.y - WING_H * 0.5)
	return Vector2(lx, ly)


func _room_at_world(is_east: bool, wp: Vector2) -> String:
	var p := _world_to_wing_local(is_east, wp)
	if p.x >= 91.5 and p.y <= 46.5:
		return "kitchen"
	if p.x <= 61.5:
		if p.y <= 58.0:
			return "second_bed"
		elif p.y <= 89.0:
			return "bath"
		else:
			return "master_bed"
	return "living"


func _build_unit_colliders(is_east: bool, uid: int) -> Dictionary:
	var walls: Array[Rect2] = []
	var all: Array[Rect2] = []
	var add_wall := func(x0: float, y0: float, x1: float, y1: float) -> void:
		var p0 := _wing_local_to_world(is_east, x0, y0)
		var p1 := _wing_local_to_world(is_east, x1, y1)
		var mn := Vector2(minf(p0.x, p1.x), minf(p0.y, p1.y))
		var mx := Vector2(maxf(p0.x, p1.x), maxf(p0.y, p1.y))
		var r := Rect2(mn, mx - mn)
		walls.append(r)
		all.append(r)
	var add_furn := func(x0: float, y0: float, x1: float, y1: float) -> void:
		var p0 := _wing_local_to_world(is_east, x0, y0)
		var p1 := _wing_local_to_world(is_east, x1, y1)
		var mn := Vector2(minf(p0.x, p1.x), minf(p0.y, p1.y))
		var mx := Vector2(maxf(p0.x, p1.x), maxf(p0.y, p1.y))
		all.append(Rect2(mn, mx - mn))

	# Outer staggered walls (1:1 with gen_apartment_80s.py!)
	add_wall.call(92, 2, 136, 5)      # Protruding kitchen north wall
	add_wall.call(91, 2, 95, 18)      # Protruding kitchen west wall
	add_wall.call(4, 16, 94, 19)      # Main north wall
	add_wall.call(4, 16, 7, 140)      # Outer side wall
	# Inner stairwell wall with entry doorway gap (y = 46..66)
	add_wall.call(133, 2, 136, 46)
	add_wall.call(133, 66, 136, 140)
	# South main wall segments around balcony sliding doors (gaps x=16..48 & x=80..122)
	add_wall.call(4, 138, 16, 141)
	add_wall.call(48, 138, 80, 141)
	add_wall.call(122, 138, 136, 141)
	# Two projecting south enclosed balconies (Master [8..58] & Living [72..131], y=140..158)
	add_wall.call(8, 156, 58, 159)
	add_wall.call(8, 140, 10, 159)
	add_wall.call(56, 140, 59, 159)
	add_wall.call(72, 156, 131, 159)
	add_wall.call(72, 140, 74, 159)
	add_wall.call(129, 140, 132, 159)
	# Interior bedroom/bath vertical wall (x=60..62, doorways y=39..55, y=67..81, y=93..109)
	add_wall.call(60, 18, 63, 39)
	add_wall.call(60, 55, 63, 67)
	add_wall.call(60, 81, 63, 93)
	add_wall.call(60, 109, 63, 139)
	# Horizontal room dividers (North Bed / Bath / Master Bed)
	add_wall.call(7, 57, 60, 60)
	add_wall.call(7, 88, 60, 91)
	# Kitchen partition (x=91..93, sliding door gap y=28..43; y=45..47)
	add_wall.call(91, 16, 94, 28)
	add_wall.call(91, 45, 133, 48)

	# Complete solid furniture colliders (zero clipping onto tables, desks, sofas, beds, counters, appliances!)
	# Master bedroom
	add_furn.call(8, 108, 38, 131)    # Master bed
	add_furn.call(10, 91, 48, 99)     # Master wardrobe
	add_furn.call(49, 114, 58, 132)   # Dressing desk
	# Bathroom
	add_furn.call(10, 62, 19, 72)     # Toilet
	add_furn.call(28, 60, 46, 69)     # Vanity sink
	# Second bedroom / study (theme-aware!)
	if uid in [301, 501, 502]:
		add_furn.call(10, 19, 48, 26) # Bookshelf / curio cabinet
		add_furn.call(14, 36, 42, 49) # Study desk
	elif uid == 202:
		add_furn.call(10, 20, 34, 30) # Workbench
		add_furn.call(38, 20, 52, 32) # Supply crates
		add_furn.call(10, 40, 36, 52) # Camp cot
	else:
		add_furn.call(8, 20, 36, 42)  # Second bed
		add_furn.call(43, 20, 57, 34) # Study desk
	# Kitchen
	add_furn.call(95, 5, 132, 14)     # North kitchen counter
	add_furn.call(122, 5, 132, 28)    # East kitchen counter
	add_furn.call(118, 31, 131, 43)   # Kitchen fridge
	# Living & Dining room (dining table is now a dynamic draggable prop -> dynamic collider!)
	add_furn.call(113, 83, 130, 125)  # L-sofa backrest & seats
	add_furn.call(103, 113, 124, 125) # L-sofa chaise
	add_furn.call(89, 95, 101, 113)   # Coffee table
	add_furn.call(64, 112, 73, 132)   # TV console (cleanly south of Master Bed doorway y=93..109!)
	add_furn.call(118, 69, 131, 80)   # Entry sideboard / safe (clear of entry door y=46..66!)
	add_furn.call(118, 143, 129, 154) # Balcony washing machine
	return {"walls": walls, "all": all}


func _build_unit_containers(uid: int, floor_num: int, is_east: bool) -> Array[Dictionary]:
	var specs := [
		{
			"key": "fridge", "room": "kitchen", "name": "%d室厨房冰箱" % uid, "ctype": "rv_fridge",
			"lx": 124.5, "ly": 37.0, "half": Vector2(8.0, 7.5),
			"hover_tex": WorldData.TEX_APT_HOVER_FRIDGE, "hover_slices": 23,
			"ui": WorldData.TEX_UI_RV_FRIDGE_HD,
		},
		{
			"key": "wardrobe", "room": "master_bed", "name": "%d室主卧衣柜" % uid, "ctype": "rv_cabinet",
			"lx": 29.0, "ly": 95.0, "half": Vector2(20.0, 6.0),
			"hover_tex": WorldData.TEX_APT_HOVER_WARDROBE, "hover_slices": 23,
			"ui": WorldData.TEX_UI_RV_CABINET_HD,
		},
		{
			"key": "cabinet", "room": "living", "name": "%d室客厅储物柜" % uid if uid != 502 else "502室收藏保险柜", "ctype": "rv_cabinet",
			"lx": 124.5, "ly": 74.5, "half": Vector2(7.0, 6.0),
			"hover_tex": WorldData.TEX_APT_HOVER_CABINET, "hover_slices": 13,
			"ui": WorldData.TEX_UI_RV_CABINET_HD,
		},
	]
	var out: Array[Dictionary] = []
	for sp in specs:
		var wp := _wing_local_to_world(is_east, float(sp.lx), float(sp.ly))
		var c := SearchableContainer.create_instance(
			"apt_%d_%s" % [uid, String(sp.key)],
			String(sp.ctype), wp, Vector2(sp.half),
			sp.hover_tex, sp.hover_tex, sp.ui
		)
		c.name = String(sp.name)
		c["short_name"] = {"fridge": "冰箱", "wardrobe": "衣柜", "cabinet": "保险柜" if uid == 502 else "储物柜"}[sp.key]
		c["unit_id"] = uid
		c["floor"] = floor_num
		c["room"] = String(sp.room)
		c["hover_tex"] = sp.hover_tex
		c["hover_slices"] = int(sp.hover_slices)
		c["world_slices"] = int(sp.hover_slices)
		_stock_unit_container_loot(c, uid, String(sp.key))
		out.append(c)
	return out


func _stock_unit_container_loot(c: Dictionary, uid: int, key: String) -> void:
	if c.zones.is_empty():
		return
	var z0: Dictionary = c.zones[0]
	z0.items.clear()
	var pool: Array[String] = []
	if key == "fridge":
		pool = ["water", "water", "battery"]
		if uid in [101, 302, 502]:
			pool.append("moutai")
	elif key == "wardrobe":
		pool = ["battery", "sponge", "scrap"]
		if uid in [202, 501]:
			pool.append("flashlight")
		if uid in [101, 402, 502]:
			pool.append("pcb")
	else:
		pool = ["scrap", "battery", "ammo_box"]
		if uid == 202:
			pool = ["ammo_box", "revolver", "scrap"]
		elif uid == 502:
			pool = ["gold_bar", "moutai", "pcb"]
		elif uid == 101:
			pool = ["moutai", "battery", "pcb"]
		elif uid == 302:
			pool = ["gold_bar", "water", "sponge"]

	var nz := 1
	for i in mini(3, pool.size()):
		var iid := pool[i]
		var it := {
			"id": iid, "count": 1,
			"pos": Vector2(-36.0 + float(i) * 34.0 + randf_range(-6.0, 6.0), randf_range(-14.0, 14.0)),
			"vel": Vector2.ZERO, "rot": randf_range(-0.35, 0.35), "vrot": 0.0,
			"lift": 0.0, "sx": 1.0, "sy": 1.0, "vsx": 0.0, "vsy": 0.0, "z_order": nz,
		}
		if iid == "moutai":
			it["is_fake"] = randf() < 0.40
		z0.items.append(it)
		nz += 1


func slice_step(layer_spacing: float = 0.85) -> float:
	return layer_spacing * pitch


func flight_fraction(local_y: float) -> float:
	return clampf((flight_south - local_y) / (flight_south - flight_north), 0.0, 1.0)


func _has_valid_flight(stage: int, is_left: bool) -> bool:
	# Single Source of Truth for stairwell flight connectivity across ALL floors (Ground .. Top):
	#   - Left flight  (x < 0): connects even stage <-> even + 1 (only valid when odd, or even < top_stage)
	#   - Right flight (x >= 0): connects odd stage <-> odd + 1 (only valid when even > 0, or odd < top_stage)
	if is_left:
		return (stage % 2 == 1) or (stage < top_stage)
	return (stage % 2 == 0 and stage > 0) or (stage % 2 == 1 and stage < top_stage)


func floor_z_height(floor_num: int, layer_spacing: float = 0.85) -> float:
	if floor_num <= 0:
		return 0.0
	return float(HALF_SLICES + (floor_num - 1) * STORY_SLICES) * slice_step(layer_spacing)


func roof_deck_z(layer_spacing: float = 0.85) -> float:
	# Flat concrete roof deck sits at top floor + 2 slices (above parapet base)
	return float(HALF_SLICES + floor_count * STORY_SLICES + 2) * slice_step(layer_spacing)


func toggle_roof_access(player_pos: Vector2, layer_spacing: float = 0.85) -> Vector2:
	var y := roof_door.y - origin.y if north_roof_landing else 44.0
	if on_roof:
		on_roof = false
		in_building = true
		active_unit_id = 0
		active_room = ""
		current_floor = floor_count
		stair_stage = top_stage
		player_z = float(top_stage * HALF_SLICES) * slice_step(layer_spacing)
		return origin + Vector2(11.0 * signf(roof_door.x - origin.x), y)
	else:
		on_roof = true
		in_building = true
		active_unit_id = 0
		active_room = ""
		current_floor = floor_count
		stair_stage = top_stage
		player_z = roof_deck_z(layer_spacing)
		return origin + Vector2(34.0 * signf(roof_door.x - origin.x), y)


func uses_window_heights() -> bool:
	return false


func static_floor_limit(_spacing:float) -> float:
	return 0.


func footprint_parts() -> Array:
	return [bounds]


func is_point_in_building_footprint(p: Vector2) -> bool:
	return bounds.has_point(p)


func is_player_inside() -> bool:
	return in_building


func visitor_state() -> Dictionary:
	if not in_building:
		return {}
	return {"building": building_id, "stage": stair_stage, "unit": active_unit_id, "roof": on_roof}


func restore_visitor(pos: Vector2, view: Dictionary, spacing: float) -> Vector2:
	# Restart resets furniture and door locks. If either has reappeared under
	# the actor, return to this landing instead of spawning inside a solid.
	in_building = true
	stair_stage = clampi(view.stage, 0, top_stage)
	on_roof = view.roof and stair_stage == top_stage
	active_unit_id = view.unit if units.has(view.unit) else 0
	update(pos, 1.0, spacing)
	if collides(pos, 4.5) or (active_unit_id > 0 and units[active_unit_id].locked):
		active_unit_id = 0
		on_roof = false
		pos = origin + Vector2(-11, flight_north - 12 if stair_stage % 2 else flight_south + 9)
		update(pos, 1.0, spacing)
	return pos


func room_loot_visible(room: String) -> bool:
	return room.is_empty() or float(room_cap_alpha.get(room, 1.0)) < 0.85


func owns_drop(item: Dictionary) -> bool:
	return item.get("apt_building", LEGACY_ID) == building_id


func is_roof_drop(item: Dictionary) -> bool:
	# Old saves used floor 6 as the roof of the only five-storey building.
	return bool(item.get("apt_roof", not item.has("apt_building") and int(item.get("apt_floor", 0)) == 6))


func get_location_label() -> String:
	if not in_building:
		return ""
	if active_unit_id > 0 and units.has(active_unit_id):
		return String(units[active_unit_id].name)
	var title := building_name
	if on_roof:
		return title + " · 天台"
	if stair_stage == 0:
		return title + " · 1楼入户梯"
	if north_roof_landing and stair_stage == top_stage:
		return title + " · 天台出口"
	if stair_stage % 2 == 1:
		return title + " · %dF 楼道" % ((stair_stage + 1) / 2)
	return title + " · %d.5F 转角平台" % (stair_stage / 2)


func update(player_pos: Vector2, dt: float, layer_spacing: float = 0.85) -> void:
	# Local coordinates. Each stair core supplies its own flight endpoints.
	var local := player_pos - origin
	var z_step := slice_step(layer_spacing)
	var inside_stair_xy := (absf(local.x) <= 23.0 and local.y >= -65.0 and local.y <= 58.0)
	var inside_west_xy := local.x < -23.0 and bounds.has_point(player_pos)
	var inside_east_xy := local.x > 23.0 and bounds.has_point(player_pos)

	# 1. Determine building entry / exit
	if not in_building:
		if inside_stair_xy and local.y > 26.0 and local.x < 3.0:
			in_building = true
			stair_stage = 0
			current_floor = 1
			active_unit_id = 0
	else:
		if active_unit_id == 0 and stair_stage == 0 and local.y > 62.0:
			in_building = false
			current_floor = 0
			stair_stage = 0
			active_unit_id = 0

	# 2. Update stairwell traversal, rooftop deck & apartment transitions
	var target_z := 0.0
	if in_building:
		if on_roof:
			current_floor = floor_count
			active_unit_id = 0
			target_z = roof_deck_z(layer_spacing)
		elif active_unit_id > 0:
			var u: Dictionary = units[active_unit_id]
			var f := int(u.floor)
			current_floor = f
			target_z = floor_z_height(f, layer_spacing)
			if inside_stair_xy:
				active_unit_id = 0
				stair_stage = f * 2 - 1
		else:
			if stair_stage % 2 == 1 and stair_stage < top_stage:
				var f := (stair_stage + 1) / 2
				var w_uid := f * 100 + 1
				var e_uid := f * 100 + 2
				if inside_west_xy and units.has(w_uid) and (bool(units[w_uid].door_open) or bool(units[w_uid].broken)):
					active_unit_id = w_uid
					current_floor = f
				elif inside_east_xy and units.has(e_uid) and (bool(units[e_uid].door_open) or bool(units[e_uid].broken)):
					active_unit_id = e_uid
					current_floor = f

			if active_unit_id > 0:
				# Resolve the threshold on this tick. A zero-height target here
				# pulled the actor and camera toward the pavement for one frame.
				target_z = floor_z_height(current_floor, layer_spacing)
			else:
				# Single-Source-of-Truth symmetric staircase traversal (guarded by _has_valid_flight -> ZERO floor jumps!)
				var y_frac := flight_fraction(local.y)
				var on_left := local.x * flight_sign < 0.0
				var valid_flight := _has_valid_flight(stair_stage, on_left)
				if local.y <= flight_north:
					# Odd stages are north landings, including the optional roof exit.
					if stair_stage % 2 == 0 and valid_flight:
						if on_left:
							stair_stage = mini(top_stage, stair_stage + 1)  # Climbed UP Left flight
						else:
							stair_stage = maxi(1, stair_stage - 1)                    # Walked DOWN Right flight
					var f := clampi((stair_stage + 1) / 2, 1, floor_count)
					current_floor = f
					target_z = float(stair_stage * HALF_SLICES) * z_step
				elif local.y >= flight_south:
					# South Ground / Mid-Landing / top Rooftop Access Landing (even stages: 0, 2, 4, 6, 8, 10)
					if stair_stage % 2 == 1 and valid_flight:
						if not on_left:
							stair_stage = mini(top_stage, stair_stage + 1)      # Climbed UP Right flight
						else:
							stair_stage = maxi(0, stair_stage - 1)                    # Walked DOWN Left flight
					current_floor = clampi((stair_stage / 2) + 1, 1, floor_count) if stair_stage > 0 else 1
					target_z = float(stair_stage * HALF_SLICES) * z_step
				else:
					if not valid_flight:
						# Pressing against a blocked top/bottom railing -> lock strictly at current stage (ZERO floor jump!)
						target_z = float(stair_stage * HALF_SLICES) * z_step
						current_floor = clampi((stair_stage / 2) + 1, 1, floor_count) if stair_stage > 0 else 1
					elif on_left:
						var bot_s := stair_stage if (stair_stage % 2 == 0) else (stair_stage - 1)
						var z0 := float(bot_s * HALF_SLICES) * z_step
						var z1 := float((bot_s + 1) * HALF_SLICES) * z_step
						target_z = lerpf(z0, z1, y_frac)
						current_floor = clampi((bot_s / 2) + 1, 1, floor_count)
					else:
						var bot_s := stair_stage if (stair_stage % 2 == 1) else (stair_stage - 1)
						var z0 := float(bot_s * HALF_SLICES) * z_step
						var z1 := float((bot_s + 1) * HALF_SLICES) * z_step
						target_z = lerpf(z0, z1, 1.0 - y_frac)
						current_floor = clampi(((bot_s + 1) / 2) + (1 if y_frac < 0.45 else 0), 1, floor_count)

	# Carry the thickness of the outdoor slab through the final flight.
	# Both sides of the terrace doorway are the same elevation.
	if north_roof_landing and not on_roof:
		var last := float(top_stage * HALF_SLICES) * z_step
		target_z += (roof_deck_z(layer_spacing) - last) * smoothstep(last - HALF_SLICES * z_step, last, target_z)
	player_z = lerpf(player_z, target_z, 1.0 - exp(-dt * 18.0))

	_animate_doors(dt)
	# 4. Smooth per-floor & per-HALF-STORY stairwell cutaway alphas!
	# On the rooftop: show the full flat roof & all floors beneath!
	var goal_roof := 1.0 if (not in_building or on_roof) else 0.0
	roof_alpha = lerpf(roof_alpha, goal_roof, 1.0 - exp(-dt * 10.0))

	var vis_stair_stage := top_stage
	if in_building and not on_roof:
		if active_unit_id > 0:
			vis_stair_stage = current_floor * 2 - 1
		else:
			vis_stair_stage = mini(top_stage, stair_stage)
			var y_f := flight_fraction(local.y)
			if local.y > flight_north and local.y < flight_south:
				if local.x * flight_sign < 0.0 and stair_stage % 2 == 0 and y_f > 0.65:
					vis_stair_stage = mini(top_stage, stair_stage + 1)
				elif local.x * flight_sign > 0.0 and stair_stage % 2 == 1 and y_f < 0.35:
					vis_stair_stage = mini(top_stage, stair_stage + 1)

	for h in range(top_stage + 1):
		var gh := 1.0 if (not in_building or on_roof or h <= vis_stair_stage) else 0.0
		stair_half_alpha[h] = lerpf(stair_half_alpha[h], gh, 1.0 - exp(-dt * 12.0))

	for f in range(1, floor_count + 1):
		var goal_f := 1.0
		if in_building and not on_roof and f > current_floor:
			goal_f = 0.0
		floor_alpha[f - 1] = lerpf(floor_alpha[f - 1], goal_f, 1.0 - exp(-dt * 11.0))

	# 5. Per-room ceiling cap visibility inside an active apartment:
	# ONLY the room the player is currently standing in opens up; all other rooms stay covered on top!
	if active_unit_id > 0 and units.has(active_unit_id):
		var is_e := bool(units[active_unit_id].is_east)
		active_room = _room_at_world(is_e, player_pos)
	else:
		active_room = ""
	for rkey in room_cap_alpha.keys():
		var goal_cap := 0.0 if (active_unit_id > 0 and String(rkey) == active_room) else 1.0
		room_cap_alpha[rkey] = lerpf(float(room_cap_alpha[rkey]), goal_cap, 1.0 - exp(-dt * 13.0))


func units_on_floor(f:int) -> Array:
	return [f*100+1,f*100+2]


func _animate_doors(dt:float) -> void:
	# 3. Animate hinged apartment doors + active unit's 4 interior room doors + elastic impact springs!
	for uid in units.keys():
		var u: Dictionary = units[uid]
		var target_ang := float(u.get("swing",-1.65 if bool(u.is_east) else 1.65)) if bool(u.door_open) else 0.0
		u.door_angle = lerpf(float(u.door_angle), target_ang, 1.0 - exp(-dt * 12.0))
		if float(u.hit_t) > 0.0:
			u.hit_t = maxf(0.0, float(u.hit_t) - dt)
		var dtb: Dictionary = u.dining_table
		if float(dtb.hit_t) > 0.0:
			dtb.hit_t = maxf(0.0, float(dtb.hit_t) - dt)
		for rd in u.room_doors:
			if float(rd.hit_t) > 0.0:
				rd.hit_t = maxf(0.0, float(rd.hit_t) - dt)
			if active_unit_id == uid:
				var r_ang := float(rd.get("swing", -1.65 if bool(rd.is_east) else 1.65)) if bool(rd.door_open) else 0.0
				rd.door_angle = lerpf(float(rd.door_angle), r_ang, 1.0 - exp(-dt * 12.0))

func collides(pos: Vector2, radius: float, ignore_dining_table: bool = false) -> bool:
	var r_in := minf(radius, 3.2)
	if not in_building:
		if not bounds.grow(radius + 2.0).has_point(pos):
			return false
		for r in _exterior_colliders:
			if r.grow(r_in).has_point(pos):
				return true
		return false

	var local := pos - origin
	# Strict fenced rooftop deck bounds (parapet perimeter -> impossible to walk off or fall!)
	if on_roof:
		# Main rooftop slab safe interior (inset 6px inside brick parapet wall!)
		var in_main := (absf(local.x) <= 152.0 and local.y >= -62.0 and local.y <= 54.0)
		var in_north_bay := (absf(local.x) >= 24.0 and absf(local.x) <= 66.0 and local.y >= -76.0 and local.y <= -58.0)
		var in_balc_w := (local.x >= -150.0 and local.x <= -104.0 and local.y >= 50.0 and local.y <= 70.0) or (local.x >= -86.0 and local.x <= -31.0 and local.y >= 50.0 and local.y <= 70.0)
		var in_balc_e := (local.x >= 104.0 and local.x <= 150.0 and local.y >= 50.0 and local.y <= 70.0) or (local.x >= 31.0 and local.x <= 86.0 and local.y >= 50.0 and local.y <= 70.0)
		if not (in_main or in_north_bay or in_balc_w or in_balc_e):
			return true
		# Rooftop obstacles (stairwell bulkhead, water tank, 2 solar heaters)
		var roof_obs := [
			Rect2(-25.0, -60.0, 50.0, 114.0),   # Central stairwell bulkhead (img y=22..136)
			Rect2(54.0, -46.0, 32.0, 32.0),     # East water tank
			Rect2(-118.0, 9.0, 28.0, 23.0),     # West solar water heater
			Rect2(86.0, 9.0, 28.0, 23.0),       # East solar water heater
		]
		for ro in roof_obs:
			if (ro as Rect2).grow(r_in).has_point(local):
				return true
		return false

	var f := clampi(current_floor, 1, floor_count)
	var w_uid := f * 100 + 1
	var e_uid := f * 100 + 2
	var w_open := (stair_stage % 2 == 1) and units.has(w_uid) and (bool(units[w_uid].door_open) or bool(units[w_uid].broken))
	var e_open := (stair_stage % 2 == 1) and units.has(e_uid) and (bool(units[e_uid].door_open) or bool(units[e_uid].broken))

	# Stairwell bounds (strictly driven by _has_valid_flight -> ZERO deadzone gap at top/bottom railings!)
	# Doorway Threshold Corridor (Global Seam Rule):
	# When crossing an open/broken doorway between stairwell & apartment (|x| in [19..29], y in [DOOR_Y_MIN..DOOR_Y_MAX]),
	# guarantee smooth snag-free passage across the shared wall seam!
	if local.y >= DOOR_Y_MIN and local.y <= DOOR_Y_MAX:
		if w_open and local.x <= -19.0 and local.x >= -29.0:
			return false
		if e_open and local.x >= 19.0 and local.x <= 29.0:
			return false

	if absf(local.x) <= 23.0:
		for r in _stair_colliders:
			if r.grow(r_in).has_point(pos):
				return true
		if not _has_valid_flight(stair_stage, false) and local.x >= -1.0 and local.y < STAIR_Y_SOUTH + 2.0:
			return true
		if not _has_valid_flight(stair_stage, true) and local.x <= 1.0 and local.y < STAIR_Y_SOUTH + 2.0:
			return true
		if stair_stage >= 2 and local.y > 54.0:
			return true
		# Doorway opening is local y in [-35..-17] (img y = 47..65)
		if local.x < -21.0 and not (w_open and local.y >= -35.0 and local.y <= -17.0):
			return true
		if local.x > 21.0 and not (e_open and local.y >= -35.0 and local.y <= -17.0):
			return true
		return false

	# Inside an apartment wing OR stepping seamlessly across an open apartment doorway!
	var check_uid := active_unit_id
	if check_uid == 0:
		if local.x < -23.0 and w_open and local.y >= -35.0 and local.y <= -17.0:
			check_uid = w_uid
		elif local.x > 23.0 and e_open and local.y >= -35.0 and local.y <= -17.0:
			check_uid = e_uid

	if check_uid > 0 and _unit_colliders_cache.has(check_uid):
		var ucols: Array = _unit_colliders_cache[check_uid]
		for r in ucols:
			if (r as Rect2).grow(r_in).has_point(pos):
				return true
		# Closed unbroken interior room doors & unbroken movable dining table block movement!
		if units.has(check_uid):
			for rd in units[check_uid].room_doors:
				if not bool(rd.door_open) and not bool(rd.broken):
					var dp := Vector2(rd.door_pos)
					if Rect2(dp - Vector2(2.2, 7.0), Vector2(4.4, 14.0)).grow(r_in).has_point(pos):
						return true
			if not ignore_dining_table:
				var dtb: Dictionary = units[check_uid].dining_table
				if not bool(dtb.broken):
					var th: Vector2 = dtb.half
					if Rect2(Vector2(dtb.pos) - th, th * 2.0).grow(r_in).has_point(pos):
						return true
		return false

	return true


func is_point_in_ground_shelter(pos: Vector2) -> bool:
	var local := pos - origin
	return absf(local.x) <= 21.0 and local.y >= 12.0 and local.y <= 56.0


func get_ground_shelter_waypoints() -> Dictionary:
	return {
		"approach": origin + Vector2(-9.0, 74.0),
		"door": origin + Vector2(-9.0, 54.0),
		"inside": origin + Vector2(-9.0, 36.0),
	}


func get_darkest_stairwell_spot(stage: int, uid: int) -> Vector2:
	# Darkest tucked-away side corners of each stairwell landing (away from south/north frosted windows!)
	var side_x := -15.0 if (uid % 2 == 0) else 15.0
	if stage % 2 == 1:
		return origin + Vector2(side_x, -42.0 + float((uid / 2) % 3) * 6.0)
	return origin + Vector2(side_x, 42.0 + float((uid / 2) % 2) * 5.0)


func get_destructibles_on_floor(floor_num: int) -> Array:
	# Returns all unbroken destructible doors & movable props on this floor (for bracing weight-sum & zombie bashing!)
	var out: Array = []
	if floor_num < 1 or floor_num > floor_count:
		return out
	for uid:int in units_on_floor(floor_num):
		if not units.has(uid):
			continue
		var u: Dictionary = units[uid]
		if not bool(u.broken):
			out.append(u)
		var dtb: Dictionary = u.dining_table
		if not bool(dtb.broken):
			out.append(dtb)
		for rd in u.room_doors:
			if not bool(rd.broken):
				out.append(rd)
	return out


func collides_dining_table(cand_pos: Vector2, uid: int) -> bool:
	# Strictly keep dragged dining table inside the apartment's walkable living space (zero wall/furniture/door clipping!)
	if not units.has(uid) or not _unit_colliders_cache.has(uid):
		return true
	var local := cand_pos - origin
	# Never allow dragging the table out of the apartment into the stairwell or outside the wing!
	if absf(local.x) <= 32.0 or not bounds.grow(-8.5).has_point(cand_pos):
		return true
	var th:Vector2=units[uid].dining_table.half
	var trect := Rect2(cand_pos - th, th * 2.0)
	for r in _unit_colliders_cache[uid]:
		if (r as Rect2).intersects(trect):
			return true
	for rd in units[uid].room_doors:
		if not bool(rd.door_open):
			var dp := Vector2(rd.door_pos)
			if Rect2(dp - Vector2(rd.half), Vector2(rd.half) * 2).intersects(trect):
				return true
	return false


func collides_for_actor(pos: Vector2, radius: float, stage: int, unit_id: int) -> bool:
	# Identical collision rules to the player so zombies NEVER clip walls/furniture or fall through empty stair shafts!
	var r_in := minf(radius, 3.2)
	if stage < 0:
		if not bounds.grow(radius + 2.0).has_point(pos):
			return false
		for r in _exterior_colliders:
			if r.grow(r_in).has_point(pos):
				return true
		return false

	var local := pos - origin
	var f := clampi((stage + 1) / 2, 1, floor_count) if stage > 0 else 1
	var w_uid := f * 100 + 1
	var e_uid := f * 100 + 2
	var w_open := (stage % 2 == 1) and units.has(w_uid) and (bool(units[w_uid].door_open) or bool(units[w_uid].broken))
	var e_open := (stage % 2 == 1) and units.has(e_uid) and (bool(units[e_uid].door_open) or bool(units[e_uid].broken))

	# Doorway Threshold Corridor (Global Seam Rule):
	# When crossing an open/broken doorway between stairwell & apartment (|x| in [19..29], y in [DOOR_Y_MIN..DOOR_Y_MAX]),
	# guarantee smooth snag-free passage across the shared wall seam!
	if local.y >= DOOR_Y_MIN and local.y <= DOOR_Y_MAX:
		if w_open and local.x <= -19.0 and local.x >= -29.0:
			return false
		if e_open and local.x >= 19.0 and local.x <= 29.0:
			return false

	if absf(local.x) <= 23.0:
		for r in _stair_colliders:
			if r.grow(r_in).has_point(pos):
				return true
		if not _has_valid_flight(stage, false) and local.x >= -1.0 and local.y < STAIR_Y_SOUTH + 2.0:
			return true
		if not _has_valid_flight(stage, true) and local.x <= 1.0 and local.y < STAIR_Y_SOUTH + 2.0:
			return true
		if stage >= 2 and local.y > 54.0:
			return true
		if local.x < -21.0 and not (w_open and local.y >= -35.0 and local.y <= -17.0):
			return true
		if local.x > 21.0 and not (e_open and local.y >= -35.0 and local.y <= -17.0):
			return true
		return false

	var check_uid := unit_id
	if check_uid == 0:
		if local.x < -23.0 and w_open and local.y >= -35.0 and local.y <= -17.0:
			check_uid = w_uid
		elif local.x > 23.0 and e_open and local.y >= -35.0 and local.y <= -17.0:
			check_uid = e_uid

	if check_uid > 0 and _unit_colliders_cache.has(check_uid):
		for r in _unit_colliders_cache[check_uid]:
			if (r as Rect2).grow(r_in).has_point(pos):
				return true
		if units.has(check_uid):
			for rd in units[check_uid].room_doors:
				if not bool(rd.door_open) and not bool(rd.broken):
					var dp := Vector2(rd.door_pos)
					if Rect2(dp - Vector2(2.2, 7.0), Vector2(4.4, 14.0)).grow(r_in).has_point(pos):
						return true
			var dtb: Dictionary = units[check_uid].dining_table
			if not bool(dtb.broken):
				var th: Vector2 = dtb.half
				if Rect2(Vector2(dtb.pos) - th, th * 2.0).grow(r_in).has_point(pos):
					return true
		return false
	return true


func zombie_collides(pos: Vector2, radius: float) -> bool:
	return collides_for_actor(pos, radius, -1, 0)


func _has_unit_wall_los(uid: int, a: Vector2, b: Vector2) -> bool:
	if not _unit_wall_colliders_cache.has(uid):
		return true
	var walls: Array = _unit_wall_colliders_cache[uid]
	var dist := a.distance_to(b)
	var steps := maxi(4, int(ceilf(dist / 3.5)))
	for i in range(1, steps):
		var p := a.lerp(b, float(i) / float(steps))
		for w in walls:
			if (w as Rect2).has_point(p):
				return false
	return true


func get_interactable_candidates(player_pos: Vector2, layer_spacing: float = 0.85) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not in_building:
		return out
	var z_step := slice_step(layer_spacing)

	# 0. Rooftop Bulkhead Iron Door (flush-fit inside top top landing wall & rooftop bulkhead!)
	if on_roof or (active_unit_id == 0 and stair_stage == top_stage):
		var rz := roof_deck_z(layer_spacing) if on_roof else float(top_stage * HALF_SLICES + 2) * z_step
		out.append({
			"kind": "apt_roof_door",
			"ref": null,
			"pos": roof_door,
			"interact_pos": roof_door,
			"rot": 0.0,
			"tex": WorldData.TEX_APT_ROOF_DOOR,
			"slices": ROOF_DOOR_SLICES,
			"spacing_mul": pitch,
			"z_offset": rz,
			"in_range": player_pos.distance_to(roof_door) <= 68.0,
			"name": "门",
			"action": "下楼" if on_roof else "上楼顶",
		})
		return out
	# 1. Apartment security doors on current floor (from stairwell landing OR inside that unit's living room!)
	if current_floor >= 1 and current_floor <= floor_count:
		var z_off := floor_z_height(current_floor, layer_spacing) + z_step
		for uid:int in units_on_floor(current_floor):
			if not units.has(uid):
				continue
			var u: Dictionary = units[uid]
			if bool(u.broken):
				continue
			var can_see_door := (active_unit_id == 0 and stair_stage % 2 == 1) or (active_unit_id == uid and active_room == "living")
			if not can_see_door:
				continue
			var dp: Vector2 = u.door_pos
			var d_ang := float(u.get("angle0",0.)) + float(u.door_angle)
			var hinge := dp + Vector2(0.0, -7.5).rotated(float(u.get("angle0",0.)))
			var d_center := hinge + Vector2(0.0, 7.5).rotated(d_ang)
			out.append({
				"kind": "apt_door",
				"ref": u,
				"pos": d_center,
				"interact_pos": dp,
				"rot": d_ang,
				"tex": WorldData.TEX_APT_DOOR,
				"slices": 24,
				"spacing_mul": pitch,
				"z_offset": z_off,
				"in_range": player_pos.distance_to(dp) <= 64.0,
				"name": u.get("door_label", "门"),
				"action": "开锁" if bool(u.get("locked", false)) else ("关闭" if bool(u.door_open) else "打开"),
			})

	# 1b. Interior wooden room doors inside active apartment (usable from BOTH sides: living room OR that room!)
	if active_unit_id > 0 and units.has(active_unit_id):
		var u_rd: Dictionary = units[active_unit_id]
		var z_rd := floor_z_height(int(u_rd.floor), layer_spacing) + z_step
		for rd in u_rd.room_doors:
			if bool(rd.broken):
				continue
			var r_key := String(rd.room)
			if active_room != "living" and active_room != r_key:
				continue
			var dp := Vector2(rd.door_pos)
			var d_ang := float(rd.get("angle0", 0.0)) + float(rd.door_angle)
			var hinge := dp + Vector2(0.0, -6.5).rotated(float(rd.get("angle0", 0.0)))
			var d_center := hinge + Vector2(0.0, 6.5).rotated(d_ang)
			out.append({
				"kind": "apt_door",
				"ref": rd,
				"pos": d_center,
				"interact_pos": dp,
				"rot": d_ang,
				"tex": WorldData.TEX_APT_ROOM_DOOR,
				"slices": 22,
				"spacing_mul": pitch,
				"z_offset": z_rd,
				"in_range": player_pos.distance_to(dp) <= 58.0,
				"name": rd.get("door_label", "门"),
				"action": "开锁" if bool(rd.get("locked", false)) else ("关闭" if bool(rd.door_open) else "打开"),
			})

	# 1c. Draggable Wooden Dining Table inside active apartment (push/pull to clear the kitchen doorway!)
	if active_unit_id > 0 and units.has(active_unit_id) and active_room == "living":
		var u_tb: Dictionary = units[active_unit_id]
		var dtb: Dictionary = u_tb.dining_table
		if not bool(dtb.broken):
			var tpos := Vector2(dtb.pos)
			if _has_unit_wall_los(active_unit_id, player_pos, tpos):
				out.append({
					"kind": "apt_dining_table",
					"ref": dtb,
					"pos": tpos,
					"interact_pos": tpos,
					"rot": dtb.get("angle",0.0),
					"tex": dtb.get("tex", WorldData.TEX_APT_DINING_TABLE),
					"slices": 9,
					"spacing_mul": pitch,
					"z_offset": floor_z_height(int(u_tb.floor), layer_spacing) + z_step * 2.0,
					"in_range": player_pos.distance_to(tpos) <= 44.0,
					"name": "桌子",
					"action": "推动",
				})

	# 2. Searchable furniture containers: STRICTLY same room + clear wall LOS (NEVER through walls!)
	if active_unit_id > 0 and units.has(active_unit_id):
		var u: Dictionary = units[active_unit_id]
		var z_off := floor_z_height(int(u.floor), layer_spacing) + z_step * 2.0
		for cont in u.containers:
			if String(cont.get("room", "")) != active_room:
				continue
			var cp: Vector2 = cont.pos
			if not _has_unit_wall_los(active_unit_id, player_pos, cp):
				continue
			var short_name := String(cont.get("short_name", "储物柜"))
			out.append({
				"kind": "container",
				"ref": cont,
				"pos": cp,
				"interact_pos": cp,
				"rot": cont.get("angle",0.0),
				"tex": cont.get("hover_tex", WorldData.TEX_APT_BOX_HOVER),
				"slices": int(cont.get("hover_slices", 22)),
				"spacing_mul": pitch,
				"z_offset": z_off,
				"in_range": player_pos.distance_to(cp) <= 64.0,
				"name": short_name,
				"action": "查看" if bool(cont.get("searched_world", false)) else "搜索",
			})
	return out


func get_occ_lighting_params(layer_spacing: float = 0.85) -> Dictionary:
	if not in_building or on_roof:
		return {"active": 0.0, "tex": null, "rect": Vector4(0.0, 0.0, 1.0, 1.0), "floor_z": 0.0, "ceil_z": 0.0}
	var z_step := slice_step(layer_spacing)
	if active_unit_id == 0:
		# High-Performance Stairwell Mode:
		# Scope occ_map strictly to the 48x164 stairwell across the FULL building height [0 .. roof_deck_z - 1.5]!
		# -> Closed left/right wings skip 100% of ray-marching (instant 80+ FPS!)
		# -> All stairs & landings across ground to roof have ZERO lighting flicker or brightness snap!
		return {
			"active": 1.0,
			"tex": WorldData.TEX_APT_OCC_STAIR,
			"rect": Vector4(origin.x - STAIR_W * 0.5, origin.y - WING_H * 0.5, STAIR_W, WING_H),
			"floor_z": 0.0,
			"ceil_z": roof_deck_z(layer_spacing) - 1.5 * z_step,
		}
	# Inside an active apartment unit: scope Z strictly to this story so closed lower stories & room caps skip ray-marching!
	var f := clampi(current_floor, 1, floor_count)
	var z_floor := floor_z_height(f, layer_spacing)
	var z_ceil := z_floor + float(STORY_SLICES - 2) * z_step
	return {
		"active": 1.0,
		"tex": WorldData.TEX_APT_FULL_OCC,
		"rect": Vector4(origin.x - 160.0, origin.y - 82.0, 320.0, 164.0),
		"floor_z": z_floor,
		"ceil_z": z_ceil,
	}


func toggle_door(u: Dictionary) -> void:
	u.door_open = not bool(u.door_open)


func append_draw_items(
	draw_items: Array[Dictionary],
	layer_spacing: float,
	hovered_interact: Dictionary,
	active_search: Dictionary
) -> void:
	# Only a settled exterior contains no animated doors, interactables or
	# fading floor caps. A new plan or layer spacing rebuilds this snapshot.
	var outside := not in_building and active_unit_id == 0 and roof_alpha >= .9999
	if outside and _cached_spacing == layer_spacing:
		draw_items.append_array(_outside)
		return
	var start := draw_items.size()
	_append_structure(draw_items, layer_spacing, hovered_interact, active_search)
	if outside:
		_outside = draw_items.slice(start)
		for piece in _outside:
			piece["static_slab"] = true
		_cached_spacing = layer_spacing


func _append_structure(draw_items: Array[Dictionary], layer_spacing: float,
		hovered_interact: Dictionary, active_search: Dictionary) -> void:
	var west_pos := origin + Vector2(-WING_OFFSET_X, 0.0)
	var east_pos := origin + Vector2(WING_OFFSET_X, 0.0)
	var z_step := slice_step(layer_spacing)

	# 0. Ground Half-Basement Plinth + Ground Stairwell Entry (always visible!)
	draw_items.append({
		"tex": WorldData.TEX_APT_BASE_W, "slices": HALF_SLICES, "rows": 1, "row": 0,
		"pos": west_pos, "rot": 0.0, "scale": Vector2.ONE,
		"spacing_mul": pitch, "flash": 0.0, "outline": 0.0, "lean_vec": Vector2.ZERO,
		"z_offset": 0.0, "opacity": 1.0, "shadow_slice": 2, "lod_step": 1, "_depth": 0.0,
	})
	draw_items.append({
		"tex": WorldData.TEX_APT_BASE_E, "slices": HALF_SLICES, "rows": 1, "row": 0,
		"pos": east_pos, "rot": 0.0, "scale": Vector2.ONE,
		"spacing_mul": pitch, "flash": 0.0, "outline": 0.0, "lean_vec": Vector2.ZERO,
		"z_offset": 0.0, "opacity": 1.0, "shadow_slice": 2, "lod_step": 1, "_depth": 0.0,
	})
	draw_items.append({
		"tex": WorldData.TEX_APT_STAIR_GROUND, "slices": GROUND_STAIR_SLICES, "rows": 1, "row": 0,
		"pos": origin, "rot": 0.0, "scale": Vector2.ONE,
		"spacing_mul": pitch, "flash": 0.0, "outline": 0.0, "lean_vec": Vector2.ZERO,
		"z_offset": 0.0, "opacity": stair_half_alpha[0], "no_shadow": true, "shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
	})

	# 1. Residential stories with SPLIT Half-Story Stairwell!
	for f in range(1, floor_count + 1):
		var fa := floor_alpha[f - 1]
		var z_off := floor_z_height(f, layer_spacing)
		var low_idx := f * 2 - 1  # 1, 3, 5, 7, 9
		var up_idx := f * 2       # 2, 4, 6, 8 (no upper flight above the top floor!)

		# Lower-half stairwell (deterministic depth_bias = -2.0 so shared wall seam NEVER ties with wings!)
		if stair_half_alpha[low_idx] > 0.008:
			draw_items.append({
				"tex": WorldData.TEX_APT_STAIR_LOWER, "slices": STAIR_TEX_SLICES, "rows": 1, "row": 0,
				"pos": origin, "rot": 0.0, "scale": Vector2.ONE,
				"spacing_mul": pitch, "flash": 0.0, "outline": 0.0, "lean_vec": Vector2.ZERO,
				"z_offset": z_off, "depth_bias": -2.0, "opacity": stair_half_alpha[low_idx], "no_shadow": true, "shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
			})
		# Upper-half stairwell (South Mid-Landing + Left Flight -> next floor)
		if up_idx < top_stage and stair_half_alpha[up_idx] > 0.008:
			draw_items.append({
				"tex": WorldData.TEX_APT_STAIR_UPPER, "slices": STAIR_TEX_SLICES, "rows": 1, "row": 0,
				"pos": origin, "rot": 0.0, "scale": Vector2.ONE,
				"spacing_mul": pitch, "flash": 0.0, "outline": 0.0, "lean_vec": Vector2.ZERO,
				"z_offset": z_off + float(HALF_SLICES) * z_step, "depth_bias": -2.0, "opacity": stair_half_alpha[up_idx], "no_shadow": true, "shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
			})

		if fa <= 0.008:
			continue

		var w_uid := f * 100 + 1
		var e_uid := f * 100 + 2
		var w_tex: Texture2D = WorldData.TEX_APT_UNITS[w_uid] if (active_unit_id == w_uid) else WorldData.TEX_APT_WING_EXT_W
		var e_tex: Texture2D = WorldData.TEX_APT_UNITS[e_uid] if (active_unit_id == e_uid) else WorldData.TEX_APT_WING_EXT_E

		draw_items.append({
			"tex": w_tex, "slices": STORY_SLICES, "rows": 1, "row": 0,
			"pos": west_pos, "rot": 0.0, "scale": Vector2.ONE,
			"spacing_mul": pitch, "flash": 0.0, "outline": 0.0, "lean_vec": Vector2.ZERO,
			"z_offset": z_off, "opacity": fa, "no_shadow": (f > 1), "shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
		})
		draw_items.append({
			"tex": e_tex, "slices": STORY_SLICES, "rows": 1, "row": 0,
			"pos": east_pos, "rot": 0.0, "scale": Vector2.ONE,
			"spacing_mul": pitch, "flash": 0.0, "outline": 0.0, "lean_vec": Vector2.ZERO,
			"z_offset": z_off, "opacity": fa, "no_shadow": (f > 1), "shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
		})

		_append_entry_doors(draw_items, hovered_interact, f, z_off, z_step)

	# 1b. Top rooftop access landing
	if stair_half_alpha[top_stage] > 0.008:
		draw_items.append({
			"tex": WorldData.TEX_APT_STAIR_TOP, "slices": STAIR_TEX_SLICES, "rows": 1, "row": 0,
			"pos": origin, "rot": 0.0, "scale": Vector2.ONE,
			"spacing_mul": pitch, "flash": 0.0, "outline": 0.0, "lean_vec": Vector2.ZERO,
			"z_offset": float(top_stage * HALF_SLICES) * z_step, "depth_bias": -2.0,
			"opacity": stair_half_alpha[top_stage], "no_shadow": true, "shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
		})

	# 1c. Global Stairwell Upper-Landing Floor Plane Rule:
	# Whenever standing on ANY landing, BOTH the descending flight + lower landing AND the ascending flight +
	# upper landing floor plane are ALWAYS visible (never ending in mid-air)!
	if in_building and not on_roof:
		for h in range(top_stage):
			var cap_a := stair_half_alpha[h] * (1.0 - stair_half_alpha[h + 1])
			if cap_a > 0.01:
				var slab_tex: Texture2D = WorldData.TEX_APT_LANDING_NORTH if (h % 2 == 0) else WorldData.TEX_APT_LANDING_SOUTH
				draw_items.append({
					"tex": slab_tex, "slices": 2, "rows": 1, "row": 0,
					"pos": origin, "rot": 0.0, "scale": Vector2.ONE,
					"spacing_mul": pitch, "flash": 0.0, "outline": 0.0, "lean_vec": Vector2.ZERO,
					"z_offset": float((h + 1) * HALF_SLICES) * z_step, "depth_bias": -2.0,
					"opacity": cap_a, "no_shadow": true, "shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
				})

	# 2. Per-Room Ceiling Caps: strictly +1 slice ABOVE wall top AND unique depth_bias per room -> ZERO rotation flicker!
	if active_unit_id > 0 and units.has(active_unit_id):
		var u: Dictionary = units[active_unit_id]
		var z_floor := floor_z_height(int(u.floor), layer_spacing)
		var cap_z := z_floor + float(STORY_SLICES) * z_step
		var cap_pos := east_pos if bool(u.is_east) else west_pos
		var cap_dict: Dictionary = WorldData.TEX_APT_ROOM_CAPS_E if bool(u.is_east) else WorldData.TEX_APT_ROOM_CAPS_W
		var cap_order := ["living", "kitchen", "master_bed", "bath", "second_bed"]
		for ci in cap_order.size():
			var rkey: String = cap_order[ci]
			var ca := float(room_cap_alpha.get(rkey, 1.0))
			if ca <= 0.01:
				continue
			draw_items.append({
				"tex": cap_dict[rkey], "slices": 1, "rows": 1, "row": 0,
				"pos": cap_pos, "rot": 0.0, "scale": Vector2.ONE,
				"spacing_mul": pitch, "flash": 0.0, "outline": 0.0, "lean_vec": Vector2.ZERO,
				"z_offset": cap_z + float(ci) * 0.02, "depth_bias": 10.0 + float(ci) * 4.0,
				"opacity": ca, "no_shadow": true, "shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
			})

		_append_furnishings(draw_items, hovered_interact, active_search, u, z_floor, z_step)

	# 3. Stepped Rooftop & Flush-Fit Left-Side Rooftop Bulkhead Iron Door!
	if roof_alpha > 0.008:
		var roof_z := float(HALF_SLICES + floor_count * STORY_SLICES) * z_step
		draw_items.append({
			"tex": WorldData.TEX_APT_ROOF, "slices": ROOF_SLICES, "rows": 1, "row": 0,
			"pos": origin, "rot": 0.0, "scale": Vector2.ONE,
			"spacing_mul": pitch, "flash": 0.0, "outline": 0.0, "lean_vec": Vector2.ZERO,
			"z_offset": roof_z, "opacity": roof_alpha, "no_shadow": true, "shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
		})
	_append_roof_door(draw_items, hovered_interact, layer_spacing)


func _append_entry_doors(draw_items: Array[Dictionary], hovered_interact: Dictionary, f: int, z_off: float, z_step: float) -> void:
	var low_idx := f * 2 - 1
	if in_building and stair_half_alpha[low_idx] > 0.15:
		for uid:int in units_on_floor(f):
			if not units.has(uid):
				continue
			var u: Dictionary = units[uid]
			if bool(u.broken):
				continue
			var sfx := WorldData.destructible_spring_fx(u)
			var is_hov: bool = (String(hovered_interact.get("kind", "")) == "apt_door" and hovered_interact.get("ref") == u)
			var dp: Vector2 = u.door_pos
			var d_ang := float(u.get("angle0",0.)) + float(u.door_angle) + float(sfx.rot_jolt)
			var hinge := dp + Vector2(0.0, -7.5).rotated(float(u.get("angle0",0.)))
			var d_center := hinge + Vector2(0.0, 7.5).rotated(d_ang)
			draw_items.append({
				"tex": WorldData.TEX_APT_DOOR, "slices": 24, "rows": 1, "row": 0,
				"pos": d_center, "rot": d_ang, "scale": Vector2(sfx.scale),
				"spacing_mul": pitch, "flash": float(sfx.flash), "outline": 1.0 if is_hov else 0.0, "lean_vec": Vector2(sfx.lean),
				"crack_stage": int(u.crack_stage),
				"z_offset": z_off + z_step * 1.0, "opacity": stair_half_alpha[low_idx], "no_shadow": true, "shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
			})


func _append_furnishings(draw_items: Array[Dictionary], hovered_interact: Dictionary, active_search: Dictionary,
		u: Dictionary, z_floor: float, z_step: float) -> void:
	var z_off := z_floor + z_step * 2.0
	var h_kind := String(hovered_interact.get("kind", ""))
	# Render all 4 interactive wooden interior room doors (flush at z_floor + 1 slice + Q-bouncy impact spring & cracks!)
	for rd in u.room_doors:
		if bool(rd.broken):
			continue
		var rfx := WorldData.destructible_spring_fx(rd)
		var is_rd_hov: bool = (h_kind == "apt_door" and hovered_interact.get("ref") == rd)
		var dp := Vector2(rd.door_pos)
		var d_ang := float(rd.get("angle0", 0.0)) + float(rd.door_angle) + float(rfx.rot_jolt)
		var hinge := dp + Vector2(0.0, -6.5).rotated(float(rd.get("angle0", 0.0)))
		var d_center := hinge + Vector2(0.0, 6.5).rotated(d_ang)
		draw_items.append({
			"tex": WorldData.TEX_APT_ROOM_DOOR, "slices": 22, "rows": 1, "row": 0,
			"pos": d_center, "rot": d_ang, "scale": Vector2(rfx.scale),
			"spacing_mul": pitch, "flash": float(rfx.flash), "outline": 1.0 if is_rd_hov else 0.0, "lean_vec": Vector2(rfx.lean),
			"crack_stage": int(rd.crack_stage),
			"z_offset": z_floor + z_step * 1.0, "opacity": 1.0, "no_shadow": true, "shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
		})
	# Render movable wooden dining table at its persisted world position (1:1 exact outer outline + spring & cracks!)
	var dtb: Dictionary = u.dining_table
	if not bool(dtb.broken):
		var tfx := WorldData.destructible_spring_fx(dtb)
		var is_tb_hov: bool = (h_kind == "apt_dining_table" and hovered_interact.get("ref") == dtb)
		draw_items.append({
			"tex": dtb.get("tex", WorldData.TEX_APT_DINING_TABLE), "slices": 9, "rows": 1, "row": 0,
			"pos": Vector2(dtb.pos), "rot": float(dtb.get("angle",0.0)) + float(tfx.rot_jolt) * 0.45, "scale": Vector2(tfx.scale),
			"spacing_mul": pitch, "flash": float(tfx.flash), "outline": 1.0 if is_tb_hov else 0.0, "lean_vec": Vector2(tfx.lean),
			"crack_stage": int(dtb.crack_stage),
			"z_offset": z_off, "opacity": 1.0, "no_shadow": true, "shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
		})
	for cont in u.containers:
		var is_hov: bool = (h_kind == "container" and hovered_interact.get("ref") == cont)
		var is_searching: bool = (not active_search.is_empty() and active_search.get("container") == cont)
		if is_hov or is_searching:
			draw_items.append({
				"tex": cont.get("hover_tex", WorldData.TEX_APT_BOX_HOVER),
				"slices": int(cont.get("hover_slices", 22)), "rows": 1, "row": 0,
				"pos": Vector2(cont.pos), "rot": cont.get("angle",0.0), "scale": Vector2.ONE,
				"spacing_mul": pitch, "flash": 0.12 if is_searching else 0.0, "outline": 1.0,
				"outline_only": true, "lean_vec": Vector2.ZERO,
				"z_offset": z_off, "no_shadow": true, "shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
			})


func _append_roof_door(draw_items: Array[Dictionary], hovered_interact: Dictionary, layer_spacing: float) -> void:
	var z_step := slice_step(layer_spacing)
	if in_building and (on_roof or stair_half_alpha[top_stage] > 0.15):
		var is_rhov := (String(hovered_interact.get("kind", "")) == "apt_roof_door")
		var rdoor_z := roof_deck_z(layer_spacing) if on_roof else float(top_stage * HALF_SLICES + 2) * z_step
		var rdoor_a := 1.0 if on_roof else stair_half_alpha[top_stage]
		draw_items.append({
			"tex": WorldData.TEX_APT_ROOF_DOOR, "slices": ROOF_DOOR_SLICES, "rows": 1, "row": 0,
			"pos": roof_door, "rot": 0.0, "scale": Vector2.ONE,
			"spacing_mul": pitch, "flash": 0.0, "outline": 1.0 if is_rhov else 0.0, "lean_vec": Vector2.ZERO,
			"z_offset": rdoor_z, "opacity": rdoor_a, "no_shadow": true, "shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
		})
