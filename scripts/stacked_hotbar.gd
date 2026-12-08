class_name StackedHotbar
extends Control

# Pure 2D Pixel-Stacked Hotbar UI:
# - Extensible slot count (starts at 4, expandable via expand_slots())
# - Flat crisp 6-layer pixel-stacked 3D tray aesthetic (no complex lighting/multi-angle)
# - Smooth spring slide-up from bottom when picking up items or selecting slots
# - Per-slot 2nd-order Q-elastic bounce & flash when a flying item lands in the slot!

signal slot_selected(index: int)
signal item_landed(slot_index: int, item_id: String)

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

# Smooth bottom resting translucent state + active pop/bounce spring
var _shown: bool = true
var _hide_timer: float = 0.0
var _slide_pos: float = 0.0            # 0.0 = resting at very bottom
var _slide_vel: float = 0.0
var _bar_bounce_y: float = 0.0
var _bar_bounce_vy: float = 0.0
var _active_alpha: float = 0.68
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_init_slots(max_slots)


func _init_slots(count: int) -> void:
	max_slots = count
	while slots.size() < max_slots:
		slots.append({"id": "", "name": "", "tex": null, "slices": 1, "count": 0})
		_slot_springs.append({
			"sx": 1.0, "sy": 1.0, "vsx": 0.0, "vsy": 0.0,
			"dy": 0.0, "vdy": 0.0, "flash": 0.0,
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
	# Crisp subtle Q-elastic pop on the newly selected slot
	var sp := _slot_springs[selected_index]
	sp.vsx += 2.2
	sp.vsy -= 2.4
	sp.vdy -= 48.0
	sp.flash = maxf(sp.flash, 0.35)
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
	var sp := _slot_springs[selected_index]
	sp.sx = 0.86
	sp.sy = 1.14
	queue_redraw()
	return true


func find_target_slot(item_id: String, stackable: bool) -> int:
	if stackable:
		for i in max_slots:
			if slots[i].id == item_id:
				return i
		for fl in _flying:
			if fl.id == item_id:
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

	# Juicy Q-elastic impact squash + downward catch dip + flash + sparks!
	var sp := _slot_springs[idx]
	sp.sx = 1.30
	sp.sy = 0.72
	sp.vsx = 0.8
	sp.vsy = 2.6
	sp.dy = 9.0
	sp.vdy = 45.0
	sp.flash = 1.0

	_bar_bounce_vy += 65.0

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
	var total_w := float(max_slots) * SLOT_SIZE + float(max_slots - 1) * SLOT_GAP
	var start_x := (vp.x - total_w) * 0.5 + SLOT_SIZE * 0.5
	var base_y := vp.y - 44.0 + slide_val * 110.0 + _bar_bounce_y
	return Vector2(start_x + float(idx) * (SLOT_SIZE + SLOT_GAP), base_y)


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)

	# Rest permanently at the very bottom in a sleek translucent state; brighten smoothly on pickup/switch!
	if _flying.size() > 0:
		_hide_timer = maxf(_hide_timer, 3.0)
	elif _hide_timer > 0.0 and _hide_timer < 900.0:
		_hide_timer = maxf(0.0, _hide_timer - dt)

	var target_alpha := 0.84 if (_hide_timer > 0.0 or _flying.size() > 0) else 0.58
	_active_alpha = lerpf(_active_alpha, target_alpha, minf(1.0, dt * 6.5))

	var target_slide := 0.0
	var slide_force := (target_slide - _slide_pos) * 190.0 - _slide_vel * 18.0
	_slide_vel += slide_force * dt
	_slide_pos += _slide_vel * dt

	# Sympathetic whole-bar catch bounce
	var bar_f := -_bar_bounce_y * 220.0 - _bar_bounce_vy * 14.0
	_bar_bounce_vy += bar_f * dt
	_bar_bounce_y += _bar_bounce_vy * dt

	# Per-slot Q-elastic damped spring physics!
	for sp in _slot_springs:
		var fx: float = (1.0 - sp.sx) * 290.0 - sp.vsx * 13.5
		var fy: float = (1.0 - sp.sy) * 290.0 - sp.vsy * 13.5
		var fdy: float = -sp.dy * 260.0 - sp.vdy * 13.0
		sp.vsx += fx * dt
		sp.vsy += fy * dt
		sp.vdy += fdy * dt
		sp.sx += sp.vsx * dt
		sp.sy += sp.vsy * dt
		sp.dy += sp.vdy * dt
		sp.flash = maxf(0.0, sp.flash - dt * 3.8)

	# Tick flying pickups arcing directly into their target hotbar slot!
	for i in range(_flying.size() - 1, -1, -1):
		var fl := _flying[i]
		fl.t += dt
		fl.rot += dt * 7.5
		if fl.t >= fl.dur:
			_commit_to_slot(fl.slot_idx, fl.id, fl.name, fl.tex, fl.slices)
			_flying.remove_at(i)

	# Tick landing pixel sparks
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
	var total_w := float(max_slots) * SLOT_SIZE + float(max_slots - 1) * SLOT_GAP
	var tray_w := total_w + 36.0
	var tray_h := SLOT_SIZE + 24.0
	var tray_cx := vp.x * 0.5
	var tray_cy := vp.y - 44.0 + _slide_pos * 110.0 + _bar_bounce_y
	var ga := _active_alpha  # Master semi-transparent feel!

	# 0. Translucent 4-layer pixel-stacked outer tactical chassis tray!
	draw_rect(Rect2(tray_cx - tray_w * 0.5 + 3.0, tray_cy - tray_h * 0.5 + 7.0, tray_w, tray_h), Color(0.02, 0.03, 0.05, 0.28 * ga))
	for tl in 4:
		var tly := tray_cy - float(tl) * 2.0
		var tr := Rect2(tray_cx - tray_w * 0.5, tly - tray_h * 0.5, tray_w, tray_h)
		var f := float(tl) / 3.0
		var frame_c := Color(0.10, 0.12, 0.16).lerp(Color(0.22, 0.26, 0.32), f)
		frame_c.a = (0.36 + 0.22 * f) * ga
		draw_rect(tr, frame_c)
		if tl == 3:
			# Translucent recessed plate + crisp top highlight bevel
			draw_rect(tr.grow(-3.0), Color(0.11, 0.13, 0.18, 0.42 * ga))
			draw_rect(Rect2(tr.position.x + 3.0, tr.position.y + 1.0, tr.size.x - 6.0, 2.0), Color(0.46, 0.52, 0.60, 0.55 * ga))
			# Left & right weathered hazard grip ticks
			for k in 4:
				var gy := tr.position.y + 13.0 + float(k) * 12.0
				var stripe_c := Color("8c6e34") if (k % 2 == 0) else Color("2b3038")
				stripe_c.a = 0.72 * ga
				draw_rect(Rect2(tr.position.x + 5.0, gy, 7.0, 5.0), stripe_c)
				draw_rect(Rect2(tr.end.x - 12.0, gy, 7.0, 5.0), stripe_c)
			# 4 corner bolted rivets
			for rx in [tr.position.x + 5.0, tr.end.x - 9.0]:
				for ry in [tr.position.y + 5.0, tr.end.y - 9.0]:
					draw_rect(Rect2(rx, ry, 4.0, 4.0), Color(0.08, 0.09, 0.12, 0.68 * ga))
					draw_rect(Rect2(rx, ry, 2.0, 2.0), Color(0.50, 0.55, 0.62, 0.74 * ga))

	# 1. Draw each translucent pixel-stacked 3D slot tray
	for i in max_slots:
		var sp := _slot_springs[i]
		var center := _get_slot_center(i, _slide_pos) + Vector2(0.0, sp.dy)
		var is_sel := (i == selected_index)
		var w := SLOT_SIZE * float(sp.sx)
		var h := SLOT_SIZE * float(sp.sy)

		# Soft drop shadow underneath the pixel-stacked slot
		var sh_rect := Rect2(center.x - w * 0.5 + 2.0, center.y - h * 0.5 + 5.0, w, h)
		draw_rect(sh_rect, Color(0.03, 0.04, 0.06, 0.26 * ga))

		# 6-layer pixel-stacked extruded slot body (bottom -> top)
		for layer in STACK_LAYERS:
			var ly := center.y - float(layer) * STACK_STEP
			var r := Rect2(center.x - w * 0.5, ly - h * 0.5, w, h)
			var t := float(layer) / float(STACK_LAYERS - 1)

			var rim_col: Color
			if is_sel:
				rim_col = Color(0.56, 0.42, 0.16).lerp(Color(0.95, 0.80, 0.40), t)
				rim_col.a = (0.52 + 0.34 * t) * ga
			else:
				rim_col = Color(0.14, 0.16, 0.20).lerp(Color(0.32, 0.36, 0.42), t)
				rim_col.a = (0.34 + 0.28 * t) * ga

			if sp.flash > 0.01:
				rim_col = rim_col.lerp(Color(1.0, 0.94, 0.72, 0.92), sp.flash * 0.75)

			draw_rect(r, rim_col)

			# Translucent recessed inner well on upper layers
			if layer >= STACK_LAYERS - 2:
				var inner := r.grow(-4.0)
				var well_col := Color(0.08, 0.10, 0.14, 0.38 * ga) if layer == STACK_LAYERS - 2 else Color(0.12, 0.15, 0.20, 0.44 * ga)
				if sp.flash > 0.01:
					well_col = well_col.lerp(Color(0.42, 0.38, 0.24, 0.75), sp.flash * 0.6)
				draw_rect(inner, well_col)

		var top_center := Vector2(center.x, center.y - float(STACK_LAYERS - 1) * STACK_STEP)
		var top_rect := Rect2(center.x - w * 0.5, top_center.y - h * 0.5, w, h)

		# Selected slot tactical corner L-brackets + glowing amber status LED!
		if is_sel:
			var bc := Color(1.0, 0.91, 0.60, 0.88 * ga)
			var bl := 9.0
			var bt := 2.0
			var pad := 3.0
			var bx0 := top_rect.position.x - pad
			var by0 := top_rect.position.y - pad
			var bx1 := top_rect.end.x + pad
			var by1 := top_rect.end.y + pad
			draw_rect(Rect2(bx0, by0, bl, bt), bc)
			draw_rect(Rect2(bx0, by0, bt, bl), bc)
			draw_rect(Rect2(bx1 - bl, by0, bl, bt), bc)
			draw_rect(Rect2(bx1 - bt, by0, bt, bl), bc)
			draw_rect(Rect2(bx0, by1 - bt, bl, bt), bc)
			draw_rect(Rect2(bx0, by1 - bl, bt, bl), bc)
			draw_rect(Rect2(bx1 - bl, by1 - bt, bl, bt), bc)
			draw_rect(Rect2(bx1 - bt, by1 - bl, bt, bl), bc)
			# Glowing amber LED pill under active slot
			draw_rect(Rect2(center.x - 9.0, center.y + h * 0.5 + 3.0, 18.0, 4.0), Color(0.96, 0.78, 0.35, 0.82 * ga))
			draw_rect(Rect2(center.x - 5.0, center.y + h * 0.5 + 4.0, 10.0, 2.0), Color(1.0, 0.96, 0.78, 0.88 * ga))

		# Draw stacked pixel item inside slot (stays crisp and readable!)
		var slot := slots[i]
		if slot.id != "" and slot.tex != null:
			_draw_stacked_icon(slot.tex, slot.slices, top_center + Vector2(0.0, 4.0), 3.4 * minf(sp.sx, sp.sy), 0.35 if slot.id == "revolver" else 0.0, clampf(ga + 0.18, 0.0, 1.0))

		# Translucent pixel key badge in top-left of slot
		var badge_r := Rect2(top_rect.position.x + 3.0, top_rect.position.y + 3.0, 15.0, 15.0)
		draw_rect(badge_r, Color(0.06, 0.08, 0.11, 0.55 * ga))
		var key_col := Color(1.0, 0.89, 0.53, 0.92 * ga) if is_sel else Color(0.66, 0.72, 0.80, 0.78 * ga)
		draw_string(_font, badge_r.position + Vector2(4.0, 12.0), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, key_col)

		# Stack count badge in bottom-right (if count > 1)
		if slot.count > 1:
			var cnt_r := Rect2(top_rect.end.x - 24.0, top_rect.end.y - 17.0, 21.0, 14.0)
			draw_rect(cnt_r, Color(0.06, 0.08, 0.11, 0.62 * ga))
			draw_string(_font, cnt_r.position + Vector2(2.0, 11.0), "×%d" % slot.count, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.96, 0.97, 0.99, 0.94 * ga))

	# Selected item name pill cleanly above the hotbar
	var sel := get_selected_item()
	if sel.id != "":
		var cap_txt: String = sel.name if sel.count <= 1 else "%s ×%d" % [sel.name, sel.count]
		var sz := _font.get_string_size(cap_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 13)
		var pill_w := sz.x + 18.0
		var pill_y := tray_cy - tray_h * 0.5 - 28.0
		draw_rect(Rect2(tray_cx - pill_w * 0.5, pill_y, pill_w, 20.0), Color(0.08, 0.10, 0.13, 0.58 * ga))
		draw_rect(Rect2(tray_cx - pill_w * 0.5, pill_y, pill_w, 2.0), Color(0.85, 0.70, 0.34, 0.76 * ga))
		draw_string(_font, Vector2(tray_cx - sz.x * 0.5, pill_y + 14.0), cap_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.96, 0.88, 0.58, 0.92 * ga))

	# 2. Draw flying picked-up items arcing smoothly from world -> target hotbar slot!
	for fl in _flying:
		var k := clampf(float(fl.t) / float(fl.dur), 0.0, 1.0)
		var ease_k := k * k * (3.0 - 2.0 * k)
		var dst_center := _get_slot_center(fl.slot_idx, 0.0) + Vector2(0.0, -float(STACK_LAYERS - 1) * STACK_STEP + 4.0)
		var pos: Vector2 = fl.start.lerp(dst_center, ease_k)
		pos.y -= sin(k * PI) * 86.0
		var icon_scale := lerpf(2.8, 3.6, sin(k * PI))
		_draw_stacked_icon(fl.tex, fl.slices, pos, icon_scale, fl.rot, 1.0)

	# 3. Draw landing sparks
	for sk in _sparks:
		var s: float = sk.size
		draw_rect(Rect2(sk.pos - Vector2(s * 0.5, s * 0.5), Vector2(s, s)), sk.col)


func _draw_stacked_icon(tex: Texture2D, slices: int, pos: Vector2, px_scale: float, rot: float, alpha: float = 1.0) -> void:
	var sw := float(tex.get_width()) / float(slices)
	var sh := float(tex.get_height())
	var dst := Rect2(-sw * 0.5, -sh * 0.5, sw, sh)
	var step := 1.45 * (px_scale / 3.4)
	var mod := Color(1.0, 1.0, 1.0, alpha)
	for s_i in slices:
		var src := Rect2(s_i * sw, 0.0, sw, sh)
		var lp := Vector2(pos.x, pos.y - float(s_i) * step)
		draw_set_transform(lp, rot, Vector2(px_scale, px_scale))
		draw_texture_rect_region(tex, dst, src, mod)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
