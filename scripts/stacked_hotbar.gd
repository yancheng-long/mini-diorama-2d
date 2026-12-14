class_name StackedHotbar
extends Control

# Pure 2D Pixel-Stacked Hotbar UI:
# - Extensible slot count (starts at 4, expandable via expand_slots())
# - Flat crisp 6-layer pixel-stacked 3D tray aesthetic (no complex lighting/multi-angle)
# - Smooth spring slide-up from bottom when picking up items or selecting slots
# - Per-slot 2nd-order Q-elastic bounce & flash when a flying item lands in the slot!

signal slot_selected(index: int)
signal item_landed(slot_index: int, item_id: String)
signal backpack_clicked

const SLOT_SIZE := 54.0
const SLOT_GAP := 12.0
const STACK_LAYERS := 6
const STACK_STEP := 2.0

var max_slots: int = 4
var selected_index: int = 0
var slots: Array[Dictionary] = []      # {id: "", name: "", tex: Texture2D, slices: int, count: int}
var _slot_springs: Array[Dictionary] = []
var _flying: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _dust_puffs: Array[Dictionary] = []
var _drag_hover_slot: int = -1
var _mouse_pos: Vector2 = Vector2(-9999.0, -9999.0)

# Smooth bottom resting translucent state + active pop/bounce spring
var _shown: bool = true
var _hide_timer: float = 0.0
var _slide_pos: float = 0.0            # 0.0 = resting at very bottom
var _slide_vel: float = 0.0
var _bar_bounce_y: float = 0.0
var _bar_bounce_vy: float = 0.0
var _active_alpha: float = 0.68
var backpack_mode: bool = false
var input_blocked: bool = false
var _bp_t: float = 0.0
var _font: Font
var bag_count: int = 0
var bag_cap: int = 10
var has_bag: bool = true
var bag_id: String = "backpack_olive"
var _bag_hover: bool = false
var _bag_spring := {"sx": 1.0, "sy": 1.0, "vsx": 0.0, "vsy": 0.0, "dy": 0.0, "vdy": 0.0, "flash": 0.0, "hov_t": 0.0}


func set_backpack_mode(active: bool) -> void:
	backpack_mode = active
	if not active:
		_drag_hover_slot = -1


func set_drag_hover_slot(idx: int) -> void:
	_drag_hover_slot = idx


func trigger_slot_lock(idx: int) -> void:
	if idx < 0 or idx >= _slot_springs.size():
		return
	var sp := _slot_springs[idx]
	# Rule 23: low-inertia lock-in recoil (0.78× -> 1.0×) + procedural dust puff!
	sp.sx = 0.78
	sp.sy = 0.78
	sp.vsx = 1.8
	sp.vsy = 1.8
	sp.dy = 5.0
	sp.vdy = 24.0
	sp.flash = 1.0
	_bar_bounce_vy += 45.0
	UiStackDraw.spawn_dust(_dust_puffs, _get_slot_center(idx, _slide_pos), 10)
	queue_redraw()


func _cur_scale() -> float:
	return lerpf(1.0, 1.24, _bp_t)


func set_bag_count(cnt: int, cap: int = 10) -> void:
	bag_count = cnt
	bag_cap = cap


func can_fit_in_hotbar(item_id: String, stackable: bool) -> bool:
	return find_target_slot(item_id, stackable) >= 0


func fly_pickup_to_bag(start_screen_pos: Vector2, item_id: String, tex: Texture2D, slices: int) -> void:
	reveal(5.5)
	_flying.append({
		"id": item_id, "name": "", "tex": tex, "slices": slices,
		"slot_idx": -2, "start": start_screen_pos,
		"t": 0.0, "dur": 0.36, "rot": 0.0,
	})


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = GameFonts.ui()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_init_slots(max_slots)


func _init_slots(count: int) -> void:
	max_slots = count
	while slots.size() < max_slots:
		var is_first := (slots.size() == selected_index)
		slots.append({"id": "", "name": "", "tex": null, "slices": 1, "count": 0})
		_slot_springs.append({
			"sx": 1.0, "sy": 1.0, "vsx": 0.0, "vsy": 0.0,
			"dy": 0.0, "vdy": 0.0, "flash": 0.0,
			"sel_t": 1.0 if is_first else 0.0, "vsel": 0.0,
			"spin_t": 0.0,
		})


func expand_slots(new_count: int) -> void:
	if new_count <= max_slots:
		return
	_init_slots(new_count)
	reveal(4.0)
	queue_redraw()


func reveal(duration: float = 4.5) -> void:
	_shown = true
	_hide_timer = maxf(_hide_timer, duration)


func toggle_pinned() -> void:
	if _shown and _hide_timer > 900.0:
		_hide_timer = 0.0
		_shown = false
	else:
		_shown = true
		_hide_timer = 9999.0


func select_slot(idx: int) -> void:
	var clamped := posmod(idx, max_slots)
	selected_index = clamped
	reveal(4.5)
	# Crisp Q-elastic upward pop + silky 360° spin on the newly selected slot!
	var sp := _slot_springs[selected_index]
	sp.vsx += 1.6
	sp.vsy -= 1.8
	sp.vdy -= 56.0
	sp.spin_t = 1.0
	slot_selected.emit(selected_index)
	queue_redraw()


func cycle_slot(delta_step: int) -> void:
	select_slot(selected_index + delta_step)


func get_selected_item() -> Dictionary:
	if selected_index >= 0 and selected_index < slots.size():
		return slots[selected_index]
	return {"id": "", "count": 0}


func get_item_count(item_id: String) -> int:
	var total := 0
	for s in slots:
		if s.id == item_id:
			total += int(s.count)
	return total


func consume_selected() -> bool:
	var s := slots[selected_index]
	if s.id == "" or s.count <= 0:
		return false
	s.count -= 1
	if s.count <= 0:
		s.id = ""
		s.name = ""
		s.tex = null
		s.slices = 1
		s.count = 0
		s.erase("durability")
	var sp := _slot_springs[selected_index]
	sp.sx = 0.86
	sp.sy = 1.14
	queue_redraw()
	return true


func spend_selected_durability() -> Dictionary:
	var s := slots[selected_index]
	var cur_id := String(s.get("id", ""))
	if cur_id.is_empty():
		return {"id": "", "durability": 0, "degraded": false}
	var spec := ItemCatalog.spec(cur_id)
	if not spec.has("max_durability") or int(spec.get("max_durability", 0)) <= 0:
		return {"id": cur_id, "durability": 0, "degraded": false}
	var cur_dur := int(s.get("durability", int(spec.get("max_durability", 0)))) - 1
	var degraded := false
	if cur_dur <= 0:
		var next_id := String(spec.get("degrades_to", ""))
		if not next_id.is_empty():
			var next_sp := ItemCatalog.spec(next_id)
			s.id = next_id
			s.name = String(next_sp.get("name", next_id))
			s.tex = ItemCatalog.world_tex(next_id, s.tex)
			s.slices = ItemCatalog.world_slices(next_id, int(s.slices))
			s.count = 1
			s.durability = int(next_sp.get("max_durability", 0))
			degraded = true
			cur_id = next_id
			cur_dur = int(s.durability)
		else:
			s.durability = 0
			cur_dur = 0
	else:
		s.durability = cur_dur
	trigger_slot_lock(selected_index)
	queue_redraw()
	return {"id": cur_id, "durability": cur_dur, "degraded": degraded}


func find_target_slot(item_id: String, stackable: bool) -> int:
	if stackable:
		for i in max_slots:
			if slots[i].id == item_id:
				return i
		for fl in _flying:
			if fl.id == item_id and int(fl.slot_idx) >= 0:
				return fl.slot_idx
	for i in max_slots:
		if slots[i].id == "" and not _is_slot_reserved(i):
			return i
	return -1


func _is_slot_reserved(idx: int) -> bool:
	for fl in _flying:
		if fl.slot_idx == idx:
			return true
	return false


func fly_pickup_to_slot(start_screen_pos: Vector2, item_id: String, item_name: String, tex: Texture2D, slices: int, stackable: bool) -> int:
	var target_idx := find_target_slot(item_id, stackable)
	if target_idx < 0:
		# Auto-expand by +1 if full (demonstrating extensible hotbar!)
		expand_slots(max_slots + 1)
		target_idx = max_slots - 1

	reveal(5.5)
	_flying.append({
		"id": item_id, "name": item_name, "tex": tex, "slices": slices,
		"slot_idx": target_idx, "start": start_screen_pos,
		"t": 0.0, "dur": 0.36, "rot": 0.0,
	})
	return target_idx


func add_item_immediate(item_id: String, item_name: String, tex: Texture2D, slices: int, stackable: bool) -> int:
	var idx := find_target_slot(item_id, stackable)
	if idx < 0:
		expand_slots(max_slots + 1)
		idx = max_slots - 1
	_commit_to_slot(idx, item_id, item_name, tex, slices)
	return idx


func _commit_to_slot(idx: int, item_id: String, item_name: String, tex: Texture2D, slices: int) -> void:
	var s := slots[idx]
	if s.id == item_id:
		s.count += 1
	else:
		s.id = item_id
		s.name = item_name
		s.tex = tex
		s.slices = slices
		s.count = 1
		var spec := ItemCatalog.spec(item_id)
		if spec.has("max_durability"):
			s.durability = int(spec.get("max_durability", 0))
		else:
			s.erase("durability")

	# Rule 23: crisp lock-in recoil (0.78× -> 1.0×) + flash + procedural dust + sparks!
	trigger_slot_lock(idx)

	var center := _get_slot_center(idx, 0.0)
	for i in 10:
		var ang := (float(i) / 10.0) * TAU + randf_range(-0.2, 0.2)
		_sparks.append({
			"pos": center,
			"vel": Vector2(cos(ang), sin(ang)) * randf_range(55.0, 125.0),
			"life": 0.34, "max_life": 0.34,
			"size": randf_range(3.0, 5.0),
			"col": Color("ffe488") if (i % 2 == 0) else Color("fff8e2"),
		})

	item_landed.emit(idx, item_id)


func _get_slot_center(idx: int, slide_val: float) -> Vector2:
	var vp := get_viewport_rect().size
	var sc := _cur_scale()
	var s_sz := SLOT_SIZE * sc
	var s_gap := SLOT_GAP * sc
	var slots_w := float(max_slots) * s_sz + float(max_slots - 1) * s_gap
	var total_w := slots_w + s_gap + 10.0 * sc + s_sz
	var start_x := (vp.x - total_w) * 0.5 + s_sz * 0.5
	var base_y := vp.y - lerpf(44.0, 56.0, _bp_t) + slide_val * 110.0 + _bar_bounce_y
	return Vector2(start_x + float(idx) * (s_sz + s_gap), base_y)


func _get_bag_center(slide_val: float) -> Vector2:
	var sc := _cur_scale()
	var last_c := _get_slot_center(max_slots - 1, slide_val)
	return Vector2(last_c.x + (SLOT_SIZE + SLOT_GAP + 10.0) * sc, last_c.y)


func get_watch_dock_pos() -> Vector2:
	var bc := _get_bag_center(_slide_pos)
	var sc := _cur_scale()
	return Vector2(bc.x + (SLOT_SIZE + SLOT_GAP) * sc, bc.y - 4.0)


func get_bag_rect() -> Rect2:
	var c := _get_bag_center(_slide_pos)
	var s_sz := SLOT_SIZE * _cur_scale()
	return Rect2(c.x - s_sz * 0.5, c.y - s_sz * 0.5 - 12.0, s_sz, s_sz + 12.0)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse_pos = event.position
	if not visible or input_blocked:
		return
	if event is InputEventMouseMotion:
		_bag_hover = get_bag_rect().has_point(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if get_bag_rect().has_point(event.position):
			_bag_spring.vsx += 2.2
			_bag_spring.vsy -= 2.0
			_bag_spring.vdy -= 44.0
			backpack_clicked.emit()
			get_viewport().set_input_as_handled()


func get_slot_rect(idx: int) -> Rect2:
	var c := _get_slot_center(idx, _slide_pos)
	var s_sz := SLOT_SIZE * _cur_scale()
	return Rect2(c.x - s_sz * 0.5, c.y - s_sz * 0.5 - 10.0, s_sz, s_sz + 10.0)


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)

	# Smoothly enlarge & brighten hotbar to 100% when Backpack is open!
	_bp_t = lerpf(_bp_t, 1.0 if backpack_mode else 0.0, minf(1.0, dt * 12.0))

	# Rest permanently at the very bottom in a sleek translucent state; brighten smoothly on pickup/switch/backpack!
	if _flying.size() > 0:
		_hide_timer = maxf(_hide_timer, 3.0)
	elif _hide_timer > 0.0 and _hide_timer < 900.0:
		_hide_timer = maxf(0.0, _hide_timer - dt)

	var target_alpha := 1.0 if backpack_mode else (0.84 if (_hide_timer > 0.0 or _flying.size() > 0) else 0.58)
	_active_alpha = lerpf(_active_alpha, target_alpha, minf(1.0, dt * 10.0))

	var target_slide := 0.0
	_slide_vel = UiSpring.step_velocity(_slide_pos, _slide_vel, target_slide, 190.0, 18.0, dt)
	_slide_pos += _slide_vel * dt

	# Sympathetic whole-bar catch bounce
	_bar_bounce_vy = UiSpring.step_velocity(_bar_bounce_y, _bar_bounce_vy, 0.0, 220.0, 14.0, dt)
	_bar_bounce_y += _bar_bounce_vy * dt

	# Per-slot Q-elastic damped spring physics (Rule 23: hover enlarge 1.16×, drag-over swell 1.24×, drop lock-in 0.78×)!
	var can_hover := visible and (not input_blocked or backpack_mode)
	var mp := _mouse_pos if can_hover else Vector2(-9999.0, -9999.0)
	for idx in _slot_springs.size():
		var sp := _slot_springs[idx]
		var hov := can_hover and get_slot_rect(idx).has_point(mp)
		var target_sc := 1.24 if idx == _drag_hover_slot else (1.16 if hov else 1.0)
		var fx: float = (target_sc - float(sp.sx)) * 290.0 - float(sp.vsx) * 15.0
		var fy: float = (target_sc - float(sp.sy)) * 290.0 - float(sp.vsy) * 15.0
		var fdy: float = -sp.dy * 260.0 - sp.vdy * 13.0
		var sel_goal := 1.0 if idx == selected_index else 0.0
		var fsel: float = (sel_goal - float(sp.sel_t)) * 240.0 - float(sp.vsel) * 16.0
		sp.vsx += fx * dt
		sp.vsy += fy * dt
		sp.vdy += fdy * dt
		sp.vsel = float(sp.vsel) + fsel * dt
		sp.sx += sp.vsx * dt
		sp.sy += sp.vsy * dt
		sp.dy += sp.vdy * dt
		sp.sel_t = clampf(float(sp.sel_t) + float(sp.vsel) * dt, -0.15, 1.35)
		sp.flash = maxf(0.0, sp.flash - dt * 3.8)
		sp.spin_t = maxf(0.0, float(sp.get("spin_t", 0.0)) - dt * 2.35)

	# Right-side backpack icon Q-elastic spring + hover enlarge (1.14×) & lift
	if can_hover:
		_bag_hover = get_bag_rect().has_point(mp)
	else:
		_bag_hover = false
	var bag_target_sc := 1.14 if _bag_hover else 1.0
	var bfx: float = (bag_target_sc - float(_bag_spring.sx)) * 290.0 - float(_bag_spring.vsx) * 15.0
	var bfy: float = (bag_target_sc - float(_bag_spring.sy)) * 290.0 - float(_bag_spring.vsy) * 15.0
	var bfdy: float = -float(_bag_spring.dy) * 260.0 - float(_bag_spring.vdy) * 13.0
	_bag_spring.vsx = float(_bag_spring.vsx) + bfx * dt
	_bag_spring.vsy = float(_bag_spring.vsy) + bfy * dt
	_bag_spring.vdy = float(_bag_spring.vdy) + bfdy * dt
	_bag_spring.sx = float(_bag_spring.sx) + float(_bag_spring.vsx) * dt
	_bag_spring.sy = float(_bag_spring.sy) + float(_bag_spring.vsy) * dt
	_bag_spring.dy = float(_bag_spring.dy) + float(_bag_spring.vdy) * dt
	_bag_spring.flash = maxf(0.0, float(_bag_spring.flash) - dt * 3.8)
	_bag_spring.hov_t = lerpf(float(_bag_spring.hov_t), 1.0 if _bag_hover else 0.0, minf(1.0, dt * 14.0))

	# Tick flying pickups arcing directly into their target hotbar slot OR right-side backpack icon!
	for i in range(_flying.size() - 1, -1, -1):
		var fl := _flying[i]
		fl.t += dt
		fl.rot += dt * 7.5
		if fl.t >= fl.dur:
			if int(fl.slot_idx) == -2:
				_bag_spring.sx = 1.32
				_bag_spring.sy = 0.72
				_bag_spring.vsx = 0.8
				_bag_spring.vsy = 2.6
				_bag_spring.dy = 8.0
				_bag_spring.vdy = 42.0
				_bag_spring.flash = 1.0
				_bar_bounce_vy += 55.0
				var bc := _get_bag_center(0.0)
				for si in 8:
					var ang := (float(si) / 8.0) * TAU + randf_range(-0.2, 0.2)
					_sparks.append({
						"pos": bc, "vel": Vector2(cos(ang), sin(ang)) * randf_range(48.0, 105.0),
						"life": 0.30, "max_life": 0.30, "size": randf_range(3.0, 4.5),
						"col": Color("f0cf72") if (si % 2 == 0) else Color("fff4d4"),
					})
			else:
				_commit_to_slot(fl.slot_idx, fl.id, fl.name, fl.tex, fl.slices)
			_flying.remove_at(i)

	# Tick landing pixel sparks & procedural dust puffs
	UiStackDraw.tick_dust(_dust_puffs, dt)
	for i in range(_sparks.size() - 1, -1, -1):
		var sk := _sparks[i]
		sk.life -= dt
		if sk.life <= 0.0:
			_sparks.remove_at(i)
		else:
			sk.pos += sk.vel * dt
			sk.vel *= exp(-dt * 6.0)
			sk.col.a = clampf(sk.life / sk.max_life, 0.0, 1.0)

	queue_redraw()


func _draw() -> void:
	var vp := get_viewport_rect().size
	var ui_sc := _cur_scale()
	var s_sz := SLOT_SIZE * ui_sc
	var s_gap := SLOT_GAP * ui_sc
	var s_step := STACK_STEP * ui_sc
	var slots_w := float(max_slots) * s_sz + float(max_slots - 1) * s_gap
	var total_w := slots_w + s_gap + 10.0 * ui_sc + s_sz
	var tray_cx := vp.x * 0.5
	var tray_cy := vp.y - lerpf(44.0, 56.0, _bp_t) + _slide_pos * 110.0 + _bar_bounce_y
	var ga := _active_alpha  # Master opacity (1.0 bright & undimmed in Backpack mode!)

	# 0. Wide low-profile pixel-stacked bottom dock rail (frames 4 slots + right-side backpack icon!)
	var rail_w := total_w + 84.0 * ui_sc
	var rail_h := 20.0 * ui_sc
	var rail_top_y := tray_cy + s_sz * 0.5 - 12.0 * ui_sc
	# Soft ground shadow under the dock rail
	draw_rect(Rect2(tray_cx - rail_w * 0.5 + 3.0, rail_top_y + 5.0, rail_w, rail_h), Color(0.02, 0.03, 0.05, 0.26 * ga))
	for rl in 3:
		var ry := rail_top_y - float(rl) * 2.0 * ui_sc
		var rr := Rect2(tray_cx - rail_w * 0.5, ry, rail_w, rail_h)
		var f := float(rl) / 2.0
		var rail_c := Color(0.09, 0.11, 0.15).lerp(Color(0.22, 0.26, 0.33), f)
		rail_c.a = (0.34 + 0.22 * f + 0.28 * _bp_t) * ga
		draw_rect(rr, rail_c)
		if rl == 2:
			# Translucent inner rail strip + crisp top bevel + left/right end-cap accents
			draw_rect(rr.grow(-2.0), Color(0.10, 0.12, 0.17, (0.36 + 0.26 * _bp_t) * ga))
			draw_rect(Rect2(rr.position.x + 2.0, rr.position.y, rr.size.x - 4.0, 2.0), Color(0.52, 0.58, 0.68, (0.54 + 0.28 * _bp_t) * ga))
			draw_rect(Rect2(rr.position.x + 2.0, rr.end.y - 2.0, rr.size.x - 4.0, 2.0), Color(0.05, 0.06, 0.09, 0.55 * ga))
			# Left & right subtle end-cap trim + rivets
			draw_rect(Rect2(rr.position.x + 6.0, rr.position.y + 6.0, 14.0, 3.0), Color(0.62, 0.50, 0.24, 0.72 * ga))
			draw_rect(Rect2(rr.end.x - 20.0, rr.position.y + 6.0, 14.0, 3.0), Color(0.62, 0.50, 0.24, 0.72 * ga))
			draw_rect(Rect2(rr.position.x + 6.0, rr.position.y + 12.0, 4.0, 3.0), Color(0.48, 0.54, 0.62, 0.68 * ga))
			draw_rect(Rect2(rr.end.x - 10.0, rr.position.y + 12.0, 4.0, 3.0), Color(0.48, 0.54, 0.62, 0.68 * ga))

	# 1. Draw each standalone translucent pixel-stacked slot with individual micro-decorations
	for i in max_slots:
		var sp := _slot_springs[i]
		var sel_t := clampf(float(sp.sel_t), 0.0, 1.35)
		var lift_y := -13.0 * sel_t * ui_sc
		var center := _get_slot_center(i, _slide_pos) + Vector2(0.0, sp.dy + lift_y)
		var sel_scale := 1.0 + 0.06 * sel_t
		var w := s_sz * float(sp.sx) * sel_scale
		var h := s_sz * float(sp.sy) * sel_scale

		# Soft drop shadow underneath the slot (shifts subtly lower when slot rises!)
		var sh_rect := Rect2(center.x - w * 0.5 + 2.0, center.y - h * 0.5 + 5.0 + 4.0 * sel_t, w, h)
		draw_rect(sh_rect, Color(0.03, 0.04, 0.06, 0.30 * ga))

		# 6-layer pixel-stacked extruded slot body (brighter & solid in Backpack mode!)
		for layer in STACK_LAYERS:
			var ly := center.y - float(layer) * s_step
			var r := Rect2(center.x - w * 0.5, ly - h * 0.5, w, h)
			var t := float(layer) / float(STACK_LAYERS - 1)

			var rim_col := Color(0.14, 0.16, 0.20).lerp(Color(0.38, 0.43, 0.52), t)
			rim_col.a = clampf((0.36 + 0.28 * t + 0.12 * sel_t + 0.30 * _bp_t) * ga, 0.0, 0.98)

			if sp.flash > 0.01:
				rim_col = rim_col.lerp(Color(0.62, 0.68, 0.78, 0.85), sp.flash * 0.45)

			draw_rect(r, rim_col)

			# Recessed inner well on upper layers
			if layer >= STACK_LAYERS - 2:
				var inner := r.grow(-4.0 * ui_sc)
				var well_a := clampf((0.40 + 0.10 * sel_t + 0.32 * _bp_t) * ga, 0.0, 0.92)
				var well_col := Color(0.09, 0.11, 0.16, well_a) if layer == STACK_LAYERS - 2 else Color(0.14, 0.18, 0.24, well_a)
				draw_rect(inner, well_col)

		var top_center := Vector2(center.x, center.y - float(STACK_LAYERS - 1) * s_step)
		var top_rect := Rect2(center.x - w * 0.5, top_center.y - h * 0.5, w, h)

		# Individual per-slot pixel frame decorations (corner rivets + top clasp + side micro-ticks!)
		var dec_hi := Color(0.62, 0.68, 0.78, clampf((0.68 + 0.16 * sel_t + 0.18 * _bp_t) * ga, 0.0, 1.0))
		var dec_lo := Color(0.07, 0.08, 0.12, 0.62 * ga)
		for rx in [top_rect.position.x + 1.0, top_rect.end.x - 3.0]:
			for ry in [top_rect.position.y + 1.0, top_rect.end.y - 3.0]:
				draw_rect(Rect2(rx, ry, 2.0, 2.0), dec_lo)
				draw_rect(Rect2(rx, ry, 1.0, 1.0), dec_hi)
		# Top-center pixel bevel clasp
		draw_rect(Rect2(top_center.x - 7.0 * ui_sc, top_rect.position.y, 14.0 * ui_sc, 2.0), dec_hi)
		# Left & right mid-edge grip ticks
		draw_rect(Rect2(top_rect.position.x - 1.0, top_center.y - 4.0 * ui_sc, 2.0, 8.0 * ui_sc), dec_hi)
		draw_rect(Rect2(top_rect.end.x - 1.0, top_center.y - 4.0 * ui_sc, 2.0, 8.0 * ui_sc), dec_hi)

		# Global Rule 26: draw the EXACT same interactive HD sprite stack, auto-fitted to the slot!
		var slot := slots[i]
		if slot.id != "" and slot.tex != null:
			var sid := String(slot.id)
			var htex := _hd_tex_for(sid, slot.tex)
			var hslices := _hd_slices_for(sid, int(slot.slices))
			var max_dim := lerpf(34.0, 42.0, sel_t) * ui_sc * minf(sp.sx, sp.sy)
			var spin_t := float(sp.get("spin_t", 0.0))
			var item_rot := (1.0 - pow(spin_t, 3.0)) * TAU if spin_t > 0.001 else 0.0
			UiStackDraw.draw_icon_fitted(self, htex, hslices, top_center + Vector2(0.0, 1.0 * ui_sc), max_dim, item_rot, Color(1.0, 1.0, 1.0, clampf(ga + 0.24, 0.0, 1.0)))

		# Translucent pixel key badge in top-left of slot
		var badge_r := Rect2(top_rect.position.x + 4.0, top_rect.position.y + 4.0, 15.0 * ui_sc, 15.0 * ui_sc)
		draw_rect(badge_r, Color(0.06, 0.08, 0.11, (0.52 + 0.24 * _bp_t) * ga))
		var key_col := Color(0.92, 0.95, 1.0, ga) if (sel_t > 0.5 or _bp_t > 0.3) else Color(0.66, 0.72, 0.80, 0.78 * ga)
		draw_string(_font, badge_r.position + Vector2(4.0 * ui_sc, 11.5 * ui_sc), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, int(round(11.0 * ui_sc)), key_col)

		# Stack count badge in bottom-right (if count > 1)
		if slot.count > 1:
			var cnt_r := Rect2(top_rect.end.x - 24.0 * ui_sc, top_rect.end.y - 17.0 * ui_sc, 20.0 * ui_sc, 13.0 * ui_sc)
			draw_rect(cnt_r, Color(0.06, 0.08, 0.11, 0.70 * ga))
			draw_string(_font, cnt_r.position + Vector2(2.0, 10.0 * ui_sc), "×%d" % slot.count, HORIZONTAL_ALIGNMENT_LEFT, -1, int(round(11.0 * ui_sc)), Color(0.96, 0.97, 0.99, 0.96 * ga))

	# 1b. Right-side 2.5D Pixel-Stacked Backpack Icon (docked cleanly to the right of Slot 4!)
	var bag_hov := float(_bag_spring.hov_t)
	var bag_c := _get_bag_center(_slide_pos) + Vector2(0.0, float(_bag_spring.dy) - 6.0 * bag_hov)
	var bag_sc := 1.0 + 0.05 * bag_hov
	var bw := s_sz * float(_bag_spring.sx) * bag_sc
	var bh := s_sz * float(_bag_spring.sy) * bag_sc
	# Subtle brass vertical divider between slot 4 and the backpack icon
	var div_x := bag_c.x - s_sz * 0.5 - (s_gap + 10.0 * ui_sc) * 0.5
	draw_rect(Rect2(div_x - 1.0, tray_cy - 18.0 * ui_sc, 2.0, 28.0 * ui_sc), Color(0.68, 0.56, 0.28, (0.58 + 0.28 * _bp_t) * ga))
	# Drop shadow + 6-layer pixel-stacked pouch housing
	draw_rect(Rect2(bag_c.x - bw * 0.5 + 2.0, bag_c.y - bh * 0.5 + 5.0, bw, bh), Color(0.03, 0.04, 0.06, 0.30 * ga))
	for bl in STACK_LAYERS:
		var bly := bag_c.y - float(bl) * s_step
		var br := Rect2(bag_c.x - bw * 0.5, bly - bh * 0.5, bw, bh)
		var bt := float(bl) / float(STACK_LAYERS - 1)
		var bcol := Color(0.15, 0.14, 0.13).lerp(Color(0.40, 0.38, 0.33), bt)
		bcol.a = clampf((0.40 + 0.28 * bt + 0.10 * bag_hov + 0.28 * _bp_t) * ga, 0.0, 0.98)
		if float(_bag_spring.flash) > 0.01:
			bcol = bcol.lerp(Color(0.86, 0.72, 0.36, 0.90), float(_bag_spring.flash) * 0.50)
		draw_rect(br, bcol)
		if bl >= STACK_LAYERS - 2:
			draw_rect(br.grow(-4.0 * ui_sc), Color(0.11, 0.11, 0.13, clampf((0.44 + 0.30 * _bp_t) * ga, 0.0, 0.90)))
	var btop_c := Vector2(bag_c.x, bag_c.y - float(STACK_LAYERS - 1) * s_step)
	var btop_r := Rect2(bag_c.x - bw * 0.5, btop_c.y - bh * 0.5, bw, bh)
	draw_rect(Rect2(btop_c.x - 8.0 * ui_sc, btop_r.position.y, 16.0 * ui_sc, 2.0), Color(0.82, 0.68, 0.34, clampf((0.78 + 0.20 * _bp_t) * ga, 0.0, 1.0)))
	# Global Rule 26: [B] button draws the EXACT equipped backpack's interactive HD sprite stack, auto-fitted!
	if has_bag:
		var bid := bag_id if not bag_id.is_empty() else "backpack_olive"
		var b_htex := ItemCatalog.hd_tex(bid, WorldData.TEX_UI_FRONT_BACKPACK)
		var b_hslices := ItemCatalog.hd_slices(bid, 16)
		var b_max := 38.0 * ui_sc * minf(float(_bag_spring.sx), float(_bag_spring.sy)) * bag_sc
		UiStackDraw.draw_icon_fitted(self, b_htex, b_hslices, btop_c + Vector2(0.0, 1.0 * ui_sc), b_max, 0.0, Color(1.0, 1.0, 1.0, clampf(ga + 0.24, 0.0, 1.0)))
	# [B] key badge in top-left & bag item count in bottom-right
	draw_rect(Rect2(btop_r.position.x + 4.0, btop_r.position.y + 4.0, 15.0 * ui_sc, 15.0 * ui_sc), Color(0.06, 0.08, 0.11, 0.68 * ga))
	draw_string(_font, btop_r.position + Vector2(7.0 * ui_sc, 15.5 * ui_sc), "B", HORIZONTAL_ALIGNMENT_LEFT, -1, int(round(11.0 * ui_sc)), Color(0.95, 0.84, 0.48, ga if has_bag else ga * 0.45))
	if has_bag and bag_count > 0:
		var bc_txt := "%d/%d" % [bag_count, bag_cap]
		var bcsz := _font.get_string_size(bc_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(round(10.0 * ui_sc)))
		var bcr := Rect2(btop_r.end.x - bcsz.x - 8.0, btop_r.end.y - 16.0 * ui_sc, bcsz.x + 4.0, 12.0 * ui_sc)
		draw_rect(bcr, Color(0.06, 0.08, 0.11, 0.72 * ga))
		draw_string(_font, bcr.position + Vector2(2.0, 9.5 * ui_sc), bc_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(round(10.0 * ui_sc)), Color(0.96, 0.94, 0.86, 0.96 * ga))
	elif not has_bag:
		var nb_txt := "无包"
		var nbsz := _font.get_string_size(nb_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(round(10.0 * ui_sc)))
		draw_string(_font, Vector2(btop_c.x - nbsz.x * 0.5, btop_c.y + 6.0 * ui_sc), nb_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(round(10.0 * ui_sc)), Color(0.68, 0.72, 0.80, 0.55 * ga))

	# Selected item name pill cleanly above the raised slot (hidden during Backpack mode so it won't clutter)
	var sel := get_selected_item()
	if sel.id != "" and _bp_t < 0.25:
		var cap_txt: String = sel.name if sel.count <= 1 else "%s ×%d" % [sel.name, sel.count]
		var sz := _font.get_string_size(cap_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 13)
		var pill_w := sz.x + 18.0
		var pill_y := tray_cy - s_sz * 0.5 - float(STACK_LAYERS - 1) * s_step - 40.0
		draw_rect(Rect2(tray_cx - pill_w * 0.5, pill_y, pill_w, 20.0), Color(0.08, 0.10, 0.13, 0.56 * ga))
		draw_rect(Rect2(tray_cx - pill_w * 0.5, pill_y, pill_w, 2.0), Color(0.56, 0.62, 0.72, 0.72 * ga))
		draw_string(_font, Vector2(tray_cx - sz.x * 0.5, pill_y + 14.0), cap_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.92, 0.94, 0.98, 0.92 * ga))

	# 2. Draw flying picked-up items arcing smoothly from world -> target hotbar slot OR right-side backpack icon!
	for fl in _flying:
		var k := clampf(float(fl.t) / float(fl.dur), 0.0, 1.0)
		var ease_k := k * k * (3.0 - 2.0 * k)
		var dst_base := _get_bag_center(0.0) if int(fl.slot_idx) == -2 else _get_slot_center(fl.slot_idx, 0.0)
		var dst_center := dst_base + Vector2(0.0, -float(STACK_LAYERS - 1) * STACK_STEP + 6.0)
		var pos: Vector2 = fl.start.lerp(dst_center, ease_k)
		pos.y -= sin(k * PI) * 86.0
		var fid := String(fl.id)
		var htex := _hd_tex_for(fid, fl.tex)
		var hslices := _hd_slices_for(fid, int(fl.slices))
		var icon_scale := lerpf(1.05, 1.55, sin(k * PI)) if fid == "revolver" else lerpf(1.25, 1.85, sin(k * PI))
		_draw_stacked_icon(htex, hslices, pos, icon_scale, fl.rot, 1.0)

	# 3. Draw landing sparks & procedural dust puffs
	UiStackDraw.draw_dust(self, _dust_puffs, ga)
	for sk in _sparks:
		var s: float = sk.size
		draw_rect(Rect2(sk.pos - Vector2(s * 0.5, s * 0.5), Vector2(s, s)), sk.col)


func count_item_in_hotbar(item_id: String) -> int:
	var total := 0
	for sl in slots:
		if String(sl.id) == item_id:
			total += int(sl.count)
	return total


func consume_one_in_hotbar(item_id: String) -> bool:
	for i in slots.size():
		var sl := slots[i]
		if String(sl.id) == item_id and int(sl.count) > 0:
			sl.count = int(sl.count) - 1
			if int(sl.count) <= 0:
				sl.id = ""
				sl.name = ""
				sl.tex = null
				sl.slices = 1
				sl.count = 0
			var sp := _slot_springs[i]
			sp.vsx -= 2.2
			sp.vsy += 2.2
			sp.vdy += 28.0
			queue_redraw()
			return true
	return false


func _hd_tex_for(item_id: String, fallback: Texture2D) -> Texture2D:
	return ItemCatalog.hd_tex(item_id, fallback)


func _hd_slices_for(item_id: String, fallback: int) -> int:
	return ItemCatalog.hd_slices(item_id, fallback)


func _draw_stacked_icon(tex: Texture2D, slices: int, pos: Vector2, px_scale: float, rot: float, alpha: float = 1.0) -> void:
	var step := 0.72 * px_scale if slices >= 10 else 1.45 * (px_scale / 3.4)
	UiStackDraw.draw_icon(self, tex, slices, pos, px_scale, rot, step, Color(1.0, 1.0, 1.0, alpha))
