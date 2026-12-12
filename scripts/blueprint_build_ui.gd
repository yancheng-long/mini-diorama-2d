class_name BlueprintBuildUI
extends Control

# Wasteland RV Blueprint Repair & 5-Click Escalating Excitement Construction UI:
# - Pairs cleanly on the right side of the open BackpackUI!
# - Shows 3 required module slots as translucent blueprint silhouettes (scrap x5, pcb x1, sponge x1).
# - Adding materials smoothly materializes each module from ghost -> solid 3D sprite-stack with sparks.
# - Once all modules are satisfied, activates a reusable 8-layer 3D mechanical switch ("待建造 0/5"):
#   each of the 5 clicks escalates excitement (bigger shake, brighter aura, higher pitch, more sparks),
#   culminating in a celebratory golden-cyan reward burst, "已完成" badge, and awarding the Water Manual!

signal closed
signal material_consumed(item_id: String)
signal build_click_sfx(step: int, completed: bool)
signal build_completed

const MODULE_DEFS := [
	{"id": "scrap",  "name": "废料支架", "req": 5, "slices": 10, "sc": 2.45},
	{"id": "pcb",    "name": "控水电路", "req": 1, "slices": 10, "sc": 2.20},
	{"id": "sponge", "name": "过滤海绵", "req": 1, "slices": 10, "sc": 2.45},
]

var is_open: bool = false
var _rv: RvSystem
var _backpack: BackpackUI
var _open_t: float = 0.0
var _open_vel: float = 0.0
var _anim_t: float = 0.0
var _panel_rect: Rect2 = Rect2()
var _slot_rects: Array[Rect2] = []
var _slot_pop: Array[float] = [0.0, 0.0, 0.0]
var _slot_solid: Array[float] = [0.0, 0.0, 0.0]
var _build_btn_rect: Rect2 = Rect2()
var _build_btn_st: Dictionary = StackedButtonHelper.make_state()
var _shake: float = 0.0
var _reward_glow: float = 0.0
var _sparks: Array[Dictionary] = []
var _mouse_pos: Vector2 = Vector2.ZERO
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func open_for_rv(rv_ref: RvSystem, bp_ref: BackpackUI) -> void:
	_rv = rv_ref
	_backpack = bp_ref
	is_open = true
	visible = true
	mouse_filter = Control.MOUSE_FILTER_PASS
	_open_vel = 3.4
	_reward_glow = 1.0 if (_rv != null and _rv.rain_mod_state == "built") else 0.0
	for i in 3:
		var mid := String(MODULE_DEFS[i].id)
		var cur := int(_rv.rain_build_slots.get(mid, 0)) if _rv != null else 0
		var req := int(MODULE_DEFS[i].req)
		_slot_solid[i] = 1.0 if cur >= req else 0.0
	queue_redraw()


func close_ui() -> void:
	if not is_open:
		return
	is_open = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	closed.emit()
	queue_redraw()


func try_drop_from_backpack(item_id: String, screen_pos: Vector2) -> bool:
	if not is_open or _rv == null or _rv.rain_mod_state != "blueprint":
		return false
	if not _panel_rect.grow(16.0).has_point(screen_pos):
		return false
	for i in MODULE_DEFS.size():
		if String(MODULE_DEFS[i].id) == item_id:
			var req := int(MODULE_DEFS[i].req)
			var cur := int(_rv.rain_build_slots.get(item_id, 0))
			if cur < req:
				_rv.rain_build_slots[item_id] = cur + 1
				_on_material_added(i, cur + 1 >= req)
				return true
	return false


func _on_material_added(idx: int, became_full: bool) -> void:
	_slot_pop[idx] = 1.0
	_shake = maxf(_shake, 4.5 if became_full else 2.2)
	var sc := _slot_rects[idx].get_center() if idx < _slot_rects.size() else _panel_rect.get_center()
	_spawn_sparks(sc, 16 if became_full else 8, Color("f6d468") if became_full else Color("68c8f8"), 160.0)
	build_click_sfx.emit(0, false)


func _spawn_sparks(pos: Vector2, count: int, col: Color, spd: float) -> void:
	for _i in count:
		var a := randf_range(0.0, TAU)
		var v := randf_range(spd * 0.35, spd)
		_sparks.append({
			"pos": pos, "vel": Vector2(cos(a), sin(a)) * v,
			"life": randf_range(0.28, 0.62), "max_life": 0.62,
			"size": randf_range(2.2, 4.4), "col": col,
		})


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_anim_t += dt
	var goal := 1.0 if is_open else 0.0
	_open_vel = UiSpring.step_velocity(_open_t, _open_vel, goal, 185.0, 18.0, dt)
	_open_t += _open_vel * dt
	if not is_open and _open_t <= 0.01 and absf(_open_vel) < 0.05:
		_open_t = 0.0
		_open_vel = 0.0
		visible = false
		return

	_shake = maxf(0.0, _shake - dt * 16.0)
	if _rv != null and _rv.rain_mod_state == "built":
		_reward_glow = lerpf(_reward_glow, 1.0, minf(1.0, dt * 4.5))
	else:
		_reward_glow = maxf(0.0, _reward_glow - dt * 2.5)

	for i in 3:
		_slot_pop[i] = maxf(0.0, _slot_pop[i] - dt * 3.8)
		var mid := String(MODULE_DEFS[i].id)
		var cur := int(_rv.rain_build_slots.get(mid, 0)) if _rv != null else 0
		var req := int(MODULE_DEFS[i].req)
		var solid_goal := 1.0 if cur >= req else 0.0
		_slot_solid[i] = lerpf(_slot_solid[i], solid_goal, minf(1.0, dt * 8.5))

	var can_build := _rv != null and _rv.rain_mod_state == "blueprint" and _rv.all_rain_materials_ready()
	StackedButtonHelper.tick(_build_btn_st, can_build and _build_btn_rect.has_point(_mouse_pos), dt)

	for i in range(_sparks.size() - 1, -1, -1):
		var sk := _sparks[i]
		sk.life = float(sk.life) - dt
		if float(sk.life) <= 0.0:
			_sparks.remove_at(i)
		else:
			sk.pos = Vector2(sk.pos) + Vector2(sk.vel) * dt
			sk.vel = Vector2(sk.vel) * exp(-dt * 5.2)
			sk.col.a = clampf(float(sk.life) / float(sk.max_life), 0.0, 1.0)

	if visible:
		queue_redraw()


func _has_point(point: Vector2) -> bool:
	return is_open and _panel_rect.grow(16.0).has_point(point)


func _gui_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventMouseMotion:
		_mouse_pos = event.position
		queue_redraw()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_mouse_pos = event.position
		if not _panel_rect.grow(16.0).has_point(_mouse_pos):
			return
		# 1. Click a module slot to auto-feed matching material from backpack/hotbar!
		if _rv != null and _rv.rain_mod_state == "blueprint":
			for i in _slot_rects.size():
				if _slot_rects[i].has_point(_mouse_pos):
					var mid := String(MODULE_DEFS[i].id)
					var req := int(MODULE_DEFS[i].req)
					var cur := int(_rv.rain_build_slots.get(mid, 0))
					if cur < req and _backpack != null and _backpack.consume_item_anywhere(mid):
						_rv.rain_build_slots[mid] = cur + 1
						_on_material_added(i, cur + 1 >= req)
						material_consumed.emit(mid)
					accept_event()
					return
			# 2. Click the 5-stage exciting mechanical "待建造" button!
			if _rv.all_rain_materials_ready() and _build_btn_rect.has_point(_mouse_pos):
				_rv.rain_build_clicks = mini(5, _rv.rain_build_clicks + 1)
				var step := _rv.rain_build_clicks
				var excitement := 0.85 + float(step) * 0.14
				StackedButtonHelper.trigger(_build_btn_st, excitement)
				_shake = 2.5 + float(step) * 1.9
				_spawn_sparks(_build_btn_rect.get_center(), 8 + step * 5, Color("ffd458"), 120.0 + float(step) * 35.0)
				if step >= 5:
					_rv.install_rain_collector()
					_reward_glow = 1.0
					_spawn_sparks(_panel_rect.get_center(), 36, Color("ffe278"), 260.0)
					_spawn_sparks(_panel_rect.get_center(), 20, Color("72e0ff"), 220.0)
					build_click_sfx.emit(step, true)
					build_completed.emit()
				else:
					build_click_sfx.emit(step, false)
				accept_event()
				return


func _tex_for(id: String) -> Texture2D:
	match id:
		"scrap": return WorldData.TEX_UI_SCRAP_HD
		"pcb": return WorldData.TEX_UI_PCB_HD
		"sponge": return WorldData.TEX_UI_SPONGE_HD
	return WorldData.TEX_UI_SCRAP_HD


func _draw() -> void:
	var prog := clampf(_open_t, 0.0, 1.2)
	if prog <= 0.01 or _rv == null:
		return
	var alpha := clampf(prog * 1.4, 0.0, 1.0)
	var vp := get_viewport_rect().size
	var pw := 348.0
	var ph := 384.0
	var swing_y := (1.0 - prog) * 140.0
	var shk := Vector2(sin(_anim_t * 52.0), cos(_anim_t * 44.0)) * _shake
	_panel_rect = Rect2(vp.x * 0.5 + 48.0 + shk.x, (vp.y - ph) * 0.5 - 24.0 + swing_y + shk.y, pw, ph)
	var c := _panel_rect.get_center()

	# Celebratory ambient golden-cyan rays on completion!
	if _reward_glow > 0.02:
		var ray_a := _reward_glow * (0.28 + 0.10 * sin(_anim_t * 4.2)) * alpha
		for ri in 12:
			var ang := _anim_t * 0.55 + float(ri) * (TAU / 12.0)
			var p1 := c + Vector2(cos(ang), sin(ang)) * 185.0
			draw_line(c, p1, Color(1.0, 0.86, 0.42, ray_a), 6.0)
		draw_circle(c, 128.0, Color(0.96, 0.82, 0.36, 0.14 * _reward_glow * alpha))

	# Blueprint drafting board frame (cyan-steel industrial board)
	var is_built := (_rv.rain_mod_state == "built")
	var bg := Color(0.08, 0.15, 0.24, 0.94 * alpha) if not is_built else Color(0.14, 0.16, 0.12, 0.94 * alpha)
	var rim := Color(0.36, 0.76, 0.98, 0.90 * alpha) if not is_built else Color(0.96, 0.80, 0.36, 0.96 * alpha)
	draw_rect(Rect2(_panel_rect.position + Vector2(6, 10), _panel_rect.size), Color(0.01, 0.02, 0.04, 0.38 * alpha))
	draw_rect(_panel_rect, bg)
	# Subtle engineering blueprint grid lines
	for gx in range(16, int(pw), 24):
		draw_line(_panel_rect.position + Vector2(gx, 0), _panel_rect.position + Vector2(gx, ph), Color(0.32, 0.62, 0.88, 0.10 * alpha), 1.0)
	for gy in range(16, int(ph), 24):
		draw_line(_panel_rect.position + Vector2(0, gy), _panel_rect.position + Vector2(pw, gy), Color(0.32, 0.62, 0.88, 0.10 * alpha), 1.0)
	draw_rect(_panel_rect, rim, false, 2.2)

	# Header
	var title := "废土蓄水装置 · 已完成" if is_built else "雨水收集蓝图 · 模组修理"
	var tsz := _font.get_string_size(title, HORIZONTAL_ALIGNMENT_CENTER, -1, 14)
	draw_string(_font, Vector2(c.x - tsz.x * 0.5, _panel_rect.position.y + 24.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.98, 0.90, 0.56, alpha) if is_built else Color(0.76, 0.92, 1.0, alpha))

	# Central 3D Sprite-Stacked Tank Preview (transitions smoothly from blueprint ghost -> solid wasteland rig!)
	var ready_ratio := 0.0
	for i in 3:
		ready_ratio += _slot_solid[i] / 3.0
	var tank_c := Vector2(c.x, _panel_rect.position.y + 116.0)
	var tank_tex: Texture2D = WorldData.TEX_UI_WATER_TANK_HD
	var tsw := float(tank_tex.get_width()) / 16.0
	var tsh := float(tank_tex.get_height())
	var tsc := 1.25 + (0.04 * sin(_anim_t * 6.0) if is_built else 0.0)
	var tank_mod := Color(0.38, 0.78, 1.0, 0.50 * alpha).lerp(Color(1.0, 1.0, 1.0, alpha), 1.0 if is_built else ready_ratio * 0.55)
	for s_i in 16:
		var src := Rect2(float(s_i) * tsw, 0.0, tsw, tsh)
		draw_set_transform(tank_c + Vector2(0.0, -float(s_i) * 0.9), 0.0, Vector2(tsc, tsc))
		draw_texture_rect_region(tank_tex, Rect2(-tsw * 0.5, -tsh * 0.5, tsw, tsh), src, tank_mod)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 3 Module Requirement Slots (Translucent silhouette -> smooth solid materialization!)
	_slot_rects.clear()
	var slot_w := 98.0
	var slot_h := 104.0
	var gap := 12.0
	var sx0 := c.x - (slot_w * 3.0 + gap * 2.0) * 0.5
	var sy0 := _panel_rect.position.y + 196.0
	for i in 3:
		var md: Dictionary = MODULE_DEFS[i]
		var mid := String(md.id)
		var req := int(md.req)
		var cur := int(_rv.rain_build_slots.get(mid, 0))
		var full := (cur >= req)
		var sr := Rect2(sx0 + float(i) * (slot_w + gap), sy0, slot_w, slot_h)
		_slot_rects.append(sr)
		var hov := (not is_built) and (not full) and sr.has_point(_mouse_pos)
		var pop := _slot_pop[i]
		var solid := _slot_solid[i]

		var sbg := Color(0.06, 0.11, 0.18, 0.85 * alpha).lerp(Color(0.14, 0.22, 0.16, 0.90 * alpha), solid)
		var srim := Color(0.96, 0.80, 0.36, alpha) if full else (Color(0.68, 0.90, 1.0, alpha) if hov else Color(0.30, 0.56, 0.78, 0.72 * alpha))
		draw_rect(sr, sbg)
		draw_rect(sr, srim, false, 2.0 if (full or hov) else 1.2)

		# 3x HD Sprite-Stacked Material Icon: Translucent ghost silhouette -> Smooth solid 3D item!
		var itex := _tex_for(mid)
		var sl := int(md.slices)
		var isw := float(itex.get_width()) / float(sl)
		var ish := float(itex.get_height())
		var isc := float(md.sc) * (1.0 + sin(pop * PI) * 0.28)
		var ic := Vector2(sr.get_center().x, sr.position.y + 44.0)
		var ghost_col := Color(0.28, 0.58, 0.88, 0.34 * alpha)
		var item_mod := ghost_col.lerp(Color(1.0, 1.0, 1.0, alpha), solid)
		for s_i in sl:
			var src := Rect2(float(s_i) * isw, 0.0, isw, ish)
			draw_set_transform(ic + Vector2(0.0, -float(s_i) * 0.85), 0.0, Vector2(isc, isc))
			draw_texture_rect_region(itex, Rect2(-isw * 0.5, -ish * 0.5, isw, ish), src, item_mod)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		var n_txt := String(md.name)
		var c_txt := "已满足" if full else "%d / %d" % [cur, req]
		var nsz := _font.get_string_size(n_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 11)
		var csz := _font.get_string_size(c_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 11)
		draw_string(_font, Vector2(sr.get_center().x - nsz.x * 0.5, sr.end.y - 22.0), n_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.88, 0.93, 0.98, alpha))
		draw_string(_font, Vector2(sr.get_center().x - csz.x * 0.5, sr.end.y - 8.0), c_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.56, 0.94, 0.64, alpha) if full else Color(0.64, 0.84, 0.98, alpha))

	# Bottom Reusable 8-Layer 3D Mechanical Switch Button ("待建造 0/5" -> 5 exciting clicks -> "已完成"!)
	_build_btn_rect = Rect2(c.x - 104.0, _panel_rect.end.y - 62.0, 208.0, 44.0)
	var all_ready := _rv.all_rain_materials_ready()
	var btn_lbl := "已完成 · 已获得蓄水说明书" if is_built else (("待建造 (%d/5)" % _rv.rain_build_clicks) if all_ready else "请拖入或点击槽位放入材料")
	var accent := Color(0.56, 0.96, 0.66) if is_built else (Color(1.0, 0.84, 0.36) if all_ready else Color(0.62, 0.72, 0.82))
	StackedButtonHelper.draw_button(self, _font, _build_btn_rect, btn_lbl, _build_btn_st, all_ready and not is_built, accent, alpha, 0.0, 12)

	# Sparks on top
	for sk in _sparks:
		var sz: float = sk.size
		draw_rect(Rect2(Vector2(sk.pos) - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), sk.col)
