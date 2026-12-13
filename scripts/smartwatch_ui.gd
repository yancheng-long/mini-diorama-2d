class_name SmartwatchUI
extends Control

# FIELD GEAR Diegetic Pixel-Stacked Smartwatch UI (Apple Watch Ultra x Green Hell Yawee Watch):
# - Replaces ALL plain HUD HP bars & native Godot clock buttons!
# - Compact Dock Mode: rests in top-right during gameplay, glides beside the backpack when BackpackUI opens;
#   displays ultra-clean minimal 3-bar status (Health / Stress / Infection) + pixel clock on its tiny OLED.
# - Click watch -> springs smoothly to screen center at 5.8x zoom with live scrolling EKG heartbeat waveform,
#   exact segmented readings, and physical side Digital Crown (pause time) + Orange Action Button (+2.5h)!

signal clock_pause_toggled
signal clock_step_requested(hours: float)

var expanded: bool = false
var health: float = 100.0
var stress: float = 12.0
var infection: float = 0.0
var hour: float = 16.6
var clock_paused: bool = false

# External dock state: fixed at top-left of Tab Ring (or beside Backpack when open; hidden in normal play unless expanded!)
var dock_visible: bool = false
var in_backpack_mode: bool = false
var dock_target_pos: Vector2 = Vector2.ZERO
var _dock_alpha: float = 0.0

# Smooth 2nd-order spring physics for zoom, hover lift & dock glide
var _expand_t: float = 0.0
var _expand_vel: float = 0.0
var _hover_t: float = 0.0
var _cur_dock: Vector2 = Vector2.ZERO
var _dock_ready: bool = false
var _ekg_phase: float = 0.0
var _crown_kick: float = 0.0
var _btn_kick: float = 0.0
var _watch_rect: Rect2 = Rect2()
var _crown_rect: Rect2 = Rect2()
var _action_rect: Rect2 = Rect2()
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	_font = GameFonts.ui()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func set_metrics(hp: float, st: float, inf: float, hr: float, paused: bool) -> void:
	health = clampf(hp, 0.0, 100.0)
	stress = clampf(st, 0.0, 100.0)
	infection = clampf(inf, 0.0, 100.0)
	hour = hr
	clock_paused = paused


func set_dock_state(is_shown: bool, is_backpack: bool, dock_pos: Vector2) -> void:
	dock_visible = is_shown
	in_backpack_mode = is_backpack
	if dock_pos != Vector2.ZERO:
		dock_target_pos = dock_pos


func open_closeup() -> void:
	if expanded:
		return
	expanded = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_expand_vel = 2.8
	queue_redraw()


func close_closeup() -> void:
	if not expanded:
		return
	expanded = false
	mouse_filter = Control.MOUSE_FILTER_PASS
	queue_redraw()


func _target_dock() -> Vector2:
	if dock_target_pos != Vector2.ZERO:
		return dock_target_pos
	var vp := get_viewport_rect().size
	return vp * 0.5 + Vector2(-186.0, -126.0)


func _process(delta: float) -> void:
	if not dock_visible and not expanded and _expand_t == 0.0 and _dock_alpha == 0.0:
		return
	var dt := minf(delta, 0.05)
	var goal := 1.0 if expanded else 0.0
	_expand_vel = UiSpring.step_velocity(_expand_t, _expand_vel, goal, 185.0, 18.5, dt)
	_expand_t = clampf(_expand_t + _expand_vel * dt, 0.0, 1.25)

	var da_goal := 1.0 if (dock_visible or expanded or _expand_t > 0.02) else 0.0
	_dock_alpha = lerpf(_dock_alpha, da_goal, minf(1.0, dt * 14.0))

	var td := _target_dock()
	if not _dock_ready and td != Vector2.ZERO:
		_cur_dock = td
		_dock_ready = true
	else:
		_cur_dock = _cur_dock.lerp(td, minf(1.0, dt * 14.0))

	var mp := get_viewport().get_mouse_position()
	var hov := (not expanded) and _dock_alpha > 0.4 and _watch_rect.has_point(mp)
	_hover_t = lerpf(_hover_t, 1.0 if hov else 0.0, minf(1.0, dt * 14.0))
	_crown_kick = lerpf(_crown_kick, 0.0, minf(1.0, dt * 16.0))
	_btn_kick = lerpf(_btn_kick, 0.0, minf(1.0, dt * 16.0))

	var bpm := 68.0 + stress * 0.65 + (100.0 - health) * 0.22 + infection * 0.25
	_ekg_phase = fposmod(_ekg_phase + dt * (bpm / 60.0), 1.0)

	if not expanded and not dock_visible and _dock_alpha <= 0.01 and _expand_t <= 0.01 and absf(_expand_vel) < 0.04:
		_dock_alpha = 0.0
		_expand_t = 0.0
		_expand_vel = 0.0
		_dock_ready = false
	queue_redraw()


func _has_point(point: Vector2) -> bool:
	if expanded:
		return true
	return _dock_alpha > 0.4 and _watch_rect.has_point(point)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if expanded and event.physical_keycode == KEY_ESCAPE:
			close_closeup()
			accept_event()
			return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if not expanded:
			if _watch_rect.has_point(event.position):
				open_closeup()
				accept_event()
				return
		else:
			if _crown_rect.has_point(event.position):
				_crown_kick = 1.0
				clock_pause_toggled.emit()
				accept_event()
				return
			if _action_rect.has_point(event.position):
				_btn_kick = 1.0
				clock_step_requested.emit(2.5)
				accept_event()
				return
			if not _watch_rect.grow(18.0).has_point(event.position):
				close_closeup()
				accept_event()
				return
			accept_event()


func _draw() -> void:
	if _dock_alpha <= 0.01 and _expand_t <= 0.01:
		return
	var vp := get_viewport_rect().size
	var tex: Texture2D = WorldData.TEX_UI_SMARTWATCH
	var et := clampf(_expand_t, 0.0, 1.15)
	var ease_t := clampf(_expand_t, 0.0, 1.0)
	var master_a := maxf(_dock_alpha, ease_t)

	if ease_t > 0.02:
		draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.03, 0.04, 0.56 * ease_t))

	var compact_sc := 1.22 * (0.78 + 0.22 * _dock_alpha)
	var sc := lerpf(compact_sc, 5.8, et) + _hover_t * 0.14
	var center := _cur_dock.lerp(vp * 0.5, ease_t) + Vector2(0.0, -5.5 * _hover_t)
	var rot := lerpf(0.0, 0.0, ease_t) + _hover_t * 0.04

	var w := 48.0 * sc
	var h := 64.0 * sc
	_watch_rect = Rect2(center.x - w * 0.5, center.y - h * 0.5, w, h)

	# 1. Soft drop shadow beneath the pixel-stacked smartwatch
	var sh_off := Vector2(3.0, 6.0) * (1.0 + 1.8 * ease_t)
	_draw_watch_stack(tex, center + sh_off, sc, rot, Color(0.01, 0.02, 0.03, 0.42 * master_a))

	# 2. 8-Layer Pixel-Stacked Rugged Smartwatch Body!
	_draw_watch_stack(tex, center, sc, rot, Color(1.0, 1.0, 1.0, master_a))

	var step_y := 0.85 * sc
	var top_c := center + Vector2(0.0, -7.0 * step_y)
	var scr_w := 26.0 * sc
	var scr_h := 32.0 * sc
	var scr_r := Rect2(top_c.x - scr_w * 0.5, top_c.y - scr_h * 0.5, scr_w, scr_h)

	_crown_rect = Rect2(top_c.x + 16.0 * sc, top_c.y - 13.0 * sc, 9.0 * sc, 11.0 * sc)
	_action_rect = Rect2(top_c.x + 16.0 * sc, top_c.y + 1.0 * sc, 9.0 * sc, 12.0 * sc)

	if ease_t < 0.48:
		_draw_compact_oled(scr_r, sc, rot, (1.0 - ease_t * 2.0) * master_a)
	else:
		var da := clampf((ease_t - 0.48) / 0.42, 0.0, 1.0)
		_draw_detailed_oled(scr_r, top_c, sc, da)


func _draw_watch_stack(tex: Texture2D, center: Vector2, sc: float, rot: float, mod: Color) -> void:
	var sw := float(tex.get_width()) / 8.0
	var sh := float(tex.get_height())
	var dst := Rect2(-sw * 0.5, -sh * 0.5, sw, sh)
	var step_y := 0.85 * sc
	for s_i in 8:
		var src := Rect2(float(s_i) * sw, 0.0, sw, sh)
		var lp := center + Vector2(0.0, -float(s_i) * step_y)
		draw_set_transform(lp, rot, Vector2(sc, sc))
		draw_texture_rect_region(tex, dst, src, mod)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_compact_oled(scr_r: Rect2, sc: float, rot: float, alpha: float) -> void:
	# Minimal OLED watch face: crisp 4-digit clock + 3 ultra-clean pixel bars (Health / Stress / Infection)!
	var c := scr_r.get_center()
	draw_set_transform(c, rot, Vector2.ONE)
	var hw := scr_r.size.x * 0.5
	var hh := scr_r.size.y * 0.5

	# Tiny 4-digit digital time at top of watch face
	var hh_i := int(floor(hour))
	var mm_i := int(floor((hour - float(hh_i)) * 60.0))
	var t_txt := "%02d:%02d" % [hh_i, mm_i]
	var fsize := maxi(9, int(7.5 * sc))
	var tsz := _font.get_string_size(t_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
	draw_string(_font, Vector2(-tsz.x * 0.5, -hh + fsize + 2.0), t_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(0.92, 0.94, 0.96, 0.92 * alpha))

	# Subtle heartbeat pixel dot
	var pulse := 1.0 if _ekg_phase < 0.16 else 0.35
	draw_rect(Rect2(-hw + 3.0, -hh + 3.0, 2.5, 2.5), Color(0.32, 0.88, 0.52, pulse * alpha))

	# 3 ultra-clean minimal pixel status bars (Green = Health, Amber = Stress, Crimson = Infection)
	var bx := -hw + 3.5
	var bw := scr_r.size.x - 7.0
	var bh := maxf(3.0, 2.4 * sc)
	var gap := maxf(2.5, 2.0 * sc)
	var y0 := 0.0

	var vals := [health / 100.0, stress / 100.0, infection / 100.0]
	var cols := [
		Color(0.34, 0.84, 0.48, alpha),   # 生命 Health (emerald)
		Color(0.92, 0.68, 0.24, alpha),   # 压力 Stress (amber)
		Color(0.78, 0.16, 0.26, alpha),   # 感染 Infection (crimson)
	]
	for i in 3:
		var by := y0 + float(i) * (bh + gap)
		draw_rect(Rect2(bx, by, bw, bh), Color(0.14, 0.17, 0.20, 0.90 * alpha))
		var fw := maxf(1.5, bw * clampf(float(vals[i]), 0.0, 1.0))
		if float(vals[i]) > 0.01:
			draw_rect(Rect2(bx, by, fw, bh), cols[i])

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_detailed_oled(scr_r: Rect2, top_c: Vector2, sc: float, alpha: float) -> void:
	# Expanded Center Close-Up Dashboard: Clock, Live Pixel EKG, 3 Detailed Segmented Metrics, Side Controls!
	var pad := 10.0
	var x0 := scr_r.position.x + pad
	var y0 := scr_r.position.y + pad
	var iw := scr_r.size.x - pad * 2.0

	# 1. Header: Clock + Day/Night phase + Live BPM
	var hh_i := int(floor(hour))
	var mm_i := int(floor((hour - float(hh_i)) * 60.0))
	var phase := "深夜" if (hour < 5.0 or hour >= 20.0) else ("清晨" if hour < 8.5 else ("白昼" if hour < 16.0 else "黄昏"))
	var bpm := int(68.0 + stress * 0.65 + (100.0 - health) * 0.22 + infection * 0.25)
	draw_string(_font, Vector2(x0, y0 + 16.0), "%02d:%02d" % [hh_i, mm_i], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.96, 0.97, 0.99, alpha))
	draw_string(_font, Vector2(x0 + 54.0, y0 + 15.0), phase, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.68, 0.74, 0.80, alpha))
	var bpm_c := Color(0.92, 0.34, 0.30, alpha) if bpm > 115 else Color(0.38, 0.88, 0.54, alpha)
	draw_string(_font, Vector2(scr_r.end.x - pad - 42.0, y0 + 15.0), "%d" % bpm, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, bpm_c)

	# 2. Live Scrolling Pixel EKG Heartbeat Waveform!
	var ekg_r := Rect2(x0, y0 + 24.0, iw, 28.0)
	draw_rect(ekg_r, Color(0.05, 0.08, 0.09, 0.95 * alpha))
	var ekg_col := Color(0.84, 0.20, 0.24, alpha) if (health < 35.0 or infection > 50.0) else (Color(0.92, 0.70, 0.26, alpha) if stress > 60.0 else Color(0.32, 0.86, 0.52, alpha))
	var segs := 26
	var prev_pt := Vector2.ZERO
	for s in segs:
		var u := float(s) / float(segs - 1)
		var ph := fposmod(u - _ekg_phase, 1.0)
		var wave := 0.0
		if ph < 0.06:
			wave = -0.35 * sin(ph / 0.06 * PI)
		elif ph < 0.12:
			wave = 1.0 * sin((ph - 0.06) / 0.06 * PI)
		elif ph < 0.18:
			wave = -0.45 * sin((ph - 0.12) / 0.06 * PI)
		var pt := Vector2(ekg_r.position.x + u * ekg_r.size.x, ekg_r.get_center().y - wave * 11.0)
		if s > 0:
			draw_line(prev_pt, pt, ekg_col, 2.0)
		prev_pt = pt

	# 3. Three Detailed Segmented Pixel Metric Rows (生命 / 压力 / 感染)
	var hp_tag := "正常" if health >= 70.0 else ("外伤" if health >= 35.0 else "危急")
	var st_tag := "平稳" if stress < 35.0 else ("紧绷" if stress < 70.0 else "恐慌")
	var in_tag := "阴性" if infection < 5.0 else ("潜伏" if infection < 45.0 else "扩散")

	var rows := [
		{"name": "生命", "val": health,    "tag": hp_tag, "col": Color(0.34, 0.84, 0.48, alpha)},
		{"name": "压力", "val": stress,    "tag": st_tag, "col": Color(0.92, 0.68, 0.24, alpha)},
		{"name": "感染", "val": infection, "tag": in_tag, "col": Color(0.78, 0.16, 0.26, alpha)},
	]

	var ry0 := ekg_r.end.y + 12.0
	for i in rows.size():
		var rd: Dictionary = rows[i]
		var ry := ry0 + float(i) * 34.0
		var v: float = float(rd.val)
		draw_string(_font, Vector2(x0, ry + 10.0), "%s  %d%%" % [String(rd.name), int(round(v))], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.90, 0.92, 0.94, alpha))
		draw_string(_font, Vector2(scr_r.end.x - pad - 28.0, ry + 10.0), String(rd.tag), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, rd.col)

		# 12 crisp pixel LED segments
		var seg_n := 12
		var seg_gap := 2.0
		var seg_w := (iw - float(seg_n - 1) * seg_gap) / float(seg_n)
		var lit := int(ceil((v / 100.0) * float(seg_n)))
		for k in seg_n:
			var sr := Rect2(x0 + float(k) * (seg_w + seg_gap), ry + 15.0, seg_w, 8.0)
			draw_rect(sr, rd.col if (k < lit and v > 0.5) else Color(0.14, 0.17, 0.20, 0.90 * alpha))

	# 4. Crisp diegetic callout hints right beside the physical Digital Crown & Orange Action Button!
	var crown_lbl := "▶ 恢复" if clock_paused else "⏸ 暂停"
	draw_string(_font, Vector2(top_c.x + 25.0 * sc, top_c.y - 6.0 * sc + _crown_kick * 2.0), crown_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.84, 0.88, 0.92, 0.88 * alpha))
	draw_string(_font, Vector2(top_c.x + 25.0 * sc, top_c.y + 8.5 * sc + _btn_kick * 2.0), "+2.5h", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.95, 0.62, 0.34, 0.92 * alpha))
