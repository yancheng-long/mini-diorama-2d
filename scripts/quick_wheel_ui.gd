class_name QuickWheelUI
extends Control

# FIELD GEAR Silky Circular Ring Wheel (Tab / Middle Mouse):
# - Segmented dark-steel annular ring centered permanently on screen (vp * 0.5)
# - Dead center holds the locked Brass Sun/Moon Day-Night Pocket Clock (DayNightDialUI)
# - Top-left of the ring holds the docked Rugged Smartwatch (SmartwatchUI)
# - Hovering any direction smoothly expands that curved ring sector outward, enlarges AND rotates
#   the 3x HD pixel-stacked item inside it, and displays live item name + count!

signal action_triggered(action_id: String)

var is_open: bool = false
var selected_idx: int = -1
var _open_t: float = 0.0
var _open_vel: float = 0.0
var _sector_push: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _sector_vpush: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _sector_rot: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _nb_rect: Rect2 = Rect2()
var _nb_hovered: bool = false
var _nb_hover_t: float = 0.0
var _watch_hovered: bool = false
var _mouse_pos: Vector2 = Vector2.ZERO
var _font: Font

# 4 annular sectors centered at -PI/2 (Top), 0 (Right), PI/2 (Bottom), PI (Left)
var entries: Array[Dictionary] = [
	{"id": "drink_water", "name": "矿泉水",   "sub": "×0",   "tex": null, "slices": 15, "count": 0, "angle": -PI * 0.5},
	{"id": "reload_gun",  "name": "快速装填", "sub": "0 发", "tex": null, "slices": 12, "count": 0, "angle": 0.0},
	{"id": "open_bag",    "name": "打开背囊", "sub": "整理", "tex": null, "slices": 1,  "count": 0, "angle": PI * 0.5},
	{"id": "equip_gun",   "name": "左轮手枪", "sub": "6 发", "tex": null, "slices": 12, "count": 0, "angle": PI},
]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func configure_icons(water_tex: Texture2D, revolver_tex: Texture2D) -> void:
	entries[0].tex = water_tex
	entries[0].slices = 15
	entries[1].tex = revolver_tex
	entries[1].slices = 12
	entries[3].tex = revolver_tex
	entries[3].slices = 12


func get_center_pos() -> Vector2:
	return get_viewport_rect().size * 0.5


func get_notebook_dock_pos() -> Vector2:
	# Fixed directly ABOVE the circular Tab wheel!
	return get_center_pos() + Vector2(0.0, -234.0)


func get_watch_dock_pos() -> Vector2:
	# Fixed directly on the RIGHT side of the circular Tab wheel!
	return get_center_pos() + Vector2(236.0, 0.0)


func open_wheel(_center_screen: Vector2, water_count: int, ammo_cur: int, has_gun: bool) -> void:
	entries[0].count = water_count
	entries[0].sub = "×%d" % water_count
	entries[1].count = ammo_cur if has_gun else 0
	entries[1].sub = ("%d/6 发" % ammo_cur) if has_gun else "未持有"
	entries[3].count = 1 if has_gun else 0
	entries[3].sub = ("%d/6 发" % ammo_cur) if has_gun else "未持有"

	if is_open:
		return
	is_open = true
	visible = true
	_mouse_pos = get_viewport().get_mouse_position()
	selected_idx = -1
	_nb_hovered = false
	_watch_hovered = false
	_open_vel = 4.6
	queue_redraw()


func release_and_close() -> void:
	if not is_open:
		return
	var chosen := selected_idx
	var nb_hit := _nb_hovered
	var watch_hit := _watch_hovered
	is_open = false
	selected_idx = -1
	_nb_hovered = false
	_watch_hovered = false
	if nb_hit:
		action_triggered.emit("open_notebook")
	elif watch_hit:
		action_triggered.emit("open_watch")
	elif chosen >= 0 and chosen < entries.size():
		action_triggered.emit(String(entries[chosen].id))
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_open or _open_t < 0.35:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if _nb_rect.has_point(event.position):
			is_open = false
			selected_idx = -1
			_nb_hovered = false
			_watch_hovered = false
			action_triggered.emit("open_notebook")
			get_viewport().set_input_as_handled()
			queue_redraw()


func get_open_progress() -> float:
	return clampf(_open_t, 0.0, 1.0)


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	var goal := 1.0 if is_open else 0.0
	var f := (goal - _open_t) * 240.0 - _open_vel * 19.5
	_open_vel += f * dt
	_open_t += _open_vel * dt

	if not is_open and _open_t <= 0.01 and absf(_open_vel) < 0.05:
		_open_t = 0.0
		_open_vel = 0.0
		visible = false
		return

	var center := get_center_pos()
	var nb_c := get_notebook_dock_pos()
	_nb_rect = Rect2(nb_c.x - 44.0, nb_c.y - 44.0, 88.0, 96.0)
	var wc := get_watch_dock_pos()
	var watch_r := Rect2(wc.x - 40.0, wc.y - 48.0, 80.0, 96.0)

	if is_open:
		_mouse_pos = get_viewport().get_mouse_position()
		_nb_hovered = _nb_rect.has_point(_mouse_pos)
		_watch_hovered = (not _nb_hovered) and watch_r.has_point(_mouse_pos)
		if _nb_hovered or _watch_hovered:
			selected_idx = -1
		else:
			var diff := _mouse_pos - center
			if diff.length() > 46.0:
				var ang := diff.angle()
				var best := -1
				var best_d := 99.0
				for i in entries.size():
					var da := absf(angle_difference(ang, float(entries[i].angle)))
					if da < best_d:
						best_d = da
						best = i
				selected_idx = best
			else:
				selected_idx = -1
	else:
		_nb_hovered = false
		_watch_hovered = false

	_nb_hover_t = lerpf(_nb_hover_t, 1.0 if _nb_hovered else 0.0, minf(1.0, dt * 14.0))

	# Silky 2nd-order damped spring expansion + smooth item rotation on hovered sector!
	for i in entries.size():
		var tg := 1.0 if (is_open and i == selected_idx) else 0.0
		var sf := (tg - _sector_push[i]) * 260.0 - _sector_vpush[i] * 17.5
		_sector_vpush[i] += sf * dt
		_sector_push[i] = clampf(_sector_push[i] + _sector_vpush[i] * dt, -0.05, 1.35)
		if is_open and i == selected_idx:
			_sector_rot[i] = wrapf(_sector_rot[i] + dt * 2.5, -PI, PI)
		else:
			_sector_rot[i] = lerp_angle(_sector_rot[i], 0.0, minf(1.0, dt * 10.0))

	if visible:
		queue_redraw()


func _build_annular_sector(center: Vector2, r_in: float, r_out: float, a0: float, a1: float, segs: int = 16) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for s in range(segs + 1):
		var a := lerpf(a0, a1, float(s) / float(segs))
		pts.append(center + Vector2(cos(a), sin(a)) * r_out)
	for s in range(segs, -1, -1):
		var a := lerpf(a0, a1, float(s) / float(segs))
		pts.append(center + Vector2(cos(a), sin(a)) * r_in)
	return pts


func _draw() -> void:
	var prog := clampf(_open_t, 0.0, 1.25)
	if prog <= 0.02:
		return
	var alpha := clampf(prog * 1.4, 0.0, 1.0)
	var vp := get_viewport_rect().size
	var center := vp * 0.5

	# Subtle tactical dim veil
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.03, 0.04, 0.34 * alpha))

	var gap_ang := 0.075
	var base_in := 62.0 * prog
	var base_out := 154.0 * prog

	# Draw 4 curved dark-steel pixel-stacked annular ring sectors!
	for i in entries.size():
		var e: Dictionary = entries[i]
		var push := clampf(_sector_push[i], 0.0, 1.3)
		var mid_a: float = float(e.angle)
		var a0 := mid_a - PI * 0.25 + gap_ang
		var a1 := mid_a + PI * 0.25 - gap_ang
		var dir := Vector2(cos(mid_a), sin(mid_a))

		var r_in := base_in + 4.0 * push
		var r_out := base_out + 20.0 * push
		var sec_c := center + dir * (6.0 * push)

		# Soft drop shadow + 3 extruded depth layers for tactile pixel-stacked ring thickness!
		var sh_pts := _build_annular_sector(sec_c + Vector2(2.0, 6.0), r_in, r_out, a0, a1)
		draw_colored_polygon(sh_pts, Color(0.01, 0.02, 0.03, 0.40 * alpha))

		for l in 3:
			var lc := sec_c + Vector2(0.0, -float(l) * 2.2)
			var f := float(l) / 2.0
			var col := Color(0.11, 0.13, 0.16).lerp(Color(0.20, 0.24, 0.28), f)
			col.a = (0.58 + 0.24 * f + 0.12 * push) * alpha
			var pts := _build_annular_sector(lc, r_in, r_out, a0, a1)
			draw_colored_polygon(pts, col)

		var top_c := sec_c + Vector2(0.0, -4.4)
		# Crisp metallic outer & inner arc rims (no bright yellow flash — sleek steel highlight!)
		var rim_col := Color(0.56, 0.62, 0.72, (0.52 + 0.34 * push) * alpha)
		draw_arc(top_c, r_out, a0, a1, 18, rim_col, 2.0)
		draw_arc(top_c, r_in, a0, a1, 16, Color(0.32, 0.36, 0.42, 0.65 * alpha), 1.5)

		# Centered item icon + name + count inside the curved sector!
		var item_r := (r_in + r_out) * 0.50
		var item_c := top_c + dir * item_r
		if e.tex != null:
			var is_gun := (String(e.id) != "drink_water")
			var sc := (lerpf(1.18, 1.72, push) if is_gun else lerpf(1.42, 1.98, push)) * clampf(prog, 0.5, 1.0)
			_draw_stacked_icon(e.tex, int(e.slices), item_c + Vector2(0.0, -4.0), sc, _sector_rot[i], alpha)
		else:
			# Crisp pixel backpack icon for "打开背囊"
			var bsc := lerpf(1.0, 1.32, push)
			var bw := 22.0 * bsc
			var bh := 20.0 * bsc
			var br := Rect2(item_c.x - bw * 0.5, item_c.y - bh * 0.5 - 6.0, bw, bh)
			draw_rect(br, Color(0.30, 0.36, 0.30, alpha))
			draw_rect(Rect2(br.position.x + 2.0, br.position.y + 2.0, bw - 4.0, bh * 0.35), Color(0.20, 0.25, 0.20, alpha))
			draw_rect(Rect2(br.get_center().x - 3.5 * bsc, br.position.y + 6.0 * bsc, 7.0 * bsc, 4.0 * bsc), Color(0.78, 0.64, 0.32, alpha))

		# Clear item name + count label inside sector (enlarges subtly when hovered!)
		var name_txt := String(e.name)
		var sub_txt := String(e.sub)
		var f_sz := 12 if push > 0.35 else 11
		var nsz := _font.get_string_size(name_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, f_sz)
		var ssz := _font.get_string_size(sub_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 10)
		var lbl_y := item_c.y + 20.0 + 3.0 * push
		draw_string(_font, Vector2(item_c.x - nsz.x * 0.5, lbl_y), name_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_sz, Color(0.94, 0.95, 0.96, alpha))
		draw_string(_font, Vector2(item_c.x - ssz.x * 0.5, lbl_y + 12.0), sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.76, 0.78, 0.72, 0.92 * alpha))

	# Fixed TOP Dock: 3D Pixel-Stacked Survival Pocket Notebook (always accessible above the Tab wheel!)
	var nb_pos := center.lerp(get_notebook_dock_pos(), clampf(prog, 0.0, 1.12)) + Vector2(0.0, -5.0 * _nb_hover_t)
	var nb_w := 80.0 * lerpf(0.72, 1.0, clampf(prog, 0.0, 1.0)) * (1.0 + 0.06 * _nb_hover_t)
	var nb_h := 80.0 * lerpf(0.72, 1.0, clampf(prog, 0.0, 1.0)) * (1.0 + 0.06 * _nb_hover_t)
	draw_rect(Rect2(nb_pos.x - nb_w * 0.5 + 2.0, nb_pos.y - nb_h * 0.5 + 6.0, nb_w, nb_h), Color(0.01, 0.02, 0.03, 0.42 * alpha))
	for nl in 3:
		var nly := nb_pos.y - float(nl) * 2.2
		var nr := Rect2(nb_pos.x - nb_w * 0.5, nly - nb_h * 0.5, nb_w, nb_h)
		var nf := float(nl) / 2.0
		var ncol := Color(0.11, 0.13, 0.16).lerp(Color(0.22, 0.26, 0.31), nf)
		ncol.a = (0.64 + 0.24 * nf + 0.10 * _nb_hover_t) * alpha
		draw_rect(nr, ncol)
	var nb_top := Rect2(nb_pos.x - nb_w * 0.5, nb_pos.y - 4.4 - nb_h * 0.5, nb_w, nb_h)
	draw_rect(nb_top, Color(0.62, 0.72, 0.84, (0.48 + 0.42 * _nb_hover_t) * alpha), false, 2.0)
	var nb_tex: Texture2D = WorldData.TEX_UI_MANUAL_HD
	if nb_tex != null:
		var nb_sc := lerpf(1.62, 1.98, _nb_hover_t) * clampf(prog, 0.45, 1.0)
		_draw_stacked_icon(nb_tex, 10, nb_pos + Vector2(0.0, -4.0), nb_sc, -0.06 + 0.12 * _nb_hover_t, alpha)
	var nb_lbl := "生存笔记本"
	var nb_fsz := 12 if _nb_hover_t > 0.35 else 11
	var nb_lsz := _font.get_string_size(nb_lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, nb_fsz)
	draw_string(_font, Vector2(nb_pos.x - nb_lsz.x * 0.5, nb_top.end.y + 13.0), nb_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, nb_fsz, Color(0.95, 0.94, 0.88, alpha))


func _draw_stacked_icon(tex: Texture2D, slices: int, pos: Vector2, px_scale: float, rot: float, alpha: float) -> void:
	var sw := float(tex.get_width()) / float(slices)
	var sh := float(tex.get_height())
	var dst := Rect2(-sw * 0.5, -sh * 0.5, sw, sh)
	var step := 0.65 * px_scale if slices >= 10 else 1.45 * (px_scale / 3.4)
	var mod := Color(1.0, 1.0, 1.0, alpha)
	for s_i in slices:
		var src := Rect2(s_i * sw, 0.0, sw, sh)
		var lp := Vector2(pos.x, pos.y - float(s_i) * step)
		draw_set_transform(lp, rot, Vector2(px_scale, px_scale))
		draw_texture_rect_region(tex, dst, src, mod)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
