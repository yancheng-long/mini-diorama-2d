class_name TurntableDeck
extends Node

## Vintage walnut Turntable interactive 3D showcase (v4 — Tactile Hi-Fi Controls).
## - Play/Pause & Eject buttons sit cleanly OUTSIDE the smoked acrylic dust cover on the front apron!
## - Play/Pause does NOT open the lid; the lid opens ONLY when inserting or ejecting a vinyl record.
## - Warm procedural mechanical SFX + spring button plunge + cabinet recoil + vinyl landing glow.

const PLAYER := "turntable"
const WARM := "vinyl_warm"
const CREAM := "vinyl_cream"
const SODA := "vinyl_soda"
const JADE := "vinyl_jade"
const DISCO := "vinyl_disco"
const COFFEE := "vinyl_coffee"
const SUNSET := "vinyl_sunset"
const KPOP := "vinyl_kpop"
const RAP := "vinyl_rap"

const BODY := preload("res://assets/sprites/turntable_body.png")
const WARM_DISC := preload("res://assets/sprites/vinyl_warm.png")
const CREAM_DISC := preload("res://assets/sprites/vinyl_cream.png")
const DISC_TEXTURES := {
	WARM: WARM_DISC,
	CREAM: CREAM_DISC,
	SODA: preload("res://assets/sprites/vinyl_soda.png"),
	JADE: preload("res://assets/sprites/vinyl_jade.png"),
	DISCO: preload("res://assets/sprites/vinyl_disco.png"),
	COFFEE: preload("res://assets/sprites/vinyl_coffee.png"),
	SUNSET: preload("res://assets/sprites/vinyl_sunset.png"),
	KPOP: preload("res://assets/sprites/vinyl_kpop.png"),
	RAP: preload("res://assets/sprites/vinyl_rap.png"),
}
const TRACK_STREAMS := {
	SODA: preload("res://assets/audio/vinyl/vinyl_soda.ogg"),
	JADE: preload("res://assets/audio/vinyl/vinyl_jade.ogg"),
	DISCO: preload("res://assets/audio/vinyl/vinyl_disco.ogg"),
	COFFEE: preload("res://assets/audio/vinyl/vinyl_coffee.ogg"),
	SUNSET: preload("res://assets/audio/vinyl/vinyl_sunset.ogg"),
	KPOP: preload("res://assets/audio/vinyl/vinyl_kpop.ogg"),
	RAP: preload("res://assets/audio/vinyl/vinyl_rap.ogg"),
}

const SFX_PLAY := preload("res://assets/audio/mix/turntable_play.wav")
const SFX_PAUSE := preload("res://assets/audio/mix/turntable_pause.wav")
const SFX_LID_OPEN := preload("res://assets/audio/mix/turntable_lid_open.wav")
const SFX_SETTLE := preload("res://assets/audio/mix/turntable_vinyl_settle.wav")
const SFX_EJECT := preload("res://assets/audio/mix/turntable_eject.wav")

const BOX := Vector2(104.0, 84.0)
const DISC_SIZE := Vector2(68.0, 68.0)
const HINGE := Vector3(0.0, -40.0, 14.5)
const PLATTER_POS := Vector2(-11.0, -0.5)
const ARM_PIVOT := Vector3(35.0, -22.0, 16.0)

# External front-apron buttons mounted strictly OUTSIDE the smoked acrylic cover!
const PLAY_BTN := Vector3(14.0, 44.5, 9.2)
const EJECT_BTN := Vector3(38.0, 44.5, 9.2)
const BTN_HALF := Vector2(11.0, 5.5)

var loaded_id := ""
var playing := false
var world_mode := false
# world_mode is the open panel. Closing it does not remove the RV player.
var installed := false
var lid_open := 0.0
var panel_open := 0.0
var insertion_left := 0.0
var _eject_lid_hold := 0.0
var _prev_lid_target := 0.0
var _panel_velocity := 0.0
var _lid_velocity := 0.0
var _arm_t := 0.0
var _arm_vel := 0.0
var _body_kick := 0.0
var _body_kick_vel := 0.0
var _play_press := 0.0
var _play_press_vel := 0.0
var _eject_press := 0.0
var _eject_press_vel := 0.0
var _settle_flash := 0.0
var _led_phase := 0.0
var _spin := 0.0
var _tilt := Vector2.ZERO
var _center := Vector2.ZERO
var _drop_from := Vector2.ZERO
var _pointer := Vector2.ZERO
var _viewport := Vector2(1280.0, 720.0)
var _drag_id := ""
var _has_player := false

var _music := AudioStreamPlayer.new()
var _distance_gain := 1.0
var _tape_gain := 1.0
var _sfx := preload("res://scripts/voice_pool.gd").new()
var _slot_indicator := Control.new()
var _slot_shown := false
var _slot_vis_t := 0.0
var _slot_vis_vel := 0.0
var _slot_anchor := Vector2.ZERO
var _slot_cur_anchor := Vector2.ZERO
var _slot_anchor_ready := false


static func is_vinyl(id: String) -> bool:
	return DISC_TEXTURES.has(id)


static func name_for(id: String) -> String:
	return String(ItemCatalog.spec(id).get("name", id))


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music.volume_db = 1.0
	_music.bus = &"Music"
	add_child(_music)
	_sfx.setup(self, 3)
	_music.finished.connect(func():
		if playing and _has_player and not loaded_id.is_empty():
			_music.play()
	)


func attach_badge(hud: Node) -> void:
	_slot_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slot_indicator.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_slot_indicator.draw.connect(_draw_slot_indicator)
	hud.add_child(_slot_indicator)


func set_slot_indicator(is_shown: bool, slot_anchor: Vector2) -> void:
	_slot_shown = is_shown and not loaded_id.is_empty()
	if slot_anchor != Vector2.ZERO:
		_slot_anchor = slot_anchor


func _sound(stream: AudioStream, pitch_jitter: float = 0.0) -> void:
	_sfx.play(stream, -7.5, pitch_jitter)


func tick_inventory(
	delta: float,
	inventory_open: bool,
	owned: bool,
	drag_id: String,
	pointer: Vector2,
	viewport: Vector2,
	beside_container: bool = false
) -> void:
	var dt := minf(delta, 0.035)
	_has_player = owned or world_mode or installed
	_drag_id = drag_id if is_vinyl(drag_id) else ""
	_pointer = pointer
	_led_phase += dt
	_eject_lid_hold = maxf(0.0, _eject_lid_hold - dt)
	_settle_flash = maxf(0.0, _settle_flash - dt * 2.4)
	_center = viewport * (Vector2(0.735, 0.54) if world_mode else Vector2(0.185 if beside_container else 0.255, 0.56))
	_viewport = viewport

	var show := inventory_open and (world_mode or (owned and (not _drag_id.is_empty() or not loaded_id.is_empty() or insertion_left > 0.0)))
	_panel_velocity = UiSpring.step_velocity(panel_open, _panel_velocity, 1.0 if show else 0.0, 195.0, 17.0, dt)
	panel_open = clampf(panel_open + _panel_velocity * dt, 0.0, 1.14)

	# Smoked acrylic dust cover opens ONLY when inserting or ejecting a vinyl record!
	var lid_target := 1.0 if (show and (not _drag_id.is_empty() or insertion_left > 0.14 or _eject_lid_hold > 0.0)) else 0.0
	if lid_target > 0.5 and _prev_lid_target <= 0.5:
		_sound(SFX_LID_OPEN, 0.03)
	_prev_lid_target = lid_target
	_lid_velocity = UiSpring.step_velocity(lid_open, _lid_velocity, lid_target, 155.0, 14.5, dt)
	lid_open = clampf(lid_open + _lid_velocity * dt, 0.0, 1.10)

	# Tonearm smoothly drops onto the spinning vinyl even under the closed smoked lid!
	var arm_target := 1.0 if (playing and not loaded_id.is_empty() and insertion_left <= 0.05) else 0.0
	_arm_vel = UiSpring.step_velocity(_arm_t, _arm_vel, arm_target, 150.0, 16.0, dt)
	_arm_t = clampf(_arm_t + _arm_vel * dt, 0.0, 1.06)

	# Tactile button plunge & whole-cabinet spring kick!
	_play_press_vel = UiSpring.step_velocity(_play_press, _play_press_vel, 0.0, 360.0, 16.0, dt)
	_play_press = clampf(_play_press + _play_press_vel * dt, -0.25, 1.25)
	_eject_press_vel = UiSpring.step_velocity(_eject_press, _eject_press_vel, 0.0, 360.0, 16.0, dt)
	_eject_press = clampf(_eject_press + _eject_press_vel * dt, -0.25, 1.25)
	_body_kick_vel = UiSpring.step_velocity(_body_kick, _body_kick_vel, 0.0, 280.0, 15.0, dt)
	_body_kick = clampf(_body_kick + _body_kick_vel * dt, -1.5, 1.5)

	var target_tilt := ((pointer - _center) / Vector2(370.0, 340.0)).clamp(Vector2(-1.0, -1.0), Vector2.ONE)
	_tilt = _tilt.lerp(target_tilt, 1.0 - exp(-12.0 * dt))

	if insertion_left > 0.0:
		var before := insertion_left
		insertion_left = maxf(0.0, insertion_left - dt)
		if before > 0.14 and insertion_left <= 0.14:
			_sound(SFX_SETTLE, 0.025)
			_body_kick_vel += 7.5
			_settle_flash = 1.0
	if not _has_player and (playing or _music.stream_paused):
		_stop()


func update_proximity_audio(listener_pos: Vector2, source_pos: Vector2) -> void:
	if not playing:
		return
	var dist := listener_pos.distance_to(source_pos)
	# Smooth near and far boundaries in amplitude, including the last audible metre.
	var weight := 1.0 - smoothstep(60.0, 260.0, dist)
	_distance_gain = weight * weight
	_update_gain()


# The portable player sits in the foreground. Keep the record running and
# its world noise intact while gently reducing its contribution to the mix.
func mix_with_tape(delta: float, active: bool) -> void:
	var goal := 0.10 if active else 1.0
	if _tape_gain == goal:
		return
	var rate := 8.0 if active else 4.2
	_tape_gain = lerpf(_tape_gain, goal, 1.0 - exp(-delta * rate))
	if absf(_tape_gain - goal) < 0.0001:
		_tape_gain = goal
	_update_gain()


func _update_gain() -> void:
	_music.volume_linear = maxf(0.0001, db_to_linear(1.0) * _distance_gain * _tape_gain)


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	var slot_goal := 1.0 if _slot_shown else 0.0
	_slot_vis_vel = UiSpring.step_velocity(_slot_vis_t, _slot_vis_vel, slot_goal, 280.0, 20.0, dt)
	_slot_vis_t = clampf(_slot_vis_t + _slot_vis_vel * dt, 0.0, 1.15)
	if not _slot_shown and _slot_vis_t < 0.01 and absf(_slot_vis_vel) < 0.05:
		_slot_vis_t = 0.0
		_slot_vis_vel = 0.0
	if not _slot_anchor_ready and _slot_anchor != Vector2.ZERO:
		_slot_cur_anchor = _slot_anchor
		_slot_anchor_ready = true
	else:
		_slot_cur_anchor = _slot_cur_anchor.lerp(_slot_anchor, minf(1.0, dt * 18.0))
	if _slot_vis_t > 0.005 or absf(_slot_vis_vel) > 0.01:
		_slot_indicator.queue_redraw()
	if playing:
		_spin = fposmod(_spin + dt * 2.0, TAU)


func _stop() -> void:
	playing = false
	_music.stop()
	_music.stream_paused = false


func load_vinyl(id: String, from: Vector2) -> void:
	assert(is_vinyl(id))
	_stop()
	loaded_id = id
	_drop_from = from
	insertion_left = 0.46
	_distance_gain = 1.0
	_update_gain()
	if TRACK_STREAMS.has(id):
		_music.stream = TRACK_STREAMS[id]
	else:
		_music.stream = CassetteDeck.RED_TRACK if id == WARM else CassetteDeck.BLUE_TRACK
	_sound(SFX_LID_OPEN, 0.02)


func eject() -> void:
	_stop()
	loaded_id = ""
	_eject_lid_hold = 0.85
	_eject_press_vel += 14.0
	_body_kick_vel += 6.0
	_sound(SFX_EJECT, 0.03)


func toggle_play() -> void:
	if loaded_id.is_empty() or insertion_left > 0.0 or not _has_player:
		return
	playing = not playing
	_play_press_vel += 15.0
	_body_kick_vel += (5.0 if playing else 3.2)
	_sound(SFX_PLAY if playing else SFX_PAUSE, 0.03)
	if playing:
		if _music.stream_paused:
			_music.stream_paused = false
		else:
			_music.play()
	else:
		_music.stream_paused = true


func _origin() -> Vector2:
	return _center + Vector2(0.0, (1.0 - minf(1.0, panel_open)) * 42.0 + _body_kick * 1.4)


func _project(p: Vector3) -> Vector2:
	var radial := UiStackDraw.radial_tilt_angles(_center, _viewport, 0.42, 0.08)
	var rx := 0.62 + radial.y + _tilt.y * 0.12
	var ry := radial.x + _tilt.x * 0.14
	var q := p.rotated(Vector3.UP, ry).rotated(Vector3.RIGHT, rx)
	var sc := 2.22 * clampf(0.68 + 0.32 * panel_open, 0.0, 1.14)
	return _origin() + Vector2(q.x, q.y) * sc


func _btn_rect(btn: Vector3) -> Rect2:
	var c := _project(btn)
	var sz := BTN_HALF * 2.2 * 1.9
	return Rect2(c - sz * 0.5, sz)


func accepts_vinyl(pointer: Vector2) -> bool:
	return panel_open > 0.35 and not _drag_id.is_empty() and pointer.distance_to(_project(Vector3(PLATTER_POS.x, PLATTER_POS.y, 15.0))) <= 122.0


func handle_click(pointer: Vector2) -> String:
	if panel_open < 0.35:
		return ""
	if _btn_rect(PLAY_BTN).grow(6.0).has_point(pointer):
		toggle_play()
		return "play"
	if _btn_rect(EJECT_BTN).grow(6.0).has_point(pointer) and not loaded_id.is_empty():
		return "eject"
	return ""


func _stack(
	canvas: CanvasItem,
	tex: Texture2D,
	count: int,
	size: Vector2,
	depth: float,
	tint: Color,
	xy_offset: Vector2 = Vector2.ZERO,
	screen_offset: Vector2 = Vector2.ZERO,
	roll: float = 0.0,
	z_base: float = 0.0
) -> void:
	var half := size * 0.5
	for i in count:
		var thickness := z_base + depth * float(i) / float(maxi(1, count - 1))
		var pts := PackedVector2Array()
		for corner: Vector2 in [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)]:
			var cr: Vector2 = corner.rotated(roll) + xy_offset
			pts.append(_project(Vector3(cr.x, cr.y, thickness)) + screen_offset)
		if absf((pts[1] - pts[0]).cross(pts[3] - pts[0])) <= 0.05:
			continue
		var u0 := (float(i) + 0.005) / float(count)
		var u1 := (float(i + 1) - 0.005) / float(count)
		var uvs := PackedVector2Array([Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0)])
		canvas.draw_polygon(pts, PackedColorArray([tint]), uvs, tex)


func _draw_smoked_box_lid(canvas: CanvasItem, alpha: float) -> void:
	var hw := BOX.x * 0.5 - 1.5
	var hh := BOX.y * 0.5 - 1.5
	var h_lid := 13.5
	var ang := 1.08 * clampf(lid_open, 0.0, 1.10)

	var xf := func(x: float, y: float, z: float) -> Vector2:
		var p := Vector3(x, y, z + HINGE.z)
		p = HINGE + (p - HINGE).rotated(Vector3.RIGHT, ang)
		return _project(p)

	var b0: Vector2 = xf.call(-hw, -hh, 0.0)
	var b1: Vector2 = xf.call(hw, -hh, 0.0)
	var b2: Vector2 = xf.call(hw, hh, 0.0)
	var b3: Vector2 = xf.call(-hw, hh, 0.0)
	var t0: Vector2 = xf.call(-hw, -hh, h_lid)
	var t1: Vector2 = xf.call(hw, -hh, h_lid)
	var t2: Vector2 = xf.call(hw, hh, h_lid)
	var t3: Vector2 = xf.call(-hw, hh, h_lid)

	# Slightly more translucent when closed so the spinning vinyl & glowing label stay luscious beneath!
	var close_fade := lerpf(0.76, 1.0, clampf(lid_open, 0.0, 1.0))
	var fill_back := Color(0.06, 0.06, 0.07, 0.50 * alpha * close_fade)
	var fill_side := Color(0.08, 0.08, 0.09, 0.58 * alpha * close_fade)
	var fill_top := Color(0.10, 0.10, 0.11, 0.36 * alpha * close_fade)
	var edge_col := Color(0.28, 0.27, 0.25, 0.88 * alpha)
	var hi_col := Color(0.78, 0.80, 0.82, 0.44 * alpha)

	canvas.draw_colored_polygon(PackedVector2Array([b0, b1, t1, t0]), fill_back)
	canvas.draw_colored_polygon(PackedVector2Array([b0, b3, t3, t0]), fill_side)
	canvas.draw_colored_polygon(PackedVector2Array([b1, b2, t2, t1]), fill_side)
	canvas.draw_colored_polygon(PackedVector2Array([t0, t1, t2, t3]), fill_top)
	canvas.draw_colored_polygon(PackedVector2Array([b3, b2, t2, t3]), fill_side)

	var s_a := t0.lerp(t1, 0.22)
	var s_b := t0.lerp(t1, 0.40)
	var s_c := t3.lerp(t2, 0.64)
	var s_d := t3.lerp(t2, 0.44)
	canvas.draw_colored_polygon(PackedVector2Array([s_a, s_b, s_c, s_d]), Color(0.86, 0.88, 0.90, 0.12 * alpha))

	for edge: Array in [[b0, b1], [b1, b2], [b2, b3], [b3, b0], [b0, t0], [b1, t1], [b2, t2], [b3, t3]]:
		canvas.draw_line(edge[0], edge[1], edge_col, 1.5)
	for edge: Array in [[t0, t1], [t1, t2], [t2, t3], [t3, t0]]:
		canvas.draw_line(edge[0], edge[1], hi_col, 1.4)


func _draw_external_button(canvas: CanvasItem, anchor: Vector3, press: float, active: bool, is_play: bool, alpha: float) -> void:
	"""Tactile beveled brass/silver push-button mounted strictly OUTSIDE on the front apron!"""
	var c := _project(anchor)
	var hovered := _btn_rect(anchor).grow(6.0).has_point(_pointer)
	var depth := maxf(1.5, 4.5 - press * 2.8)
	var w := 42.0
	var h := 20.0
	var base_r := Rect2(c.x - w * 0.5, c.y - h * 0.5, w, h)
	var cap_r := Rect2(c.x - w * 0.5, c.y - h * 0.5 - depth, w, h)

	# Dark machined bezel recess
	canvas.draw_rect(base_r.grow(2.5), Color(0.08, 0.08, 0.10, 0.90 * alpha))
	# Side bevel wall (gives real physical button height!)
	var side_c := Color(0.30, 0.26, 0.20, alpha) if active else Color(0.24, 0.26, 0.30, alpha)
	canvas.draw_rect(Rect2(base_r.position.x, cap_r.end.y, w, base_r.end.y - cap_r.end.y), side_c)
	# Brushed cap face (warm brass when playing, brushed silver otherwise)
	var cap_c := (Color(0.82, 0.66, 0.36, alpha) if active else Color(0.68, 0.72, 0.76, alpha))
	if hovered:
		cap_c = cap_c.lightened(0.12)
	canvas.draw_rect(cap_r, cap_c)
	canvas.draw_line(cap_r.position, Vector2(cap_r.end.x, cap_r.position.y), Color(1.0, 0.98, 0.92, 0.65 * alpha), 1.5)
	if hovered:
		canvas.draw_rect(cap_r.grow(1.5), Color(0.96, 0.84, 0.44, 0.85 * alpha), false, 1.5)

	# Crisp engraved symbol
	var ink := Color(0.12, 0.12, 0.14, alpha)
	var cc := cap_r.get_center()
	if is_play:
		if playing:
			canvas.draw_rect(Rect2(cc + Vector2(-5, -4), Vector2(3.5, 8)), ink)
			canvas.draw_rect(Rect2(cc + Vector2(1.5, -4), Vector2(3.5, 8)), ink)
		else:
			canvas.draw_colored_polygon(PackedVector2Array([cc + Vector2(-4, -5), cc + Vector2(-4, 5), cc + Vector2(6, 0)]), ink)
		# Tiny pulsing warm amber LED right next to Play button!
		var led_p := Vector2(cap_r.position.x - 10.0, cc.y)
		var pulse := 0.72 + 0.28 * sin(_led_phase * 5.0) if playing else 0.25
		canvas.draw_circle(led_p, 4.8 if playing else 3.2, Color(0.98, 0.66, 0.24, (0.35 if playing else 0.0) * pulse * alpha))
		canvas.draw_circle(led_p, 2.6, Color(0.98, 0.72, 0.28, (0.4 + 0.6 * pulse) * alpha) if playing else Color(0.28, 0.22, 0.18, alpha))
	else:
		canvas.draw_line(cc + Vector2(-5, 3), cc + Vector2(5, 3), ink, 2.0)
		canvas.draw_line(cc + Vector2(-5, -1), cc + Vector2(0, -5), ink, 2.0)
		canvas.draw_line(cc + Vector2(0, -5), cc + Vector2(5, -1), ink, 2.0)


func draw_showcase(canvas: CanvasItem, alpha: float) -> void:
	if panel_open < 0.023:
		return
	var a := alpha * clampf(panel_open, 0.0, 1.0)
	var tint := Color(1.0, 1.0, 1.0, a)
	canvas.draw_set_transform(Vector2.ZERO)

	# Grounded contact shadow
	canvas.draw_circle(_origin() + Vector2(10.0, 38.0), 94.0, Color(0.01, 0.02, 0.03, a * 0.34))

	# Lid BEHIND plinth when flipped open (only during insert/eject!)
	if lid_open > 0.25:
		_draw_smoked_box_lid(canvas, a)

	# 1. Deep walnut hi-fi cabinet (16 slices, depth=14.5)
	_stack(canvas, BODY, 16, BOX, 14.5, tint)

	# 2. Loaded / hovering / dropping 12" vinyl record
	var visible_id := loaded_id
	var screen_off := Vector2.ZERO
	var drop_z := 14.8
	if insertion_left > 0.0:
		var t := smoothstep(0.0, 0.29, insertion_left - 0.14)
		screen_off = (_drop_from - _project(Vector3(PLATTER_POS.x, PLATTER_POS.y, 15.0))) * t
		screen_off.y += sin(t * PI) * -20.0
		drop_z = 14.8 + t * 7.0
	elif accepts_vinyl(_pointer):
		visible_id = _drag_id
		screen_off = (_pointer - _project(Vector3(PLATTER_POS.x, PLATTER_POS.y, 15.0))) * 0.18
		drop_z = 17.8

	if not visible_id.is_empty():
		var disc_tex: Texture2D = DISC_TEXTURES.get(visible_id, CREAM_DISC)
		_stack(canvas, disc_tex, 5, DISC_SIZE, 1.8, tint, PLATTER_POS, screen_off, _spin, drop_z)

	# Subtle warm seating ring flash when vinyl lands on the platter!
	if _settle_flash > 0.01:
		var sp := _project(Vector3(PLATTER_POS.x, PLATTER_POS.y, 15.5))
		canvas.draw_arc(sp, 68.0 + (1.0 - _settle_flash) * 18.0, 0.0, TAU, 28, Color(0.98, 0.86, 0.52, _settle_flash * 0.72 * a), 2.2)

	# 3. Sculpted articulated tonearm
	var arm_ang := lerpf(0.06, 0.62, _arm_t)
	var arm_dir := Vector3(-sin(arm_ang), cos(arm_ang), 0.015)
	var p_base := _project(ARM_PIVOT)
	var p_tail := _project(ARM_PIVOT - arm_dir * 8.5)
	var p_mid := _project(ARM_PIVOT + arm_dir * 26.0)
	var p_tip := _project(ARM_PIVOT + (arm_dir + Vector3(-0.18, 0.04, 0.0)) * 34.0)
	canvas.draw_line(p_tail, p_base, Color(0.16, 0.18, 0.22, a), 8.5)
	canvas.draw_line(p_tail, p_base, Color(0.54, 0.58, 0.64, a), 3.0)
	canvas.draw_circle(p_base, 9.0, Color(0.10, 0.11, 0.14, a))
	canvas.draw_circle(p_base + Vector2(-1.5, -1.5), 4.0, Color(0.32, 0.35, 0.40, a))
	canvas.draw_line(p_base, p_mid, Color(0.10, 0.11, 0.14, a), 5.0)
	canvas.draw_line(p_base, p_mid, Color(0.52, 0.56, 0.62, a), 1.8)
	canvas.draw_line(p_mid, p_tip, Color(0.12, 0.14, 0.18, a), 7.0)
	canvas.draw_circle(p_tip, 2.2, Color(0.84, 0.34, 0.28, a))

	# Lid IN FRONT (closed!) while simply playing or paused — spinning vinyl stays visible underneath!
	if lid_open <= 0.25:
		_draw_smoked_box_lid(canvas, a)

	# 4. External tactile front-apron Play/Pause & Eject buttons (ALWAYS outside & clickable!)
	_draw_external_button(canvas, PLAY_BTN, _play_press, playing, true, a)
	if not loaded_id.is_empty():
		_draw_external_button(canvas, EJECT_BTN, _eject_press, false, false, a)

	if accepts_vinyl(_pointer):
		canvas.draw_string(GameFonts.ui(), _origin() + Vector2(-48, 134), "松手放入黑胶唱片", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.94, 0.84, 0.56, a))


func _draw_slot_indicator() -> void:
	if _slot_vis_t <= 0.005 or loaded_id.is_empty():
		return
	var a := clampf(_slot_vis_t, 0.0, 1.0)
	var sc := lerpf(0.62, 1.0, a)
	var pop_y := (1.0 - _slot_vis_t) * 24.0
	var c := _slot_cur_anchor + Vector2(0.0, pop_y)
	var tex: Texture2D = ItemCatalog.hd_tex(loaded_id)
	if tex == null:
		return
	var slices: int = ItemCatalog.hd_slices(loaded_id, 3)
	_slot_indicator.draw_circle(c + Vector2(0.0, 3.0), 18.0 * sc, Color(0.02, 0.03, 0.04, 0.30 * a))
	UiStackDraw.draw_icon(_slot_indicator, tex, slices, c, 1.25 * sc, _spin, 0.85 * sc, Color(1.0, 1.0, 1.0, a))
