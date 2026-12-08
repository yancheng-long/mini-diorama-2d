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
signal hotbar_modified

const MAX_CAPACITY := 8
const BELT_SLOT := 44.0
const BELT_GAP := 6.0

# 3x HD item specs (size cost, collision radius, HD texture, layers, usable)
const ITEM_SPECS := {
	"revolver": {"vol": 2, "radius": 34.0, "hd_slices": 12, "hd_scale": 2.35, "usable": false, "name": "左轮手枪"},
	"water":    {"vol": 1, "radius": 24.0, "hd_slices": 15, "hd_scale": 2.45, "usable": true,  "name": "矿泉水"},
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

# Live player status fed from game_main
var player_health: int = 100
var player_outfit_idx: int = 0

# Seamless open/close animation state
var _open_t: float = 0.0
var _open_vel: float = 0.0
var _cap_alpha: float = 0.0
var _font: Font

# Physics & drag state
var _dragging: Dictionary = {}   # {source:"pouch"|"belt", orig_slot:int, item:Dict, grab_off:Vector2, prev_mouse:Vector2}
var _mouse_pos: Vector2 = Vector2.ZERO
var _bag_rect: Rect2 = Rect2()
var _pouch_rect: Rect2 = Rect2()
var _left_rect: Rect2 = Rect2()
var _belt_rects: Array[Rect2] = []

# Bongo-Cat portrait live animation state
var _char_hand_norm: Vector2 = Vector2(0.0, 0.0)   # (-1..1, -1..1) tracks dragged item inside bag!
var _char_hand_cur: Vector2 = Vector2(0.0, 0.0)
var _char_bounce: float = 0.0
var _char_vbounce: float = 0.0
var _char_toss_t: float = 0.0
var _anim_clock: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func bind_hotbar(hb: StackedHotbar) -> void:
	_hotbar = hb


func set_player_state(hp: int, outfit_idx: int) -> void:
	player_health = hp
	player_outfit_idx = outfit_idx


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


func close_bag() -> void:
	if not is_open:
		return
	_cancel_drag()
	is_open = false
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
	return fallback


func add_pouch_item(item_id: String, item_name: String, tex: Texture2D, slices: int, drop_local: Vector2 = Vector2.INF) -> bool:
	if not can_add_item(item_id):
		return false
	var spec: Dictionary = ITEM_SPECS.get(item_id, {"vol": 1, "radius": 24.0, "hd_slices": slices, "hd_scale": 2.4})
	_next_uid += 1
	var spawn_p := drop_local
	if spawn_p == Vector2.INF:
		spawn_p = Vector2(randf_range(-85.0, 85.0), randf_range(-55.0, 65.0))
	pouch_items.append({
		"uid": _next_uid, "id": item_id, "name": item_name,
		"tex": tex, "slices": slices,
		"hd_tex": _hd_tex_for(item_id, tex), "hd_slices": int(spec.hd_slices),
		"pos": spawn_p, "vel": Vector2(randf_range(-25, 25), randf_range(-25, 25)),
		"rot": randf_range(-0.45, 0.45), "vrot": randf_range(-2.2, 2.2),
		"radius": float(spec.radius),
		"sx": 1.24, "sy": 0.78, "vsx": 0.0, "vsy": 0.0, "lift_z": 0.0,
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
	var dragging_out := (not _dragging.is_empty()) and (not _bag_rect.grow(16.0).has_point(_mouse_pos))
	_char_toss_t = lerpf(_char_toss_t, 1.0 if dragging_out else 0.0, minf(1.0, dt * 12.0))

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

		# 4. Soft cloth pouch wall bounce with Q-elastic cushion rebound!
		for it in pouch_items:
			var p: Vector2 = it.pos
			var v: Vector2 = it.vel
			var r: float = float(it.radius) * 0.68
			var bounced := false
			if p.x < -half_w + r:
				p.x = -half_w + r
				v.x = absf(v.x) * 0.58
				bounced = true
			elif p.x > half_w - r:
				p.x = half_w - r
				v.x = -absf(v.x) * 0.58
				bounced = true
			if p.y < -half_h + r:
				p.y = -half_h + r
				v.y = absf(v.y) * 0.58
				bounced = true
			elif p.y > half_h - r:
				p.y = half_h - r
				v.y = -absf(v.y) * 0.58
				bounced = true
			if bounced and v.length() > 35.0:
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
				if not _bag_rect.grow(18.0).has_point(_mouse_pos) and not _left_rect.grow(14.0).has_point(_mouse_pos):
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
	for i in _belt_rects.size():
		if _belt_rects[i].has_point(pos):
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
		_dragging = {"source": "pouch", "orig_slot": -1, "orig_count": 1, "item": it, "prev_mouse": _mouse_pos}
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
		}
		_char_vbounce += 4.0
		_dragging = {"source": "belt", "orig_slot": bi, "orig_count": orig_cnt, "item": it, "prev_mouse": _mouse_pos}


func _try_release() -> void:
	var it: Dictionary = _dragging.item
	var release_vel := ((_mouse_pos - Vector2(_dragging.prev_mouse)) * 42.0).limit_length(360.0)

	# 1. Dropped into Quick Belt slot?
	var bi := _find_belt_slot_at(_mouse_pos)
	if bi >= 0 and _hotbar != null:
		var dst: Dictionary = _hotbar.slots[bi]
		if String(dst.id) == "":
			_hotbar.slots[bi] = {
				"id": String(it.id), "name": String(it.name),
				"tex": it.tex, "slices": int(it.slices), "count": 1,
			}
			_dragging = {}
			_hotbar.queue_redraw()
			hotbar_modified.emit()
			_char_vbounce += 3.5
			return
		elif String(dst.id) == String(it.id) and String(it.id) != "revolver":
			dst.count = int(dst.count) + 1
			_dragging = {}
			_hotbar.queue_redraw()
			hotbar_modified.emit()
			_char_vbounce += 3.5
			return

	# 2. Dropped inside the backpack pouch? (Checks capacity if coming from belt!)
	if _bag_rect.grow(10.0).has_point(_mouse_pos):
		var coming_from_belt := (String(_dragging.source) == "belt")
		if coming_from_belt and not can_add_item(String(it.id)):
			# Full! Bounce back to belt cleanly
			_cancel_drag()
			return
		it.pos = _mouse_pos - _pouch_rect.get_center()
		it.vel = release_vel
		it.vrot = randf_range(-4.5, 4.5)
		it.vsx = 6.2
		it.vsy = -6.2
		pouch_items.append(it)
		_dragging = {}
		_char_vbounce += 5.0
		return

	# 3. Dropped OUTSIDE the backpack -> AUTOMATICALLY DISCARD TO THE 2D MAP!
	var drop_id := String(it.id)
	var drop_name := String(it.name)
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

	# Overall centered composition: Left Portrait Panel + Right Shaped Military Backpack
	var left_w := 228.0
	var bag_w := 372.0
	var bag_h := 336.0
	var gap := 22.0
	var total_w := left_w + gap + bag_w
	var swing_y := (1.0 - prog) * 280.0
	var base_x := (vp.x - total_w) * 0.5
	var base_y := (vp.y - bag_h) * 0.5 - 6.0 + swing_y

	_left_rect = Rect2(base_x, base_y + 18.0, left_w, bag_h - 18.0)
	_bag_rect = Rect2(base_x + left_w + gap, base_y, bag_w, bag_h)
	_pouch_rect = Rect2(_bag_rect.position.x + 28.0, _bag_rect.position.y + 42.0, bag_w - 56.0, bag_h - 74.0)

	# === LEFT PANEL: LIVE PLAYER STATUS + BONGO-CAT RUMMAGING CHARACTER + QUICK BELT ===
	_draw_left_portrait_panel(alpha)

	# === RIGHT PANEL: TRUE SHAPED PIXEL-STACKED MILITARY RUCKSACK + PHYSICS POUCH ===
	_draw_shaped_rucksack(prog, alpha)

	# === FLOATING DRAGGED ITEM + DISCARD TO MAP PROMPT ===
	if not _dragging.is_empty():
		var dit: Dictionary = _dragging.item
		var outside := (not _bag_rect.grow(10.0).has_point(_mouse_pos)) and (_find_belt_slot_at(_mouse_pos) < 0)
		var spec: Dictionary = ITEM_SPECS.get(String(dit.id), {"hd_scale": 2.4})
		var sc: float = float(spec.hd_scale) * 1.12
		# Lifted shadow
		_draw_hd_stacked_item(dit.hd_tex, int(dit.hd_slices), _mouse_pos + Vector2(10.0, 18.0), sc, float(dit.rot), Color(0.01, 0.02, 0.02, 0.42))
		_draw_hd_stacked_item(dit.hd_tex, int(dit.hd_slices), _mouse_pos - Vector2(0.0, 12.0), sc, float(dit.rot), Color(1.0, 1.0, 1.0, 1.0))

		if outside:
			var tip := "松手丢弃到地面"
			var sz := _font.get_string_size(tip, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
			var pr := Rect2(_mouse_pos.x - sz.x * 0.5 - 10.0, _mouse_pos.y + 28.0, sz.x + 20.0, 22.0)
			draw_rect(pr, Color(0.46, 0.07, 0.08, 0.92))
			draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 2.0), Color(0.88, 0.24, 0.22, 0.95))
			draw_string(_font, Vector2(pr.position.x + 10.0, pr.position.y + 15.0), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.98, 0.92, 0.90))


func _draw_left_portrait_panel(alpha: float) -> void:
	var r := _left_rect
	# Drop shadow + 4-layer pixel-stacked tactical card
	draw_rect(Rect2(r.position + Vector2(6.0, 10.0), r.size), Color(0.01, 0.02, 0.03, 0.50 * alpha))
	for l in 4:
		var ly := r.position.y - float(l) * 2.0
		var lr := Rect2(r.position.x, ly, r.size.x, r.size.y)
		var f := float(l) / 3.0
		var c := Color(0.11, 0.13, 0.15).lerp(Color(0.20, 0.23, 0.26), f)
		c.a = (0.86 + 0.10 * f) * alpha
		draw_rect(lr, c)

	var top := Rect2(r.position.x, r.position.y - 6.0, r.size.x, r.size.y)
	draw_rect(top.grow(-6.0), Color(0.09, 0.11, 0.13, 0.95 * alpha))

	# 1. Player Live Status Header (HP Bar + Rummaging state text)
	var hp_ratio := clampf(float(player_health) / 100.0, 0.0, 1.0)
	var state_txt := "准备丢弃…" if _char_toss_t > 0.35 else ("翻找背包中…" if not _dragging.is_empty() else "整理物资")
	draw_string(_font, top.position + Vector2(14.0, 24.0), state_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.88, 0.86, 0.78, alpha))
	draw_string(_font, top.position + Vector2(top.size.x - 62.0, 24.0), "%d / 100" % player_health, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.70, 0.76, 0.72, alpha))

	var hp_bar := Rect2(top.position.x + 14.0, top.position.y + 32.0, top.size.x - 28.0, 9.0)
	draw_rect(hp_bar, Color(0.05, 0.06, 0.08, alpha))
	var hp_col := Color(0.68, 0.14, 0.16, alpha) if hp_ratio < 0.35 else Color(0.38, 0.68, 0.44, alpha)
	draw_rect(Rect2(hp_bar.position + Vector2(1.0, 1.0), Vector2((hp_bar.size.x - 2.0) * hp_ratio, hp_bar.size.y - 2.0)), hp_col)

	# 2. BONGO-CAT STYLE LIVE RUMMAGING PIXEL CHARACTER STAGE!
	var stage := Rect2(top.position.x + 14.0, top.position.y + 50.0, top.size.x - 28.0, 168.0)
	draw_rect(stage, Color(0.07, 0.09, 0.10, 0.96 * alpha))
	# Subtle pixel floor / desk line
	draw_rect(Rect2(stage.position.x, stage.end.y - 44.0, stage.size.x, 44.0), Color(0.11, 0.13, 0.14, alpha))
	draw_rect(Rect2(stage.position.x, stage.end.y - 44.0, stage.size.x, 2.0), Color(0.24, 0.27, 0.30, alpha))

	var pal: Dictionary = OUTFIT_COLORS[player_outfit_idx % OUTFIT_COLORS.size()]
	var shirt: Color = pal.shirt
	var dark: Color = pal.dark
	var hair: Color = pal.hair
	var skin: Color = pal.skin
	shirt.a = alpha; dark.a = alpha; hair.a = alpha; skin.a = alpha

	var cx := stage.get_center().x + _char_hand_cur.x * 10.0 - _char_toss_t * 14.0
	var breath := sin(_anim_clock * 3.2) * 2.0
	var cy := stage.position.y + 78.0 + breath + _char_bounce * 3.2
	var px := 6.0  # Chunky crisp 6px pixel-art portrait scale!

	# Shoulders & Torso hunched forward over the open backpack
	draw_rect(Rect2(cx - 5.0 * px, cy + 1.0 * px, 10.0 * px, 7.0 * px), dark)
	draw_rect(Rect2(cx - 4.0 * px, cy + 1.0 * px, 8.0 * px, 6.0 * px), shirt)
	# Head (tilts & tracks dragged item!)
	var hx := cx + _char_hand_cur.x * 8.0
	var hy := cy - 5.0 * px + _char_hand_cur.y * 4.0
	draw_rect(Rect2(hx - 3.5 * px, hy, 7.0 * px, 6.0 * px), skin)
	# Hair cap
	draw_rect(Rect2(hx - 3.8 * px, hy - 1.2 * px, 7.6 * px, 2.8 * px), hair)
	draw_rect(Rect2(hx - 3.8 * px, hy + 1.0 * px, 1.2 * px, 2.2 * px), hair)
	draw_rect(Rect2(hx + 2.6 * px, hy + 1.0 * px, 1.2 * px, 2.2 * px), hair)
	# Expressive pixel eyes looking DOWN into the backpack (or looking outward when tossing!)
	var eye_dx := clampf(_char_hand_cur.x * 4.0, -4.0, 4.0)
	var eye_dy := 3.2 * px + clampf(_char_hand_cur.y * 2.0, -2.0, 3.0)
	draw_rect(Rect2(hx - 2.0 * px + eye_dx, hy + eye_dy, px * 0.9, px * 0.9), Color(0.10, 0.10, 0.12, alpha))
	draw_rect(Rect2(hx + 1.1 * px + eye_dx, hy + eye_dy, px * 0.9, px * 0.9), Color(0.10, 0.10, 0.12, alpha))

	# Mini open canvas backpack sitting right in front of the character (Bongo-Cat desk foreground!)
	var mb_r := Rect2(stage.get_center().x - 58.0, stage.end.y - 54.0, 116.0, 46.0)
	draw_rect(Rect2(mb_r.position.x - 4.0, mb_r.position.y + 4.0, mb_r.size.x + 8.0, mb_r.size.y), Color(0.16, 0.20, 0.16, alpha))
	draw_rect(mb_r, Color(0.22, 0.27, 0.22, alpha))
	draw_rect(Rect2(mb_r.position.x + 8.0, mb_r.position.y + 6.0, mb_r.size.x - 16.0, 22.0), Color(0.06, 0.08, 0.07, alpha))
	# Brass clasp on mini backpack front
	draw_rect(Rect2(mb_r.get_center().x - 6.0, mb_r.end.y - 12.0, 12.0, 6.0), Color(0.76, 0.62, 0.32, alpha))

	# SYNCHRONIZED BONGO-CAT HANDS REACHING INTO THE MINI BACKPACK!
	var bag_mouth_c := Vector2(mb_r.get_center().x, mb_r.position.y + 14.0)
	var l_shoulder := Vector2(cx - 4.2 * px, cy + 2.5 * px)
	var r_shoulder := Vector2(cx + 4.2 * px, cy + 2.5 * px)
	# Right hand actively rummages & tracks the exact dragged item position!
	var r_hand := bag_mouth_c + Vector2(_char_hand_cur.x * 38.0 + _char_toss_t * 42.0, _char_hand_cur.y * 16.0 - _char_toss_t * 28.0)
	# Left hand steadies the rim of the backpack (and bounces playfully when items collide!)
	var l_hand := Vector2(mb_r.position.x + 16.0, mb_r.position.y + 8.0 - absf(_char_bounce) * 4.0)

	# Draw chunky pixel sleeves & hands
	draw_line(l_shoulder, l_hand, dark, 12.0)
	draw_line(l_shoulder, l_hand, shirt, 8.0)
	draw_rect(Rect2(l_hand - Vector2(6, 5), Vector2(12, 10)), skin)

	draw_line(r_shoulder, r_hand, dark, 12.0)
	draw_line(r_shoulder, r_hand, shirt, 8.0)
	draw_rect(Rect2(r_hand - Vector2(6, 5), Vector2(12, 10)), skin)

	# 3. Compact 4-slot Quick Belt strip at bottom of left panel (synced with bottom 1-4 hotbar!)
	var belt_y := stage.end.y + 24.0
	draw_string(_font, Vector2(top.position.x + 14.0, belt_y - 7.0), "贴身快拔带", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.76, 0.74, 0.66, alpha))
	_belt_rects.clear()
	var belt_n := mini(4, _hotbar.max_slots) if _hotbar != null else 4
	for bi in belt_n:
		var br := Rect2(top.position.x + 14.0 + float(bi) * (BELT_SLOT + BELT_GAP), belt_y, BELT_SLOT, BELT_SLOT)
		_belt_rects.append(br)
		draw_rect(br, Color(0.18, 0.21, 0.24, 0.92 * alpha))
		draw_rect(br.grow(-2.5), Color(0.09, 0.11, 0.14, 0.94 * alpha))
		if br.has_point(_mouse_pos):
			draw_rect(br, Color(0.86, 0.82, 0.68, 0.16 * alpha))
		draw_string(_font, br.position + Vector2(4.0, 12.0), str(bi + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.62, 0.66, 0.72, alpha))
		if _hotbar != null and bi < _hotbar.slots.size():
			var sl: Dictionary = _hotbar.slots[bi]
			if String(sl.id) != "" and sl.tex != null:
				_draw_hd_stacked_item(sl.tex, int(sl.slices), br.get_center() + Vector2(0.0, 3.0), 2.7, 0.35 if String(sl.id) == "revolver" else 0.0, Color(1, 1, 1, alpha))
				if int(sl.count) > 1:
					draw_string(_font, br.end - Vector2(18.0, 4.0), "×%d" % int(sl.count), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.95, 0.94, 0.90, alpha))


func _draw_shaped_rucksack(prog: float, alpha: float) -> void:
	var r := _bag_rect
	var c_dark := Color(0.11, 0.14, 0.11, alpha)
	var c_mid := Color(0.19, 0.24, 0.19, alpha)
	var c_hi := Color(0.27, 0.33, 0.26, alpha)
	var c_strap := Color(0.14, 0.16, 0.14, alpha)
	var c_brass := Color(0.76, 0.62, 0.32, alpha)

	# 1. Top Webbed Carry Handle Loop + Side Padded Shoulder Straps peeking out!
	var handle_r := Rect2(r.get_center().x - 36.0, r.position.y - 24.0, 72.0, 24.0)
	draw_rect(handle_r, c_strap)
	draw_rect(Rect2(handle_r.position.x + 12.0, handle_r.position.y + 8.0, handle_r.size.x - 24.0, 16.0), Color(0.02, 0.03, 0.04, 0.0))
	# Side padded straps peeking behind left & right edges
	draw_rect(Rect2(r.position.x - 14.0, r.position.y + 42.0, 16.0, 148.0), c_strap)
	draw_rect(Rect2(r.end.x - 2.0, r.position.y + 42.0, 16.0, 148.0), c_strap)
	draw_rect(Rect2(r.position.x - 10.0, r.position.y + 112.0, 8.0, 16.0), c_brass)
	draw_rect(Rect2(r.end.x + 2.0, r.position.y + 112.0, 8.0, 16.0), c_brass)

	# 2. Drop shadow + 5-layer Pixel-Stacked Shaped Rucksack Body (chamfered top shoulders!)
	draw_rect(Rect2(r.position + Vector2(8.0, 14.0), r.size), Color(0.01, 0.02, 0.03, 0.56 * alpha))
	for l in 5:
		var ly := r.position.y - float(l) * 2.0
		var f := float(l) / 4.0
		var bc := c_dark.lerp(c_hi, f)
		bc.a = (0.90 + 0.08 * f) * alpha
		# Main lower torso of backpack
		draw_rect(Rect2(r.position.x, ly + 20.0, r.size.x, r.size.y - 20.0), bc)
		# Chamfered narrower top shoulders (authentic rucksack silhouette!)
		draw_rect(Rect2(r.position.x + 16.0, ly + 8.0, r.size.x - 32.0, 16.0), bc)
		draw_rect(Rect2(r.position.x + 32.0, ly, r.size.x - 64.0, 12.0), bc)

	# Dual vertical nylon webbing straps + brass buckles cleanly tucked on outer bottom corners
	for sx in [r.position.x + 12.0, r.end.x - 32.0]:
		draw_rect(Rect2(sx, r.end.y - 26.0, 20.0, 22.0), c_strap)
		draw_rect(Rect2(sx + 3.0, r.end.y - 20.0, 14.0, 10.0), c_brass)

	# 3. Deep Open Dark-Canvas Pouch Interior Cavity (ZERO GRID!)
	var pr := _pouch_rect
	draw_rect(pr.grow(4.0), c_dark)
	draw_rect(pr, Color(0.08, 0.10, 0.09, 0.96 * alpha))
	# Inner cloth shadow gradient along top & sides for depth
	draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 14.0), Color(0.04, 0.05, 0.05, 0.72 * alpha))
	draw_rect(Rect2(pr.position.x, pr.position.y, 10.0, pr.size.y), Color(0.04, 0.05, 0.05, 0.48 * alpha))
	# Stitched seam dots around the pouch rim
	var st_c := Color(0.38, 0.44, 0.36, 0.72 * alpha)
	var stx := pr.position.x + 6.0
	while stx < pr.end.x - 6.0:
		draw_rect(Rect2(stx, pr.end.y + 6.0, 4.0, 1.5), st_c)
		stx += 8.0

	# 4. Draw Free-Form 3x HD Pixel-Stacked Items inside the pouch!
	var content_a := clampf((prog - 0.30) / 0.45, 0.0, 1.0)
	if content_a > 0.02:
		var pouch_c := pr.get_center()
		for it in pouch_items:
			var spec: Dictionary = ITEM_SPECS.get(String(it.id), {"hd_scale": 2.4})
			var base_sc: float = float(spec.hd_scale)
			var sc_vec := Vector2(base_sc * float(it.sx), base_sc * float(it.sy))
			var wp := pouch_c + Vector2(it.pos)
			# Soft drop shadow on the canvas floor
			_draw_hd_stacked_item_vec(it.hd_tex, int(it.hd_slices), wp + Vector2(5.0, 9.0), sc_vec, float(it.rot), Color(0.02, 0.03, 0.02, 0.48 * content_a))
			# Crisp 3x HD pixel-stacked item!
			_draw_hd_stacked_item_vec(it.hd_tex, int(it.hd_slices), wp - Vector2(0.0, float(it.lift_z)), sc_vec, float(it.rot), Color(1.0, 1.0, 1.0, content_a))

		if pouch_items.is_empty():
			var empty_txt := "背囊空空如也 · 可将物品拖入"
			var esz := _font.get_string_size(empty_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
			draw_string(_font, pouch_c - Vector2(esz.x * 0.5, -4.0), empty_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.46, 0.50, 0.46, content_a))

	# 5. Seamless Opening Animation: Zipper Track + Hinged Curved Canvas Flap flipping wide open!
	var zip_prog := clampf((prog - 0.14) / 0.48, 0.0, 1.0)
	var flap_prog := clampf((prog - 0.36) / 0.54, 0.0, 1.0)
	var zip_x := lerpf(pr.position.x + 4.0, pr.end.x - 10.0, zip_prog)
	var zx := pr.position.x + 2.0
	while zx < pr.end.x - 4.0:
		var parted := (zx < zip_x)
		draw_rect(Rect2(zx, pr.position.y - 6.0, 3.0, 3.0), Color(0.64, 0.56, 0.36, 0.85 * alpha) if parted else Color(0.28, 0.30, 0.28, alpha))
		zx += 6.0
	# Brass zipper pull tab
	draw_rect(Rect2(zip_x - 3.0, pr.position.y - 9.0, 8.0, 10.0), c_brass)

	# Hinged curved top flap lifting from covering the pouch -> folded back at top!
	var flap_h := lerpf(pr.size.y * 0.72, 22.0, flap_prog)
	var flap_y := pr.position.y - lerpf(8.0, 34.0, flap_prog)
	var flap_r := Rect2(r.position.x + 18.0, flap_y, r.size.x - 36.0, flap_h)
	draw_rect(flap_r, c_mid)
	draw_rect(Rect2(flap_r.position.x, flap_r.end.y - 3.0, flap_r.size.x, 3.0), c_dark)
	for bx in [flap_r.position.x + 46.0, flap_r.end.x - 66.0]:
		draw_rect(Rect2(bx, flap_r.end.y - 8.0, 20.0, 10.0), c_strap)
		draw_rect(Rect2(bx + 4.0, flap_r.end.y - 6.0, 12.0, 6.0), c_brass)

	# 6. Dynamic Capacity Limit Indicator (pops in crisply when dragging in/out!)
	if _cap_alpha > 0.05:
		var used := used_capacity()
		var ratio := clampf(float(used) / float(MAX_CAPACITY), 0.0, 1.0)
		var is_full := (used >= MAX_CAPACITY)
		var cap_y := pr.end.y + 12.0
		var cap_txt := "容量 %d / %d%s" % [used, MAX_CAPACITY, " · 已满" if is_full else ""]
		var cap_col := Color(0.84, 0.22, 0.20, _cap_alpha * alpha) if is_full else Color(0.82, 0.78, 0.68, _cap_alpha * alpha)
		draw_string(_font, Vector2(pr.position.x, cap_y + 10.0), cap_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, cap_col)
		var bar_r := Rect2(pr.position.x + 98.0, cap_y + 2.0, pr.size.x - 98.0, 9.0)
		draw_rect(bar_r, Color(0.06, 0.08, 0.07, 0.92 * _cap_alpha * alpha))
		var fill_c := Color(0.72, 0.14, 0.16, _cap_alpha * alpha) if is_full else Color(0.76, 0.64, 0.34, _cap_alpha * alpha)
		draw_rect(Rect2(bar_r.position + Vector2(1.0, 1.0), Vector2((bar_r.size.x - 2.0) * ratio, bar_r.size.y - 2.0)), fill_c)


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
