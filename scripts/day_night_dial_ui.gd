class_name DayNightDialUI
extends Control

# FIELD GEAR Diegetic Pixel-Stacked Mechanical Sun/Moon Day-Night Pocket Dial (Top-Center):
# - 6-layer 2.5D weathered brass pocket-clock casing hanging cleanly at top-center
# - Upper semi-circular sky aperture with live pixel sky color, twinkling night stars,
#   and physically orbiting pixel Sun & Crescent Moon tracking the 24-hour day-night cycle!
# - Lower engraved plaque displays crisp pixel time & phase; Left-click toggles pause, Right-click/Wheel winds time!

signal clock_pause_toggled
signal clock_step_requested(hours: float)

var hour: float = 16.6
var clock_paused: bool = false
var reveal_t: float = 0.0  # Permanently locked to the exact center of the Tab Circular Wheel!

var _display_hour: float = 16.6
var _hover_t: float = 0.0
var _kick: float = 0.0
var _vkick: float = 0.0
var _dial_rect: Rect2 = Rect2()
var _anim_t: float = 0.0
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	_font = ThemeDB.fallback_font
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func set_time(hr: float, paused: bool) -> void:
	hour = hr
	clock_paused = paused


func set_reveal(t: float) -> void:
	reveal_t = clampf(t, 0.0, 1.2)
	visible = reveal_t > 0.01


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_anim_t += dt

	var diff := fposmod(hour - _display_hour + 12.0, 24.0) - 12.0
	_display_hour = fposmod(_display_hour + diff * minf(1.0, dt * 10.0), 24.0)

	if reveal_t <= 0.01:
		return

	var mp := get_viewport().get_mouse_position()
	var hov := _dial_rect.has_point(mp)
	_hover_t = lerpf(_hover_t, 1.0 if hov else 0.0, minf(1.0, dt * 14.0))

	var kf := -_kick * 240.0 - _vkick * 15.0
	_vkick += kf * dt
	_kick += _vkick * dt

	queue_redraw()


func _has_point(point: Vector2) -> bool:
	return reveal_t > 0.35 and _dial_rect.has_point(point)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and _dial_rect.has_point(event.position):
		if event.button_index == MOUSE_BUTTON_LEFT:
			_vkick += 5.5
			clock_pause_toggled.emit()
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_vkick += 6.5
			clock_step_requested.emit(2.5)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_vkick -= 5.0
			clock_step_requested.emit(-1.5)
			accept_event()


func _sample_sky_color(h: float) -> Color:
	var c_night := Color("141c2e")
	var c_dawn  := Color("9c5242")
	var c_day   := Color("4c789a")
	var c_dusk  := Color("a8582c")
	if h < 5.0:
		return c_night
	elif h < 7.0:
		return c_night.lerp(c_dawn, (h - 5.0) / 2.0)
	elif h < 9.5:
		return c_dawn.lerp(c_day, (h - 7.0) / 2.5)
	elif h < 15.5:
		return c_day
	elif h < 18.0:
		return c_day.lerp(c_dusk, (h - 15.5) / 2.5)
	elif h < 20.0:
		return c_dusk.lerp(c_night, (h - 18.0) / 2.0)
	return c_night


func _draw() -> void:
	if reveal_t <= 0.01:
		return
	var vp := get_viewport_rect().size
	var tex: Texture2D = WorldData.TEX_UI_DAY_NIGHT_DIAL
	# Permanently locked to the exact center of the Tab Circular Ring!
	var sc := (1.68 + _hover_t * 0.08 + _kick * 0.04) * clampf(reveal_t, 0.25, 1.15)
	var center := vp * 0.5 + Vector2(0.0, _kick * 2.0)
	var w := 56.0 * sc
	var h := 56.0 * sc
	_dial_rect = Rect2(center.x - w * 0.5, center.y - h * 0.5, w, h)

	# 1. Soft drop shadow beneath the 6-layer brass pocket watch
	_draw_dial_stack(tex, center + Vector2(2.0, 5.0), sc, Color(0.01, 0.02, 0.03, 0.42))

	# 2. 6-Layer 2.5D Pixel-Stacked Brass Pocket Clock Body
	_draw_dial_stack(tex, center, sc, Color(1.0, 1.0, 1.0, 1.0))

	# Compute top-slice dial center (texture center is 28,28; dial circle center is 27.5,31.0 -> offset +3.0*sc in Y)
	var step_y := 0.85 * sc
	var top_dial_c := center + Vector2(0.0, -5.0 * step_y + 3.0 * sc)
	var r_in := 16.0 * sc
	var horizon_y := top_dial_c.y + 2.0 * sc

	# 3. Semi-Circular Sky Aperture Fill (crisp horizontal pixel scanlines!)
	var sky_c := _sample_sky_color(_display_hour)
	var sky_hi := sky_c.lightened(0.16)
	var px_step := maxf(1.5, sc)
	var sy := top_dial_c.y - r_in
	while sy < horizon_y:
		var dy := sy - top_dial_c.y
		var span_sq := r_in * r_in - dy * dy
		if span_sq > 0.0:
			var hw := sqrt(span_sq)
			var grad := clampf((sy - (top_dial_c.y - r_in)) / maxf(1.0, r_in + 2.0 * sc), 0.0, 1.0)
			draw_rect(Rect2(top_dial_c.x - hw, sy, hw * 2.0, px_step + 0.5), sky_c.lerp(sky_hi, grad * 0.65))
		sy += px_step

	# Subtle twinkling pixel stars during night/dusk
	var night_k := 1.0 if (_display_hour < 5.5 or _display_hour >= 19.5) else (clampf((_display_hour - 17.5) / 2.0, 0.0, 1.0) if _display_hour > 17.5 else clampf((6.5 - _display_hour), 0.0, 1.0))
	if night_k > 0.08:
		var stars := [Vector2(-9, -9), Vector2(-3, -12), Vector2(5, -10), Vector2(10, -5), Vector2(-11, -3), Vector2(2, -6)]
		for idx in stars.size():
			var tw := 0.55 + 0.45 * sin(_anim_t * 3.2 + float(idx) * 1.7)
			var sp := top_dial_c + Vector2(stars[idx].x, stars[idx].y) * sc
			draw_rect(Rect2(sp, Vector2(1.8, 1.8)), Color(0.92, 0.95, 1.0, night_k * tw))

	# 4. Physically Orbiting Pixel Sun & Pixel Crescent Moon!
	var orbit_r := 11.2 * sc
	# Sun: 06:00 left (-PI) -> 12:00 zenith (-PI/2) -> 18:00 right (0)
	if _display_hour >= 5.2 and _display_hour <= 18.8:
		var s_ang := PI + ((_display_hour - 6.0) / 12.0) * PI
		var sp := Vector2(top_dial_c.x + cos(s_ang) * orbit_r, horizon_y + sin(s_ang) * orbit_r)
		if sp.y < horizon_y - 1.0:
			var sun_sz := 4.2 * sc
			draw_rect(Rect2(sp.x - sun_sz * 0.5, sp.y - sun_sz * 0.5, sun_sz, sun_sz), Color("ffcf56"))
			draw_rect(Rect2(sp.x - sun_sz * 0.3, sp.y - sun_sz * 0.3, sun_sz * 0.6, sun_sz * 0.6), Color("fff6c4"))

	# Moon: 18:00 left (-PI) -> 00:00 zenith (-PI/2) -> 06:00 right (0)
	var m_hr := fposmod(_display_hour + 12.0, 24.0)
	if m_hr >= 5.2 and m_hr <= 18.8:
		var m_ang := PI + ((m_hr - 6.0) / 12.0) * PI
		var mp := Vector2(top_dial_c.x + cos(m_ang) * orbit_r, horizon_y + sin(m_ang) * orbit_r)
		if mp.y < horizon_y - 1.0:
			var m_sz := 3.8 * sc
			draw_rect(Rect2(mp.x - m_sz * 0.5, mp.y - m_sz * 0.5, m_sz, m_sz), Color("dce6f6"))
			draw_rect(Rect2(mp.x - m_sz * 0.1, mp.y - m_sz * 0.5, m_sz * 0.5, m_sz * 0.7), sky_c)

	# Re-draw crisp horizontal brass horizon divider bar over the lower rim of the sun/moon
	draw_rect(Rect2(top_dial_c.x - r_in, horizon_y, r_in * 2.0, 2.2), Color("a68642"))

	# 5. Lower Engraved Time Plaque (crisp 4-digit clock + phase word + pause dot)
	var hh_i := int(floor(hour))
	var mm_i := int(floor((hour - float(hh_i)) * 60.0))
	var t_txt := "%02d:%02d" % [hh_i, mm_i]
	var phase := "深夜" if (hour < 5.0 or hour >= 20.0) else ("清晨" if hour < 8.5 else ("白昼" if hour < 16.0 else "黄昏"))
	var tsz := _font.get_string_size(t_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 11)
	var psz := _font.get_string_size(phase, HORIZONTAL_ALIGNMENT_CENTER, -1, 9)
	draw_string(_font, Vector2(top_dial_c.x - tsz.x * 0.5, horizon_y + 13.0), t_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("f0e6cc"))
	draw_string(_font, Vector2(top_dial_c.x - psz.x * 0.5, horizon_y + 23.0), phase, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("a89872"))
	if clock_paused:
		draw_rect(Rect2(top_dial_c.x + tsz.x * 0.5 + 3.0, horizon_y + 6.0, 3.0, 5.0), Color("e6a23c"))


func _draw_dial_stack(tex: Texture2D, center: Vector2, sc: float, mod: Color) -> void:
	var sw := float(tex.get_width()) / 6.0
	var sh := float(tex.get_height())
	var dst := Rect2(-sw * 0.5, -sh * 0.5, sw, sh)
	var step_y := 0.85 * sc
	for s_i in 6:
		var src := Rect2(float(s_i) * sw, 0.0, sw, sh)
		var lp := center + Vector2(0.0, -float(s_i) * step_y)
		draw_set_transform(lp, 0.0, Vector2(sc, sc))
		draw_texture_rect_region(tex, dst, src, mod)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
