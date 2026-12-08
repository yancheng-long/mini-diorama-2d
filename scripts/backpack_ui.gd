class_name BackpackUI
extends Control

# FIELD GEAR Free-Form Physics Rummaging Backpack UI + Bongo-Cat Live Portrait:
# - True shaped military canvas rucksack (top carry handle, straps, brass buckles, hinging curved flap, zipper)
# - ZERO grid! Free-form open cloth pouch with 3x HD pixel-stacked items, elastic chain-reaction collisions & Q-elastic springs
# - Left Panel: Live player status (HP, state) + Bongo-Cat-style pixel character whose hands & head track your rummaging live!
# - Dynamic capacity bar appears when dragging in/out; dragging outside the backpack drops the item right onto the 2D map!

signal closed
signal item_used(item_id: String)
signal item_dropped_to_world(item_id: String, item_name: String, count: int)
signal box_tapped(opened: bool)
signal hotbar_modified
signal container_item_taken(item_id: String, count: int)
signal container_item_stored(item_id: String, count: int)
signal container_zone_revealed

var try_load_revolver_cb: Callable = Callable()
var try_load_battery_cb: Callable = Callable()

const MAX_CAPACITY := 10
const BELT_SLOT := 44.0
const BELT_GAP := 6.0

# 3x HD item specs (size cost, collision radius, HD texture, layers, usable, caliber)
const ITEM_SPECS := {
	"revolver":   {"vol": 2, "radius": 34.0, "hd_slices": 12, "hd_scale": 2.35, "usable": false, "caliber": ".38", "name": ".38 左轮手枪"},
	"water":      {"vol": 1, "radius": 24.0, "hd_slices": 15, "hd_scale": 2.45, "usable": true,  "caliber": "",    "name": "矿泉水"},
	"ammo_box":   {"vol": 1, "radius": 25.0, "hd_slices": 10, "hd_scale": 2.35, "usable": false, "caliber": ".38", "name": ".38 弹药盒"},
	"ammo":       {"vol": 0, "radius": 15.0, "hd_slices": 10, "hd_scale": 2.10, "usable": false, "caliber": ".38", "name": ".38 子弹"},
	"flashlight": {"vol": 1, "radius": 26.0, "hd_slices": 10, "hd_scale": 2.30, "usable": false, "caliber": "",    "name": "手电筒"},
	"battery":    {"vol": 0, "radius": 15.0, "hd_slices": 10, "hd_scale": 2.05, "usable": false, "caliber": "",    "name": "干电池"},
}

# Outfit color palettes matching WorldData.TEX_OUTFITS[0..5] for the Bongo-Cat portrait!
const OUTFIT_COLORS := [
	{"shirt": Color("8a2b28"), "dark": Color("581b19"), "hair": Color("241c18"), "skin": Color("d6a484")},
	{"shirt": Color("3a5c7a"), "dark": Color("243b50"), "hair": Color("1e1c20"), "skin": Color("d8aa8a")},
	{"shirt": Color("4a6244"), "dark": Color("2e3f2a"), "hair": Color("3c281c"), "skin": Color("d4a282")},
	{"shirt": Color("6a5274"), "dark": Color("44324c"), "hair": Color("201818"), "skin": Color("dcb092")},
	{"shirt": Color("9a7438"), "dark": Color("644a22"), "hair": Color("2a2018"), "skin": Color("d29e7e")},
	{"shirt": Color("383c44"), "dark": Color("22262c"), "hair": Color("18181a"), "skin": Color("d6a686")},
]

var is_open: bool = false
var pouch_items: Array[Dictionary] = []  # {uid, id, name, tex, slices, hd_tex, hd_slices, pos, vel, rot, vrot, radius, sx, sy, vsx, vsy, lift_z}
var _next_uid: int = 1
var _hotbar: StackedHotbar

# Live player, revolver & flashlight status fed from game_main
var player_health: int = 100
var player_outfit_idx: int = 0
var player_has_revolver: bool = false
var revolver_ammo: int = 6
var revolver_max: int = 6
var player_has_flashlight: bool = false
var fl_has_battery: bool = false
var fl_battery_pct: float = 0.0

# Seamless open/close animation state
var _open_t: float = 0.0
var _open_vel: float = 0.0
var _cap_alpha: float = 0.0
var _font: Font

# Physics & drag state
var _dragging: Dictionary = {}   # {source:"pouch"|"belt", orig_slot:int, item:Dict, prev_mouse:Vector2, start_mouse:Vector2}
var _mouse_pos: Vector2 = Vector2.ZERO
var _bag_rect: Rect2 = Rect2()
var _pouch_rect: Rect2 = Rect2()
var _left_rect: Rect2 = Rect2()
var _belt_rects: Array[Rect2] = []
var _bag_sparks: Array[Dictionary] = []

# Silky Side-View Magnified Revolver + Left Swing-Out Cylinder loading showcase state!
var _rev_inspect_t: float = 0.0
var _rev_inspect_vel: float = 0.0
var _cyl_swing_t: float = 0.0
var _cyl_swing_vel: float = 0.0
var _cyl_rot_cur: float = 0.0
var _cyl_rot_goal: float = 0.0
var _cyl_rot_vel: float = 0.0
var _rev_hold_t: float = 0.0
var _rev_kick: float = 0.0
var _rev_vkick: float = 0.0
var _insert_bullet_t: float = 0.0
var _rev_showcase_rect: Rect2 = Rect2()

# Unified Side-View Magnified Flashlight + Unscrewing Left Tail-Cap Battery Bay showcase!
var _fl_inspect_t: float = 0.0
var _fl_inspect_vel: float = 0.0
var _fl_cap_t: float = 0.0
var _fl_cap_vel: float = 0.0
var _fl_hold_t: float = 0.0
var _fl_kick: float = 0.0
var _fl_vkick: float = 0.0
var _insert_bat_t: float = 0.0
var _fl_showcase_rect: Rect2 = Rect2()

# Bongo-Cat full-body rummaging + mouse-follow 3D backpack tilt state
var _char_hand_norm: Vector2 = Vector2(0.0, 0.0)   # (-1..1, -1..1) tracks dragged item inside bag!
var _char_hand_cur: Vector2 = Vector2(0.0, 0.0)
var _char_bounce: float = 0.0
var _char_vbounce: float = 0.0
var _char_toss_t: float = 0.0
var _char_toss_kick: float = 0.0
var _char_rummage_e: float = 0.0
var _char_r_hand_pos: Vector2 = Vector2.ZERO
var _toss_fx: Array[Dictionary] = []               # Low-poly tossed items arcing out of the character's hand!
var _bag_tilt: Vector2 = Vector2.ZERO              # Smooth mouse-follow 2.5D parallax tilt!
var _anim_clock: float = 0.0

# Right-side 3x HD Searchable Container panel state
var active_container: Dictionary = {}
var _container_rect: Rect2 = Rect2()
var _container_zone_rects: Array[Rect2] = []
var _container_tilt: Vector2 = Vector2.ZERO
var _container_shake: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func bind_hotbar(hb: StackedHotbar) -> void:
	_hotbar = hb


func set_player_state(hp: int, outfit_idx: int, has_rev: bool = false, rev_ammo: int = 6, rev_max: int = 6, has_fl: bool = false, has_bat: bool = false, bat_pct: float = 0.0) -> void:
	player_health = hp
	player_outfit_idx = outfit_idx
	player_has_revolver = has_rev
	revolver_ammo = rev_ammo
	revolver_max = maxi(1, rev_max)
	player_has_flashlight = has_fl
	fl_has_battery = has_bat
	fl_battery_pct = clampf(bat_pct, 0.0, 100.0)


func open_bag() -> void:
	if is_open:
		return
	is_open = true
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_dragging = {}
	_open_vel = 2.6
	_char_vbounce += 4.5
	# Give items a subtle lively jostle as the backpack flops open!
	for it in pouch_items:
		it.vel += Vector2(randf_range(-45, 45), randf_range(-35, 45))
		it.vrot += randf_range(-3.0, 3.0)
		it.vsx += 2.2
		it.vsy -= 2.2
	queue_redraw()


func open_with_container(container: Dictionary) -> void:
	active_container = container
	_container_zone_rects.clear()
	_container_shake = 2.5
	SearchableContainer.ensure_active_zone_searching(active_container)
	if is_open:
		_char_vbounce += 4.0
		queue_redraw()
	else:
		open_bag()


func close_bag() -> void:
	if not is_open:
		return
	_cancel_drag()
	is_open = false
	active_container = {}
	_container_rect = Rect2()
	_container_zone_rects.clear()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	closed.emit()
	queue_redraw()


func toggle_bag() -> void:
	if is_open:
		close_bag()
	else:
		open_bag()


func get_open_progress() -> float:
	return clampf(_open_t, 0.0, 1.0)


func get_watch_dock_pos() -> Vector2:
	# Dock the smartwatch cleanly right beside the open backpack & crouching character!
	if _left_rect.size.x > 10.0:
		return Vector2(_left_rect.position.x - 42.0, _left_rect.get_center().y + 18.0)
	return Vector2.ZERO


func used_capacity() -> int:
	var total := 0
	for it in pouch_items:
		var spec: Dictionary = ITEM_SPECS.get(String(it.id), {"vol": 1})
		total += int(spec.vol)
	return total


func can_add_item(item_id: String) -> bool:
	var spec: Dictionary = ITEM_SPECS.get(item_id, {"vol": 1})
	return used_capacity() + int(spec.vol) <= MAX_CAPACITY


func _hd_tex_for(item_id: String, fallback: Texture2D) -> Texture2D:
	if item_id == "revolver":
		return WorldData.TEX_UI_REVOLVER_HD
	if item_id == "water":
		return WorldData.TEX_UI_WATER_HD
	if item_id == "ammo_box":
		return WorldData.TEX_UI_AMMO_BOX_HD
	if item_id == "ammo":
		return WorldData.TEX_UI_AMMO_HD
	if item_id == "flashlight":
		return WorldData.TEX_UI_FLASHLIGHT_HD
	if item_id == "battery":
		return WorldData.TEX_UI_BATTERY_HD
	return fallback


func _world_tex_for(item_id: String) -> Texture2D:
	match item_id:
		"revolver": return WorldData.TEX_REVOLVER
		"water": return WorldData.TEX_BOTTLE
		"ammo_box": return WorldData.TEX_AMMO_BOX
		"ammo": return WorldData.TEX_UI_AMMO_HD
		"flashlight": return WorldData.TEX_FLASHLIGHT
		"battery": return WorldData.TEX_BATTERY
	return WorldData.TEX_BOTTLE


func _world_slices_for(item_id: String) -> int:
	match item_id:
		"revolver": return 4
		"water": return 5
		"ammo_box": return 4
		"ammo": return 10
		"flashlight": return 3
		"battery": return 4
	return 4


func _is_stackable_item(item_id: String) -> bool:
	return item_id in ["water", "ammo", "ammo_box", "battery"]


func add_pouch_item(item_id: String, item_name: String, tex: Texture2D, slices: int, drop_local: Vector2 = Vector2.INF) -> bool:
	if not can_add_item(item_id):
		return false
	var spec: Dictionary = ITEM_SPECS.get(item_id, {"vol": 1, "radius": 24.0, "hd_slices": slices, "hd_scale": 2.4})
	_next_uid += 1
	var spawn_p := drop_local
	if spawn_p == Vector2.INF:
		spawn_p = Vector2(randf_range(-52.0, 52.0), randf_range(-40.0, 44.0))
	pouch_items.append({
		"uid": _next_uid, "id": item_id, "name": item_name,
		"tex": tex, "slices": slices,
		"hd_tex": _hd_tex_for(item_id, tex), "hd_slices": int(spec.hd_slices),
		"pos": spawn_p, "vel": Vector2(randf_range(-25, 25), randf_range(-25, 25)),
		"rot": randf_range(-0.45, 0.45), "vrot": randf_range(-2.2, 2.2),
		"radius": float(spec.radius),
		"sx": 1.24, "sy": 0.78, "vsx": 0.0, "vsy": 0.0, "lift_z": 0.0,
		"clicks_left": 3 if item_id == "ammo_box" else 0,
	})
	return true


# Backwards-compatible helper name for capture scripts / callers
func add_grid_item(item_id: String, item_name: String, tex: Texture2D, slices: int, count: int = 1, _stackable: bool = true) -> bool:
	var ok := false
	for _i in count:
		if add_pouch_item(item_id, item_name, tex, slices):
			ok = true
	return ok


func consume_item_anywhere(item_id: String) -> bool:
	if _hotbar != null:
		for i in _hotbar.slots.size():
			var sl: Dictionary = _hotbar.slots[i]
			if String(sl.id) == item_id and int(sl.count) > 0:
				sl.count = int(sl.count) - 1
				if int(sl.count) <= 0:
					sl.id = ""
					sl.name = ""
					sl.tex = null
					sl.slices = 1
					sl.count = 0
				_hotbar.queue_redraw()
				hotbar_modified.emit()
				return true
	for i in range(pouch_items.size() - 1, -1, -1):
		if String(pouch_items[i].id) == item_id:
			pouch_items.remove_at(i)
			return true
	return false


func count_item_total(item_id: String) -> int:
	var total := 0
	if _hotbar != null:
		for sl in _hotbar.slots:
			if String(sl.id) == item_id:
				total += int(sl.count)
	for it in pouch_items:
		if String(it.id) == item_id:
			total += 1
	return total


func _cancel_drag() -> void:
	if _dragging.is_empty():
		return
	var it: Dictionary = _dragging.item
	if String(_dragging.source) == "pouch":
		it.pos = it.pos.clamp(Vector2(-120, -90), Vector2(120, 90))
		pouch_items.append(it)
	elif String(_dragging.source) == "belt" and _hotbar != null:
		var idx: int = int(_dragging.orig_slot)
		if idx >= 0 and idx < _hotbar.slots.size():
			_hotbar.slots[idx] = {
				"id": String(it.id), "name": String(it.name),
				"tex": it.tex, "slices": int(it.slices), "count": int(_dragging.get("orig_count", 1)),
			}
			_hotbar.queue_redraw()
	elif String(_dragging.source) == "container" and not active_container.is_empty():
		var zi: int = int(_dragging.get("orig_zone", -1))
		var zones: Array = active_container.get("zones", [])
		if zi >= 0 and zi < zones.size():
			var z: Dictionary = zones[zi]
			var returned := false
			if _is_stackable_item(String(it.id)):
				for existing in z.items:
					if String(existing.id) == String(it.id):
						existing.count = int(existing.get("count", 1)) + 1
						returned = true
						break
			if not returned:
				z.items.append({
					"id": String(it.id),
					"count": 1,
					"pos": Vector2(_dragging.get("orig_pos", Vector2.ZERO)),
					"vel": Vector2.ZERO,
					"rot": float(it.get("rot", 0.0)),
					"vrot": 0.0,
					"lift": 0.0,
					"sx": 1.0, "sy": 1.0, "vsx": 0.0, "vsy": 0.0,
					"z_order": int(active_container.get("next_z", 1)),
				})
				active_container.next_z = int(active_container.get("next_z", 1)) + 1
	_dragging = {}


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_anim_clock += dt

	var goal := 1.0 if is_open else 0.0
	var k := 165.0 if is_open else 220.0
	var d := 17.5 if is_open else 22.0
	var f := (goal - _open_t) * k - _open_vel * d
	_open_vel += f * dt
	_open_t += _open_vel * dt

	if not is_open and _open_t <= 0.01 and absf(_open_vel) < 0.05:
		_open_t = 0.0
		_open_vel = 0.0
		visible = false
		return

	# Dynamic capacity bar visibility (pops in crisply when dragging in/out!)
	var show_cap := (not _dragging.is_empty()) or (used_capacity() >= MAX_CAPACITY)
	_cap_alpha = lerpf(_cap_alpha, 1.0 if show_cap else 0.38, minf(1.0, dt * 10.0))

	# Bongo-Cat portrait spring physics!
	var cb_f := -_char_bounce * 210.0 - _char_vbounce * 14.0
	_char_vbounce += cb_f * dt
	_char_bounce += _char_vbounce * dt
	_char_hand_cur = _char_hand_cur.lerp(_char_hand_norm, minf(1.0, dt * 18.0))
	var hand_spd := (_char_hand_norm - _char_hand_cur).length()
	_char_rummage_e = lerpf(_char_rummage_e, clampf(hand_spd * 3.8 + (0.65 if not _dragging.is_empty() else 0.0), 0.15, 1.4), minf(1.0, dt * 10.0))
	var dragging_out := (not _dragging.is_empty()) and (not _bag_rect.grow(16.0).has_point(_mouse_pos)) and (_find_belt_slot_at(_mouse_pos) < 0) and (active_container.is_empty() or not _container_rect.grow(10.0).has_point(_mouse_pos))
	_char_toss_t = lerpf(_char_toss_t, 1.0 if dragging_out else 0.0, minf(1.0, dt * 12.0))
	_char_toss_kick = maxf(0.0, _char_toss_kick - dt * 3.8)
	for i in range(_toss_fx.size() - 1, -1, -1):
		var tf: Dictionary = _toss_fx[i]
		tf.life = float(tf.life) - dt
		if float(tf.life) <= 0.0:
			_toss_fx.remove_at(i)
		else:
			tf.pos = Vector2(tf.pos) + Vector2(tf.vel) * dt
			tf.vel = Vector2(tf.vel) + Vector2(0.0, 520.0) * dt
			tf.rot = float(tf.rot) + float(tf.vrot) * dt

	# Smooth mouse-follow 3D tilt for the 18-layer sprite-stacked open backpack!
	var bag_c := _bag_rect.get_center()
	var raw_tilt := Vector2.ZERO
	if _bag_rect.size.x > 10.0:
		raw_tilt = ((_mouse_pos - bag_c) / Vector2(360.0, 280.0)).clamp(Vector2(-1.0, -1.0), Vector2(1.0, 1.0))
	_bag_tilt = _bag_tilt.lerp(raw_tilt, minf(1.0, dt * 10.0))

	# Independent mouse-follow 3D tilt & sequential zone search for the right-side 3x HD container!
	if not active_container.is_empty():
		var cont_c := _container_rect.get_center()
		var raw_ctilt := Vector2.ZERO
		if _container_rect.size.x > 10.0:
			raw_ctilt = ((_mouse_pos - cont_c) / Vector2(340.0, 280.0)).clamp(Vector2(-1.0, -1.0), Vector2(1.0, 1.0))
		_container_tilt = _container_tilt.lerp(raw_ctilt, minf(1.0, dt * 10.0))
		_container_shake = maxf(0.0, _container_shake - dt * 16.0)
		if is_open:
			_tick_container_search_and_physics(dt)
	else:
		_container_tilt = _container_tilt.lerp(Vector2.ZERO, minf(1.0, dt * 10.0))
		_container_shake = 0.0

	# Silky Side-View Magnified Revolver + Left Swing-Out Cylinder springs!
	_rev_hold_t = maxf(0.0, _rev_hold_t - dt)
	_insert_bullet_t = maxf(0.0, _insert_bullet_t - dt * 5.2)
	var dragging_ammo := (not _dragging.is_empty()) and (String(_dragging.item.id) == "ammo")
	var show_rev := is_open and player_has_revolver and (dragging_ammo or _rev_hold_t > 0.0)
	var rev_goal := 1.0 if show_rev else 0.0
	var rf := (rev_goal - _rev_inspect_t) * 195.0 - _rev_inspect_vel * 18.0
	_rev_inspect_vel += rf * dt
	_rev_inspect_t = clampf(_rev_inspect_t + _rev_inspect_vel * dt, 0.0, 1.25)

	var cyl_goal := 1.0 if (show_rev and _rev_inspect_t > 0.28) else 0.0
	var cf := (cyl_goal - _cyl_swing_t) * 210.0 - _cyl_swing_vel * 16.5
	_cyl_swing_vel += cf * dt
	_cyl_swing_t = clampf(_cyl_swing_t + _cyl_swing_vel * dt, 0.0, 1.28)

	var crf := (_cyl_rot_goal - _cyl_rot_cur) * 260.0 - _cyl_rot_vel * 17.5
	_cyl_rot_vel += crf * dt
	_cyl_rot_cur += _cyl_rot_vel * dt

	var kf := -_rev_kick * 260.0 - _rev_vkick * 15.0
	_rev_vkick += kf * dt
	_rev_kick += _rev_vkick * dt

	# Unified Side-View Magnified Flashlight + Unscrewing Tail-Cap springs (identical feel to Revolver!)
	_fl_hold_t = maxf(0.0, _fl_hold_t - dt)
	_insert_bat_t = maxf(0.0, _insert_bat_t - dt * 4.8)
	var dragging_bat := (not _dragging.is_empty()) and (String(_dragging.item.id) == "battery")
	var show_fl := is_open and player_has_flashlight and (dragging_bat or _fl_hold_t > 0.0)
	var fl_goal := 1.0 if show_fl else 0.0
	var flf := (fl_goal - _fl_inspect_t) * 195.0 - _fl_inspect_vel * 18.0
	_fl_inspect_vel += flf * dt
	_fl_inspect_t = clampf(_fl_inspect_t + _fl_inspect_vel * dt, 0.0, 1.25)

	var cap_goal := 1.0 if (show_fl and _fl_inspect_t > 0.28 and _insert_bat_t <= 0.15) else 0.0
	var capf := (cap_goal - _fl_cap_t) * 210.0 - _fl_cap_vel * 16.5
	_fl_cap_vel += capf * dt
	_fl_cap_t = clampf(_fl_cap_t + _fl_cap_vel * dt, 0.0, 1.28)

	var fkf := -_fl_kick * 260.0 - _fl_vkick * 15.0
	_fl_vkick += fkf * dt
	_fl_kick += _fl_vkick * dt

	# Tick backpack confetti / brass sparks!
	for i in range(_bag_sparks.size() - 1, -1, -1):
		var sk := _bag_sparks[i]
		sk.life = float(sk.life) - dt
		if float(sk.life) <= 0.0:
			_bag_sparks.remove_at(i)
		else:
			sk.pos = Vector2(sk.pos) + Vector2(sk.vel) * dt
			sk.vel = Vector2(sk.vel) * exp(-dt * 6.0)
			sk.col.a = clampf(float(sk.life) / float(sk.max_life), 0.0, 1.0)

	if is_open:
		_tick_pouch_physics(dt)

	if visible:
		queue_redraw()


func _tick_pouch_physics(dt: float) -> void:
	var half_w := maxf(40.0, _pouch_rect.size.x * 0.5 - 12.0)
	var half_h := maxf(40.0, _pouch_rect.size.y * 0.5 - 12.0)
	var pouch_c := _pouch_rect.get_center()

	# 1. If dragging an item inside the pouch, rummage & shove neighbors with chain-reaction impulses!
	if not _dragging.is_empty():
		var dit: Dictionary = _dragging.item
		var drag_local := _mouse_pos - pouch_c
		var drag_vel := (_mouse_pos - Vector2(_dragging.prev_mouse)) / maxf(0.008, dt)
		_dragging.prev_mouse = _mouse_pos
		dit.pos = drag_local
		dit.lift_z = lerpf(float(dit.lift_z), 14.0, minf(1.0, dt * 18.0))
		dit.sx = lerpf(float(dit.sx), 1.08, minf(1.0, dt * 16.0))
		dit.sy = lerpf(float(dit.sy), 1.08, minf(1.0, dt * 16.0))

		# Sync Bongo-Cat hand target to dragged item!
		_char_hand_norm = Vector2(
			clampf(drag_local.x / maxf(1.0, half_w), -1.15, 1.15),
			clampf(drag_local.y / maxf(1.0, half_h), -1.0, 1.0)
		)

		# Shove nearby items in the pile (rummaging collision!)
		if _pouch_rect.grow(24.0).has_point(_mouse_pos):
			var dr: float = float(dit.radius) * 0.88
			for other in pouch_items:
				var diff: Vector2 = Vector2(other.pos) - drag_local
				var min_d: float = dr + float(other.radius) * 0.85
				var d2 := diff.length_squared()
				if d2 < min_d * min_d:
					var dist := sqrt(maxf(0.01, d2))
					var n := diff / dist if dist > 0.1 else Vector2.RIGHT.rotated(randf_range(-PI, PI))
					var pen := min_d - dist
					other.pos = Vector2(other.pos) + n * (pen * 0.55)
					var kick := n * (pen * 7.5) + drag_vel * 0.28
					other.vel = Vector2(other.vel) + kick.limit_length(340.0) * dt * 14.0
					other.vrot = clampf(float(other.vrot) + (n.x * drag_vel.y - n.y * drag_vel.x) * 0.008, -10.0, 10.0)
					if pen > 4.0:
						other.vsx = float(other.vsx) + 3.2
						other.vsy = float(other.vsy) - 3.2
						_char_vbounce += 1.6
	else:
		_char_hand_norm = Vector2(sin(_anim_clock * 1.4) * 0.16, cos(_anim_clock * 1.9) * 0.10)

	# 2. Integrate item motion + Q-elastic squash-stretch springs
	for it in pouch_items:
		it.pos = Vector2(it.pos) + Vector2(it.vel) * dt
		it.vel = Vector2(it.vel) * exp(-dt * 5.8)
		it.rot = wrapf(float(it.rot) + float(it.vrot) * dt, -PI, PI)
		it.vrot = float(it.vrot) * exp(-dt * 5.2)
		it.lift_z = lerpf(float(it.lift_z), 0.0, minf(1.0, dt * 14.0))

		# 2nd-order Q-elastic squash & stretch spring!
		var fx: float = (1.0 - float(it.sx)) * 280.0 - float(it.vsx) * 12.5
		var fy: float = (1.0 - float(it.sy)) * 280.0 - float(it.vsy) * 12.5
		it.vsx = float(it.vsx) + fx * dt
		it.vsy = float(it.vsy) + fy * dt
		it.sx = clampf(float(it.sx) + float(it.vsx) * dt, 0.70, 1.38)
		it.sy = clampf(float(it.sy) + float(it.vsy) * dt, 0.70, 1.38)

	# 3. Pair-wise elastic chain-reaction collisions (3 sub-passes for crisp domino cascades!)
	var n_items := pouch_items.size()
	for _pass in 3:
		for i in n_items:
			var a := pouch_items[i]
			for j in range(i + 1, n_items):
				var b := pouch_items[j]
				var diff: Vector2 = Vector2(b.pos) - Vector2(a.pos)
				# Slight stacking overlap allowed (0.78x) so pile feels naturally stuffed!
				var min_d: float = (float(a.radius) + float(b.radius)) * 0.78
				var d2 := diff.length_squared()
				if d2 < min_d * min_d:
					var dist := sqrt(maxf(0.01, d2))
					var n := diff / dist if dist > 0.1 else Vector2(cos(float(i * 3 + j)), sin(float(i * 3 + j)))
					var overlap := min_d - dist
					a.pos = Vector2(a.pos) - n * (overlap * 0.5)
					b.pos = Vector2(b.pos) + n * (overlap * 0.5)

					var rel_v: Vector2 = Vector2(b.vel) - Vector2(a.vel)
					var vn := rel_v.dot(n)
					if vn < 0.0:
						var restitution := 0.68
						var imp := -(1.0 + restitution) * vn * 0.52
						a.vel = Vector2(a.vel) - n * imp
						b.vel = Vector2(b.vel) + n * imp
						if absf(vn) > 32.0:
							var sq := clampf(absf(vn) * 0.025, 1.2, 4.8)
							a.vsx = float(a.vsx) + sq
							a.vsy = float(a.vsy) - sq
							b.vsx = float(b.vsx) + sq
							b.vsy = float(b.vsy) - sq
							a.vrot = float(a.vrot) + randf_range(-2.2, 2.2)
							b.vrot = float(b.vrot) + randf_range(-2.2, 2.2)

		# 4. Strict curved oval inner cloth wall collision (ZERO clipping into zipper rim or walls!)
		for it in pouch_items:
			var p: Vector2 = it.pos
			var v: Vector2 = it.vel
			var r: float = float(it.radius) * 0.94
			var rx := maxf(18.0, 94.0 - r)
			var ry := maxf(18.0, 78.0 - r)
			var nx := p.x / rx
			var ny := p.y / ry
			var el := nx * nx + ny * ny
			if el > 1.0:
				var inv := 1.0 / sqrt(el)
				p.x = nx * inv * rx
				p.y = ny * inv * ry
				var wall_n := Vector2(nx, ny).normalized()
				var vn := v.dot(wall_n)
				if vn > 0.0:
					v -= wall_n * (vn * 1.55)
					if vn > 32.0:
						it.vsx = float(it.vsx) - 2.6
						it.vsy = float(it.vsy) + 2.6
			it.pos = p
			it.vel = v


func _gui_input(event: InputEvent) -> void:
	if not is_open:
		return

	if event is InputEventMouseMotion:
		_mouse_pos = event.position
		queue_redraw()
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_I or event.physical_keycode == KEY_B or event.physical_keycode == KEY_ESCAPE:
			close_bag()
			accept_event()
			return

	if event is InputEventMouseButton:
		_mouse_pos = event.position
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if not _dragging.is_empty():
				_cancel_drag()
				accept_event()
				return
			# Right-click item in pouch to use directly (e.g. drink water)
			var hit_i := _find_pouch_item_at(_mouse_pos)
			if hit_i >= 0:
				var it := pouch_items[hit_i]
				var spec: Dictionary = ITEM_SPECS.get(String(it.id), {})
				if bool(spec.get("usable", false)):
					item_used.emit(String(it.id))
					accept_event()
					return

		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				var on_hotbar := (_find_belt_slot_at(_mouse_pos) >= 0)
				var on_cont := (not active_container.is_empty()) and _container_rect.grow(18.0).has_point(_mouse_pos)
				if not on_hotbar and not on_cont and not _bag_rect.grow(18.0).has_point(_mouse_pos) and not _left_rect.grow(14.0).has_point(_mouse_pos):
					close_bag()
					accept_event()
					return
				_try_grab()
			else:
				if not _dragging.is_empty():
					_try_release()
			accept_event()
			queue_redraw()


func _find_pouch_item_at(screen_pos: Vector2) -> int:
	var pouch_c := _pouch_rect.get_center()
	# Search top-to-bottom (reverse draw order!) so top stacked items grab first!
	for i in range(pouch_items.size() - 1, -1, -1):
		var it := pouch_items[i]
		var ipos: Vector2 = pouch_c + Vector2(it.pos)
		if ipos.distance_to(screen_pos) <= float(it.radius) * 1.15:
			return i
	return -1


func _find_belt_slot_at(pos: Vector2) -> int:
	if _hotbar == null:
		return -1
	for i in _hotbar.max_slots:
		if _hotbar.get_slot_rect(i).grow(4.0).has_point(pos):
			return i
	return -1


func _try_grab() -> void:
	# 1. Grab from free-form pouch pile
	var pi := _find_pouch_item_at(_mouse_pos)
	if pi >= 0:
		var it := pouch_items[pi]
		pouch_items.remove_at(pi)
		it.vsx = 4.2
		it.vsy = -4.2
		_char_vbounce += 4.0
		_dragging = {"source": "pouch", "orig_slot": -1, "orig_count": 1, "item": it, "prev_mouse": _mouse_pos, "start_mouse": _mouse_pos}
		return

	# 2. Grab from Quick Belt slot
	var bi := _find_belt_slot_at(_mouse_pos)
	if bi >= 0 and _hotbar != null and String(_hotbar.slots[bi].id) != "":
		var sl: Dictionary = _hotbar.slots[bi]
		var iid := String(sl.id)
		var spec: Dictionary = ITEM_SPECS.get(iid, {"vol": 1, "radius": 24.0, "hd_slices": int(sl.slices)})
		_next_uid += 1
		var orig_cnt: int = int(sl.count)
		# Pull 1 physical unit out of the belt slot
		sl.count = orig_cnt - 1
		if int(sl.count) <= 0:
			_hotbar.slots[bi] = {"id": "", "name": "", "tex": null, "slices": 1, "count": 0}
		_hotbar.queue_redraw()
		hotbar_modified.emit()
		var it := {
			"uid": _next_uid, "id": iid, "name": String(sl.name),
			"tex": sl.tex, "slices": int(sl.slices),
			"hd_tex": _hd_tex_for(iid, sl.tex), "hd_slices": int(spec.hd_slices),
			"pos": _mouse_pos - _pouch_rect.get_center(), "vel": Vector2.ZERO,
			"rot": 0.0, "vrot": 0.0, "radius": float(spec.radius),
			"sx": 1.15, "sy": 0.88, "vsx": 3.0, "vsy": -3.0, "lift_z": 12.0,
			"clicks_left": 3 if iid == "ammo_box" else 0,
		}
		_char_vbounce += 4.0
		_dragging = {"source": "belt", "orig_slot": bi, "orig_count": orig_cnt, "item": it, "prev_mouse": _mouse_pos, "start_mouse": _mouse_pos}
		return

	# 3. Grab from revealed right-side Searchable Container zone!
	if not active_container.is_empty():
		var hit := _find_container_item_at(_mouse_pos)
		if not hit.is_empty():
			var zi: int = int(hit.zone_idx)
			var ii: int = int(hit.item_idx)
			var zones: Array = active_container.get("zones", [])
			var z: Dictionary = zones[zi]
			var cit: Dictionary = z.items[ii]
			var iid := String(cit.id)
			var orig_pos: Vector2 = Vector2(cit.pos)
			var cur_cnt := int(cit.get("count", 1))
			if cur_cnt > 1:
				cit.count = cur_cnt - 1
				cit.sx = 1.24
				cit.sy = 0.80
			else:
				z.items.remove_at(ii)
			var spec: Dictionary = ITEM_SPECS.get(iid, {"vol": 1, "radius": 24.0, "hd_slices": 10, "name": iid})
			var wtex := _world_tex_for(iid)
			var wslices := _world_slices_for(iid)
			_next_uid += 1
			var it := {
				"uid": _next_uid, "id": iid, "name": String(spec.get("name", iid)),
				"tex": wtex, "slices": wslices,
				"hd_tex": _hd_tex_for(iid, wtex), "hd_slices": int(spec.hd_slices),
				"pos": _mouse_pos - _pouch_rect.get_center(), "vel": Vector2.ZERO,
				"rot": float(cit.get("rot", 0.0)), "vrot": 0.0, "radius": float(spec.radius),
				"sx": 1.15, "sy": 0.88, "vsx": 3.0, "vsy": -3.0, "lift_z": 12.0,
				"clicks_left": 3 if iid == "ammo_box" else 0,
			}
			_char_vbounce += 4.0
			_dragging = {
				"source": "container", "orig_slot": -1, "orig_zone": zi, "orig_pos": orig_pos,
				"orig_count": 1, "item": it, "prev_mouse": _mouse_pos, "start_mouse": _mouse_pos,
			}


func _spawn_bag_sparks(screen_pos: Vector2, count: int, col: Color, spd_max: float = 160.0) -> void:
	for _i in count:
		var ang := randf_range(-PI, PI)
		var spd := randf_range(35.0, spd_max)
		_bag_sparks.append({
			"pos": screen_pos + Vector2(randf_range(-6, 6), randf_range(-6, 6)),
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"size": randf_range(2.5, 5.0),
			"life": randf_range(0.22, 0.45), "max_life": 0.45,
			"col": col,
		})


func _tap_ammo_box(it: Dictionary) -> void:
	var pouch_c := _pouch_rect.get_center()
	var screen_p := pouch_c + Vector2(it.pos)
	var rem: int = int(it.get("clicks_left", 3)) - 1
	it.clicks_left = rem
	if rem > 0:
		# Juicy Q-elastic squash-stretch + tear rattle + cardboard confetti!
		it.vsx = 9.5
		it.vsy = -9.5
		it.vrot = randf_range(-9.5, 9.5)
		it.lift_z = 9.0
		pouch_items.append(it)
		_spawn_bag_sparks(screen_p, 7, Color("c8a668"), 130.0)
		_char_vbounce += 5.0
		box_tapped.emit(false)
	else:
		# 3rd click -> Box bursts open & vanishes, 6 Q-elastic loose .38 bullets explode radially into the bag!
		_spawn_bag_sparks(screen_p, 16, Color("d4aa62"), 200.0)
		_spawn_bag_sparks(screen_p, 8, Color("a62c26"), 165.0)
		var base_p: Vector2 = it.pos
		for k in 6:
			var ang := float(k) * (TAU / 6.0) + randf_range(-0.28, 0.28)
			var dir := Vector2(cos(ang), sin(ang))
			_next_uid += 1
			pouch_items.append({
				"uid": _next_uid, "id": "ammo", "name": ".38 子弹",
				"tex": WorldData.TEX_UI_AMMO_HD, "slices": 10,
				"hd_tex": WorldData.TEX_UI_AMMO_HD, "hd_slices": 10,
				"pos": base_p + dir * 10.0,
				"vel": dir * randf_range(110.0, 175.0),
				"rot": randf_range(-PI, PI), "vrot": randf_range(-12.0, 12.0),
				"radius": 15.0,
				"sx": 1.48, "sy": 0.58, "vsx": -5.0, "vsy": 5.0, "lift_z": 12.0,
				"clicks_left": 0,
			})
		_char_vbounce += 7.5
		box_tapped.emit(true)


func _find_flashlight_under(screen_pos: Vector2) -> Dictionary:
	# 0. Magnified Side-View Flashlight + Open Tail-Cap Battery Bay showcase!
	if _fl_inspect_t > 0.35 and _fl_showcase_rect.grow(16.0).has_point(screen_pos):
		return {"where": "showcase", "idx": 0}
	var pouch_c := _pouch_rect.get_center()
	for i in range(pouch_items.size() - 1, -1, -1):
		var it := pouch_items[i]
		if String(it.id) == "flashlight" and (pouch_c + Vector2(it.pos)).distance_to(screen_pos) <= float(it.radius) * 1.3:
			return {"where": "pouch", "idx": i}
	var bi := _find_belt_slot_at(screen_pos)
	if bi >= 0 and _hotbar != null and String(_hotbar.slots[bi].id) == "flashlight":
		return {"where": "belt", "idx": bi}
	return {}


func _find_revolver_under(screen_pos: Vector2, ammo_caliber: String = ".38") -> Dictionary:
	# Caliber-matched loading: only accepts bullets matching the firearm's caliber!
	var rev_spec: Dictionary = ITEM_SPECS.get("revolver", {"caliber": ".38"})
	if String(rev_spec.get("caliber", "")) != ammo_caliber:
		return {}
	# 0. Magnified Side-View Revolver + Swung-Out Left Cylinder showcase!
	if _rev_inspect_t > 0.35 and _rev_showcase_rect.grow(16.0).has_point(screen_pos):
		return {"where": "showcase", "idx": 0}
	# 1. Check pouch items
	var pouch_c := _pouch_rect.get_center()
	for i in range(pouch_items.size() - 1, -1, -1):
		var it := pouch_items[i]
		if String(it.id) == "revolver" and (pouch_c + Vector2(it.pos)).distance_to(screen_pos) <= float(it.radius) * 1.25:
			return {"where": "pouch", "idx": i}
	# 2. Check bottom hotbar slots!
	var bi := _find_belt_slot_at(screen_pos)
	if bi >= 0 and _hotbar != null and String(_hotbar.slots[bi].id) == "revolver":
		return {"where": "belt", "idx": bi}
	return {}


func _try_release() -> void:
	var it: Dictionary = _dragging.item
	var moved_dist := _mouse_pos.distance_to(Vector2(_dragging.get("start_mouse", _mouse_pos)))
	var release_vel := ((_mouse_pos - Vector2(_dragging.prev_mouse)) * 42.0).limit_length(360.0)

	# Click (not drag) on a sealed ammo_box -> tear it open progressively (3 clicks -> 6 Q-elastic loose bullets!)
	if String(it.id) == "ammo_box" and String(_dragging.source) == "pouch" and moved_dist < 10.0:
		_dragging = {}
		_tap_ammo_box(it)
		return

	# 0a. Battery -> Flashlight installation (in pouch OR bottom hotbar!)
	if String(it.id) == "battery":
		var fl_hit := _find_flashlight_under(_mouse_pos)
		if not fl_hit.is_empty() and try_load_battery_cb.is_valid():
			if bool(try_load_battery_cb.call()):
				if String(fl_hit.where) == "pouch":
					var fl_it := pouch_items[int(fl_hit.idx)]
					fl_it.vsx = 6.5
					fl_it.vsy = -6.5
				elif _hotbar != null:
					var sp: Dictionary = _hotbar._slot_springs[int(fl_hit.idx)]
					sp.vsx += 4.5
					sp.vsy -= 4.5
					sp.vdy += 42.0
				_fl_hold_t = 0.72
				_insert_bat_t = 1.0
				_fl_vkick += 9.5
				_spawn_bag_sparks(_mouse_pos, 10, Color("68e692"), 140.0)
				_dragging = {}
				_char_vbounce += 5.0
				return

	# 0b. Manual caliber-matched bullet loading: drop a loose ".38 ammo" onto magnified Side-View Revolver / Cylinder / Hotbar!
	if String(it.id) == "ammo":
		var a_spec: Dictionary = ITEM_SPECS.get(String(it.id), {"caliber": ".38"})
		var rev_hit := _find_revolver_under(_mouse_pos, String(a_spec.get("caliber", ".38")))
		if not rev_hit.is_empty() and try_load_revolver_cb.is_valid():
			if bool(try_load_revolver_cb.call()):
				if String(rev_hit.where) == "pouch":
					var rev_it := pouch_items[int(rev_hit.idx)]
					rev_it.vsx = 6.5
					rev_it.vsy = -6.5
				elif String(rev_hit.where) == "belt" and _hotbar != null:
					var sp: Dictionary = _hotbar._slot_springs[int(rev_hit.idx)]
					sp.vsx += 4.5
					sp.vsy -= 4.5
					sp.vdy += 42.0
				# Silky insertion & cylinder-spin feedback animation!
				_rev_hold_t = 0.72
				_insert_bullet_t = 1.0
				_cyl_rot_goal += PI / 3.0
				_rev_vkick += 9.5
				_spawn_bag_sparks(_mouse_pos, 10, Color("f6d468"), 140.0)
				_dragging = {}
				_char_vbounce += 5.5
				return

	# 1. Dropped into Quick Belt slot?
	var bi := _find_belt_slot_at(_mouse_pos)
	if bi >= 0 and _hotbar != null:
		var dst: Dictionary = _hotbar.slots[bi]
		var from_cont := (String(_dragging.source) == "container")
		if String(dst.id) == "":
			_hotbar.slots[bi] = {
				"id": String(it.id), "name": String(it.name),
				"tex": it.tex, "slices": int(it.slices), "count": 1,
			}
			_dragging = {}
			_hotbar.queue_redraw()
			hotbar_modified.emit()
			if from_cont:
				container_item_taken.emit(String(it.id), 1)
			_char_vbounce += 3.5
			return
		elif String(dst.id) == String(it.id) and String(it.id) != "revolver":
			dst.count = int(dst.count) + 1
			_dragging = {}
			_hotbar.queue_redraw()
			hotbar_modified.emit()
			if from_cont:
				container_item_taken.emit(String(it.id), 1)
			_char_vbounce += 3.5
			return

	# 1b. Dropped into Right-Side Searchable Container? (Bidirectional storage + item stacking!)
	if not active_container.is_empty() and _container_rect.grow(10.0).has_point(_mouse_pos):
		var zi := _find_container_zone_at(_mouse_pos)
		var zones: Array = active_container.get("zones", [])
		if zi >= 0 and zi < zones.size():
			var z: Dictionary = zones[zi]
			if String(z.state) == "revealed":
				var zrect: Rect2 = _container_zone_rects[zi]
				var local_p := _mouse_pos - zrect.get_center()
				var lim_x := maxf(10.0, zrect.size.x * 0.5 - 18.0)
				var lim_y := maxf(10.0, zrect.size.y * 0.5 - 18.0)
				local_p = local_p.clamp(Vector2(-lim_x, -lim_y), Vector2(lim_x, lim_y))
				var from_player := (String(_dragging.source) != "container")
				# Stack onto matching stackable item if dropped right on top of it!
				var stacked := false
				if _is_stackable_item(String(it.id)):
					for other in z.items:
						if String(other.id) == String(it.id) and Vector2(other.pos).distance_to(local_p) <= 24.0:
							other.count = int(other.get("count", 1)) + 1
							other.sx = 1.28
							other.sy = 0.76
							other.vsx = -2.0
							other.vsy = 2.0
							stacked = true
							_spawn_bag_sparks(_mouse_pos, 6, Color("9ad4f0"), 110.0)
							break
				if not stacked:
					z.items.append({
						"id": String(it.id),
						"count": 1,
						"pos": local_p,
						"vel": release_vel * 0.45,
						"rot": randf_range(-0.28, 0.28),
						"vrot": randf_range(-3.0, 3.0),
						"lift": 0.0,
						"sx": 1.24, "sy": 0.78, "vsx": 0.0, "vsy": 0.0,
						"z_order": int(active_container.get("next_z", 1)),
					})
					active_container.next_z = int(active_container.get("next_z", 1)) + 1
				_dragging = {}
				if from_player:
					container_item_stored.emit(String(it.id), 1)
				_char_vbounce += 4.5
				return
			else:
				# Locked / still searching zone -> tactile shake & bounce back!
				z.shake = 6.0
				_container_shake = 3.5
				_cancel_drag()
				return
		_cancel_drag()
		return

	# 2. Dropped inside the backpack pouch? (Checks capacity if coming from belt or container!)
	if _bag_rect.grow(10.0).has_point(_mouse_pos):
		var from_cont := (String(_dragging.source) == "container")
		var needs_cap := (String(_dragging.source) == "belt" or from_cont)
		if needs_cap and not can_add_item(String(it.id)):
			# Full! Bounce back cleanly
			_cancel_drag()
			return
		it.pos = _mouse_pos - _pouch_rect.get_center()
		it.vel = release_vel
		it.vrot = randf_range(-4.5, 4.5)
		it.vsx = 6.2
		it.vsy = -6.2
		pouch_items.append(it)
		_dragging = {}
		if from_cont:
			container_item_taken.emit(String(it.id), 1)
		_char_vbounce += 5.0
		return

	# 3. Dropped OUTSIDE the backpack -> if from container, bounce back safely; else discard to 2D map!
	if String(_dragging.source) == "container":
		_cancel_drag()
		return
	var drop_id := String(it.id)
	var drop_name := String(it.name)
	# Spawn low-poly tossed item visibly flying out of the character's outstretched hand!
	var wtex := _world_tex_for(drop_id)
	var wslices := _world_slices_for(drop_id)
	if wtex != null and _char_r_hand_pos != Vector2.ZERO:
		_toss_fx.append({
			"tex": wtex, "slices": wslices,
			"pos": _char_r_hand_pos,
			"vel": Vector2(-155.0, -175.0),
			"rot": 0.0, "vrot": -9.5,
			"life": 0.52, "max_life": 0.52,
		})
	_char_toss_kick = 1.0
	_dragging = {}
	_char_vbounce += 6.0
	item_dropped_to_world.emit(drop_id, drop_name, 1)


func _draw() -> void:
	var prog := clampf(_open_t, 0.0, 1.35)
	if prog <= 0.01:
		return
	var alpha := clampf(prog * 1.45, 0.0, 1.0)
	var vp := get_viewport_rect().size

	# Subtle dark tactical vignette over the blurred slow-mo world
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.03, 0.04, 0.42 * alpha))

	# Balanced centered composition (leaving clean breathing room above the bottom hotbar!)
	var has_cont := not active_container.is_empty()
	var swing_y := (1.0 - prog) * 280.0
	if has_cont:
		var left_w := 200.0
		var bag_w := 340.0
		var bag_h := 340.0
		var cont_w := 304.0
		var cont_h := 368.0
		var gap1 := 24.0
		var gap2 := 34.0
		var total_w := left_w + gap1 + bag_w + gap2 + cont_w
		var base_x := (vp.x - total_w) * 0.5 + 18.0
		var base_y := (vp.y - bag_h) * 0.5 - 30.0 + swing_y

		_left_rect = Rect2(base_x, base_y - 4.0, left_w, bag_h + 8.0)
		_bag_rect = Rect2(base_x + left_w + gap1, base_y, bag_w, bag_h)
		var b_sc := bag_w / 384.0
		_pouch_rect = Rect2(_bag_rect.position.x + 100.0 * b_sc, _bag_rect.position.y + 92.0 * b_sc, 184.0 * b_sc, 156.0 * b_sc)
		_container_rect = Rect2(_bag_rect.end.x + gap2, (vp.y - cont_h) * 0.5 - 30.0 + swing_y, cont_w, cont_h)
	else:
		var left_w := 230.0
		var bag_w := 384.0
		var bag_h := 384.0
		var gap := 48.0
		var total_w := left_w + gap + bag_w
		var base_x := (vp.x - total_w) * 0.5
		var base_y := (vp.y - bag_h) * 0.5 - 32.0 + swing_y

		_left_rect = Rect2(base_x, base_y + 12.0, left_w, bag_h - 24.0)
		_bag_rect = Rect2(base_x + left_w + gap, base_y, bag_w, bag_h)
		# Tight inner oval cavity centered strictly inside the hollow dark cloth pouch (zero wall clipping!)
		_pouch_rect = Rect2(_bag_rect.position.x + 100.0, _bag_rect.position.y + 92.0, 184.0, 156.0)
		_container_rect = Rect2()

	# === LEFT: BORDERLESS 3x HD FULL-BODY CHARACTER (fades smoothly aside when Revolver or Flashlight showcase pops up!) ===
	var inspect_max := maxf(_rev_inspect_t, _fl_inspect_t)
	var char_a := alpha * clampf(1.0 - inspect_max * 1.15, 0.0, 1.0)
	if char_a > 0.02:
		_draw_left_portrait_panel(char_a)

	# === CENTER: 18-LAYER ORGANIC OPEN BACKPACK SPRITE-STACK MODEL WITH MOUSE-FOLLOW 3D TILT ===
	_draw_shaped_rucksack(prog, alpha)

	# === RIGHT: 3x HD SPRITE-STACKED SEARCHABLE CONTAINER (when inspecting a fridge/cabinet!) ===
	if has_cont:
		_draw_container_panel(prog, alpha)

	# === UNIFIED SILKY LOADING SHOWCASES (Side-View Revolver OR Side-View Flashlight!) ===
	if _rev_inspect_t > 0.02:
		_draw_revolver_loading_showcase(alpha)
	if _fl_inspect_t > 0.02:
		_draw_flashlight_loading_showcase(alpha)

	# === BAG CONFETTI / BRASS SPARKS ===
	for sk in _bag_sparks:
		var s: float = sk.size
		draw_rect(Rect2(Vector2(sk.pos) - Vector2(s * 0.5, s * 0.5), Vector2(s, s)), sk.col)

	# === FLOATING DRAGGED ITEM (EXACTLY CENTERED ON MOUSE CURSOR!) + CONTEXT PROMPTS ===
	if not _dragging.is_empty():
		var dit: Dictionary = _dragging.item
		var in_cont := (not active_container.is_empty()) and _container_rect.grow(10.0).has_point(_mouse_pos)
		var outside := (not _bag_rect.grow(10.0).has_point(_mouse_pos)) and (_find_belt_slot_at(_mouse_pos) < 0) and (not in_cont)
		var spec: Dictionary = ITEM_SPECS.get(String(dit.id), {"hd_scale": 2.4})
		var sc: float = float(spec.hd_scale) * 1.10
		# Compensate vertical stack extrusion so the visual center of the item sits DEAD-CENTER on _mouse_pos!
		var stack_half_h := float(int(dit.hd_slices) - 1) * 1.15 * (sc / 2.4) * 0.5
		var draw_c := _mouse_pos + Vector2(0.0, stack_half_h)
		_draw_hd_stacked_item(dit.hd_tex, int(dit.hd_slices), draw_c + Vector2(8.0, 14.0), sc, float(dit.rot), Color(0.01, 0.02, 0.02, 0.42))
		_draw_hd_stacked_item(dit.hd_tex, int(dit.hd_slices), draw_c, sc, float(dit.rot), Color(1.0, 1.0, 1.0, 1.0))

		var over_rev := (String(dit.id) == "ammo") and (not _find_revolver_under(_mouse_pos, ".38").is_empty())
		var over_fl := (String(dit.id) == "battery") and (not _find_flashlight_under(_mouse_pos).is_empty())
		if over_rev:
			var tip := "松手压入 .38 左轮 (+1)"
			var sz := _font.get_string_size(tip, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
			var pr := Rect2(_mouse_pos.x - sz.x * 0.5 - 10.0, _mouse_pos.y + 26.0, sz.x + 20.0, 22.0)
			draw_rect(pr, Color(0.28, 0.22, 0.08, 0.94))
			draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 2.0), Color(0.92, 0.76, 0.34, 0.96))
			draw_string(_font, Vector2(pr.position.x + 10.0, pr.position.y + 15.0), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.98, 0.92, 0.72))
		elif over_fl:
			var tip := "松手装入电池 (100%)"
			var sz := _font.get_string_size(tip, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
			var pr := Rect2(_mouse_pos.x - sz.x * 0.5 - 10.0, _mouse_pos.y + 26.0, sz.x + 20.0, 22.0)
			draw_rect(pr, Color(0.10, 0.24, 0.16, 0.94))
			draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 2.0), Color(0.38, 0.84, 0.52, 0.96))
			draw_string(_font, Vector2(pr.position.x + 10.0, pr.position.y + 15.0), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.88, 0.98, 0.90))
		elif in_cont and String(_dragging.source) != "container":
			var zi_hov := _find_container_zone_at(_mouse_pos)
			var zones_hov: Array = active_container.get("zones", [])
			var can_store := (zi_hov >= 0 and zi_hov < zones_hov.size() and String(zones_hov[zi_hov].state) == "revealed")
			var tip := "松手存入 %s" % String(active_container.name) if can_store else "该区域尚未搜索完毕"
			var sz := _font.get_string_size(tip, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
			var pr := Rect2(_mouse_pos.x - sz.x * 0.5 - 10.0, _mouse_pos.y + 28.0, sz.x + 20.0, 22.0)
			draw_rect(pr, Color(0.10, 0.22, 0.28, 0.94) if can_store else Color(0.32, 0.14, 0.12, 0.94))
			draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 2.0), Color(0.46, 0.80, 0.94, 0.96) if can_store else Color(0.88, 0.36, 0.28, 0.96))
			draw_string(_font, Vector2(pr.position.x + 10.0, pr.position.y + 15.0), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.90, 0.96, 1.0))
		elif outside and String(_dragging.source) != "container":
			var tip := "松手丢弃到地面"
			var sz := _font.get_string_size(tip, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
			var pr := Rect2(_mouse_pos.x - sz.x * 0.5 - 10.0, _mouse_pos.y + 28.0, sz.x + 20.0, 22.0)
			draw_rect(pr, Color(0.46, 0.07, 0.08, 0.92))
			draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 2.0), Color(0.88, 0.24, 0.22, 0.95))
			draw_string(_font, Vector2(pr.position.x + 10.0, pr.position.y + 15.0), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.98, 0.92, 0.90))


func get_hand_cursor_info() -> Dictionary:
	# 2 = Tight clenched grip (dragging item or pressing LMB to tear/load/grab)
	if not _dragging.is_empty() or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return {"pose": 2, "snap_pos": Vector2.ZERO, "has_snap": false}
	# 1 = Soft ready-grip + subtle magnetic fingertip snap onto hovered item!
	var pidx := _find_pouch_item_at(_mouse_pos)
	if pidx >= 0 and pidx < pouch_items.size():
		var bag_c := _bag_rect.get_center()
		var slice_step := Vector2(_bag_tilt.x * 1.15, -2.3 + _bag_tilt.y * 0.85)
		var pouch_c := _pouch_rect.get_center() + slice_step * 4.0
		var bag_rot := _bag_tilt.x * 0.065
		var ipos := pouch_c + Vector2(pouch_items[pidx].pos).rotated(bag_rot)
		return {"pose": 1, "snap_pos": ipos, "has_snap": true}
	if not active_container.is_empty():
		var hit_c := _find_container_item_at(_mouse_pos)
		if not hit_c.is_empty():
			var zi := int(hit_c.zone_idx)
			var cit: Dictionary = hit_c.item
			if zi >= 0 and zi < _container_zone_rects.size():
				var cont_rot := _container_tilt.x * 0.055
				var zc := _container_zone_rects[zi].get_center()
				return {"pose": 1, "snap_pos": zc + Vector2(cit.pos).rotated(cont_rot), "has_snap": true}
	var bslot := _find_belt_slot_at(_mouse_pos)
	if bslot >= 0 and _hotbar != null and String(_hotbar.slots[bslot].id) != "":
		return {"pose": 1, "snap_pos": _hotbar.get_slot_rect(bslot).get_center(), "has_snap": true}
	if _rev_inspect_t > 0.3 and _rev_showcase_rect.has_point(_mouse_pos):
		return {"pose": 1, "snap_pos": _rev_showcase_rect.get_center(), "has_snap": true}
	if _fl_inspect_t > 0.3 and _fl_showcase_rect.has_point(_mouse_pos):
		return {"pose": 1, "snap_pos": _fl_showcase_rect.get_center(), "has_snap": true}
	return {"pose": 0, "snap_pos": Vector2.ZERO, "has_snap": false}


func _draw_left_portrait_panel(alpha: float) -> void:
	# Authentic 24-Layer 2.5D Sprite-Stacked Character bending over (弯腰) a LOW-POLY 6x6x6 backpack,
	# with lively mouse-following rummaging hands & low-poly toss-out animation when discarding!
	var r := _left_rect
	var cx := r.get_center().x
	var breath := sin(_anim_clock * 3.2) * 1.8
	var base_y := r.end.y - 46.0 + _char_bounce * 3.0 + breath

	var char_tex: Texture2D = WorldData.TEX_OUTFITS[player_outfit_idx % WorldData.TEX_OUTFITS.size()]
	var low_bag_tex: Texture2D = WorldData.TEX_WEAR_BACKPACK
	var pal: Dictionary = OUTFIT_COLORS[player_outfit_idx % OUTFIT_COLORS.size()]
	var shirt: Color = pal.shirt
	var dark: Color = pal.dark
	var skin := Color(0.86, 0.66, 0.50, alpha)
	shirt.a = alpha
	dark.a = alpha

	var char_sc := Vector2(10.6, 10.6)
	var lower_step := Vector2(0.0, -7.2)
	var lower_rot := PI * 0.5
	var char_feet := Vector2(cx + _char_hand_cur.x * 3.0, base_y)

	# Low-poly matching backpack (6x6 x 6 slices at exact matching voxel scale!) right in front of the character!
	var low_bag_c := char_feet + Vector2(0.0, 26.0)
	var low_bag_sc := Vector2(10.6, 10.6)
	var low_bag_step := Vector2(_char_hand_cur.x * 0.45, -5.4)
	var bag_mouth := low_bag_c + low_bag_step * 5.0

	# 1. Soft ground shadow beneath character & low-poly backpack
	draw_circle(char_feet + Vector2(0.0, 14.0), 56.0, Color(0.02, 0.03, 0.04, 0.38 * alpha))

	# 2. Lower body (slices 0..11, sturdy stance)
	_draw_stack_slice_range(char_tex, 24, 15, 0, 0, 11, char_feet, char_sc, lower_rot, lower_step, Color(1.0, 1.0, 1.0, alpha))

	# 3. Back half of low-poly backpack (slices 0..2) behind character's rummaging hands
	_draw_stack_slice_range(low_bag_tex, 6, 1, 0, 0, 2, low_bag_c, low_bag_sc, PI * 0.5, low_bag_step, Color(1.0, 1.0, 1.0, alpha))

	# 4. Bending-over Upper Body (slices 12..23 progressively leaning forward/downward toward the low-poly bag!)
	var toss_amt := clampf(_char_toss_t + _char_toss_kick * 0.7, 0.0, 1.2)
	var bend_amt := clampf(1.0 - toss_amt * 0.55, 0.35, 1.0)
	var sw := float(char_tex.get_width()) / 24.0
	var sh := float(char_tex.get_height()) / 15.0
	var dst := Rect2(-sw * 0.5, -sh * 0.5, sw, sh)
	var upper_rot := PI * 0.5 + _char_hand_cur.x * 0.24 - toss_amt * 0.32
	var waist_pos := char_feet + lower_step * 11.0
	for s_i in range(12, 24):
		var u_idx := float(s_i - 11)
		# Progressive forward/downward crouch lean (弯腰) + subtle mouse-follow sway!
		var bend_off := Vector2(_char_hand_cur.x * u_idx * 1.15 - toss_amt * u_idx * 1.8, -u_idx * (5.2 - 1.35 * bend_amt) + u_idx * 1.15 * bend_amt)
		var lp := waist_pos + bend_off
		var src := Rect2(float(s_i) * sw, 0.0, sw, sh)  # Use row 0 clean torso/head; we animate lively voxel arms below!
		draw_set_transform(lp, upper_rot, char_sc)
		draw_texture_rect_region(char_tex, dst, src, Color(1.0, 1.0, 1.0, alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 5. Lively Mouse-Following Voxel Rummaging Arms (or Outward Toss-Out Arm holding LOW-POLY item!)
	var sh_base := waist_pos + Vector2(_char_hand_cur.x * 6.0 - toss_amt * 8.0, -24.0 + 6.0 * bend_amt)
	var l_sh := sh_base + Vector2(-24.0, 2.0)
	var r_sh := sh_base + Vector2(24.0, 2.0)

	var dig_l := sin(_anim_clock * 11.5) * 7.5 * _char_rummage_e
	var dig_r := cos(_anim_clock * 11.5) * 8.5 * _char_rummage_e
	var l_hand := bag_mouth + Vector2(-12.0 + _char_hand_cur.x * 10.0, 4.0 + dig_l)
	var r_bag_hand := bag_mouth + Vector2(10.0 + _char_hand_cur.x * 16.0, 4.0 + _char_hand_cur.y * 6.0 + dig_r)
	var r_toss_hand := sh_base + Vector2(-58.0 - _char_toss_kick * 16.0, -14.0 - _char_toss_kick * 12.0)
	var r_hand := r_bag_hand.lerp(r_toss_hand, clampf(toss_amt, 0.0, 1.0))
	_char_r_hand_pos = r_hand

	var l_elbow := l_sh.lerp(l_hand, 0.5) + Vector2(-10.0, 4.0)
	var r_elbow := r_sh.lerp(r_hand, 0.5) + Vector2(10.0 * (1.0 - toss_amt), 6.0)

	# Chunky pixel-block sleeves + voxel hands (matching the 10.6x voxel grid!)
	draw_line(l_sh, l_elbow, dark, 18.0)
	draw_line(l_elbow, l_hand, dark, 15.0)
	draw_line(l_sh, l_elbow, shirt, 13.0)
	draw_line(l_elbow, l_hand, shirt, 11.0)
	draw_rect(Rect2(l_hand - Vector2(6.0, 6.0), Vector2(12.0, 12.0)), skin)

	draw_line(r_sh, r_elbow, dark, 18.0)
	draw_line(r_elbow, r_hand, dark, 15.0)
	draw_line(r_sh, r_elbow, shirt, 13.0)
	draw_line(r_elbow, r_hand, shirt, 11.0)
	draw_rect(Rect2(r_hand - Vector2(6.0, 6.0), Vector2(12.0, 12.0)), skin)

	# When dragging an item outside the bag, show the character's outstretched hand holding the matching LOW-POLY item!
	if _char_toss_t > 0.12 and not _dragging.is_empty():
		var did := String(_dragging.item.id)
		var wtex := _world_tex_for(did)
		var wslices := _world_slices_for(did)
		if wtex != null:
			_draw_stack_slice_range(wtex, wslices, 1, 0, 0, wslices - 1, r_hand + Vector2(-4.0, -4.0), Vector2(5.4, 5.4), -0.35, Vector2(0.0, -2.6), Color(1.0, 1.0, 1.0, alpha * clampf(_char_toss_t * 1.4, 0.0, 1.0)))

	# 6. Front half of low-poly backpack (slices 3..5) drawn OVER hands inside the bag mouth!
	_draw_stack_slice_range(low_bag_tex, 6, 1, 0, 3, 5, low_bag_c, low_bag_sc, PI * 0.5, low_bag_step, Color(1.0, 1.0, 1.0, alpha))

	# 7. Active low-poly thrown item arcs flying out of the character's hand onto the ground!
	for tf in _toss_fx:
		var fa := clampf(float(tf.life) / maxf(0.01, float(tf.max_life)), 0.0, 1.0) * alpha
		var tslices: int = int(tf.slices)
		_draw_stack_slice_range(tf.tex, tslices, 1, 0, 0, tslices - 1, Vector2(tf.pos), Vector2(5.2, 5.2), float(tf.rot), Vector2(0.0, -2.4), Color(1.0, 1.0, 1.0, fa))


func _draw_shaped_rucksack(prog: float, alpha: float) -> void:
	# 18-Layer Organic Open Backpack Sprite-Stack Pseudo-3D Model with REAL-TIME MOUSE-FOLLOW TILT!
	var bag_c := _bag_rect.get_center()
	var bag_tex: Texture2D = WorldData.TEX_UI_OPEN_BACKPACK
	var fit_sc := _bag_rect.size.x / 384.0
	var bag_sc := Vector2(6.0, 6.0) * fit_sc * (0.86 + 0.14 * clampf(prog, 0.0, 1.12))
	var bag_rot := _bag_tilt.x * 0.065
	# Each slice shifts smoothly with mouse parallax so you peer into the 3D soft open backpack!
	var slice_step := Vector2(_bag_tilt.x * 1.15, -2.3 + _bag_tilt.y * 0.85)
	var content_a := clampf((prog - 0.25) / 0.45, 0.0, 1.0)

	# Soft ground shadow beneath the entire organic backpack
	_draw_stack_slice_range(bag_tex, 18, 1, 0, 0, 2, bag_c + Vector2(12.0, 22.0), bag_sc, bag_rot, Vector2(0.0, -1.0), Color(0.01, 0.02, 0.03, 0.42 * alpha))

	# PASS 1: Bottom straps, metal D-rings & dark interior floor (layers 0..3)
	_draw_stack_slice_range(bag_tex, 18, 1, 0, 0, 3, bag_c, bag_sc, bag_rot, slice_step, Color(1, 1, 1, alpha))

	# PASS 2: Free-Form 3x HD Pixel-Stacked Physics Items nested INSIDE the 3D backpack cavity!
	if content_a > 0.02:
		var pouch_c := _pouch_rect.get_center() + slice_step * 4.0
		for it in pouch_items:
			var spec: Dictionary = ITEM_SPECS.get(String(it.id), {"hd_scale": 2.4})
			var base_sc: float = float(spec.hd_scale)
			var sc_vec := Vector2(base_sc * float(it.sx), base_sc * float(it.sy))
			var wp := pouch_c + Vector2(it.pos).rotated(bag_rot)
			# Soft shadow on the dark cloth floor
			_draw_hd_stacked_item_vec(it.hd_tex, int(it.hd_slices), wp + Vector2(5.0, 9.0), sc_vec, float(it.rot) + bag_rot, Color(0.01, 0.02, 0.02, 0.50 * content_a))
			# Crisp 3x HD pixel-stacked item!
			var top_p := wp - Vector2(0.0, float(it.lift_z))
			_draw_hd_stacked_item_vec(it.hd_tex, int(it.hd_slices), top_p, sc_vec, float(it.rot) + bag_rot, Color(1.0, 1.0, 1.0, content_a))
			# Progressive paper-tear visual on partially opened sealed ammo box (撕纸感!)
			if String(it.id) == "ammo_box" and int(it.get("clicks_left", 3)) < 3:
				var tear_stage := 3 - int(it.clicks_left)  # 1 or 2
				var lid_p := top_p + Vector2(0.0, -float(int(it.hd_slices) - 1) * 1.15)
				draw_set_transform(lid_p, float(it.rot) + bag_rot, Vector2.ONE)
				var gap_w := 18.0 if tear_stage == 1 else 36.0
				# Dark torn slit peeking into the cardboard box
				draw_rect(Rect2(-18.0, -14.0, gap_w, 6.0), Color(0.07, 0.06, 0.05, 0.92 * content_a))
				# Jagged curling pale-tan ripped paper flap peeling back!
				draw_rect(Rect2(-18.0 + gap_w - 4.0, -21.0 - float(tear_stage) * 3.0, 14.0, 9.0), Color(0.86, 0.78, 0.58, content_a))
				draw_rect(Rect2(-16.0 + gap_w - 2.0, -19.0 - float(tear_stage) * 3.0, 10.0, 4.0), Color(0.68, 0.22, 0.18, content_a))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		if pouch_items.is_empty():
			var empty_txt := "背囊空空如也 · 可将物品拖入"
			var esz := _font.get_string_size(empty_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
			draw_string(_font, pouch_c - Vector2(esz.x * 0.5, -4.0), empty_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.50, 0.54, 0.56, content_a))

	# PASS 3: Soft curved walls, open zipper mouth & folded-open curved top lid (layers 4..17)
	# Animated opening: reveal upper lid layers smoothly as prog goes 0.35 -> 1.0!
	var max_layer := int(lerpf(9.0, 17.0, clampf((prog - 0.25) / 0.65, 0.0, 1.0)))
	_draw_stack_slice_range(bag_tex, 18, 1, 0, 4, max_layer, bag_c, bag_sc, bag_rot, slice_step, Color(1, 1, 1, alpha))

	# Dynamic Capacity Limit Indicator cleanly floating beneath the open backpack when dragging in/out!
	if _cap_alpha > 0.05:
		var used := used_capacity()
		var ratio := clampf(float(used) / float(MAX_CAPACITY), 0.0, 1.0)
		var is_full := (used >= MAX_CAPACITY)
		var bar_w := 240.0
		var cap_x := bag_c.x - bar_w * 0.5
		var cap_y := _bag_rect.end.y - 6.0
		var cap_txt := "容量 %d / %d%s" % [used, MAX_CAPACITY, " · 已满" if is_full else ""]
		var cap_col := Color(0.86, 0.24, 0.22, _cap_alpha * alpha) if is_full else Color(0.86, 0.84, 0.76, _cap_alpha * alpha)
		draw_string(_font, Vector2(cap_x, cap_y + 10.0), cap_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, cap_col)
		var bar_r := Rect2(cap_x + 88.0, cap_y + 2.0, bar_w - 88.0, 8.0)
		draw_rect(bar_r, Color(0.05, 0.06, 0.07, 0.84 * _cap_alpha * alpha))
		var fill_c := Color(0.74, 0.14, 0.16, _cap_alpha * alpha) if is_full else Color(0.76, 0.64, 0.34, _cap_alpha * alpha)
		draw_rect(Rect2(bar_r.position + Vector2(1.0, 1.0), Vector2((bar_r.size.x - 2.0) * ratio, bar_r.size.y - 2.0)), fill_c)


func _draw_revolver_loading_showcase(alpha: float) -> void:
	# Magnified side-profile 3x HD Revolver + Left Swing-Out 6-Chamber Cylinder!
	var it := clampf(_rev_inspect_t, 0.0, 1.18)
	var ct := clampf(_cyl_swing_t, 0.0, 1.22)
	var show_a := clampf(it * 1.35, 0.0, 1.0) * alpha
	var r := _left_rect
	var rev_c := Vector2(r.get_center().x + 28.0, r.get_center().y + 10.0 - (1.0 - minf(1.0, it)) * 42.0)
	var kick_off := Vector2(_rev_kick * 5.0, -absf(_rev_kick) * 2.5)
	var rev_pos := rev_c + kick_off

	# Swung-out 6-chamber cylinder pops out cleanly to the LEFT on a steel crane arm!
	var cyl_pos := rev_pos + Vector2(-94.0 * ct, 8.0 * ct)
	var cyl_sc := (2.35 + _rev_kick * 0.08) * clampf(0.45 + 0.55 * ct, 0.0, 1.25)
	var rev_sc := (4.55 + _rev_kick * 0.10) * clampf(0.55 + 0.45 * it, 0.0, 1.2)
	_rev_showcase_rect = Rect2(cyl_pos.x - 62.0, rev_pos.y - 84.0, 265.0, 176.0)

	# 1. Hinged steel crane arm connecting the side-view revolver frame to the swung-out left cylinder!
	if ct > 0.06:
		draw_line(rev_pos + Vector2(-8.0, 10.0), cyl_pos, Color(0.18, 0.21, 0.26, show_a), 10.0)
		draw_line(rev_pos + Vector2(-8.0, 10.0), cyl_pos, Color(0.42, 0.47, 0.54, show_a), 5.0)

	# 2. Magnified 3x HD Side-View Revolver (12-layer pixel-stacked side profile!)
	_draw_hd_stacked_item(WorldData.TEX_UI_REVOLVER_HD, 12, rev_pos + Vector2(8.0, 14.0), rev_sc, -0.06, Color(0.01, 0.02, 0.03, 0.44 * show_a))
	_draw_hd_stacked_item(WorldData.TEX_UI_REVOLVER_HD, 12, rev_pos, rev_sc, -0.06 + _rev_kick * 0.03, Color(1.0, 1.0, 1.0, show_a))

	# 3. Left Swung-Out 6-Chamber Fluted Steel Cylinder showing LIVE loaded vs empty chambers!
	if ct > 0.04:
		var c_tex: Texture2D = WorldData.TEX_UI_REVOLVER_CYLINDER
		_draw_stack_slice_range(c_tex, 6, 1, 0, 0, 5, cyl_pos + Vector2(6.0, 10.0), Vector2(cyl_sc, cyl_sc), _cyl_rot_cur, Vector2(0.0, -0.9 * cyl_sc), Color(0.01, 0.02, 0.03, 0.45 * show_a))
		_draw_stack_slice_range(c_tex, 6, 1, 0, 0, 5, cyl_pos, Vector2(cyl_sc, cyl_sc), _cyl_rot_cur, Vector2(0.0, -0.9 * cyl_sc), Color(1.0, 1.0, 1.0, show_a))

		var top_c := cyl_pos + Vector2(0.0, -5.0 * 0.9 * cyl_sc)
		var ch_orbit := 10.6 * cyl_sc
		var ch_r := 3.9 * cyl_sc
		var hovering_drop := (not _dragging.is_empty()) and (String(_dragging.item.id) == "ammo") and _rev_showcase_rect.grow(16.0).has_point(_mouse_pos)
		for i in 6:
			var ang := _cyl_rot_cur - PI * 0.5 + float(i) * (TAU / 6.0)
			var cp := top_c + Vector2(cos(ang), sin(ang)) * ch_orbit
			draw_circle(cp, ch_r, Color(0.08, 0.10, 0.12, show_a))
			if i < revolver_ammo:
				draw_circle(cp, ch_r * 0.84, Color(0.86, 0.70, 0.28, show_a))
				draw_circle(cp, ch_r * 0.42, Color(0.84, 0.88, 0.92, show_a))
			else:
				var is_next := (i == revolver_ammo and hovering_drop)
				var ring_c := Color(0.96, 0.80, 0.36, show_a) if is_next else Color(0.24, 0.28, 0.34, show_a)
				draw_arc(cp, ch_r * 0.76, 0.0, TAU, 14, ring_c, 2.2 if is_next else 1.3)

		# Silky bullet insertion animation pressing into the top chamber!
		if _insert_bullet_t > 0.01:
			var ins_p := top_c + Vector2(0.0, -ch_orbit - _insert_bullet_t * 22.0)
			_draw_hd_stacked_item(WorldData.TEX_UI_AMMO_HD, 10, ins_p, 1.9 * (0.7 + 0.3 * _insert_bullet_t), 0.0, Color(1.0, 1.0, 1.0, show_a))

		# Live chamber count readout beneath the swung-out cylinder
		var cnt_txt := "%d / %d" % [revolver_ammo, revolver_max] if revolver_ammo < revolver_max else "已满 6 / 6"
		var csz := _font.get_string_size(cnt_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 13)
		var cnt_col := Color(0.94, 0.82, 0.46, show_a) if revolver_ammo < revolver_max else Color(0.46, 0.84, 0.56, show_a)
		draw_string(_font, Vector2(cyl_pos.x - csz.x * 0.5, cyl_pos.y + 62.0), cnt_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, cnt_col)


func _draw_flashlight_loading_showcase(alpha: float) -> void:
	# Unified Side-View Magnified 3x HD Flashlight + Unscrewing Left Tail-Cap Battery Bay!
	var it := clampf(_fl_inspect_t, 0.0, 1.18)
	var ct := clampf(_fl_cap_t, 0.0, 1.22)
	var show_a := clampf(it * 1.35, 0.0, 1.0) * alpha
	var r := _left_rect
	var fl_c := Vector2(r.get_center().x + 26.0, r.get_center().y + 10.0 - (1.0 - minf(1.0, it)) * 42.0)
	var kick_off := Vector2(_fl_kick * 5.0, -absf(_fl_kick) * 2.5)
	var fl_pos := fl_c + kick_off
	var fl_sc := (4.85 + _fl_kick * 0.10) * clampf(0.55 + 0.45 * it, 0.0, 1.2)
	var cap_pos := fl_pos + Vector2(-92.0 * ct, 4.0 * ct)
	_fl_showcase_rect = Rect2(cap_pos.x - 42.0, fl_pos.y - 74.0, 260.0, 152.0)

	# 1. Dark recessed cylindrical battery bay exposed at the left tail of the flashlight!
	var hovering_drop := (not _dragging.is_empty()) and (String(_dragging.item.id) == "battery") and _fl_showcase_rect.grow(16.0).has_point(_mouse_pos)
	if ct > 0.05:
		var bay_r := Rect2(fl_pos.x - 86.0, fl_pos.y - 26.0, 56.0, 34.0)
		draw_rect(bay_r, Color(0.08, 0.10, 0.12, 0.94 * show_a))
		draw_rect(bay_r, Color(0.42, 0.86, 0.56, show_a) if hovering_drop else Color(0.32, 0.36, 0.44, show_a), false, 2.0)
		# Brass contact spring inside the battery tube
		draw_line(Vector2(bay_r.end.x - 6.0, bay_r.get_center().y - 6.0), Vector2(bay_r.end.x - 16.0, bay_r.get_center().y + 6.0), Color(0.84, 0.68, 0.30, show_a), 2.0)

	# 2. Silky battery slide-in animation!
	if _insert_bat_t > 0.01:
		var bat_p := fl_pos + Vector2(-74.0 - _insert_bat_t * 36.0, -6.0)
		_draw_hd_stacked_item(WorldData.TEX_UI_BATTERY_HD, 10, bat_p, 2.2, PI * 0.5, Color(1.0, 1.0, 1.0, show_a))

	# 3. Magnified 3x HD Side-View Tactical Flashlight (10-layer pixel-stacked!)
	_draw_hd_stacked_item(WorldData.TEX_UI_FLASHLIGHT_HD, 10, fl_pos + Vector2(8.0, 14.0), fl_sc, 0.0, Color(0.01, 0.02, 0.03, 0.44 * show_a))
	_draw_hd_stacked_item(WorldData.TEX_UI_FLASHLIGHT_HD, 10, fl_pos, fl_sc, _fl_kick * 0.025, Color(1.0, 1.0, 1.0, show_a))

	# 4. Unscrewed knurled aluminum tail-cap floating cleanly to the LEFT!
	if ct > 0.05:
		var cap_r := Rect2(cap_pos.x - 14.0, cap_pos.y - 28.0, 22.0, 38.0)
		draw_rect(Rect2(cap_r.position + Vector2(4, 6), cap_r.size), Color(0.01, 0.02, 0.03, 0.42 * show_a))
		draw_rect(cap_r, Color(0.24, 0.28, 0.34, show_a))
		draw_rect(Rect2(cap_r.end.x - 6.0, cap_r.position.y + 4.0, 6.0, cap_r.size.y - 8.0), Color(0.56, 0.62, 0.70, show_a))

	# 5. Phone-style battery charge readout beneath the flashlight showcase!
	var bw := 68.0
	var bh := 22.0
	var bx := fl_pos.x - bw * 0.5
	var by := fl_pos.y + 42.0
	draw_rect(Rect2(bx, by, bw, bh), Color(0.18, 0.21, 0.26, 0.94 * show_a))
	draw_rect(Rect2(bx + bw, by + 6.0, 5.0, bh - 12.0), Color(0.36, 0.40, 0.48, show_a))
	draw_rect(Rect2(bx + 3.0, by + 3.0, bw - 6.0, bh - 6.0), Color(0.06, 0.08, 0.10, 0.96 * show_a))
	if fl_has_battery and fl_battery_pct > 0.0:
		var fc := Color(0.30, 0.84, 0.46, show_a) if fl_battery_pct > 40.0 else (Color(0.94, 0.70, 0.24, show_a) if fl_battery_pct > 15.0 else Color(0.88, 0.18, 0.20, show_a))
		draw_rect(Rect2(bx + 4.0, by + 4.0, (bw - 8.0) * (fl_battery_pct / 100.0), bh - 8.0), fc)
	var btxt := "%d%%" % int(ceil(fl_battery_pct)) if fl_has_battery else "未装电池"
	var bsz := _font.get_string_size(btxt, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
	draw_string(_font, Vector2(fl_pos.x - bsz.x * 0.5, by + bh + 16.0), btxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.90, 0.92, 0.94, show_a))


func _draw_stack_slice_range(tex: Texture2D, total_slices: int, rows: int, row: int, s_from: int, s_to: int, pos: Vector2, sc: Vector2, rot: float, step_vec: Vector2, mod: Color) -> void:
	var sw := float(tex.get_width()) / float(total_slices)
	var sh := float(tex.get_height()) / float(rows)
	var dst := Rect2(-sw * 0.5, -sh * 0.5, sw, sh)
	for s_i in range(s_from, mini(s_to + 1, total_slices)):
		var src := Rect2(float(s_i) * sw, float(row) * sh, sw, sh)
		var lp := pos + step_vec * float(s_i)
		draw_set_transform(lp, rot, sc)
		draw_texture_rect_region(tex, dst, src, mod)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_hd_stacked_item(tex: Texture2D, slices: int, pos: Vector2, px_scale: float, rot: float, mod: Color) -> void:
	_draw_hd_stacked_item_vec(tex, slices, pos, Vector2(px_scale, px_scale), rot, mod)


func _draw_hd_stacked_item_vec(tex: Texture2D, slices: int, pos: Vector2, sc: Vector2, rot: float, mod: Color) -> void:
	var sw := float(tex.get_width()) / float(slices)
	var sh := float(tex.get_height())
	var dst := Rect2(-sw * 0.5, -sh * 0.5, sw, sh)
	var step := 1.15 * (sc.y / 2.4)
	for s_i in slices:
		var src := Rect2(s_i * sw, 0.0, sw, sh)
		var lp := Vector2(pos.x, pos.y - float(s_i) * step)
		draw_set_transform(lp, rot, sc)
		draw_texture_rect_region(tex, dst, src, mod)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _tick_container_search_and_physics(dt: float) -> void:
	var zones: Array = active_container.get("zones", [])
	for zi in zones.size():
		var z: Dictionary = zones[zi]
		var st := String(z.state)
		if st == "searching":
			z.search_t = float(z.search_t) + dt
			z.shake = maxf(float(z.get("shake", 0.0)) - dt * 8.0, 1.35)
			if float(z.search_t) >= float(z.search_dur):
				z.state = "revealed"
				z.reveal_anim = 1.0
				z.shake = 6.5
				_container_shake = 4.2
				# Pop newly revealed items with crisp Q-elastic bounce!
				for cit in z.items:
					cit.sx = 1.32
					cit.sy = 0.72
					cit.vsx = -2.8
					cit.vsy = 2.8
					cit.vel = Vector2(randf_range(-28.0, 28.0), randf_range(-22.0, 22.0))
				if zi < _container_zone_rects.size():
					var zc := _container_zone_rects[zi].get_center()
					_spawn_bag_sparks(zc, 12, Color("8ed2f2"), 145.0)
					_spawn_bag_sparks(zc, 6, Color("f6d468"), 110.0)
				_char_vbounce += 4.2
				container_zone_revealed.emit()
				SearchableContainer.ensure_active_zone_searching(active_container)
		else:
			z.shake = maxf(0.0, float(z.get("shake", 0.0)) - dt * 18.0)
			if st == "revealed":
				z.reveal_anim = maxf(0.0, float(z.get("reveal_anim", 0.0)) - dt * 3.8)

		# Gentle free-form physics & soft overlap stacking inside revealed zones
		if String(z.state) == "revealed":
			var z_items: Array = z.items
			var lim_x := 36.0
			var lim_y := 38.0
			if zi < _container_zone_rects.size():
				lim_x = maxf(14.0, _container_zone_rects[zi].size.x * 0.5 - 20.0)
				lim_y = maxf(14.0, _container_zone_rects[zi].size.y * 0.5 - 20.0)
			for cit in z_items:
				cit.pos = Vector2(cit.pos) + Vector2(cit.get("vel", Vector2.ZERO)) * dt
				cit.vel = Vector2(cit.get("vel", Vector2.ZERO)) * exp(-dt * 6.5)
				cit.rot = wrapf(float(cit.get("rot", 0.0)) + float(cit.get("vrot", 0.0)) * dt, -PI, PI)
				cit.vrot = float(cit.get("vrot", 0.0)) * exp(-dt * 5.8)
				var sx := float(cit.get("sx", 1.0))
				var sy := float(cit.get("sy", 1.0))
				var vsx := float(cit.get("vsx", 0.0)) + ((1.0 - sx) * 260.0 - float(cit.get("vsx", 0.0)) * 13.0) * dt
				var vsy := float(cit.get("vsy", 0.0)) + ((1.0 - sy) * 260.0 - float(cit.get("vsy", 0.0)) * 13.0) * dt
				cit.vsx = vsx
				cit.vsy = vsy
				cit.sx = clampf(sx + vsx * dt, 0.72, 1.36)
				cit.sy = clampf(sy + vsy * dt, 0.72, 1.36)
				var cp: Vector2 = cit.pos
				cp.x = clampf(cp.x, -lim_x, lim_x)
				cp.y = clampf(cp.y, -lim_y, lim_y)
				cit.pos = cp
			# Soft overlap separation (0.68x allows natural stacking inside shelves!)
			for a_i in z_items.size():
				for b_i in range(a_i + 1, z_items.size()):
					var a: Dictionary = z_items[a_i]
					var b: Dictionary = z_items[b_i]
					var diff: Vector2 = Vector2(b.pos) - Vector2(a.pos)
					var min_d := 24.0
					var d2 := diff.length_squared()
					if d2 < min_d * min_d:
						var dist := sqrt(maxf(0.01, d2))
						var n := diff / dist if dist > 0.1 else Vector2(1.0, 0.0)
						var push := (min_d - dist) * 0.35
						a.pos = (Vector2(a.pos) - n * push).clamp(Vector2(-lim_x, -lim_y), Vector2(lim_x, lim_y))
						b.pos = (Vector2(b.pos) + n * push).clamp(Vector2(-lim_x, -lim_y), Vector2(lim_x, lim_y))


func _find_container_zone_at(screen_pos: Vector2) -> int:
	for zi in _container_zone_rects.size():
		if _container_zone_rects[zi].grow(4.0).has_point(screen_pos):
			return zi
	return -1


func _find_container_item_at(screen_pos: Vector2) -> Dictionary:
	var zones: Array = active_container.get("zones", [])
	for zi in range(zones.size()):
		if zi >= _container_zone_rects.size():
			continue
		var z: Dictionary = zones[zi]
		if String(z.state) != "revealed":
			continue
		var zc := _container_zone_rects[zi].get_center()
		var z_items: Array = z.items
		for ii in range(z_items.size() - 1, -1, -1):
			var cit: Dictionary = z_items[ii]
			var spec: Dictionary = ITEM_SPECS.get(String(cit.id), {"radius": 24.0})
			var ipos := zc + Vector2(cit.pos)
			if ipos.distance_to(screen_pos) <= float(spec.radius) * 1.15:
				return {"zone_idx": zi, "item_idx": ii}
	return {}


func _draw_container_panel(prog: float, alpha: float) -> void:
	var ctex: Texture2D = active_container.ui_tex
	var total_slices: int = int(active_container.ui_slices)
	var back_end: int = int(active_container.ui_back_end)
	var front_start: int = int(active_container.ui_front_start)
	var sw := float(ctex.get_width()) / float(total_slices)
	var sh := float(ctex.get_height())
	var fit_sc := minf(_container_rect.size.x / sw, _container_rect.size.y / sh)
	var sc_val := fit_sc * (0.86 + 0.14 * clampf(prog, 0.0, 1.12))
	var cont_sc := Vector2(sc_val, sc_val)
	var cont_rot := _container_tilt.x * 0.055
	var slice_step := Vector2(_container_tilt.x * 1.15, -2.0 + _container_tilt.y * 0.78)
	var shake_off := Vector2(sin(_anim_clock * 46.0), cos(_anim_clock * 38.0)) * (_container_shake * 0.65)
	var cont_c := _container_rect.get_center() + shake_off
	var content_a := clampf((prog - 0.25) / 0.45, 0.0, 1.0) * alpha

	# Compute live zone screen rects aligned to the recessed interior shelf plane (slice ~5)
	var zones: Array = active_container.get("zones", [])
	_container_zone_rects.clear()
	var shelf_origin := cont_c + slice_step * 5.0 - Vector2(sw * sc_val * 0.5, sh * sc_val * 0.5)
	for zi in zones.size():
		var nr: Rect2 = zones[zi].norm_rect
		var zr := Rect2(
			shelf_origin.x + nr.position.x * sw * sc_val,
			shelf_origin.y + nr.position.y * sh * sc_val,
			nr.size.x * sw * sc_val,
			nr.size.y * sh * sc_val
		)
		_container_zone_rects.append(zr)

	# PASS 0: Ground drop shadow beneath the 3x HD container
	_draw_stack_slice_range(ctex, total_slices, 1, 0, 0, 2, cont_c + Vector2(12.0, 20.0), cont_sc, cont_rot, Vector2(0.0, -1.0), Color(0.01, 0.02, 0.03, 0.42 * alpha))

	# PASS 1: Deep cold backplate, cabinet sides & internal shelves (slices 0..back_end)
	_draw_stack_slice_range(ctex, total_slices, 1, 0, 0, back_end, cont_c, cont_sc, cont_rot, slice_step, Color(1, 1, 1, alpha))

	# PASS 2: 3x HD Sprite-Stacked items nested INSIDE each REVEALED compartment!
	if content_a > 0.02:
		var hov_zone := _find_container_zone_at(_mouse_pos)
		for zi in zones.size():
			var z: Dictionary = zones[zi]
			if String(z.state) != "revealed":
				continue
			var zr: Rect2 = _container_zone_rects[zi]
			var zc := zr.get_center()
			# Subtle icy highlight when hovering a revealed zone while dragging an item in
			if not _dragging.is_empty() and hov_zone == zi:
				draw_rect(zr.grow(-2.0), Color(0.42, 0.78, 0.94, 0.14 * content_a))
				draw_rect(zr.grow(-2.0), Color(0.56, 0.86, 0.98, 0.48 * content_a), false, 2.0)

			var z_items: Array = z.items
			for cit in z_items:
				var iid := String(cit.id)
				var spec: Dictionary = ITEM_SPECS.get(iid, {"hd_scale": 2.2, "hd_slices": 10})
				var base_sc: float = float(spec.hd_scale) * 0.88
				var sc_vec := Vector2(base_sc * float(cit.get("sx", 1.0)), base_sc * float(cit.get("sy", 1.0)))
				var htex := _hd_tex_for(iid, _world_tex_for(iid))
				var hslices := int(spec.hd_slices)
				var wp := zc + Vector2(cit.pos).rotated(cont_rot)
				_draw_hd_stacked_item_vec(htex, hslices, wp + Vector2(4.0, 8.0), sc_vec, float(cit.get("rot", 0.0)) + cont_rot, Color(0.01, 0.02, 0.03, 0.48 * content_a))
				_draw_hd_stacked_item_vec(htex, hslices, wp, sc_vec, float(cit.get("rot", 0.0)) + cont_rot, Color(1.0, 1.0, 1.0, content_a))
				var cnt := int(cit.get("count", 1))
				if cnt > 1:
					var btxt := "×%d" % cnt
					var bsz := _font.get_string_size(btxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
					var br := Rect2(wp.x + 8.0, wp.y + 4.0, bsz.x + 6.0, 14.0)
					draw_rect(br, Color(0.06, 0.08, 0.12, 0.86 * content_a))
					draw_rect(Rect2(br.position.x, br.position.y, br.size.x, 1.5), Color(0.62, 0.84, 0.96, 0.85 * content_a))
					draw_string(_font, br.position + Vector2(3.0, 11.0), btxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.95, 0.97, 1.0, content_a))

			if z_items.is_empty():
				var etxt := "空"
				var esz := _font.get_string_size(etxt, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
				draw_string(_font, zc - Vector2(esz.x * 0.5, -4.0), etxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.46, 0.56, 0.66, 0.55 * content_a))

	# PASS 3: Front beveled rim, rubber gasket, hinges & top header fascia (slices front_start..end)
	_draw_stack_slice_range(ctex, total_slices, 1, 0, front_start, total_slices - 1, cont_c, cont_sc, cont_rot, slice_step, Color(1, 1, 1, alpha))

	# PASS 4: Diegetic Frosted Glass / Door Covers on "covered", "searching", and popping-open zones!
	if content_a > 0.02:
		var front_off := slice_step * float(total_slices - 6)
		for zi in zones.size():
			var z: Dictionary = zones[zi]
			var st := String(z.state)
			var rev_anim := float(z.get("reveal_anim", 0.0))
			if st == "revealed" and rev_anim <= 0.01:
				continue
			var base_zr: Rect2 = _container_zone_rects[zi]
			var z_shake := Vector2(sin(_anim_clock * 34.0 + float(zi)), cos(_anim_clock * 29.0 + float(zi))) * float(z.get("shake", 0.0))
			var zr := Rect2(base_zr.position + front_off + z_shake, base_zr.size)
			var cover_a := content_a if st != "revealed" else content_a * rev_anim
			if st == "revealed":
				# Pop & slide outward as cover disappears!
				zr.position.y -= (1.0 - rev_anim) * 14.0
				zr = zr.grow((1.0 - rev_anim) * 5.0)

			# Opaque frosted-glass pixel shutter door completely hiding contents behind it
			draw_rect(zr, Color(0.14, 0.19, 0.25, 0.96 * cover_a))
			draw_rect(zr.grow(-3.0), Color(0.20, 0.28, 0.36, 0.95 * cover_a))
			# Top & left metallic bevel + bottom/right shadow
			draw_rect(Rect2(zr.position.x, zr.position.y, zr.size.x, 3.0), Color(0.46, 0.58, 0.68, 0.85 * cover_a))
			draw_rect(Rect2(zr.position.x, zr.position.y, 3.0, zr.size.y), Color(0.38, 0.48, 0.58, 0.78 * cover_a))
			draw_rect(Rect2(zr.position.x, zr.end.y - 3.0, zr.size.x, 3.0), Color(0.08, 0.11, 0.15, 0.90 * cover_a))
			# Diagonal frosted-glass pixel sheen streaks
			for k in 3:
				var sx0 := zr.position.x + 12.0 + float(k) * 26.0
				var sy0 := zr.position.y + 10.0
				draw_line(Vector2(sx0, sy0), Vector2(sx0 - 8.0, sy0 + 22.0), Color(0.56, 0.74, 0.86, 0.24 * cover_a), 3.0)
			# Brushed steel vertical handle on inner edge
			var hx := (zr.end.x - 10.0) if (zi % 2 == 0) else (zr.position.x + 7.0)
			draw_rect(Rect2(hx, zr.get_center().y - 14.0, 3.0, 28.0), Color(0.68, 0.76, 0.84, 0.85 * cover_a))

			var zc := zr.get_center()
			if st == "searching":
				var prog_z := clampf(float(z.search_t) / maxf(0.1, float(z.search_dur)), 0.0, 1.0)
				# Tactile scanning bar shimmer sweeping across the frosted door
				var scan_y := zr.position.y + 6.0 + fmod(_anim_clock * 64.0, maxf(10.0, zr.size.y - 12.0))
				draw_rect(Rect2(zr.position.x + 4.0, scan_y, zr.size.x - 8.0, 3.0), Color(0.95, 0.80, 0.36, 0.36 * cover_a))
				# Golden circular progress ring + orbiting magnifying glass (Delta-Force / extraction style!)
				var rr := 20.0
				draw_circle(zc, rr + 3.0, Color(0.06, 0.08, 0.12, 0.72 * cover_a))
				draw_arc(zc, rr, 0.0, TAU, 32, Color(0.12, 0.15, 0.20, 0.88 * cover_a), 3.8)
				draw_arc(zc, rr, -PI * 0.5, -PI * 0.5 + TAU * prog_z, 32, Color(0.95, 0.78, 0.32, 0.96 * cover_a), 3.2)
				var orb := Vector2(cos(_anim_clock * 5.6) * 2.4, sin(_anim_clock * 5.6) * 2.4)
				var mc := zc + orb + Vector2(-2.0, -2.0)
				draw_arc(mc, 6.0, 0.0, TAU, 18, Color(0.94, 0.96, 1.0, 0.94 * cover_a), 2.0)
				draw_line(mc + Vector2(4.2, 4.2), mc + Vector2(9.0, 9.0), Color(0.94, 0.82, 0.44, 0.96 * cover_a), 2.4)
				# Active border pulse on the cabinet compartment
				draw_rect(zr.grow(-1.0), Color(0.95, 0.78, 0.32, (0.45 + 0.30 * sin(_anim_clock * 9.0)) * cover_a), false, 2.0)
			elif st == "covered":
				# Subtle waiting-to-search emblem
				draw_arc(zc, 11.0, 0.0, TAU, 18, Color(0.46, 0.58, 0.68, 0.42 * cover_a), 1.8)
				draw_circle(zc, 3.0, Color(0.56, 0.68, 0.78, 0.50 * cover_a))

	# Container name & progress readout cleanly beneath the 3x HD fridge
	var rev_cnt := 0
	for z in zones:
		if String(z.state) == "revealed":
			rev_cnt += 1
	var status_str := "已搜完" if rev_cnt >= zones.size() else "搜索中 %d/%d" % [rev_cnt, zones.size()]
	var title_txt := "%s · %s" % [String(active_container.name), status_str]
	var tsz := _font.get_string_size(title_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
	var tx := cont_c.x - tsz.x * 0.5
	var ty := _container_rect.end.y + 10.0
	draw_string(_font, Vector2(tx + 1.0, ty + 1.0), title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.04, 0.05, 0.07, 0.9 * alpha))
	draw_string(_font, Vector2(tx, ty), title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.84, 0.90, 0.96, alpha))

