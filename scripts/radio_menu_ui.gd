class_name RadioMenuUI
extends Control

# FIELD GEAR Old-School Military Field Radio Pause / Exit Menu (Esc):
# - Pixel-stacked rugged field radio slides in from the right edge
# - Telescoping steel antenna extends upward, power switch clicks ON, warm amber frequency dial glows
# - Scroll wheel, Up/Down, or click frequency presets to slide the red tuning needle & rotate the dial knob!

signal action_selected(action_id: String)

var is_open: bool = false
var selected_idx: int = 0
var _slide_t: float = 0.0
var _slide_vel: float = 0.0
var _needle_pos: float = 0.0
var _knob_angle: float = 0.0
var _font: Font
var _radio_rect: Rect2 = Rect2()
var _btn_rects: Array[Rect2] = []
var _blur_on: bool = true

const STATIONS := [
	{"id": "resume",      "freq": "88.5", "label": "继续行动"},
	{"id": "restart",     "freq": "96.0", "label": "重新部署"},
	{"id": "toggle_blur", "freq": "104.2","label": "移轴虚化"},
	{"id": "quit",        "freq": "OFF",  "label": "切断信号 · 退出"},
]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func open_radio(blur_enabled: bool) -> void:
	_blur_on = blur_enabled
	if is_open:
		return
	is_open = true
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	selected_idx = 0
	_slide_vel = 2.6
	queue_redraw()


func close_radio() -> void:
	if not is_open:
		return
	is_open = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func toggle_radio(blur_enabled: bool) -> void:
	if is_open:
		close_radio()
	else:
		open_radio(blur_enabled)


func get_open_progress() -> float:
	return clampf(_slide_t, 0.0, 1.0)


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	var goal := 1.0 if is_open else 0.0
	_slide_vel = UiSpring.step_velocity(_slide_t, _slide_vel, goal, 185.0, 19.0, dt)
	_slide_t += _slide_vel * dt

	if not is_open and _slide_t <= 0.01 and absf(_slide_vel) < 0.05:
		_slide_t = 0.0
		_slide_vel = 0.0
		visible = false
		return

	_needle_pos = lerpf(_needle_pos, float(selected_idx), minf(1.0, dt * 15.0))
	_knob_angle = lerpf(_knob_angle, float(selected_idx) * 0.78 - 0.9, minf(1.0, dt * 14.0))

	if visible:
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not is_open:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			close_radio()
			action_selected.emit("resume")
			accept_event()
			return
		elif event.physical_keycode == KEY_UP or event.physical_keycode == KEY_W:
			selected_idx = posmod(selected_idx - 1, STATIONS.size())
			accept_event()
			queue_redraw()
			return
		elif event.physical_keycode == KEY_DOWN or event.physical_keycode == KEY_S:
			selected_idx = posmod(selected_idx + 1, STATIONS.size())
			accept_event()
			queue_redraw()
			return
		elif event.physical_keycode == KEY_ENTER or event.physical_keycode == KEY_SPACE:
			_trigger_current()
			accept_event()
			return

	if event is InputEventMouseMotion:
		for i in _btn_rects.size():
			if _btn_rects[i].has_point(event.position):
				if selected_idx != i:
					selected_idx = i
					queue_redraw()
				break

	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			selected_idx = posmod(selected_idx - 1, STATIONS.size())
			accept_event()
			queue_redraw()
			return
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			selected_idx = posmod(selected_idx + 1, STATIONS.size())
			accept_event()
			queue_redraw()
			return
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if not _radio_rect.grow(16.0).has_point(event.position):
				close_radio()
				action_selected.emit("resume")
				accept_event()
				return
			for i in _btn_rects.size():
				if _btn_rects[i].has_point(event.position):
					selected_idx = i
					_trigger_current()
					accept_event()
					return


func _trigger_current() -> void:
	var sid := String(STATIONS[selected_idx].id)
	if sid == "toggle_blur":
		_blur_on = not _blur_on
		action_selected.emit(sid)
		queue_redraw()
		return
	close_radio()
	action_selected.emit(sid)


func _draw() -> void:
	var prog := clampf(_slide_t, 0.0, 1.25)
	if prog <= 0.01:
		return
	var alpha := clampf(prog * 1.4, 0.0, 1.0)
	var vp := get_viewport_rect().size

	# Subtle dim veil
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.03, 0.04, 0.48 * alpha))

	var rw := 284.0
	var rh := 348.0
	var slide_x := (1.0 - prog) * 340.0
	var rx := vp.x - rw - 44.0 + slide_x
	var ry := (vp.y - rh) * 0.5 + 16.0
	_radio_rect = Rect2(rx, ry, rw, rh)

	# 1. Telescoping steel antenna extending smoothly upward from top-left!
	var ant_prog := clampf((prog - 0.15) / 0.75, 0.0, 1.0)
	var ant_h := 92.0 * ant_prog
	if ant_h > 4.0:
		var ax := rx + 26.0
		draw_rect(Rect2(ax - 3.0, ry - 14.0, 6.0, 14.0), Color(0.32, 0.36, 0.40, alpha))
		draw_rect(Rect2(ax - 2.0, ry - 14.0 - ant_h * 0.55, 4.0, ant_h * 0.55), Color(0.56, 0.60, 0.66, alpha))
		draw_rect(Rect2(ax - 1.0, ry - 14.0 - ant_h, 2.0, ant_h * 0.45), Color(0.74, 0.78, 0.84, alpha))
		draw_rect(Rect2(ax - 2.5, ry - 17.0 - ant_h, 5.0, 4.0), Color(0.84, 0.86, 0.90, alpha))

	# 2. Drop shadow + 5-layer pixel-stacked rugged military radio chassis!
	draw_rect(Rect2(rx + 8.0, ry + 12.0, rw, rh), Color(0.01, 0.02, 0.03, 0.56 * alpha))
	for l in 5:
		var ly := ry - float(l) * 2.0
		var r := Rect2(rx, ly, rw, rh)
		var f := float(l) / 4.0
		var body_c := Color(0.11, 0.13, 0.12).lerp(Color(0.22, 0.25, 0.24), f)
		body_c.a = (0.90 + 0.08 * f) * alpha
		draw_rect(r, body_c)

	var face := Rect2(rx, ry - 8.0, rw, rh)
	draw_rect(face.grow(-6.0), Color(0.14, 0.16, 0.16, 0.96 * alpha))
	# 4 corner heavy industrial bolts
	for bx in [face.position.x + 8.0, face.end.x - 14.0]:
		for by in [face.position.y + 8.0, face.end.y - 14.0]:
			draw_rect(Rect2(bx, by, 6.0, 6.0), Color(0.08, 0.09, 0.10, alpha))
			draw_rect(Rect2(bx + 1.0, by + 1.0, 3.0, 3.0), Color(0.46, 0.50, 0.54, alpha))

	# Top model nameplate + Power LED & Toggle Switch
	var is_off := (selected_idx == STATIONS.size() - 1)
	var power_glow := (0.20 if is_off else 1.0) * clampf((prog - 0.30) / 0.45, 0.0, 1.0)
	draw_string(_font, face.position + Vector2(18.0, 26.0), "PRC-77  战地无线电", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.78, 0.76, 0.68, alpha))
	# Power toggle switch
	var sw_r := Rect2(face.end.x - 42.0, face.position.y + 14.0, 14.0, 18.0)
	draw_rect(sw_r, Color(0.08, 0.09, 0.10, alpha))
	var sw_knob_y := sw_r.position.y + (9.0 if is_off else 2.0)
	draw_rect(Rect2(sw_r.position.x + 2.0, sw_knob_y, 10.0, 7.0), Color(0.68, 0.66, 0.60, alpha))
	# Warm amber power LED
	var led_c := Color(0.95, 0.74, 0.28, alpha) if not is_off else Color(0.32, 0.12, 0.10, alpha)
	draw_rect(Rect2(face.end.x - 56.0, face.position.y + 19.0, 6.0, 6.0), led_c)

	# 3. Warm Amber Backlit Frequency Tuning Window!
	var dial_r := Rect2(face.position.x + 18.0, face.position.y + 42.0, rw - 36.0, 56.0)
	draw_rect(dial_r, Color(0.07, 0.08, 0.08, alpha))
	var glow_bg := Color(0.14, 0.12, 0.09).lerp(Color(0.34, 0.25, 0.10), power_glow)
	glow_bg.a = 0.96 * alpha
	draw_rect(dial_r.grow(-3.0), glow_bg)
	# Frequency ruler ticks
	var tick_y := dial_r.position.y + 30.0
	for t in 25:
		var tx := dial_r.position.x + 14.0 + float(t) * ((dial_r.size.x - 28.0) / 24.0)
		var th := 10.0 if (t % 4 == 0) else 5.0
		draw_rect(Rect2(tx, tick_y - th, 1.5, th), Color(0.92, 0.78, 0.44, (0.35 + 0.55 * power_glow) * alpha))
	for si in STATIONS.size():
		var sx := dial_r.position.x + 22.0 + float(si) * ((dial_r.size.x - 44.0) / float(STATIONS.size() - 1))
		draw_string(_font, Vector2(sx - 12.0, dial_r.position.y + 46.0), String(STATIONS[si].freq), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.95, 0.84, 0.54, (0.45 + 0.50 * power_glow) * alpha))
	# Sliding red tuning needle!
	var nx := dial_r.position.x + 22.0 + (_needle_pos / float(STATIONS.size() - 1)) * (dial_r.size.x - 44.0)
	draw_rect(Rect2(nx - 1.5, dial_r.position.y + 6.0, 3.0, dial_r.size.y - 12.0), Color(0.86, 0.16, 0.14, alpha))

	# 4. Station Preset Buttons (physical depressed/raised radio keys!)
	_btn_rects.clear()
	var btn_y0 := dial_r.end.y + 18.0
	for i in STATIONS.size():
		var br := Rect2(face.position.x + 18.0, btn_y0 + float(i) * 38.0, rw - 36.0, 30.0)
		_btn_rects.append(br)
		var sel := (i == selected_idx)
		var lift := -2.0 if sel else 0.0
		var r_draw := Rect2(br.position + Vector2(0.0, lift), br.size)
		draw_rect(Rect2(br.position + Vector2(2.0, 3.0), br.size), Color(0.03, 0.04, 0.04, 0.50 * alpha))
		var bcol := Color(0.24, 0.27, 0.26, 0.96 * alpha) if sel else Color(0.16, 0.19, 0.18, 0.92 * alpha)
		draw_rect(r_draw, bcol)
		draw_rect(Rect2(r_draw.position.x, r_draw.position.y, 4.0, r_draw.size.y), Color(0.86, 0.68, 0.30, alpha) if sel else Color(0.30, 0.34, 0.34, alpha))
		var lbl := String(STATIONS[i].label)
		if String(STATIONS[i].id) == "toggle_blur":
			lbl += " · %s" % ("开" if _blur_on else "关")
		draw_string(_font, r_draw.position + Vector2(14.0, 20.0), "%s   %s" % [String(STATIONS[i].freq), lbl], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.95, 0.92, 0.84, alpha) if sel else Color(0.72, 0.74, 0.72, alpha))

	# 5. Bottom Pixel Speaker Grille + Rotary Tuning Knob!
	var spk_y := btn_y0 + float(STATIONS.size()) * 38.0 + 12.0
	for gy in 5:
		for gx in 18:
			draw_rect(Rect2(face.position.x + 22.0 + float(gx) * 8.0, spk_y + float(gy) * 8.0, 4.0, 4.0), Color(0.06, 0.07, 0.07, alpha))
	# Rotary tuning dial knob on bottom-right
	var kc := Vector2(face.end.x - 48.0, spk_y + 20.0)
	draw_circle(kc + Vector2(2.0, 3.0), 21.0, Color(0.03, 0.04, 0.04, 0.55 * alpha))
	draw_circle(kc, 20.0, Color(0.24, 0.27, 0.28, alpha))
	draw_circle(kc, 15.0, Color(0.14, 0.16, 0.17, alpha))
	var kdir := Vector2.RIGHT.rotated(_knob_angle)
	draw_line(kc + kdir * 4.0, kc + kdir * 14.0, Color(0.90, 0.82, 0.56, alpha), 2.5)
