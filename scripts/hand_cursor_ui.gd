class_name HandCursorUI
extends Control

# First-Person Right-Hand 2.5D Voxel Sprite-Stacked Cursor (NO arm, ZERO per-slice outline!):
# - Active whenever BackpackUI / Container Search / Loading Showcase is open
# - Pose 0 (Open): relaxed right hand moving freely
# - Pose 1 (Light Grip): cupped ready-grip with subtle magnetic finger snap onto hovered items!
# - Pose 2 (Tight Grip): clenched grip visibly holding dragged items, tearing ammo box, loading bullets/batteries
# - Zero-lag position tracking + silky magnetic snap, spring wrist tilt & Q-elastic grab/release bounce!

const TEX_MONEY_POUCH := preload("res://assets/sprites/ui_cursor_money_pouch.png")
const TEX_MAGNIFIER := preload("res://assets/sprites/ui_cursor_magnifier.png")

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
var _scoop_prog: float = 0.0     # Smooth 0.0 -> 1.0 morph into vertical scooping palm ("竖着的手掌")!
var _scoop_ready_flash: float = 0.0
var _was_scoop_ready: bool = false
var _cursor_hidden: bool = false
var _draw_outline: bool = true
var _shrink_on_hover: bool = false
var _hover_shrink_t: float = 0.0
var _cursor_mode: String = "default"  # "default" | "trade" (extensible!)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 200


func _exit_tree() -> void:
	if _cursor_hidden:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		_cursor_hidden = false


func set_hand_state(is_active: bool, target_pose: int, mouse_pos: Vector2, snap_pos: Vector2 = Vector2.ZERO, has_snap: bool = false, scoop_prog: float = 0.0, draw_outline: bool = true, shrink_on_hover: bool = false, cursor_mode: String = "default") -> void:
	active = is_active
	_draw_outline = draw_outline
	_shrink_on_hover = shrink_on_hover
	_cursor_mode = cursor_mode
	if active and not visible:
		visible = true
	var sp := clampf(scoop_prog, 0.0, 1.0)
	if sp >= 0.99 and not _was_scoop_ready:
		_was_scoop_ready = true
		_scoop_ready_flash = 1.0
		_vsx -= 4.2
		_vsy += 5.2
	elif sp < 0.95:
		_was_scoop_ready = false
	_scoop_prog = sp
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
		_vis_t = 0.0
		if visible:
			visible = false
			queue_redraw()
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
	var vel_tilt := clampf(_vel.x * 0.00042, -0.30, 0.30)
	var scoop_s := _scoop_prog * _scoop_prog * (3.0 - 2.0 * _scoop_prog)
	# Regular hand tilts slightly as it morphs; dedicated vertical cupped palm stays upright with responsive velocity sway!
	var target_tilt := lerpf(base_tilt + snap_tilt + vel_tilt, vel_tilt * 0.65, scoop_s)
	_tilt = lerpf(_tilt, target_tilt, minf(1.0, dt * 18.0))
	_scoop_ready_flash = maxf(0.0, _scoop_ready_flash - dt * 3.8)
	_hover_shrink_t = lerpf(_hover_shrink_t, 1.0 if _shrink_on_hover else 0.0, minf(1.0, dt * 18.0))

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

	# Half the previous size (0.54 base), shrinking further on world hover — NO transparency fade!
	var sc_base := 0.54 * (0.85 + 0.15 * _vis_t) * lerpf(1.0, 0.78, _hover_shrink_t)
	var hand_alpha := _vis_t
	var scoop_s := _scoop_prog * _scoop_prog * (3.0 - 2.0 * _scoop_prog)
	var scoop_a := clampf((scoop_s - 0.25) / 0.65, 0.0, 1.0)
	var normal_a := 1.0 - scoop_a

	# 0. Subtle 0.5s long-press charge ring while morphing into dedicated vertical cupped palm!
	if _scoop_prog > 0.06 and _scoop_prog < 0.99:
		var r_ring := 22.0
		draw_arc(_pos, r_ring, 0.0, TAU, 24, Color(0.10, 0.12, 0.16, 0.55 * _vis_t), 2.8)
		draw_arc(_pos, r_ring, -PI * 0.5, -PI * 0.5 + TAU * _scoop_prog, 24, Color(0.96, 0.82, 0.36, 0.92 * _vis_t), 2.8)
	elif _scoop_ready_flash > 0.02:
		draw_arc(_pos + Vector2(18.0, 0.0), 22.0 + (1.0 - _scoop_ready_flash) * 14.0, 0.0, TAU, 24, Color(0.98, 0.88, 0.44, 0.78 * _scoop_ready_flash), 2.4)

	var lift_vec := Vector2(0.0, -_lift_z * 0.40)

	# A. Regular 8-layer First-Person Right Hand (fades out cleanly as vertical palm takes over!)
	if normal_a > 0.01:
		var sc := Vector2(sc_base * _sx, sc_base * _sy)
		var step_vec := Vector2(-clampf(_vel.x * 0.0010, -1.2, 1.2), -0.82 * sc_base)
		var grip_off := Vector2(3.0, 5.5) if pose_state == 0 else (Vector2(1.5, 2.5) if pose_state == 1 else Vector2(1.0, 1.0))
		var draw_base := _pos + _snap_off + grip_off
		var rot_n := _tilt + scoop_s * 0.45
		var sh_pos := draw_base + Vector2(5.0 + _lift_z * 0.35, 7.0 + _lift_z * 0.45)
		var src_s := Rect2(3.0 * sw, float(pose_state) * sh, sw, sh)
		draw_set_transform(sh_pos, rot_n, sc * 0.95)
		draw_texture_rect_region(tex, dst, src_s, Color(0.02, 0.03, 0.05, 0.14 * _vis_t * normal_a))
		if _draw_outline:
			var o_col := Color(0.06, 0.05, 0.04, 0.90 * hand_alpha * normal_a)
			var o_offsets := [Vector2(-1.1, 0.0), Vector2(1.1, 0.0), Vector2(0.0, -1.1), Vector2(0.0, 1.1)]
			for s_i in slices:
				var src_o := Rect2(float(s_i) * sw, float(pose_state) * sh, sw, sh)
				var lp_o := draw_base + lift_vec + step_vec * float(s_i)
				for off in o_offsets:
					draw_set_transform(lp_o + off, rot_n, sc)
					draw_texture_rect_region(tex, dst, src_o, o_col)
		for s_i in slices:
			var src := Rect2(float(s_i) * sw, float(pose_state) * sh, sw, sh)
			var lp := draw_base + lift_vec + step_vec * float(s_i)
			draw_set_transform(lp, rot_n, sc)
			draw_texture_rect_region(tex, dst, src, Color(1.0, 1.0, 1.0, hand_alpha * normal_a))
		# Contextual TRUE 2.5D sprite-stacked cursor icons matching TEX_UI_HAND_FP voxel style!
		if _cursor_mode == "trade":
			var bag_base := draw_base + lift_vec + step_vec * 6.0 + Vector2(-1.0, -5.0)
			var bag_sc := Vector2(1.05, 1.05) * (0.85 + 0.15 * _vis_t)
			var bag_step := Vector2(-clampf(_vel.x * 0.0006, -0.7, 0.7), -1.05)
			UiStackDraw.draw_slices(self, TEX_MONEY_POUCH, 8, 1, 0, 0, 7, bag_base, bag_sc, rot_n * 0.45, bag_step, Color(1.0, 1.0, 1.0, hand_alpha * normal_a))
		elif _cursor_mode == "search":
			var mag_base := _pos + lift_vec + Vector2(2.0, 4.0)
			var mag_sc := Vector2(1.38, 1.38) * (0.85 + 0.15 * _vis_t)
			var mag_step := Vector2(-clampf(_vel.x * 0.0006, -0.7, 0.7), -0.95)
			# Soft drop shadow + 8-layer voxel brass magnifying glass!
			draw_set_transform(mag_base + Vector2(3.0, 5.0), rot_n * 0.4, mag_sc * 0.92)
			draw_texture_rect_region(TEX_MAGNIFIER, Rect2(-8.0, -8.0, 16.0, 16.0), Rect2(0.0, 0.0, 16.0, 16.0), Color(0.02, 0.03, 0.05, 0.24 * hand_alpha))
			UiStackDraw.draw_slices(self, TEX_MAGNIFIER, 8, 1, 0, 0, 7, mag_base, mag_sc, rot_n * 0.4, mag_step, Color(1.0, 1.0, 1.0, hand_alpha * normal_a))

	# B. Dedicated 8-layer Vertical Cupped-Palm Sprite Stack (TEX_UI_HAND_SCOOP, hollow cradle facing LEFT!)
	if scoop_a > 0.01:
		var stex: Texture2D = WorldData.TEX_UI_HAND_SCOOP
		var sslices := 8
		var ssw := float(stex.get_width()) / float(sslices)
		var ssh := float(stex.get_height())
		var sdst := Rect2(-ssw * 0.5, -ssh * 0.5, ssw, ssh)
		var s_sc_base := 1.12 * (0.86 + 0.14 * scoop_a)
		var s_sc := Vector2(s_sc_base * _sx, s_sc_base * _sy)
		var s_step := Vector2(-0.55 * s_sc_base - clampf(_vel.x * 0.0010, -1.2, 1.2), -0.45 * s_sc_base)
		# Anchor vertical cupped palm cleanly to the RIGHT so scooped items rest snugly on its LEFT side!
		var s_base := _pos + Vector2(12.0, 1.0)
		var s_sh := s_base + Vector2(5.0 + _lift_z * 0.30, 8.0 + _lift_z * 0.40)
		var hand_tint := Color(1.0, 1.0, 1.0, _vis_t * scoop_a).lerp(Color(1.0, 0.96, 0.82, _vis_t * scoop_a), _scoop_ready_flash * 0.45)
		var s_src_s := Rect2(3.0 * ssw, 0.0, ssw, ssh)
		draw_set_transform(s_sh, _tilt, s_sc * 0.95)
		draw_texture_rect_region(stex, sdst, s_src_s, Color(0.02, 0.03, 0.05, 0.14 * _vis_t * scoop_a))
		for s_i in sslices:
			var src := Rect2(float(s_i) * ssw, 0.0, ssw, ssh)
			var lp := s_base + lift_vec + s_step * float(s_i)
			draw_set_transform(lp, _tilt, s_sc)
			draw_texture_rect_region(stex, sdst, src, hand_tint)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
