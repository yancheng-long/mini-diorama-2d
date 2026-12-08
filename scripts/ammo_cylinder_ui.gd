class_name AmmoCylinderUI
extends Control

# FIELD GEAR Diegetic 6-Layer Pixel-Stacked Revolver Cylinder Ammo HUD (Top-Left):
# - Replaces plain "左轮 6 / 6" text completely!
# - Physically rotates 60 degrees with mechanical spring detent on every shot / loaded round
# - Shows 6 individual chambers (gleaming brass cartridge + silver primer vs hollow dark bore)
# - Displays crisp circular progress ring (圆环样式) around the cylinder & above player during 1-by-1 loading!

var shown: bool = false
var ammo_cur: int = 6
var ammo_max: int = 6
var hotbar_reserve: int = 0
var reloading: bool = false
var reload_prog: float = 0.0
var player_screen_pos: Vector2 = Vector2.ZERO

var _vis_t: float = 0.0
var _rot_goal: float = 0.0
var _rot_cur: float = 0.0
var _rot_vel: float = 0.0
var _kick: float = 0.0
var _vkick: float = 0.0
var _last_ammo: int = 6
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func set_state(is_shown: bool, cur: int, max_c: int, reserve: int, is_reloading: bool, prog: float, p_screen: Vector2) -> void:
	shown = is_shown
	if cur != _last_ammo:
		var delta_a := cur - _last_ammo
		_rot_goal += (PI / 3.0) * (-1.0 if delta_a < 0 else 1.0)
		_vkick += 6.0 if delta_a > 0 else -5.0
		_last_ammo = cur
	ammo_cur = clampi(cur, 0, max_c)
	ammo_max = maxi(1, max_c)
	hotbar_reserve = reserve
	reloading = is_reloading
	reload_prog = clampf(prog, 0.0, 1.0)
	player_screen_pos = p_screen


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_vis_t = lerpf(_vis_t, 1.0 if shown else 0.0, minf(1.0, dt * 12.0))

	# Mechanical spring detent rotation for the 6-shot cylinder
	var rf := (_rot_goal - _rot_cur) * 260.0 - _rot_vel * 18.0
	_rot_vel += rf * dt
	_rot_cur += _rot_vel * dt

	var kf := -_kick * 240.0 - _vkick * 16.0
	_vkick += kf * dt
	_kick += _vkick * dt

	if _vis_t > 0.01 or reloading:
		queue_redraw()


func _draw() -> void:
	if _vis_t <= 0.01:
		return
	var alpha := clampf(_vis_t, 0.0, 1.0)
	var tex: Texture2D = WorldData.TEX_UI_REVOLVER_CYLINDER
	var sc := (1.58 + _kick * 0.03) * (0.85 + 0.15 * alpha)
	var center := Vector2(54.0, 56.0 - (1.0 - alpha) * 28.0)

	# 1. Soft drop shadow beneath the 6-layer steel cylinder
	_draw_cylinder_stack(tex, center + Vector2(2.0, 5.0), sc, _rot_cur, Color(0.01, 0.02, 0.03, 0.42 * alpha))

	# 2. 6-Layer 2.5D Pixel-Stacked Fluted Steel Cylinder Body
	_draw_cylinder_stack(tex, center, sc, _rot_cur, Color(1.0, 1.0, 1.0, alpha))

	# 3. Draw 6 physical chambers on the top slice face (brass bullet rims vs empty dark bores!)
	var step_y := 0.85 * sc
	var top_c := center + Vector2(0.0, -5.0 * step_y)
	var ch_orbit := 10.6 * sc
	var ch_r := 3.9 * sc
	for i in 6:
		var ang := _rot_cur - PI * 0.5 + float(i) * (TAU / 6.0)
		var cp := top_c + Vector2(cos(ang), sin(ang)) * ch_orbit
		# Dark machined chamber bore
		draw_circle(cp, ch_r, Color(0.08, 0.10, 0.12, alpha))
		if i < ammo_cur:
			# Gleaming brass cartridge base + silver primer dot!
			draw_circle(cp, ch_r * 0.84, Color(0.84, 0.68, 0.28, alpha))
			draw_circle(cp, ch_r * 0.42, Color(0.82, 0.86, 0.90, alpha))
		else:
			# Empty hollow chamber ring
			draw_arc(cp, ch_r * 0.72, 0.0, TAU, 12, Color(0.24, 0.28, 0.34, alpha), 1.2)

	# 4. Crisp Circular Progress Ring (圆环样式) around the cylinder during 1-by-1 reload!
	if reloading:
		var ring_r := 21.5 * sc
		draw_arc(top_c, ring_r, 0.0, TAU, 32, Color(0.10, 0.12, 0.16, 0.75 * alpha), 4.0)
		if reload_prog > 0.01:
			draw_arc(top_c, ring_r, -PI * 0.5, -PI * 0.5 + TAU * reload_prog, 32, Color(0.95, 0.78, 0.32, alpha), 3.6)

		# Also draw a clean miniature circular reload ring right above the player in-world!
		if player_screen_pos != Vector2.ZERO:
			var pr_c := player_screen_pos + Vector2(0.0, -18.0)
			draw_arc(pr_c, 13.0, 0.0, TAU, 24, Color(0.08, 0.10, 0.14, 0.75), 3.2)
			if reload_prog > 0.01:
				draw_arc(pr_c, 13.0, -PI * 0.5, -PI * 0.5 + TAU * reload_prog, 24, Color(0.96, 0.80, 0.34, 0.95), 2.8)

	# 5. Subtle engraved brass counter below cylinder (e.g. "6/6" + hotbar reserve count)
	var num_txt := "%d / %d" % [ammo_cur, ammo_max]
	var nsz := _font.get_string_size(num_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
	var num_col := Color(0.90, 0.24, 0.22, alpha) if ammo_cur == 0 else Color(0.92, 0.86, 0.72, alpha)
	draw_string(_font, Vector2(center.x - nsz.x * 0.5, center.y + 39.0), num_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, num_col)

	var res_txt := "快拔 ×%d" % hotbar_reserve if hotbar_reserve > 0 else "无快拔弹"
	var rsz := _font.get_string_size(res_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 10)
	var res_col := Color(0.84, 0.74, 0.44, 0.90 * alpha) if hotbar_reserve > 0 else Color(0.56, 0.60, 0.66, 0.76 * alpha)
	draw_string(_font, Vector2(center.x - rsz.x * 0.5, center.y + 52.0), res_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, res_col)


func _draw_cylinder_stack(tex: Texture2D, center: Vector2, sc: float, rot: float, mod: Color) -> void:
	var sw := float(tex.get_width()) / 6.0
	var sh := float(tex.get_height())
	var dst := Rect2(-sw * 0.5, -sh * 0.5, sw, sh)
	var step_y := 0.85 * sc
	for s_i in 6:
		var src := Rect2(float(s_i) * sw, 0.0, sw, sh)
		var lp := center + Vector2(0.0, -float(s_i) * step_y)
		draw_set_transform(lp, rot, Vector2(sc, sc))
		draw_texture_rect_region(tex, dst, src, mod)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
