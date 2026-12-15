class_name RvSystem
extends RefCounted

# Drivable & Enterable Class-C Motorhome (RV) System:
# - 3D-printer-style single-stack baked hull + ALL static furniture (rv_body_baked.png, 210x90 x 48 slices):
#   ZERO furniture-to-furniture layer jumping, ZERO clipping, and ~20x fewer draw calls!
# - Combined with StackRenderer2D's exact Global Z-Slice Bucketing so full-size (1.0x) player &
#   small countertop pickups sort with 100% mathematical accuracy from every 360-degree camera angle!
# - Supports runtime 3D-printer stamping (`stamp_prop_into_body`) for adding/swapping big interior furniture.
# - Strict zombie/NPC exclusion zone (`blocks_npc`) so zombies can never enter or spawn inside the RV.

const RV_SCALE := 0.50
const HALF_LEN := 52.5
const HALF_WID := 22.5
const RV_SP_MUL := 1.15
const INNER_PLAYER_SCALE := 1.0
const MAX_FWD := 142.0
const MAX_REV := -58.0
const TIRE_RADIUS := 5.0
const ACCEL := 148.0
const BRAKE := 260.0

var pos := Vector2(4.0, 4.0)
var angle := 0.0
var speed := 0.0
var steer := 0.0
var wheel_phase := 0.0
var headlights_on := true
var suspension_lean := Vector2.ZERO
var squash := Vector2.ONE

var driving := false
var door_open := false
var door_angle := 0.0
var roof_t := 1.0
var roof_alpha := 1.0
var player_scale := 1.0
# Multiplayer-readable occupant state: "none" / "entering" / "exiting" / "sitting_in" / "seated" / "standing_out"
var seat_state := "none"
var seat_z_offset := 0.0
var road_layer: int = 0
var terrain_z: float = 0.0
var slope_vec: Vector2 = Vector2.ZERO
var seat_spacing_mul := 1.0

# Runtime-editable baked body texture (initialized from TEX_RV_BODY_BAKED; supports 3D-printer stamping!)
var _body_img: Image = null
var _body_tex: Texture2D = null

# Smooth readable interaction animations ("enter" / "exit" / "sit_in" / "sit_out" / "")
var transit_mode := ""
var transit_t := 0.0
var transit_dur := 0.42
var transit_start := Vector2.ZERO
var transit_mid := Vector2.ZERO
var transit_end := Vector2.ZERO

var wall_colliders: Array[Rect2] = []
var prop_colliders: Array[Rect2] = []
var inner_containers: Array[Dictionary] = []
var inner_pickups: Array[Dictionary] = []
var _blood_tread_t := 0.0

# Blueprint Vehicle Modifications (visible 3D sprite-stacked exterior upgrades!)
# rain_mod_state: "none" | "blueprint" (hologram ghost awaiting repair materials) | "built" (functional wasteland rig!)
var rain_mod_state := "none"
var has_rain_collector := false
var turntable_placed := false
var show_turntable_ghost := false
const TURNTABLE_LOCAL_POS := Vector2(-2.0, -13.0)
const TURNTABLE_Z := 12.6
var rain_build_slots := {"scrap": 0, "pcb": 0, "sponge": 0}
const RAIN_BUILD_REQ := {"scrap": 5, "pcb": 1, "sponge": 1}
var rain_build_clicks := 0       # Must click "待建造" 5 times after all materials are filled!
var rain_water := 0.0            # 0.0..100.0 (represents 0.0..20.0 L)
var sponge_durability := 100.0   # 0.0..100.0 (drains while harvesting rain; turns yellow->brown->black!)
var sponge_depleted_alerted := false
var water_slosh := 0.0           # Dynamic fluid slosh tilt driven by RV acceleration & turning
var water_vslosh := 0.0
var _prev_speed := 0.0


func setup() -> void:
	_body_tex = WorldData.TEX_RV_BODY_BAKED
	# Hollow perimeter walls (105 x 45 footprint: x in [-52.5, +52.5], y in [-22.5, +22.5])
	wall_colliders = [
		Rect2(-52.5, -22.5, 92.0, 4.5),   # Top (driver-side) wall
		Rect2(-52.5, 18.0, 63.0, 4.5),    # Bottom wall left of doorway (-52.5..+10.5)
		Rect2(22.5, 18.0, 17.0, 4.5),     # Bottom wall right of doorway (+22.5..+39.5)
		Rect2(-52.5, -22.5, 4.5, 45.0),   # Rear wall
		Rect2(36.0, -22.5, 16.5, 45.0),   # Front cab nose & windshield
	]
	# Strictly non-overlapping furniture colliders matching rv_body_baked.png with generous aisle clearance (zero entry snag!)
	prop_colliders = [
		Rect2(-48.5, -18.0, 20.5, 36.0),  # Rear master queen bed
		Rect2(-26.5, -18.5, 27.5, 10.0),  # Galley kitchen counter
		Rect2(1.0, -18.5, 12.5, 10.0),    # Compact 12V refrigerator
		Rect2(19.5, -16.5, 9.5, 11.0),    # Driver captain's chair (widened aisle!)
		Rect2(20.0, 6.0, 9.0, 11.0),      # Passenger captain's chair (leaves 11-unit wide doorway aisle!)
		Rect2(29.0, -17.5, 8.5, 35.0),    # Automotive dashboard & steering wheel
		Rect2(-26.5, 8.5, 12.5, 10.0),    # Pre-unlocked storage cupboard
		Rect2(-14.0, 8.5, 23.0, 10.0),    # Tufted terracotta leather sofa (ends at x=9.0 -> wide clean entry!)
	]
	inner_containers = [
		SearchableContainer.create_instance(
			"rv_fridge", "rv_fridge", Vector2(7.0, -13.5), Vector2(6.0, 5.0),
			WorldData.TEX_RV_FRIDGE, WorldData.TEX_RV_FRIDGE, WorldData.TEX_UI_RV_FRIDGE_HD
		),
		SearchableContainer.create_instance(
			"rv_storage", "rv_cabinet", Vector2(-20.5, 13.5), Vector2(6.0, 5.0),
			WorldData.TEX_RV_CABINET, WorldData.TEX_RV_CABINET, WorldData.TEX_UI_RV_CABINET_HD
		),
	]
	inner_containers[0].name = "车载小冰箱"
	inner_containers[0]["local_pos"] = Vector2(7.0, -13.5)
	inner_containers[0]["world_slices"] = 36
	# Stock a Red collectible ("足金金条") in the RV fridge FIRST shelf (zone 0) and "飞天陈酿" in the lower shelf (zone 1)!
	if inner_containers[0].zones.size() >= 1:
		inner_containers[0].zones[0].items.append({
			"id": "gold_bar", "count": 1, "pos": Vector2(-18.0, 6.0),
			"vel": Vector2.ZERO, "rot": -0.22, "vrot": 0.0,
			"lift": 0.0, "sx": 1.0, "sy": 1.0, "vsx": 0.0, "vsy": 0.0, "z_order": 9,
		})
		inner_containers[0].zones[0].items.append({
			"id": "backpack", "count": 1, "pos": Vector2(18.0, 4.0),
			"vel": Vector2.ZERO, "rot": 0.06, "vrot": 0.0,
			"lift": 0.0, "sx": 1.0, "sy": 1.0, "vsx": 0.0, "vsy": 0.0, "z_order": 10,
		})
		inner_containers[0].zones[0].items.append({
			"id": "gold_nugget_1", "count": 1, "pos": Vector2(-56.0, 34.0),
			"vel": Vector2.ZERO, "rot": 0.2, "vrot": 0.0,
			"lift": 0.0, "sx": 1.0, "sy": 1.0, "vsx": 0.0, "vsy": 0.0, "z_order": 11,
		})
		inner_containers[0].zones[0].items.append({
			"id": "gold_nugget_3", "count": 1, "pos": Vector2(-34.0, 38.0),
			"vel": Vector2.ZERO, "rot": -0.3, "vrot": 0.0,
			"lift": 0.0, "sx": 1.0, "sy": 1.0, "vsx": 0.0, "vsy": 0.0, "z_order": 12,
		})
		inner_containers[0].zones[0].items.append({
			"id": "gold_nugget_5", "count": 1, "pos": Vector2(-10.0, 36.0),
			"vel": Vector2.ZERO, "rot": 0.15, "vrot": 0.0,
			"lift": 0.0, "sx": 1.0, "sy": 1.0, "vsx": 0.0, "vsy": 0.0, "z_order": 13,
		})
	if inner_containers[0].zones.size() >= 2:
		inner_containers[0].zones[1].items.append({
			"id": "moutai", "count": 1, "pos": Vector2(12.0, 4.0),
			"vel": Vector2.ZERO, "rot": -0.14, "vrot": 0.0,
			"lift": 0.0, "sx": 1.0, "sy": 1.0, "vsx": 0.0, "vsy": 0.0, "z_order": 9,
			"is_fake": randf() < 0.45,
		})
		var fridge: Dictionary = inner_containers[0]
		var media_z := maxi(10, int(fridge.next_z))
		var media_ids := [CassetteDeck.PLAYER, CassetteDeck.RED, CassetteDeck.BLUE, CassetteDeck.HOME, CassetteDeck.ASH, CassetteDeck.ELEGY, CassetteDeck.NEON, CassetteDeck.ALLEY, CassetteDeck.MIST, CassetteDeck.FERRY, CassetteDeck.REQUIEM]
		var top_shelf := [CassetteDeck.ASH, CassetteDeck.ELEGY, CassetteDeck.NEON, CassetteDeck.ALLEY, CassetteDeck.MIST, CassetteDeck.FERRY, CassetteDeck.REQUIEM]
		for i in media_ids.size():
			var mid_id: String = media_ids[i]
			var top_i := top_shelf.find(mid_id)
			var m_pos := Vector2(-56.0 + top_i * 19.0, -11.0) if top_i >= 0 else Vector2((i - 1.5) * 32.0, 31.0)
			fridge.zones[1].items.append({
				"id": mid_id, "count": 1, "pos": m_pos,
				"vel": Vector2.ZERO, "rot": randf_range(-0.12, 0.12), "vrot": 0.0,
				"lift": 0.0, "sx": 1.0, "sy": 1.0, "vsx": 0.0, "vsy": 0.0, "z_order": media_z + i,
			})
		fridge.next_z = media_z + media_ids.size()
	inner_containers[1].name = "房车储物橱柜"
	inner_containers[1]["local_pos"] = Vector2(-20.5, 13.5)
	inner_containers[1]["world_slices"] = 32
	# Pre-unlock the RV storage cupboard & stock starter repair supplies (scrap x5, pcb x1, sponge x2) for blueprint building!
	inner_containers[1].searched_world = true
	for z in inner_containers[1].zones:
		z.state = "revealed"
		z.items.clear()
	var starter_mat := [
		["scrap", Vector2(-60, -24)], ["scrap", Vector2(-24, -18)], ["scrap", Vector2(12, -26)],
		["scrap", Vector2(48, -16)], ["scrap", Vector2(-42, 18)],
		["pcb", Vector2(22, 18)], ["sponge", Vector2(-12, 16)], ["sponge", Vector2(56, 18)],
	]
	var nz := 1
	for sm in starter_mat:
		inner_containers[1].zones[0].items.append({
			"id": String(sm[0]), "count": 1, "pos": Vector2(sm[1]),
			"vel": Vector2.ZERO, "rot": randf_range(-0.3, 0.3), "vrot": 0.0,
			"lift": 0.0, "sx": 1.0, "sy": 1.0, "vsx": 0.0, "vsy": 0.0, "z_order": nz,
		})
		nz += 1
	# Place vintage turntable & 2 vinyl records in the pre-unlocked RV storage cupboard!
	var tt_zone: Dictionary = inner_containers[1].zones[1] if inner_containers[1].zones.size() > 1 else inner_containers[1].zones[0]
	var tt_items := [
		[TurntableDeck.PLAYER, Vector2(-42, 4)],
		[TurntableDeck.WARM, Vector2(18, -8)],
		[TurntableDeck.CREAM, Vector2(52, 10)],
		[TurntableDeck.SODA, Vector2(-56, 28)],
		[TurntableDeck.JADE, Vector2(-36, 28)],
		[TurntableDeck.DISCO, Vector2(-16, 28)],
		[TurntableDeck.COFFEE, Vector2(4, 28)],
		[TurntableDeck.SUNSET, Vector2(24, 28)],
		[TurntableDeck.KPOP, Vector2(44, 28)],
		[TurntableDeck.RAP, Vector2(64, 28)],
		[CassetteDeck.GUOFENG, Vector2(-54, -24)],
		[CassetteDeck.MANDOPOP, Vector2(-32, -24)],
		[CassetteDeck.COUNTRY, Vector2(-10, -24)],
		[CassetteDeck.BLUES, Vector2(12, -24)],
		[CassetteDeck.JPOP, Vector2(34, -24)],
		[CassetteDeck.ANIME, Vector2(56, -24)],
	]
	for ti in tt_items:
		tt_zone.items.append({
			"id": String(ti[0]), "count": 1, "pos": Vector2(ti[1]),
			"vel": Vector2.ZERO, "rot": randf_range(-0.12, 0.12), "vrot": 0.0,
			"lift": 0.0, "sx": 1.0, "sy": 1.0, "vsx": 0.0, "vsy": 0.0, "z_order": nz,
		})
		nz += 1
	inner_containers[1].next_z = nz

	# Small dynamic countertop pickups (z_offset = 12.6 sits cleanly above kitchen counter top at z = 11.0!)
	inner_pickups = [
		{"kind": "bottle", "name": "矿泉水", "local_pos": Vector2(-19.5, -13.0), "z_offset": 12.6, "collected": false},
		{"kind": "blueprint_rain", "name": "雨水收集蓝图", "local_pos": Vector2(-13.5, -13.0), "z_offset": 12.6, "collected": false},
		{"kind": "battery", "name": "干电池", "local_pos": Vector2(-7.5, -13.0), "z_offset": 12.6, "collected": false},
	]
	sync_world_positions()


# Runtime 3D-printer helper: stamps a furniture sprite-stack directly into the baked RV texture!
func stamp_prop_into_body(prop_tex: Texture2D, prop_slices: int, px_x: int, px_y: int, z_start: int = 0) -> void:
	if _body_img == null:
		_body_img = WorldData.TEX_RV_BODY_BAKED.get_image().duplicate()
	var p_img := prop_tex.get_image()
	var pw := int(p_img.get_width() / prop_slices)
	var ph := p_img.get_height()
	for zi in prop_slices:
		var tz := z_start + zi
		if tz >= 0 and tz < 48:
			_body_img.blend_rect(p_img, Rect2i(zi * pw, 0, pw, ph), Vector2i(tz * 210 + px_x, px_y))
	if _body_tex is ImageTexture:
		(_body_tex as ImageTexture).update(_body_img)
	else:
		_body_tex = ImageTexture.create_from_image(_body_img)


func to_world(local_p: Vector2) -> Vector2:
	return pos + local_p.rotated(angle)


func to_local(world_p: Vector2) -> Vector2:
	return (world_p - pos).rotated(-angle)


func sync_world_positions() -> void:
	for c in inner_containers:
		c.pos = to_world(Vector2(c.local_pos))
	for pk in inner_pickups:
		pk["pos"] = to_world(Vector2(pk.local_pos))


func is_point_inside(world_p: Vector2) -> bool:
	var lp := to_local(world_p)
	return lp.x > -49.0 and lp.x < 39.0 and absf(lp.y) < 19.5


func cabin_door_pos() -> Vector2:
	return to_world(Vector2(16.5, 21.0))


func cab_door_pos() -> Vector2:
	# Exterior driver-side cab door for direct board-and-drive entry!
	return to_world(Vector2(24.0, -22.0))


func water_tank_pos() -> Vector2:
	# Exterior rear-side clear rainwater tank mounted cleanly behind the entry door!
	return to_world(Vector2(-38.0, 25.0))


func turntable_world_pos() -> Vector2:
	return to_world(TURNTABLE_LOCAL_POS)


func place_turntable() -> bool:
	if turntable_placed:
		return false
	turntable_placed = true
	show_turntable_ghost = false
	squash = Vector2(1.03, 0.97)
	return true


func place_rain_blueprint() -> bool:
	if rain_mod_state != "none":
		return false
	rain_mod_state = "blueprint"
	rain_build_slots = {"scrap": 0, "pcb": 0, "sponge": 0}
	rain_build_clicks = 0
	squash = Vector2(1.03, 0.97)
	return true


func all_rain_materials_ready() -> bool:
	for k in RAIN_BUILD_REQ:
		if int(rain_build_slots.get(k, 0)) < int(RAIN_BUILD_REQ[k]):
			return false
	return true


func install_rain_collector() -> bool:
	if rain_mod_state == "built":
		return false
	rain_mod_state = "built"
	has_rain_collector = true
	sponge_durability = 100.0
	sponge_depleted_alerted = false
	rain_water = maxf(rain_water, 18.0)
	squash = Vector2(1.06, 0.94)
	return true


func replace_sponge() -> bool:
	if rain_mod_state != "built":
		return false
	sponge_durability = 100.0
	sponge_depleted_alerted = false
	return true


func tick_rain_and_water(dt: float, rain_intensity: float) -> bool:
	# Returns true on the exact frame sponge durability hits 0% so caller can toast an alert!
	var just_depleted := false
	if has_rain_collector and rain_intensity > 0.05 and sponge_durability > 0.0:
		rain_water = minf(100.0, rain_water + dt * 3.6 * rain_intensity)
		sponge_durability = maxf(0.0, sponge_durability - dt * 2.2 * rain_intensity)
		if sponge_durability <= 0.0 and not sponge_depleted_alerted:
			sponge_depleted_alerted = true
			just_depleted = true
	var accel := (speed - _prev_speed) / maxf(0.008, dt)
	_prev_speed = speed
	var slosh_drive := clampf(accel * 0.004 + steer * clampf(absf(speed) / 80.0, 0.0, 1.0) * 0.65, -0.85, 0.85)
	var sf := (slosh_drive - water_slosh) * 32.0 - water_vslosh * 3.4
	water_vslosh += sf * dt
	water_slosh = clampf(water_slosh + water_vslosh * dt, -0.75, 0.75)
	return just_depleted


func driver_seat_pos() -> Vector2:
	return to_world(Vector2(23.0, -11.0))


func is_in_transit() -> bool:
	return not transit_mode.is_empty()


func start_enter_transit(from_world: Vector2) -> void:
	door_open = true
	transit_mode = "enter"
	seat_state = "entering"
	transit_t = 0.0
	transit_dur = 0.40
	transit_start = from_world
	transit_mid = to_world(Vector2(14.5, 20.5))
	transit_end = to_world(Vector2(13.5, -0.5))


func start_exit_transit(from_world: Vector2) -> void:
	door_open = true
	transit_mode = "exit"
	seat_state = "exiting"
	transit_t = 0.0
	transit_dur = 0.38
	transit_start = from_world
	transit_mid = to_world(Vector2(14.5, 20.5))
	transit_end = to_world(Vector2(14.5, 31.5))


func start_cab_enter_transit(from_world: Vector2) -> void:
	# Direct exterior driver-side door entry -> smoothly hops straight into driver seat & starts driving!
	driving = false
	door_open = false
	transit_mode = "cab_enter"
	seat_state = "sitting_in"
	transit_t = 0.0
	transit_dur = 0.44
	transit_start = from_world
	transit_mid = to_world(Vector2(24.0, -23.0))
	transit_end = to_world(Vector2(24.0, -11.0))


func start_sit_in_transit(from_world: Vector2) -> void:
	driving = false
	door_open = false
	transit_mode = "sit_in"
	seat_state = "sitting_in"
	transit_t = 0.0
	transit_dur = 0.44
	transit_start = from_world
	transit_mid = to_world(Vector2(16.5, -4.5))
	transit_end = to_world(Vector2(24.0, -11.0))


func start_sit_out_transit() -> void:
	driving = false
	speed = 0.0
	transit_mode = "sit_out"
	seat_state = "standing_out"
	transit_t = 0.0
	transit_dur = 0.40
	transit_start = to_world(Vector2(24.0, -11.0))
	transit_mid = to_world(Vector2(16.5, -4.5))
	transit_end = to_world(Vector2(16.5, 1.0))


func tick_transit(delta: float) -> Dictionary:
	transit_t = minf(transit_dur, transit_t + delta)
	var u := clampf(transit_t / maxf(0.01, transit_dur), 0.0, 1.0)
	var cur_pos: Vector2
	var move_dir: Vector2
	if u < 0.45:
		var k := u / 0.45
		var s := k * k * (3.0 - 2.0 * k)
		cur_pos = transit_start.lerp(transit_mid, s)
		move_dir = (transit_mid - transit_start).normalized()
	else:
		var k := (u - 0.45) / 0.55
		var s := k * k * (3.0 - 2.0 * k)
		cur_pos = transit_mid.lerp(transit_end, s)
		move_dir = (transit_end - transit_mid).normalized()

	player_scale = 1.0
	var is_sitting := false
	if transit_mode == "enter":
		_step_roof_fade(delta, 0.0, 2.2)
		seat_z_offset = 0.0
		seat_spacing_mul = 1.0
	elif transit_mode == "exit":
		_step_roof_fade(delta, 1.0, 2.0)
		seat_z_offset = 0.0
		seat_spacing_mul = 1.0
	elif transit_mode == "sit_in" or transit_mode == "cab_enter":
		# Step up to seat (0..0.45), then hop/settle onto captain's chair cushion & grip wheel (0.45..1.0)!
		var sit_k := clampf((u - 0.45) / 0.55, 0.0, 1.0)
		var sit_s := sit_k * sit_k * (3.0 - 2.0 * sit_k)
		seat_z_offset = lerpf(0.0, 4.4, sit_s) + sin(sit_k * PI) * 2.2
		seat_spacing_mul = lerpf(1.0, 0.76, sit_s)
		is_sitting = sit_k > 0.35
		_step_roof_fade(delta, 1.0 if transit_mode == "cab_enter" else 0.0, 2.2)
	elif transit_mode == "sit_out":
		# Stand up cleanly from captain's chair (0..0.45), then step back into central aisle (0.45..1.0)!
		var stand_k := clampf(u / 0.45, 0.0, 1.0)
		var stand_s := stand_k * stand_k * (3.0 - 2.0 * stand_k)
		seat_z_offset = lerpf(4.4, 0.0, stand_s) + sin(stand_k * PI) * 1.8
		seat_spacing_mul = lerpf(0.76, 1.0, stand_s)
		is_sitting = stand_k < 0.55
		_step_roof_fade(delta, 0.0, 2.2)

	var done := (u >= 1.0)
	var finished_mode := transit_mode if done else ""
	if done:
		if transit_mode == "enter":
			door_open = false
			seat_state = "none"
		elif transit_mode == "exit":
			door_open = false
			seat_state = "none"
		elif transit_mode == "sit_in" or transit_mode == "cab_enter":
			driving = true
			seat_state = "seated"
			seat_z_offset = 4.4
			seat_spacing_mul = 0.76
			squash = Vector2(1.04, 0.96)
		elif transit_mode == "sit_out":
			seat_state = "none"
			seat_z_offset = 0.0
			seat_spacing_mul = 1.0
		transit_mode = ""
	return {
		"pos": cur_pos, "dir": move_dir, "done": done,
		"finished_mode": finished_mode, "is_sitting": is_sitting, "u": u,
	}


# Solid exclusion zone so zombies & citizens can NEVER enter or spawn inside the RV area!
func blocks_npc(world_p: Vector2, rad: float) -> bool:
	var lp := to_local(world_p)
	return absf(lp.x) < (HALF_LEN + rad + 2.0) and absf(lp.y) < (HALF_WID + rad + 2.0)


func collides_world(world_p: Vector2, rad: float) -> bool:
	if driving or is_in_transit():
		return false
	var lp := to_local(world_p)
	if absf(lp.x) > (HALF_LEN + rad + 2.0) or absf(lp.y) > (HALF_WID + rad + 2.0):
		return false
	for r in wall_colliders:
		if r.grow(rad).has_point(lp):
			return true
	if not door_open:
		if Rect2(10.5, 18.0, 12.0, 4.5).grow(rad).has_point(lp):
			return true
	for r in prop_colliders:
		if r.grow(rad).has_point(lp):
			return true
	return false


func enter_driving() -> void:
	driving = true
	door_open = false
	transit_mode = ""
	seat_state = "seated"
	seat_z_offset = 4.4
	seat_spacing_mul = 0.76
	player_scale = 1.0
	squash = Vector2(1.04, 0.96)


func exit_driving_to_interior() -> Vector2:
	driving = false
	speed = 0.0
	seat_state = "none"
	seat_z_offset = 0.0
	seat_spacing_mul = 1.0
	player_scale = 1.0
	sync_world_positions()
	return to_world(Vector2(16.5, 0.0))


func driver_seated_world_pos() -> Vector2:
	return to_world(Vector2(24.0, -11.0))


func _step_roof_fade(dt: float, goal: float, rate: float = 2.15) -> void:
	roof_t = move_toward(roof_t, goal, dt * rate)
	# Silky cubic smoothstep S-curve (zero abrupt pop at start or end!)
	roof_alpha = roof_t * roof_t * (3.0 - 2.0 * roof_t)


func tick_visuals(delta: float, player_pos: Vector2) -> void:
	var dt := minf(delta, 0.05)
	door_angle = lerpf(door_angle, 1.45 if door_open else 0.0, minf(1.0, dt * 8.5))
	player_scale = 1.0
	if not is_in_transit():
		var inside := (not driving) and is_point_inside(player_pos)
		_step_roof_fade(dt, 0.0 if inside else 1.0, 2.05)
	squash = squash.lerp(Vector2.ONE, minf(1.0, dt * 11.0))
	suspension_lean = suspension_lean.lerp(Vector2.ZERO, minf(1.0, dt * 8.0))
	sync_world_positions()


static func pickup_visual(kind: String) -> Dictionary:
	var cid := "water" if kind == "bottle" else kind
	if not ItemCatalog.SPECS.has(cid):
		cid = "battery"
	var colors := {
		"cassette_player": Color("#c2c6ad"), "cassette_red": Color("#c2c6ad"), "cassette_ash": Color("#88b8a7"), "cassette_home": Color("#d59c46"), "cassette_elegy": Color("#b88246"), "cassette_neon": Color("#8d5cc9"), "cassette_alley": Color("#8ab5a4"), "cassette_mist": Color("#7c93a3"), "cassette_ferry": Color("#3d628c"), "cassette_requiem": Color("#b84735"), "cassette_guofeng": Color("#497a71"), "cassette_mandopop": Color("#b5653a"), "cassette_country": Color("#b38246"), "cassette_blues": Color("#345082"), "cassette_jpop": Color("#c9698b"), "cassette_anime": Color("#3b7ec2"), "cassette_blue": Color("#c2c6ad"),
		"water": Color("8cd8f8"), "ammo": Color("f0ce68"), "ammo_box": Color("f0ce68"),
		"flashlight": Color("b8d8f0"), "revolver": Color("f6d878"), "blueprint_rain": Color("68b8f8"),
		"scrap": Color("c89872"), "pcb": Color("62d288"), "moutai": Color("f64646"),
		"gold_bar": Color("f64646"), "sponge": Color("f2dc78"), "manual_water": Color("e6d8b4"),
		"battery": Color("e8a864"), "lockpick": Color("8ad890"),
	}
	var spec: Dictionary = ItemCatalog.spec(cid)
	var disp_name := "蓄水说明书" if cid == "manual_water" else String(spec.get("name", cid))
	return {
		"tex": ItemCatalog.world_tex(cid), "slices": ItemCatalog.world_slices(cid),
		"ui_tex": ItemCatalog.hd_tex(cid), "ui_slices": ItemCatalog.hd_slices(cid),
		"id": cid, "name": disp_name,
		"stack": cid in ["water", "scrap"],
		"col": colors.get(cid, Color("e8a864")),
	}


func get_visual_pitch(cam_angle: float) -> float:
	return -slope_vec.dot(Vector2.RIGHT.rotated(cam_angle)) * 1.45


func get_draw_angle(cam_angle: float) -> float:
	return angle + get_visual_pitch(cam_angle)


func get_draw_lean() -> Vector2:
	return suspension_lean - slope_vec * 9.5


func append_draw_items(
	draw_items: Array[Dictionary],
	layer_spacing: float,
	hovered_interact: Dictionary,
	active_search: Dictionary,
	player_pos: Vector2,
	_cam_angle: float = 0.0
) -> void:
	var inside := is_point_inside(player_pos) and not driving
	# Camera-aware 2.5D ramp slope pitching (single source of truth shared with hit-testing!):
	var draw_ang := get_draw_angle(_cam_angle)
	var draw_lean := get_draw_lean()

	# 1. ONE single 3D-printer-baked RV hull + ALL static furniture (zero inter-furniture sorting bugs!)
	draw_items.append({
		"contact_size": Vector2(114.0, 56.0),
		"tex": _body_tex, "painted": true, "slices": 48, "rows": 1, "row": 0,
		"pos": pos, "rot": draw_ang, "scale": squash * RV_SCALE,
		"spacing_mul": RV_SP_MUL, "flash": 0.0, "outline": 0.0,
		"lean_vec": draw_lean, "z_offset": terrain_z, "shadow_slice": 2, "lod_step": 1, "_depth": 0.0,
	})

	VehicleVisuals.append_wheels(
		draw_items, pos, draw_ang, squash, terrain_z, draw_lean,
		47.0 * RV_SP_MUL * RV_SCALE * layer_spacing * squash.y, layer_spacing,
		Vector2(30, -32), 21.2, TIRE_RADIUS, 4.4, steer * 0.48, wheel_phase
	)

	# 2. Hinged Side Entry Door (matches exact body lean slope per height slice -> zero gap when driving!)
	var door_hinge := Vector2(10.5, 21.0)
	var door_local := door_hinge + Vector2(6.0, 0.0).rotated(door_angle)
	var door_hov := (String(hovered_interact.get("kind", "")) == "rv_door")
	draw_items.append({
		"tex": WorldData.TEX_RV_DOOR, "painted": true, "slices": 40, "rows": 1, "row": 0,
		"pos": to_world(door_local), "rot": draw_ang + door_angle, "scale": squash * RV_SCALE,
		"spacing_mul": RV_SP_MUL, "flash": 0.0, "outline": 1.0 if door_hov else 0.0,
		"lean_vec": draw_lean * (40.0 / 48.0), "z_offset": terrain_z, "shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
	})

	# 3. Hover-ONLY highlight overlay for baked interactive furniture (clean, never clutters adjacent props!)
	if inside:
		var h_kind := String(hovered_interact.get("kind", ""))
		if h_kind == "rv_driver_seat":
			draw_items.append(_make_hover_overlay(WorldData.TEX_RV_SEAT, 32, Vector2(23.0, -11.0), 0.0, draw_ang, draw_lean))
		else:
			for cont in inner_containers:
				var is_hov: bool = (h_kind == "container" and hovered_interact.get("ref") == cont)
				var is_searching: bool = (not active_search.is_empty() and active_search.get("container") == cont)
				if is_hov or is_searching:
					draw_items.append(_make_hover_overlay(cont.tex_closed, int(cont.world_slices), Vector2(cont.local_pos), 0.12 if is_searching else 0.0, draw_ang, draw_lean))

	# 4. Small dynamic pickups inside the RV (move with RV in local coords; hidden when roof is fully closed!)
	if roof_alpha < 0.99:
		for pk in inner_pickups:
			if pk.collected:
				continue
			var pk_world := to_world(Vector2(pk.local_pos))
			var is_hov_pk: bool = (String(hovered_interact.get("kind", "")) == "rv_pickup" and hovered_interact.get("ref") == pk)
			var vis := pickup_visual(String(pk.kind))
			draw_items.append({
				"tex": vis.tex, "slices": int(vis.slices), "rows": 1, "row": 0,
				"pos": pk_world, "rot": angle + 0.25, "scale": Vector2.ONE,
				"spacing_mul": 1.0, "flash": 0.0, "outline": 1.0 if is_hov_pk else 0.0,
				"lean_vec": Vector2.ZERO, "z_offset": terrain_z + float(pk.z_offset),
				"no_shadow": true, "shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
			})
		# 4c. Turntable blueprint hologram OR placed walnut turntable on RV countertop!
		if turntable_placed or show_turntable_ghost:
			var is_tt_bp := not turntable_placed
			var tt_hov := (String(hovered_interact.get("kind", "")) == "rv_turntable")
			draw_items.append({
				"tex": ItemCatalog.world_tex(TurntableDeck.PLAYER),
				"slices": ItemCatalog.world_slices(TurntableDeck.PLAYER),
				"rows": 1, "row": 0,
				"pos": turntable_world_pos(), "rot": angle, "scale": Vector2.ONE,
				"spacing_mul": 1.0, "flash": 0.0,
				"outline": 1.0 if (tt_hov and not is_tt_bp) else 0.0,
				"holo": 1.0 if is_tt_bp else 0.0, "no_shadow": true,
				"lean_vec": Vector2.ZERO, "z_offset": terrain_z + TURNTABLE_Z,
				"shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
			})

	# 5. Fading Class-C Roof + Cab-Over Bunk Overhang
	# Anchors base to body top's exact suspension_lean offset (suspension_lean * 5.0) & flush z=47 so body+roof move as ONE rigid piece!
	if roof_alpha > 0.004:
		draw_items.append({
			"tex": WorldData.TEX_RV_ROOF, "painted": true, "slices": 18, "rows": 1, "row": 0,
			"pos": pos + draw_lean * 5.0, "rot": draw_ang, "scale": squash * RV_SCALE,
			"spacing_mul": RV_SP_MUL, "flash": 0.0, "outline": 0.0,
			"lean_vec": draw_lean * (18.0 / 48.0), "shadow_slice": 0, "lod_step": 1,
			"z_offset": terrain_z + 47.0 * RV_SP_MUL * RV_SCALE * layer_spacing, "opacity": roof_alpha,
			"depth_bias": 48.0, "_depth": 0.0,
		})
		# 5b. Blueprint Ghost OR Built Wasteland Roof Rain Catchment Gutter + Funnel!
		if rain_mod_state != "none":
			var is_bp := (rain_mod_state == "blueprint")
			draw_items.append({
				"tex": WorldData.TEX_RV_MOD_RAIN_ROOF, "slices": 12, "rows": 1, "row": 0,
				"pos": pos + draw_lean * 5.6, "rot": draw_ang, "scale": squash * RV_SCALE,
				"spacing_mul": RV_SP_MUL, "flash": 0.0, "outline": 0.0,
				"holo": 1.0 if is_bp else 0.0, "no_shadow": is_bp,
				"lean_vec": draw_lean * (12.0 / 48.0), "shadow_slice": 0, "lod_step": 1,
				"z_offset": terrain_z + 55.0 * RV_SP_MUL * RV_SCALE * layer_spacing, "opacity": roof_alpha,
				"depth_bias": 56.0, "_depth": 0.0,
			})

	# 6. Blueprint Ghost OR Built Wasteland External Clear Water Tank + Scrap Cradle + Brass Spigot!
	if rain_mod_state != "none":
		var is_bp_t := (rain_mod_state == "blueprint")
		var hk := String(hovered_interact.get("kind", ""))
		var tank_hov := (hk == "rv_water_tank" or hk == "rv_blueprint_site")
		draw_items.append({
			"tex": WorldData.TEX_RV_MOD_WATER_TANK, "slices": 36, "rows": 1, "row": 0,
			"pos": water_tank_pos(), "rot": angle, "scale": squash * RV_SCALE,
			"spacing_mul": RV_SP_MUL, "flash": 0.0, "outline": 1.0 if tank_hov else 0.0,
			"holo": 1.0 if is_bp_t else 0.0, "no_shadow": is_bp_t,
			"lean_vec": suspension_lean * (36.0 / 48.0), "shadow_slice": 0 if is_bp_t else 1, "lod_step": 1,
			"z_offset": terrain_z + 2.0, "_depth": 0.0,
		})


func _make_hover_overlay(tex: Texture2D, slices: int, local_p: Vector2, flash: float, draw_ang: float = angle, draw_lean: Vector2 = suspension_lean) -> Dictionary:
	return {
		"tex": tex, "slices": slices, "rows": 1, "row": 0,
		"pos": to_world(local_p), "rot": draw_ang, "scale": squash * RV_SCALE,
		"spacing_mul": RV_SP_MUL, "flash": flash, "outline": 1.0, "outline_only": true,
		"lean_vec": draw_lean * (float(slices) / 48.0), "z_offset": terrain_z, "no_shadow": true, "shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
	}


func tick_driving(delta: float, world: WorldData, crowd: CrowdSystem, combat: CombatSystem, renderer: StackRenderer2D) -> Dictionary:
	var hitstop := 0.0
	var shake := 0.0
	var shake_dir := Vector2.ZERO

	var throttle := Input.get_axis("walk_down", "walk_up")
	var steer_in := Input.get_axis("walk_left", "walk_right")
	var handbrake := Input.is_physical_key_pressed(KEY_SPACE)

	if handbrake:
		speed = move_toward(speed, 0.0, BRAKE * 1.35 * delta)
	elif throttle > 0.05:
		if speed < 0.0:
			speed = move_toward(speed, 0.0, BRAKE * delta)
		else:
			speed = move_toward(speed, MAX_FWD, ACCEL * throttle * delta)
	elif throttle < -0.05:
		if speed > 0.0:
			speed = move_toward(speed, 0.0, BRAKE * delta)
		else:
			speed = move_toward(speed, MAX_REV, ACCEL * 0.72 * absf(throttle) * delta)
	else:
		speed *= exp(-delta * 2.5)
		if absf(speed) < 2.0:
			speed = 0.0

	steer = lerpf(steer, steer_in, minf(1.0, delta * 9.5))
	var spd_abs := absf(speed)
	if spd_abs > 2.5:
		var turn_fac := clampf(spd_abs / 42.0, 0.30, 1.0) * (1.0 if speed >= 0.0 else -1.0)
		var turn_rate := 2.35 if handbrake else 1.85
		var cand_angle := wrapf(angle + steer * turn_rate * turn_fac * delta, -PI, PI)
		if not _hits_world(pos, cand_angle, world):
			angle = cand_angle
		else:
			# Try a gentle lateral nudge away from wall so turning near curbs NEVER jams the hull!
			var side_try := Vector2(-sin(angle), cos(angle))
			var nudged := false
			for sgn in [-1.0, 1.0]:
				var np: Vector2 = pos + side_try * (float(sgn) * 2.2)
				if not _hits_world(np, cand_angle, world):
					pos = np
					angle = cand_angle
					nudged = true
					break
			if not nudged and _hits_world(pos, angle, world):
				# Already overlapping: allow turning if it reduces overlap count!
				if _overlap_score(pos, cand_angle, world) <= _overlap_score(pos, angle, world):
					angle = cand_angle

	var fwd := Vector2.RIGHT.rotated(angle)
	var side := Vector2(-fwd.y, fwd.x)
	var pitch_lean := -fwd * clampf(throttle * 0.85, -0.8, 0.8)
	var roll_lean := side * (steer * clampf(spd_abs / 85.0, 0.0, 1.0) * 1.45)
	suspension_lean = suspension_lean.lerp(pitch_lean + roll_lean, minf(1.0, delta * 10.0))

	# Smooth anti-jam capsule sliding collision (allows sliding along walls & effortless unstuck recovery!)
	var wheel_start := pos
	var step := fwd * speed * delta
	var cur_ov := _overlap_score(pos, angle, world)
	var target_p := pos + step
	if not _hits_world(target_p, angle, world) or (cur_ov > 0 and _overlap_score(target_p, angle, world) < cur_ov):
		pos = target_p
	else:
		var moved := false
		var nx := pos + Vector2(step.x, 0.0)
		if absf(step.x) > 0.001 and (not _hits_world(nx, angle, world) or (cur_ov > 0 and _overlap_score(nx, angle, world) < cur_ov)):
			pos.x = nx.x
			moved = true
		var ny := pos + Vector2(0.0, step.y)
		if absf(step.y) > 0.001 and (not _hits_world(ny, angle, world) or (cur_ov > 0 and _overlap_score(ny, angle, world) < cur_ov)):
			pos.y = ny.y
			moved = true
		if moved:
			# Smooth wall scrape: keep most momentum so RV glides past obstacles instead of snagging!
			speed *= 0.90
		else:
			# Try slight lateral slide along vehicle side axis before stopping
			var slid := false
			for sgn in [-1.0, 1.0]:
				var sp: Vector2 = pos + step * 0.65 + side * (float(sgn) * 3.0)
				if not _hits_world(sp, angle, world):
					pos = sp
					speed *= 0.82
					slid = true
					break
			if not slid:
				speed *= 0.25
				if spd_abs > 18.0:
					shake = maxf(shake, 2.2)

	wheel_phase = VehicleVisuals.advance_wheel_phase(wheel_phase, (pos - wheel_start).dot(fwd), TIRE_RADIUS)

	if spd_abs > 28.0 and randf() < delta * (26.0 if handbrake else 12.0):
		var rear_l := pos + Vector2(-34.0, -18.0).rotated(angle)
		var rear_r := pos + Vector2(-34.0, 18.0).rotated(angle)
		for rp in [rear_l, rear_r]:
			renderer.particles.append({
				"pos": rp, "vel": -fwd * randf_range(12.0, 28.0) + Vector2(randf_range(-8, 8), randf_range(-8, 8)),
				"z": 2.0, "vz": randf_range(6.0, 14.0), "drag": 4.0, "grav": 18.0,
				"life": 0.36, "max_life": 0.36, "size": 2.4,
				"col": Color(0.58, 0.56, 0.52, 0.45), "base_a": 0.45,
			})

	if _blood_tread_t > 0.0 and spd_abs > 16.0:
		_blood_tread_t -= delta
		if randf() < delta * 28.0:
			for wy in [-16.0, 16.0]:
				if renderer.blood_pools.size() >= 84:
					renderer.blood_pools.pop_front()
				renderer.blood_pools.append({
					"pos": pos + Vector2(-32.0, wy).rotated(angle),
					"radius": 1.6, "target_r": randf_range(2.2, 3.0),
				})

	if spd_abs >= 20.0:
		for actor in crowd.residents:
			var ap: Vector2 = actor.pos
			var local: Vector2 = (ap - pos).rotated(-angle)
			if absf(local.x) < (HALF_LEN + 3.5) and absf(local.y) < (HALF_WID + 3.0):
				if actor.fallen and float(actor.get("crushed_cd", 0.0)) > 0.0:
					continue
				var side_sign := 1.0 if local.y >= 0.0 else -1.0
				if not actor.fallen and spd_abs >= 60.0:
					var launch_dir := (fwd * 0.78 + side * side_sign * 0.62).normalized()
					actor.hp = 0
					actor.fallen = true
					actor.fall_t = 0.0
					actor.knock_vel = launch_dir * clampf(spd_abs * 2.2, 130.0, 260.0)
					actor.squash = Vector2(1.42, 0.62)
					actor.lean = launch_dir * 3.0
					actor.crushed_cd = 0.45
					if randf() < 0.65:
						crowd.spawn_gib(WorldData.TEX_GIB_ARM if randf() < 0.5 else WorldData.TEX_GIB_LEG, ap, launch_dir * 95.0, 9.0)
					_spawn_roadkill_blood(ap, launch_dir, renderer, 14)
					squash = Vector2(0.96, 1.05)
					hitstop = maxf(hitstop, 0.026)
					shake = maxf(shake, 4.8)
					shake_dir = launch_dir
					combat.play_sfx(CombatSystem.SFX_SHOTS[2], -7.0, 0.25)
					crowd.alert(pos, 180.0, false)
				else:
					actor.hp = 0
					actor.fallen = true
					actor.fall_t = 0.25
					actor.spacing = 0.14
					actor.knock_vel = fwd * speed * 0.35
					actor.crushed_cd = 0.65
					_blood_tread_t = 0.65
					_spawn_roadkill_blood(ap, fwd * signf(speed), renderer, 10)
					for k in 3:
						if renderer.blood_pools.size() >= 84:
							renderer.blood_pools.pop_front()
						renderer.blood_pools.append({
							"pos": ap + fwd * float(k - 1) * 4.5 + Vector2(randf_range(-2, 2), randf_range(-2, 2)),
							"radius": 2.4, "target_r": randf_range(4.2, 6.2),
						})
					squash = Vector2(1.05, 0.95)
					shake = maxf(shake, 3.2)
					shake_dir = fwd
					combat.play_sfx(CombatSystem.SFX_SHOTS[2], -10.5, 0.30)

	for actor in crowd.residents:
		if float(actor.get("crushed_cd", 0.0)) > 0.0:
			actor.crushed_cd = maxf(0.0, float(actor.crushed_cd) - delta)

	sync_world_positions()
	return {"hitstop": hitstop, "shake": shake, "shake_dir": shake_dir}


func _hits_world(test_pos: Vector2, test_angle: float, world: WorldData) -> bool:
	# Rounded 3-circle capsule hull (front / center / rear) — zero sharp-corner snagging!
	var fwd := Vector2.RIGHT.rotated(test_angle)
	for ax in [-28.0, 0.0, 28.0]:
		var probe: Vector2 = test_pos + fwd * ax
		if world.collides(probe, 15.0, road_layer) or (road_layer == 0 and world.chunks.apartment_at(probe, 15.0) != null):
			return true
	return false


func _overlap_score(test_pos: Vector2, test_angle: float, world: WorldData) -> int:
	var fwd := Vector2.RIGHT.rotated(test_angle)
	var score := 0
	for ax in [-28.0, 0.0, 28.0]:
		var probe: Vector2 = test_pos + fwd * ax
		if world.collides(probe, 15.0, road_layer) or (road_layer == 0 and world.chunks.apartment_at(probe, 15.0) != null):
			score += 1
	return score


func _spawn_roadkill_blood(p: Vector2, dir: Vector2, renderer: StackRenderer2D, count: int) -> void:
	for _i in count:
		renderer.particles.append({
			"pos": p + Vector2(randf_range(-3, 3), randf_range(-3, 3)),
			"vel": dir.rotated(randf_range(-0.9, 0.9)) * randf_range(30.0, 95.0),
			"z": randf_range(4.0, 12.0), "vz": randf_range(24.0, 68.0),
			"drag": 4.2, "grav": 165.0, "life": randf_range(0.28, 0.52), "max_life": 0.52,
			"size": randf_range(1.6, 2.8),
			"col": Color(0.56, 0.04, 0.05, 0.95) if randf() < 0.6 else Color(0.36, 0.02, 0.03, 0.95),
			"base_a": 0.95,
		})
