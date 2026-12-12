class_name LockpickUI
extends Control

# 3x Sprite-Stacking Pseudo-3D Keyhole & 80s Rim-Lock Picking UI:
# - Docks cleanly on the right side of the open BackpackUI with mouse-following 2.5D parallax tilt!
# - Phase 1: Displays 3x Circular Brass Keyhole (Ref 1). Dragging "lockpick" onto it snaps & fixes the pick in place.
# - Phase 2: Keyhole slides down; 3x 80s Rim-Lock + 2 Retractable Cylindrical Deadbolts (Ref 2 & 3) spring in above!
#   * Mouse Wheel Up/Down -> push lockpick inward / pull outward (depth 0..1)
#   * Mouse Move -> rotate lockpick (-1.55..+1.55 rad)
#   * Approaching the random target (depth, angle) smoothly retracts both cylindrical bolts inward with metallic clicks!
#   * Reaching target range triggers crisp unlock SFX + spark feedback, unlocks the door, and auto-closes UI!

signal closed
signal lock_click_sfx(closeness: float)
signal door_unlocked(door_ref: Dictionary)
signal lockpick_returned

var is_open: bool = false

var _door_ref: Dictionary = {}
var _open_t: float = 0.0
var _open_vel: float = 0.0
var _shift_t: float = 0.0
var _shift_vel: float = 0.0
var _pick_inserted: bool = false
var _unlocked: bool = false
var _auto_close_t: float = 0.0
var _unlock_flash: float = 0.0

var _target_depth: float = 0.5
var _target_angle: float = 0.0
var _pick_depth: float = 0.12
var _pick_depth_cur: float = 0.12
var _pick_angle: float = 0.0
var _pick_angle_cur: float = 0.0
var _bolt_retract: float = 0.0
var _last_click_band: int = 0
var _click_cd: float = 0.0

var _mouse_pos: Vector2 = Vector2.ZERO
var _tilt: Vector2 = Vector2.ZERO
var _keyhole_center: Vector2 = Vector2.ZERO
var _lock_center: Vector2 = Vector2.ZERO
var _sparks: Array[Dictionary] = []
var _anim_t: float = 0.0
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func open_for_door(door_ref: Dictionary) -> void:
	_door_ref = door_ref
	is_open = true
	visible = true
	# Keep MOUSE_FILTER_IGNORE so sibling BackpackUI underneath receives 100% of clicks & drags!
	# LockpickUI handles mouse motion & scroll wheel cleanly via _input().
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_open_t = 0.0
	_open_vel = 3.6
	_shift_t = 0.0
	_shift_vel = 0.0
	_pick_inserted = false
	_unlocked = false
	_auto_close_t = 0.0
	_unlock_flash = 0.0
	_pick_depth = 0.12
	_pick_depth_cur = 0.12
	_pick_angle = 0.0
	_pick_angle_cur = 0.0
	_bolt_retract = 0.0
	_last_click_band = 0
	_click_cd = 0.0
	_sparks.clear()
	# Randomize target depth & angle cleanly for this lock attempt
	_target_depth = randf_range(0.22, 0.86)
	_target_angle = randf_range(-1.12, 1.12)
	queue_redraw()


func close_ui() -> void:
	if not is_open:
		return
	var had_pick := _pick_inserted
	_pick_inserted = false
	is_open = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if had_pick:
		lockpick_returned.emit()
	closed.emit()
	queue_redraw()


func is_pick_inserted() -> bool:
	return is_open and _pick_inserted


func try_insert_lockpick(item_id: String, screen_pos: Vector2) -> bool:
	if not is_open or _pick_inserted or _unlocked or item_id != "lockpick":
		return false
	_update_layout()
	if screen_pos.distance_to(_keyhole_center) <= 112.0:
		_pick_inserted = true
		_shift_vel = 4.2
		_pick_depth = 0.16
		_pick_depth_cur = 0.16
		_pick_angle = clampf(((screen_pos.x - _keyhole_center.x) / 145.0) * 1.45, -1.55, 1.55)
		_pick_angle_cur = _pick_angle
		_last_click_band = 0
		lock_click_sfx.emit(0.35)
		_spawn_sparks(_keyhole_center, 8, Color("ffe28a"))
		queue_redraw()
		return true
	return false


func _update_layout() -> void:
	var vp := get_viewport_rect().size
	var cx := vp.x * 0.77
	var cy := vp.y * 0.48
	var shift := clampf(_shift_t, 0.0, 1.15)
	_keyhole_center = Vector2(cx, cy + 92.0 * shift)
	_lock_center = Vector2(cx, cy - 88.0)


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventMouseMotion:
		_mouse_pos = event.position
		if _pick_inserted and not _unlocked:
			_update_layout()
			_pick_angle = clampf(((_mouse_pos.x - _keyhole_center.x) / 150.0) * 1.50, -1.55, 1.55)
	elif event is InputEventMouseButton and _pick_inserted and not _unlocked:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_pick_depth = clampf(_pick_depth + 0.075, 0.0, 1.0)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_pick_depth = clampf(_pick_depth - 0.075, 0.0, 1.0)
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not is_open and _open_t <= 0.005:
		if visible:
			visible = false
		return

	_anim_t += delta
	_click_cd = maxf(0.0, _click_cd - delta)
	_unlock_flash = maxf(0.0, _unlock_flash - delta * 2.2)

	var goal := 1.0 if is_open else 0.0
	_open_vel = UiSpring.step_velocity(_open_t, _open_vel, goal, 190.0, 18.0, delta)
	_open_t = clampf(_open_t + _open_vel * delta, 0.0, 1.25)

	var sh_goal := 1.0 if _pick_inserted else 0.0
	_shift_vel = UiSpring.step_velocity(_shift_t, _shift_vel, sh_goal, 165.0, 16.5, delta)
	_shift_t = clampf(_shift_t + _shift_vel * delta, 0.0, 1.18)

	_update_layout()
	# Smooth mouse-follow 2.5D parallax tilt (identical to BackpackUI & SearchableContainer!)
	var ref_c := (_keyhole_center + _lock_center) * 0.5 if _pick_inserted else _keyhole_center
	var raw_tilt := Vector2(
		clampf((_mouse_pos.x - ref_c.x) / 230.0, -1.0, 1.0),
		clampf((_mouse_pos.y - ref_c.y) / 190.0, -1.0, 1.0)
	)
	_tilt = _tilt.lerp(raw_tilt, minf(1.0, delta * 9.5))

	if is_open and _pick_inserted:
		_pick_depth_cur = lerpf(_pick_depth_cur, _pick_depth, minf(1.0, delta * 15.0))
		_pick_angle_cur = lerpf(_pick_angle_cur, _pick_angle, minf(1.0, delta * 14.0))

		if not _unlocked:
			var d_err := absf(_pick_depth_cur - _target_depth) / 0.36
			var a_err := absf(_pick_angle_cur - _target_angle) / 0.85
			var prox := clampf(1.0 - sqrt(d_err * d_err + a_err * a_err), 0.0, 1.0)
			_bolt_retract = lerpf(_bolt_retract, prox * 0.86, minf(1.0, delta * 12.0))

			# Crisp metallic pin-tumbler click ticks as you probe closer to the sweet spot!
			var band := int(floor(prox * 4.0))
			if band > _last_click_band and _click_cd <= 0.0:
				_click_cd = 0.14
				lock_click_sfx.emit(prox)
			_last_click_band = band

			# Sweet-spot range reached -> UNLOCK!
			if absf(_pick_depth_cur - _target_depth) <= 0.095 and absf(_pick_angle_cur - _target_angle) <= 0.23:
				_unlocked = true
				_auto_close_t = 0.58
				_unlock_flash = 1.0
				_door_ref["locked"] = false
				_spawn_sparks(_lock_center, 18, Color("ffe894"))
				_spawn_sparks(_keyhole_center, 10, Color("a8f0c0"))
				door_unlocked.emit(_door_ref)
		else:
			_bolt_retract = lerpf(_bolt_retract, 1.0, minf(1.0, delta * 18.0))
			_auto_close_t -= delta
			if _auto_close_t <= 0.0:
				close_ui()

	for i in range(_sparks.size() - 1, -1, -1):
		var sk := _sparks[i]
		sk.life = float(sk.life) - delta
		if float(sk.life) <= 0.0:
			_sparks.remove_at(i)
		else:
			sk.pos = Vector2(sk.pos) + Vector2(sk.vel) * delta
			sk.vel = Vector2(sk.vel) * exp(-delta * 6.5)

	queue_redraw()


func _spawn_sparks(center: Vector2, count: int, col: Color) -> void:
	for i in count:
		var ang := (float(i) / float(maxi(1, count))) * TAU + randf_range(-0.25, 0.25)
		_sparks.append({
			"pos": center + Vector2(randf_range(-6.0, 6.0), randf_range(-6.0, 6.0)),
			"vel": Vector2(cos(ang), sin(ang)) * randf_range(45.0, 135.0),
			"life": 0.42, "max_life": 0.42, "size": randf_range(2.5, 4.5), "col": col,
		})


func _draw_stack_3d(tex: Texture2D, slices: int, center: Vector2, px_scale: float, rot: float, tilt_step: Vector2, alpha: float = 1.0, flash: float = 0.0) -> void:
	var sw := float(tex.get_width()) / float(slices)
	var sh := float(tex.get_height())
	var dst := Rect2(-sw * 0.5, -sh * 0.5, sw, sh)
	var half_s := float(slices - 1) * 0.5
	for i in slices:
		var src := Rect2(i * sw, 0.0, sw, sh)
		var off := tilt_step * (float(i) - half_s)
		var mod := Color(1.0 + flash * 0.45, 1.0 + flash * 0.35, 1.0 + flash * 0.15, alpha)
		draw_set_transform(center + off, rot, Vector2(px_scale, px_scale))
		draw_texture_rect_region(tex, dst, src, mod)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw() -> void:
	var prog := clampf(_open_t, 0.0, 1.0)
	if prog <= 0.01:
		return
	_update_layout()

	var sc_pop := lerpf(0.76, 1.0, prog)
	var tilt_vec := Vector2(-_tilt.x * 2.1, -_tilt.y * 1.9 - 1.35)

	# 1. Above-Keyhole 3x Pseudo-3D 80s Rim-Lock + 2 Retractable Cylindrical Deadbolts (springs in when pick is inserted!)
	var lock_vis := clampf(_shift_t, 0.0, 1.0)
	if lock_vis > 0.02:
		var l_sc := 3.10 * lerpf(0.72, 1.0, lock_vis) * sc_pop
		var tremor := Vector2.ZERO
		if _bolt_retract > 0.45 and not _unlocked:
			var t_amp := (_bolt_retract - 0.45) * 2.4
			tremor = Vector2(sin(_anim_t * 48.0), cos(_anim_t * 53.0)) * t_amp
		var lc := _lock_center + tremor

		# Soft drop shadow behind rim-lock
		draw_rect(Rect2(lc - Vector2(36.0 * l_sc, 22.0 * l_sc) + Vector2(6.0, 10.0), Vector2(72.0 * l_sc, 44.0 * l_sc)), Color(0.02, 0.03, 0.04, 0.34 * lock_vis * prog))

		# Main hammered copper-bronze 80s rim-lock housing FIRST so the cylindrical bolts emerge OUT of its black holes!
		_draw_stack_3d(WorldData.TEX_UI_LOCK_BODY_HD, 14, lc, l_sc, 0.0, tilt_vec * 0.90, lock_vis * prog, _unlock_flash * 0.6)

		# Two gleaming cylindrical deadbolts emerging cleanly from the two black face holes on the copper box
		# and retracting smoothly inward as _bolt_retract goes 0 -> 1!
		var bolt_tex: Texture2D = WorldData.TEX_UI_LOCK_BOLTS_HD
		var b_sw := float(bolt_tex.get_width()) / 12.0
		var b_sh := float(bolt_tex.get_height())
		var vis_frac := clampf(lerpf(1.0, 0.22, _bolt_retract), 0.18, 1.0)
		var b_vis_w := b_sw * vis_frac
		var b_dst := Rect2(-b_vis_w * 0.5, -b_sh * 0.5, b_vis_w, b_sh)
		var hole_right_x := lc.x - 19.5 * l_sc
		var bolt_center := Vector2(hole_right_x - (b_vis_w * 0.5) * l_sc, lc.y + 0.5 * l_sc) + tilt_vec * 5.8
		var half_bs := 11.0 * 0.5
		for bi in 12:
			var b_src := Rect2(float(bi) * b_sw, 0.0, b_vis_w, b_sh)
			var b_off := tilt_vec * 0.85 * (float(bi) - half_bs)
			var b_mod := Color(1.0 + _unlock_flash * 0.25, 1.0 + _unlock_flash * 0.20, 1.0 + _unlock_flash * 0.10, lock_vis * prog)
			draw_set_transform(bolt_center + b_off, 0.0, Vector2(l_sc, l_sc))
			draw_texture_rect_region(bolt_tex, b_dst, b_src, b_mod)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Crisp unlock status pill above the rim-lock
		if _unlocked:
			var utxt := "已开锁"
			var usz := _font.get_string_size(utxt, HORIZONTAL_ALIGNMENT_CENTER, -1, 14)
			var upos := Vector2(lc.x - usz.x * 0.5, lc.y - 28.0 * l_sc - 8.0)
			draw_string(_font, upos + Vector2(1.0, 1.0), utxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.02, 0.03, 0.04, 0.85))
			draw_string(_font, upos, utxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("a4f2b4"))

	# 2. 3x Pseudo-3D Circular Brass Keyhole (Ref 1 — starts centered, slides down when pick is inserted!)
	var kh_sc := 3.15 * sc_pop
	var kc := _keyhole_center
	draw_circle(kc + Vector2(5.0, 9.0), 25.0 * kh_sc, Color(0.02, 0.03, 0.05, 0.38 * prog))
	# Slight cylinder twist feedback as player approaches sweet spot!
	var cyl_rot := _pick_angle_cur * (0.08 + 0.14 * _bolt_retract) if _pick_inserted else 0.0
	_draw_stack_3d(WorldData.TEX_UI_LOCK_KEYHOLE_HD, 14, kc, kh_sc, cyl_rot, tilt_vec * 0.92, prog, _unlock_flash * 0.4)

	# 3. Inserted 3x Lockpick cleanly ON TOP of the brass keyhole (Mouse Wheel = push in/out depth, Mouse Move = rotate!)
	if _pick_inserted:
		var pick_sc := 3.60 * sc_pop
		var pick_slices := ItemCatalog.hd_slices("lockpick", 3)
		var protrude := lerpf(28.0, 8.0, _pick_depth_cur) * (pick_sc / 3.6)
		var pdir := Vector2.RIGHT.rotated(_pick_angle_cur)
		var pick_top_off := tilt_vec * (7.2 + (1.0 - _pick_depth_cur) * 2.0)
		var pick_center := kc + Vector2(0.0, 1.0 * kh_sc) - pdir * protrude + pick_top_off
		_draw_stack_3d(WorldData.TEX_UI_LOCKPICK_HD, pick_slices, pick_center, pick_sc, _pick_angle_cur, tilt_vec * 0.72, prog, _unlock_flash * 0.35)

	# 4. Minimal tactile control hint below keyhole (clean & unobtrusive)
	var hint := "滚轮：进出深度  ·  移动鼠标：旋转开锁" if _pick_inserted else "从背包拖动【开锁器】至锁孔"
	var hsz := _font.get_string_size(hint, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
	var hp := Vector2(kc.x - hsz.x * 0.5, kc.y + 30.0 * kh_sc + 14.0)
	draw_string(_font, hp + Vector2(1.0, 1.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.02, 0.03, 0.04, 0.85 * prog))
	draw_string(_font, hp, hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.90, 0.86, 0.76, 0.92 * prog))

	# 5. Metallic sparks
	for sk in _sparks:
		var sa := clampf(float(sk.life) / maxf(0.01, float(sk.max_life)), 0.0, 1.0)
		var c: Color = sk.col
		var s: float = sk.size
		draw_rect(Rect2(Vector2(sk.pos) - Vector2(s * 0.5, s * 0.5), Vector2(s, s)), Color(c.r, c.g, c.b, sa))
