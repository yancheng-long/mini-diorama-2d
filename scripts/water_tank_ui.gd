class_name WaterTankUI
extends Control

# 3x HD Wasteland Scrap-Built Translucent RV Water Tank Inspection & Dispensing UI:
# - Pseudo-3D 16-layer cobbled-together tank with visible top sponge filter (tints yellow->brown->black!)
# - LIVE sloshing translucent water inside + ALL buttons use reusable 8-layer 3D mechanical switches!
# - Filling a bottle animates a clear empty bottle under the brass spigot, live water stream pouring in,
#   tank water smoothly draining while bottle fills & sloshes, then popping/flying to inventory!

signal closed
signal bottle_fill_completed
signal direct_drink_requested
signal sponge_replace_requested

var is_open: bool = false
var water_pct: float = 0.0
var _display_pct: float = 0.0
var sponge_pct: float = 100.0
var has_spare_sponge: bool = false
var is_raining: bool = false

var _open_t: float = 0.0
var _open_vel: float = 0.0
var _slosh: float = 0.0
var _vslosh: float = 0.0
var _wave_t: float = 0.0
var _panel_rect: Rect2 = Rect2()
var _tank_rect: Rect2 = Rect2()
var _btn_fill_rect: Rect2 = Rect2()
var _btn_drink_rect: Rect2 = Rect2()
var _btn_sponge_rect: Rect2 = Rect2()
var _btn_fill_st: Dictionary = StackedButtonHelper.make_state()
var _btn_drink_st: Dictionary = StackedButtonHelper.make_state()
var _btn_sponge_st: Dictionary = StackedButtonHelper.make_state()

# Live bottle-filling stream animation!
var _filling_active: bool = false
var _fill_anim_t: float = 0.0     # 0.0..1.0 pour -> 1.0..1.35 fly away!
var _fill_start_pct: float = 0.0
var _sparks: Array[Dictionary] = []

var _mouse_pos: Vector2 = Vector2.ZERO
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func open_tank(pct: float, spg_pct: float, spare_sponge: bool, raining: bool, init_slosh: float = 0.0) -> void:
	water_pct = clampf(pct, 0.0, 100.0)
	_display_pct = water_pct
	sponge_pct = clampf(spg_pct, 0.0, 100.0)
	has_spare_sponge = spare_sponge
	is_raining = raining
	is_open = true
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_filling_active = false
	_fill_anim_t = 0.0
	_open_vel = 3.2
	_vslosh += clampf(init_slosh * 3.0 + 1.8, -4.0, 4.0)
	queue_redraw()


func close_tank() -> void:
	if not is_open:
		return
	is_open = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	closed.emit()
	queue_redraw()


func sync_live(pct: float, spg_pct: float, spare_sponge: bool, raining: bool, rv_slosh: float) -> void:
	water_pct = clampf(pct, 0.0, 100.0)
	sponge_pct = clampf(spg_pct, 0.0, 100.0)
	has_spare_sponge = spare_sponge
	is_raining = raining
	if absf(rv_slosh) > 0.05:
		_vslosh += rv_slosh * 0.25


func _spawn_splash(pos: Vector2, count: int, col: Color) -> void:
	for _i in count:
		var a := randf_range(0.0, TAU)
		var v := randf_range(35.0, 130.0)
		_sparks.append({
			"pos": pos, "vel": Vector2(cos(a), sin(a)) * v,
			"life": randf_range(0.24, 0.48), "max_life": 0.48,
			"size": randf_range(2.0, 3.6), "col": col,
		})


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_wave_t += dt
	var goal := 1.0 if is_open else 0.0
	_open_vel = UiSpring.step_velocity(_open_t, _open_vel, goal, 180.0, 18.0, dt)
	_open_t += _open_vel * dt
	if not is_open and _open_t <= 0.01 and absf(_open_vel) < 0.05:
		_open_t = 0.0
		_open_vel = 0.0
		visible = false
		return

	if _filling_active:
		var prev_t := _fill_anim_t
		_fill_anim_t += dt * 1.18
		var pour_u := clampf(_fill_anim_t, 0.0, 1.0)
		_display_pct = lerpf(_fill_start_pct, maxf(0.0, _fill_start_pct - 25.0), pour_u)
		_vslosh += sin(_wave_t * 14.0) * 0.45 * dt
		if prev_t < 1.0 and _fill_anim_t >= 1.0:
			_spawn_splash(_tank_rect.get_center() + Vector2(0.0, 145.0), 14, Color("84e0ff"))
			bottle_fill_completed.emit()
		if _fill_anim_t >= 1.38:
			_filling_active = false
			_fill_anim_t = 0.0
	else:
		_display_pct = lerpf(_display_pct, water_pct, minf(1.0, dt * 8.0))

	var sf := -_slosh * 24.0 - _vslosh * 2.4
	_vslosh += sf * dt
	_slosh = clampf(_slosh + _vslosh * dt, -0.58, 0.58)

	var can_fill := (not _filling_active) and water_pct >= 25.0
	var can_drink := (not _filling_active) and water_pct >= 15.0
	var can_spg := has_spare_sponge and sponge_pct < 99.0
	StackedButtonHelper.tick(_btn_fill_st, can_fill and _btn_fill_rect.has_point(_mouse_pos), dt)
	StackedButtonHelper.tick(_btn_drink_st, can_drink and _btn_drink_rect.has_point(_mouse_pos), dt)
	StackedButtonHelper.tick(_btn_sponge_st, can_spg and _btn_sponge_rect.has_point(_mouse_pos), dt)

	for i in range(_sparks.size() - 1, -1, -1):
		var sk := _sparks[i]
		sk.life = float(sk.life) - dt
		if float(sk.life) <= 0.0:
			_sparks.remove_at(i)
		else:
			sk.pos = Vector2(sk.pos) + Vector2(sk.vel) * dt
			sk.vel = Vector2(sk.vel) * exp(-dt * 5.0)
			sk.col.a = clampf(float(sk.life) / float(sk.max_life), 0.0, 1.0)

	if visible:
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventMouseMotion:
		_mouse_pos = event.position
		if _tank_rect.has_point(_mouse_pos):
			_vslosh += clampf(event.relative.x * 0.012, -0.8, 0.8)
		queue_redraw()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE or event.physical_keycode == KEY_E or event.physical_keycode == KEY_F:
			close_tank()
			accept_event()
			return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_mouse_pos = event.position
		if _btn_fill_rect.has_point(_mouse_pos):
			if not _filling_active and water_pct >= 25.0:
				StackedButtonHelper.trigger(_btn_fill_st, 1.0)
				_filling_active = true
				_fill_anim_t = 0.0
				_fill_start_pct = water_pct
				_vslosh += 2.6
				_spawn_splash(_btn_fill_rect.get_center(), 8, Color("76d8ff"))
			accept_event()
			return
		if _btn_drink_rect.has_point(_mouse_pos):
			if not _filling_active and water_pct >= 15.0:
				StackedButtonHelper.trigger(_btn_drink_st, 1.0)
				_vslosh -= 2.4
				_spawn_splash(_btn_drink_rect.get_center(), 8, Color("72e89c"))
				direct_drink_requested.emit()
			accept_event()
			return
		if _btn_sponge_rect.has_point(_mouse_pos):
			if has_spare_sponge and sponge_pct < 99.0:
				StackedButtonHelper.trigger(_btn_sponge_st, 1.0)
				_spawn_splash(_btn_sponge_rect.get_center(), 10, Color("f6dc74"))
				sponge_replace_requested.emit()
			accept_event()
			return
		if _tank_rect.has_point(_mouse_pos):
			_vslosh += 3.2 if (_mouse_pos.x < _tank_rect.get_center().x) else -3.2
			accept_event()
			return
		if not _panel_rect.grow(32.0).has_point(_mouse_pos):
			close_tank()
			accept_event()
			return


func _draw() -> void:
	var prog := clampf(_open_t, 0.0, 1.2)
	if prog <= 0.01:
		return
	var alpha := clampf(prog * 1.4, 0.0, 1.0)
	var vp := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.03, 0.05, 0.42 * alpha))

	var pw := 440.0
	var ph := 456.0
	var swing_y := (1.0 - prog) * 120.0
	_panel_rect = Rect2((vp.x - pw) * 0.5, (vp.y - ph) * 0.5 - 24.0 + swing_y, pw, ph)
	var tank_c := Vector2(_panel_rect.position.x + pw * 0.5, _panel_rect.position.y + 188.0)
	var sc := 2.95 * (0.86 + 0.14 * clampf(prog, 0.0, 1.12))
	var tex: Texture2D = WorldData.TEX_UI_WATER_TANK_HD
	var sw := float(tex.get_width()) / 16.0
	var sh := float(tex.get_height())
	_tank_rect = Rect2(tank_c.x - sw * sc * 0.5, tank_c.y - sh * sc * 0.5, sw * sc, sh * sc)

	var tilt_x := clampf((_mouse_pos.x - tank_c.x) / 360.0, -1.0, 1.0)
	var step_vec := Vector2(tilt_x * 0.9, -1.65)

	# PASS 0: Soft flat shadow
	_draw_slices(tex, 16, 0, 0, tank_c + Vector2(8.0, 14.0), sc, Vector2.ZERO, Color(0.02, 0.03, 0.05, 0.24 * alpha))
	# PASS 1: Translucent wasteland tank back wall + scrap cradle (slices 0..7)
	_draw_slices(tex, 16, 0, 7, tank_c, sc, step_vec, Color(1.0, 1.0, 1.0, alpha))

	# PASS 1b: Live Visible 3D Sponge Filter inside top filter chamber (tints yellow->brown->black with wear!)
	var spg_tex: Texture2D = WorldData.TEX_UI_SPONGE_HD
	var spg_c := tank_c + Vector2(0.0, -40.5 * sc) + step_vec * 6.0
	var spg_tint := StackedButtonHelper.consumable_tint("sponge", sponge_pct)
	spg_tint.a = alpha * (0.45 if sponge_pct <= 0.1 else 1.0)
	_draw_slices(spg_tex, 10, 0, 9, spg_c, sc * 0.72, Vector2(tilt_x * 0.4, -0.8), spg_tint)

	# PASS 2: LIVE Sloshing Translucent Water inside the salvaged clear barrel!
	var fill := clampf(_display_pct / 100.0, 0.0, 1.0)
	if fill > 0.01:
		var inner_x0 := tank_c.x - 19.0 * sc + step_vec.x * 7.0
		var inner_x1 := tank_c.x + 19.0 * sc + step_vec.x * 7.0
		var inner_bot := tank_c.y + 32.0 * sc + step_vec.y * 7.0
		var inner_top := tank_c.y - 31.0 * sc + step_vec.y * 7.0
		var base_y := lerpf(inner_bot, inner_top, fill)
		var tilt_dy := sin(_slosh + sin(_wave_t * 2.6) * 0.05) * (inner_x1 - inner_x0) * 0.22
		var segs := 12
		var pts := PackedVector2Array()
		var surf_pts := PackedVector2Array()
		var rain_amp := 1.45 if is_raining else 0.75
		for i in range(segs + 1):
			var u := float(i) / float(segs)
			var wx := lerpf(inner_x0, inner_x1, u)
			# Deep enclosed tank: dual counter-propagating standing waves (distinct from ground pavement rain!)
			var w1 := sin(_wave_t * 4.4 + u * 6.4) * (1.7 + absf(_vslosh) * 1.4)
			var w2 := cos(_wave_t * 6.8 - u * 11.2) * (1.05 * rain_amp)
			var wy := clampf(base_y + lerpf(-tilt_dy, tilt_dy, u) + w1 + w2, inner_top, inner_bot)
			pts.append(Vector2(wx, wy))
			surf_pts.append(Vector2(wx, wy))
		pts.append(Vector2(inner_x1, inner_bot))
		pts.append(Vector2(inner_x0, inner_bot))
		draw_colored_polygon(pts, Color(0.16, 0.62, 0.88, 0.56 * alpha))
		# Soft translucent perspective water meniscus ellipse across the top liquid surface
		var mid_x := (inner_x0 + inner_x1) * 0.5
		var mid_y := clampf(base_y, inner_top, inner_bot)
		var rx := (inner_x1 - inner_x0) * 0.48
		draw_set_transform(Vector2(mid_x, mid_y), 0.0, Vector2(1.0, 0.24))
		draw_circle(Vector2.ZERO, rx, Color(0.46, 0.84, 0.98, 0.28 * alpha))
		# When raining: filtered droplets drip from top sponge -> expanding concentric elliptical ripples on water surface!
		if is_raining and sponge_pct > 0.5:
			for ri in 3:
				var rp := fmod(_wave_t * 0.92 + float(ri) * 0.33, 1.0)
				var dx_r := sin(float(ri) * 2.4 + 0.8) * rx * 0.36
				var rr := 4.0 + rp * (rx * 0.58)
				var ra := (1.0 - rp) * (1.0 - rp) * 0.85 * alpha
				draw_arc(Vector2(dx_r, 0.0), rr, 0.0, TAU, 24, Color(0.84, 0.96, 1.0, ra), 2.2)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_polyline(surf_pts, Color(0.76, 0.94, 1.0, 0.88 * alpha), 2.4)
		# Falling filtered water drops from top sponge chamber into the water surface during rain!
		if is_raining and sponge_pct > 0.5 and mid_y > inner_top + 10.0:
			for di in 2:
				var dp := fmod(_wave_t * 1.45 + float(di) * 0.5, 1.0)
				var dx_d := mid_x + ( -10.0 if di == 0 else 12.0)
				var dy_d := lerpf(inner_top - 4.0, mid_y, dp * dp)
				draw_line(Vector2(dx_d, dy_d - 6.0), Vector2(dx_d, dy_d + 2.0), Color(0.78, 0.94, 1.0, 0.82 * alpha), 2.0)
		for bi in 4:
			var b_prog := fmod(_wave_t * (0.28 + float(bi) * 0.07) + float(bi) * 0.31, 1.0)
			var bx := lerpf(inner_x0 + 10.0, inner_x1 - 10.0, 0.15 + float(bi) * 0.24) + sin(_wave_t * 3.0 + float(bi)) * 2.5
			var by := lerpf(inner_bot - 4.0, base_y + 4.0, b_prog)
			if by > base_y + 3.0:
				draw_circle(Vector2(bx, by), 2.2, Color(0.84, 0.96, 1.0, 0.45 * alpha))

	if is_raining and sponge_pct > 0.0:
		var drop_y := lerpf(tank_c.y - 31.0 * sc, tank_c.y + 28.0 * sc, fmod(_wave_t * 2.1, 1.0))
		draw_line(Vector2(tank_c.x, drop_y - 8.0), Vector2(tank_c.x, drop_y + 4.0), Color(0.74, 0.94, 1.0, 0.78 * alpha), 2.2)

	# PASS 3: Front scratched clear barrel, straps, exposed green PCB, brass faucet (slices 8..15)
	_draw_slices(tex, 16, 8, 15, tank_c, sc, step_vec, Color(1.0, 1.0, 1.0, alpha))

	# PASS 4: LIVE Bottle-Filling Stream + Translucent Water Bottle Filling Up & Flying Away!
	if _filling_active:
		var spigot_p := tank_c + Vector2(0.0, 48.0 * sc) + step_vec * 10.0
		var pour_u := clampf(_fill_anim_t, 0.0, 1.0)
		var fly_u := clampf((_fill_anim_t - 1.0) / 0.38, 0.0, 1.0)
		var b_pos := spigot_p + Vector2(0.0, 44.0)
		if fly_u > 0.0:
			b_pos = b_pos.lerp(Vector2(vp.x * 0.5, vp.y - 42.0), fly_u * fly_u)
		var b_sc := (2.75 + sin(fly_u * PI) * 0.45) * (1.0 - fly_u * 0.45)
		var b_a := (1.0 - fly_u * 0.7) * alpha
		# Dynamic translucent pouring stream from brass spigot into bottle mouth!
		if pour_u < 0.98:
			var stream_w := 4.0 + sin(_wave_t * 28.0) * 1.0
			draw_line(spigot_p, b_pos + Vector2(0.0, -14.0), Color(0.46, 0.86, 1.0, 0.78 * alpha), stream_w)
			draw_line(spigot_p, b_pos + Vector2(0.0, -14.0), Color(0.86, 0.98, 1.0, 0.85 * alpha), 1.6)
		# Translucent PET bottle filling up live!
		var wtex: Texture2D = WorldData.TEX_UI_WATER_HD
		_draw_slices(wtex, 15, 0, 6, b_pos, b_sc, Vector2(0.0, -1.0), Color(1.0, 1.0, 1.0, b_a))
		if pour_u > 0.04:
			var bx0 := b_pos.x - 4.2 * b_sc
			var bx1 := b_pos.x + 4.2 * b_sc
			var by_bot := b_pos.y + 8.4 * b_sc - 7.0
			var by_top := lerpf(by_bot, b_pos.y - 3.6 * b_sc - 7.0, pour_u)
			var wv := sin(_wave_t * 18.0) * 1.8
			var bpts := PackedVector2Array([Vector2(bx0, by_top + wv), Vector2(bx1, by_top - wv), Vector2(bx1, by_bot), Vector2(bx0, by_bot)])
			draw_colored_polygon(bpts, Color(0.18, 0.66, 0.92, 0.65 * b_a))
			draw_line(Vector2(bx0, by_top + wv), Vector2(bx1, by_top - wv), Color(0.80, 0.96, 1.0, 0.9 * b_a), 2.0)
		_draw_slices(wtex, 15, 7, 14, b_pos, b_sc, Vector2(0.0, -1.0), Color(1.0, 1.0, 1.0, b_a))

	# Volume & Sponge Durability Readout cleanly above the tank
	var liters := (_display_pct / 100.0) * 20.0
	var title := "废土蓄水槽 · %.0f%% (%.1fL / 20L)" % [_display_pct, liters]
	var spg_str := ("过滤海绵已耗尽！请更换" if sponge_pct <= 0.1 else ("海绵剩余 %.0f%% · %s" % [sponge_pct, "雨天蓄水中" if is_raining else "待机"]))
	var tsz := _font.get_string_size(title, HORIZONTAL_ALIGNMENT_CENTER, -1, 14)
	var ssz := _font.get_string_size(spg_str, HORIZONTAL_ALIGNMENT_CENTER, -1, 11)
	draw_string(_font, Vector2(tank_c.x - tsz.x * 0.5, _panel_rect.position.y - 10.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.90, 0.96, 1.0, alpha))
	var sub_col := Color(0.96, 0.36, 0.30, alpha) if sponge_pct <= 0.1 else (Color(0.50, 0.86, 1.0, alpha) if is_raining else Color(0.82, 0.80, 0.66, alpha))
	draw_string(_font, Vector2(tank_c.x - ssz.x * 0.5, _panel_rect.position.y + 6.0), spg_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, sub_col)

	# Bottom Row: ALL 3 buttons use our reusable 8-Layer 3D Mechanical Switch Button!
	var by := _panel_rect.end.y - 52.0
	_btn_fill_rect = Rect2(_panel_rect.position.x + 8.0, by, 136.0, 42.0)
	_btn_drink_rect = Rect2(_panel_rect.position.x + 152.0, by, 136.0, 42.0)
	_btn_sponge_rect = Rect2(_panel_rect.position.x + 296.0, by, 136.0, 42.0)
	StackedButtonHelper.draw_button(self, _font, _btn_fill_rect, "接水 (-25%)", _btn_fill_st, (not _filling_active) and water_pct >= 25.0, Color(0.56, 0.88, 1.0), alpha, tilt_x, 12)
	StackedButtonHelper.draw_button(self, _font, _btn_drink_rect, "饮水 (-15%)", _btn_drink_st, (not _filling_active) and water_pct >= 15.0, Color(0.56, 0.94, 0.68), alpha, tilt_x, 12)
	StackedButtonHelper.draw_button(self, _font, _btn_sponge_rect, "更换海绵", _btn_sponge_st, has_spare_sponge and sponge_pct < 99.0, Color(0.98, 0.84, 0.42), alpha, tilt_x, 12)

	for sk in _sparks:
		var s: float = sk.size
		draw_rect(Rect2(Vector2(sk.pos) - Vector2(s * 0.5, s * 0.5), Vector2(s, s)), sk.col)


func _draw_slices(tex: Texture2D, total: int, s_from: int, s_to: int, pos: Vector2, sc: float, step: Vector2, mod: Color) -> void:
	var sw := float(tex.get_width()) / float(total)
	var sh := float(tex.get_height())
	var dst := Rect2(-sw * 0.5, -sh * 0.5, sw, sh)
	for i in range(s_from, mini(s_to + 1, total)):
		var src := Rect2(float(i) * sw, 0.0, sw, sh)
		draw_set_transform(pos + step * float(i), 0.0, Vector2(sc, sc))
		draw_texture_rect_region(tex, dst, src, mod)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
