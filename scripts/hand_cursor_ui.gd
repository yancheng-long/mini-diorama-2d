class_name HandCursorUI
extends Control

# First-Person Right-Hand 2.5D Voxel Sprite-Stacked Cursor (NO arm, ZERO per-slice outline!):
# - Active whenever BackpackUI / Container Search / Loading Showcase is open
# - Pose 0 (Open): relaxed right hand moving freely
# - Pose 1 (Light Grip): cupped ready-grip with subtle magnetic finger snap onto hovered items!
# - Pose 2 (Tight Grip): clenched grip visibly holding dragged items, tearing ammo box, loading bullets/batteries
# - Zero-lag position tracking + silky magnetic snap, spring wrist tilt & Q-elastic grab/release bounce!

var active: bool = false
var pose_state: int = 0          # 0 = open, 1 = hover light-grip, 2 = tight clenched grip
var _last_pose: int = 0
var _pos: Vector2 = Vector2.ZERO
var _prev_pos: Vector2 = Vector2.ZERO
var _snap_target: Vector2 = Vector2.ZERO
var _has_snap: bool = false
var _snap_off: Vector2 = Vector2.ZERO
var _vel: Vector2 = Vector2.ZERO
var _tilt: float = 0.0
var _lift_z: float = 8.0
var _sx: float = 1.0
var _sy: float = 1.0
var _vsx: float = 0.0
var _vsy: float = 0.0
var _vis_t: float = 0.0
var _cursor_hidden: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 200


func _exit_tree() -> void:
	if _cursor_hidden:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		_cursor_hidden = false


func set_hand_state(is_active: bool, target_pose: int, mouse_pos: Vector2, snap_pos: Vector2 = Vector2.ZERO, has_snap: bool = false) -> void:
	active = is_active
	if active and not _cursor_hidden:
		if DisplayServer.get_name() != "headless":
			Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
		_cursor_hidden = true
		_pos = mouse_pos
		_prev_pos = mouse_pos
	elif not active and _cursor_hidden:
		if DisplayServer.get_name() != "headless":
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		_cursor_hidden = false

	if target_pose != _last_pose:
		if target_pose == 2:
			# Crisp tactile clench kick on grab!
			_vsx -= 4.4
			_vsy += 4.0
		elif _last_pose == 2:
			# Silky spring pop open on release!
			_vsx += 3.8
			_vsy -= 3.2
		elif target_pose == 1:
			# Subtle magnetic fingertip latch settle on hover!
			_vsx -= 2.0
			_vsy += 1.8
		_last_pose = target_pose
	pose_state = clampi(target_pose, 0, 2)
	_has_snap = has_snap and pose_state == 1
	_snap_target = snap_pos
	if mouse_pos != Vector2.ZERO:
		_pos = mouse_pos


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_vis_t = lerpf(_vis_t, 1.0 if active else 0.0, minf(1.0, dt * 18.0))
	if _vis_t <= 0.01 and not active:
		return

	# Instant zero-lag position + smooth velocity for expressive wrist tilt!
	var inst_vel := (_pos - _prev_pos) / maxf(0.004, dt)
	_prev_pos = _pos
	_vel = _vel.lerp(inst_vel, minf(1.0, dt * 18.0))

	# Subtle magnetic fingertip pull toward hovered item center (指头吸附感!)
	var target_snap_off := Vector2.ZERO
	if _has_snap:
		var to_item := _snap_target - _pos
		if to_item.length() < 46.0:
			target_snap_off = to_item * 0.28
	_snap_off = _snap_off.lerp(target_snap_off, minf(1.0, dt * 20.0))

	var base_tilt := -0.14 if pose_state == 0 else (-0.08 if pose_state == 1 else -0.04)
	var snap_tilt := clampf(_snap_off.x * 0.012, -0.16, 0.16)
	var vel_tilt := clampf(_vel.x * 0.00038, -0.26, 0.26)
	_tilt = lerpf(_tilt, base_tilt + snap_tilt + vel_tilt, minf(1.0, dt * 18.0))

	var lift_goal := 9.0 if pose_state == 0 else (2.5 if pose_state == 1 else 10.5)
	_lift_z = lerpf(_lift_z, lift_goal, minf(1.0, dt * 18.0))

	# 2nd-order Q-elastic hand squeeze spring
	var fx := (1.0 - _sx) * 290.0 - _vsx * 16.0
	var fy := (1.0 - _sy) * 290.0 - _vsy * 16.0
	_vsx += fx * dt
	_vsy += fy * dt
	_sx = clampf(_sx + _vsx * dt, 0.78, 1.24)
	_sy = clampf(_sy + _vsy * dt, 0.78, 1.24)

	queue_redraw()


func _draw() -> void:
	if _vis_t <= 0.01:
		return
	var tex: Texture2D = WorldData.TEX_UI_HAND_FP
	var slices := 8
	var rows := 3
	var sw := float(tex.get_width()) / float(slices)
	var sh := float(tex.get_height()) / float(rows)
	var dst := Rect2(-sw * 0.5, -sh * 0.5, sw, sh)

	var sc_base := 2.15 * (0.85 + 0.15 * _vis_t)
	var sc := Vector2(sc_base * _sx, sc_base * _sy)
	# Tight solid voxel step (0.82 * sc) -> smooth sculpted 3D hand with ZERO pancake/zebra gaps!
	var step_y := 0.82 * sc_base
	# Grip anchor: fingertips latch right onto hovered item; clenched fist holds directly over dragged item!
	var grip_off := Vector2(6.0, 11.0) if pose_state == 0 else (Vector2(3.0, 5.0) if pose_state == 1 else Vector2(2.0, 2.0))
	var draw_base := _pos + _snap_off + grip_off

	# 1. Soft 2.5D cast shadow beneath the floating right hand
	var sh_pos := draw_base + Vector2(5.0 + _lift_z * 0.40, 7.0 + _lift_z * 0.55)
	for s_i in [0, 3, 6]:
		var src_s := Rect2(float(s_i) * sw, float(pose_state) * sh, sw, sh)
		draw_set_transform(sh_pos + Vector2(0.0, -float(s_i) * step_y * 0.35), _tilt, sc)
		draw_texture_rect_region(tex, dst, src_s, Color(0.01, 0.02, 0.03, 0.18 * _vis_t))

	# 2. Full 8-layer solid 2.5D Voxel First-Person Right Hand!
	var lift_vec := Vector2(0.0, -_lift_z * 0.40)
	for s_i in slices:
		var src := Rect2(float(s_i) * sw, float(pose_state) * sh, sw, sh)
		var lp := draw_base + lift_vec + Vector2(0.0, -float(s_i) * step_y)
		draw_set_transform(lp, _tilt, sc)
		draw_texture_rect_region(tex, dst, src, Color(1.0, 1.0, 1.0, _vis_t))

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
