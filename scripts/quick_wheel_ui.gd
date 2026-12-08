class_name QuickWheelUI
extends Control

# FIELD GEAR Tactical Quick-Use Radial Pouch Wheel (Hold Tab or Middle Mouse):
# - Snappy 0.14s pixel-stacked radial pouch unfold around screen center
# - Hovered sector physically protrudes radially outward (+12 px) & enlarges icon (NO bright flash!)
# - Release key/button to immediately execute the selected quick action/consumable.

signal action_triggered(action_id: String)

var is_open: bool = false
var selected_idx: int = -1
var _open_t: float = 0.0
var _open_vel: float = 0.0
var _sector_push: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _anchor: Vector2 = Vector2.ZERO
var _mouse_pos: Vector2 = Vector2.ZERO
var _font: Font

# 4 tactical quick-pouch sectors: Top, Right, Bottom, Left
var entries: Array[Dictionary] = [
	{"id": "drink_water", "name": "矿泉水",   "sub": "+25 体力", "tex": null, "slices": 5, "count": 0, "dir": Vector2(0, -1)},
	{"id": "reload_gun",  "name": "快速装填", "sub": "补充弹仓", "tex": null, "slices": 4, "count": 0, "dir": Vector2(1, 0)},
	{"id": "open_bag",    "name": "打开背囊", "sub": "整理物资", "tex": null, "slices": 1, "count": 0, "dir": Vector2(0, 1)},
	{"id": "equip_gun",   "name": "快拔左轮", "sub": "切换武器", "tex": null, "slices": 4, "count": 0, "dir": Vector2(-1, 0)},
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


func open_wheel(center_screen: Vector2, water_count: int, ammo_cur: int, has_gun: bool) -> void:
	entries[0].count = water_count
	entries[0].sub = ("剩余 ×%d" % water_count) if water_count > 0 else "已耗尽"
	entries[1].count = ammo_cur if has_gun else 0
	entries[1].sub = ("余弹 %d 发" % ammo_cur) if has_gun else "未持有"
	entries[3].count = 1 if has_gun else 0
	entries[3].sub = "一键持枪" if has_gun else "未持有"

	if is_open:
		return
	is_open = true
	visible = true
	_anchor = center_screen
	_mouse_pos = get_viewport().get_mouse_position()
	selected_idx = -1
	_open_vel = 4.2
	queue_redraw()


func release_and_close() -> void:
	if not is_open:
		return
	var chosen := selected_idx
	is_open = false
	selected_idx = -1
	if chosen >= 0 and chosen < entries.size():
		action_triggered.emit(String(entries[chosen].id))
	queue_redraw()


func get_open_progress() -> float:
	return clampf(_open_t, 0.0, 1.0)


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	var goal := 1.0 if is_open else 0.0
	var f := (goal - _open_t) * 280.0 - _open_vel * 22.0
	_open_vel += f * dt
	_open_t += _open_vel * dt

	if not is_open and _open_t <= 0.01 and absf(_open_vel) < 0.05:
		_open_t = 0.0
		_open_vel = 0.0
		visible = false
		return

	if is_open:
		_mouse_pos = get_viewport().get_mouse_position()
		var diff := _mouse_pos - _anchor
		if diff.length() > 22.0:
			var best := -1
			var best_dot := -2.0
			var nd := diff.normalized()
			for i in entries.size():
				var d: float = nd.dot(entries[i].dir)
				if d > best_dot:
					best_dot = d
					best = i
			selected_idx = best
		else:
			selected_idx = -1

	for i in _sector_push.size():
		var tg := 1.0 if (is_open and i == selected_idx) else 0.0
		_sector_push[i] = lerpf(_sector_push[i], tg, minf(1.0, dt * 16.0))

	if visible:
		queue_redraw()


func _draw() -> void:
	var prog := clampf(_open_t, 0.0, 1.25)
	if prog <= 0.02:
		return
	var alpha := clampf(prog * 1.4, 0.0, 1.0)
	var vp := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.03, 0.04, 0.24 * alpha))

	# Center pixel-stacked tactical buckle hub
	var hub_r := 30.0 * clampf(prog, 0.4, 1.0)
	var hub_rect := Rect2(_anchor.x - hub_r, _anchor.y - hub_r * 0.65, hub_r * 2.0, hub_r * 1.3)
	draw_rect(Rect2(hub_rect.position + Vector2(2, 4), hub_rect.size), Color(0.01, 0.02, 0.03, 0.45 * alpha))
	draw_rect(hub_rect, Color(0.16, 0.19, 0.23, 0.78 * alpha))
	draw_rect(hub_rect.grow(-2.5), Color(0.09, 0.11, 0.14, 0.84 * alpha))

	var center_txt := "快取盘"
	var sub_txt := "滑动选择"
	if selected_idx >= 0 and selected_idx < entries.size():
		center_txt = String(entries[selected_idx].name)
		sub_txt = String(entries[selected_idx].sub)
	var csz := _font.get_string_size(center_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
	var ssz := _font.get_string_size(sub_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 10)
	draw_string(_font, Vector2(_anchor.x - csz.x * 0.5, _anchor.y - 1.0), center_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.92, 0.91, 0.86, alpha))
	draw_string(_font, Vector2(_anchor.x - ssz.x * 0.5, _anchor.y + 13.0), sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.68, 0.72, 0.76, alpha))

	# 4 radial pixel-stacked tactical pouch cards!
	var base_rad := 78.0 * prog
	for i in entries.size():
		var e: Dictionary = entries[i]
		var push: float = _sector_push[i]
		var d: Vector2 = e.dir
		var card_center := _anchor + d * (base_rad + 12.0 * push)
		var cw := lerpf(58.0, 64.0, push)
		var ch := lerpf(54.0, 60.0, push)

		# Shadow shifts further as the pouch physically pushes outward
		draw_rect(Rect2(card_center.x - cw * 0.5 + 3.0, card_center.y - ch * 0.5 + 5.0 + 3.0 * push, cw, ch), Color(0.02, 0.03, 0.04, 0.36 * alpha))

		# 4-layer pixel-stacked pouch card (uniform dark tactical slate — NO bright yellow flash!)
		for l in 4:
			var ly := card_center.y - float(l) * 2.0
			var r := Rect2(card_center.x - cw * 0.5, ly - ch * 0.5, cw, ch)
			var f := float(l) / 3.0
			var col := Color(0.13, 0.16, 0.15).lerp(Color(0.28, 0.32, 0.34), f)
			col.a = (0.48 + 0.32 * f + 0.12 * push) * alpha
			draw_rect(r, col)
			if l == 3:
				draw_rect(r.grow(-3.0), Color(0.10, 0.12, 0.14, (0.64 + 0.14 * push) * alpha))
				# Micro corner rivets on each radial card
				var rv_c := Color(0.58, 0.64, 0.72, 0.76 * alpha)
				for rx in [r.position.x + 2.0, r.end.x - 4.0]:
					for ry in [r.position.y + 2.0, r.end.y - 4.0]:
						draw_rect(Rect2(rx, ry, 2.0, 2.0), rv_c)

		var top_c := Vector2(card_center.x, card_center.y - 6.0)
		if e.tex != null:
			var is_gun := (String(e.id) != "drink_water")
			var sc := lerpf(1.05, 1.38, push) if is_gun else lerpf(1.30, 1.65, push)
			_draw_stacked_icon(e.tex, int(e.slices), top_c + Vector2(0.0, 2.0), sc, 0.0, alpha)
		else:
			# Crisp pixel backpack silhouette icon for "打开背囊"
			var br := Rect2(top_c.x - 10.0, top_c.y - 9.0, 20.0, 18.0)
			draw_rect(br, Color(0.32, 0.38, 0.31, alpha))
			draw_rect(Rect2(br.position.x + 2.0, br.position.y + 2.0, 16.0, 6.0), Color(0.22, 0.27, 0.22, alpha))
			draw_rect(Rect2(br.position.x + 7.0, br.position.y + 6.0, 6.0, 4.0), Color(0.76, 0.64, 0.34, alpha))

		# Short bottom label inside card
		var lbl := String(e.name).substr(0, 4)
		var lsz := _font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, 10)
		draw_string(_font, Vector2(top_c.x - lsz.x * 0.5, top_c.y + ch * 0.5 - 6.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.84, 0.86, 0.88, alpha))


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
