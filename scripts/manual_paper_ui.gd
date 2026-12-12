class_name ManualPaperUI
extends Control

# Top-Spiral Pocket Notebook UI with True Pseudo-3D Sprite-Stacking + Full 360° Wrap-Around Pixel-Art Page Curl!
# - Pages curl up over the top twin-wire spiral AND wrap behind the notebook body (drawn behind PASS 1 once past 180°),
#   so pages genuinely flip to the back of the notebook and NEVER pop/disappear at the top!
# - Printed text curves & foreshortens line-by-line directly on the front face of the curling paper.

signal closed
signal page_flipped(is_cover: bool)

const TAB_DEFS := [
	{"id": "tasks",   "label": "任务",   "row": 0, "col": Color(0.96, 0.56, 0.28), "pages": 2},
	{"id": "manuals", "label": "说明书", "row": 1, "col": Color(0.32, 0.72, 0.96), "pages": 2},
]
const MAX_FLIP_ANGLE := PI * 1.72  # 0° -> 310°: arcs over top spiral (180°) and tucks completely behind the back cover!

var is_open: bool = false
var active_tab: int = 0
var active_page: int = 0
var unlocked_water_manual: bool = false
var _rv: RvSystem
var _has_blueprint: bool = false

# Open/Close state machine: "closed" | "opening_rise" | "opening_cover" | "open" | "closing_cover" | "closing_drop"
var _phase: String = "closed"
var _rise_t: float = 0.0
var _rise_vel: float = 0.0
var _cover_t: float = 0.0        # 0.0 = cover flat closed on front, 1.0 = cover wrapped 310° behind the back cover!
var _flip_kick: float = 0.0      # Tactile pixel-animation spring recoil when flipping pages
var _flip_kick_vel: float = 0.0

# Active curling page sheets (single flip OR multi-sheet chapter cascade!)
# {t, dir (+1=forward/to-back, -1=back/from-back), delay, speed, bend, text_tab, text_page, has_text}
var _flip_sheets: Array[Dictionary] = []
var _under_tab: int = 0
var _under_page: int = 0

var _tab_pull: Array[float] = [1.0, 0.0]
var _paper_rect: Rect2 = Rect2()
var _tab_rects: Array[Rect2] = []
var _next_corner_rect: Rect2 = Rect2()
var _prev_corner_rect: Rect2 = Rect2()
var _mouse_pos: Vector2 = Vector2.ZERO
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func open_manual(rv_ref: RvSystem = null, has_bp: bool = false, default_tab: int = -1) -> void:
	if rv_ref != null:
		_rv = rv_ref
	_has_blueprint = has_bp
	if default_tab >= 0 and default_tab < TAB_DEFS.size():
		active_tab = default_tab
		active_page = 0
	_under_tab = active_tab
	_under_page = active_page
	is_open = true
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_phase = "opening_rise"
	_rise_t = 0.0
	_rise_vel = 3.8
	_cover_t = 0.0
	_flip_sheets.clear()
	page_flipped.emit(true)
	queue_redraw()


func close_manual() -> void:
	if not is_open or _phase == "closing_cover" or _phase == "closing_drop":
		return
	is_open = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phase = "closing_cover"
	_flip_sheets.clear()
	_under_tab = active_tab
	_under_page = active_page
	page_flipped.emit(true)
	closed.emit()
	queue_redraw()


func switch_tab(idx: int) -> void:
	if idx < 0 or idx >= TAB_DEFS.size() or idx == active_tab:
		return
	var prev_tab := active_tab
	var prev_page := active_page
	var dir := 1 if idx > active_tab else -1
	active_tab = idx
	active_page = 0
	_flip_sheets.clear()
	if dir > 0:
		# Forward cascade: top turning sheet carries OLD chapter text over the spiral & behind the back cover!
		_under_tab = active_tab
		_under_page = active_page
		_flip_sheets.append({"t": 0.0, "dir": 1, "delay": 0.0,   "speed": 2.05, "bend": 0.54, "text_tab": prev_tab, "text_page": prev_page, "has_text": true})
		_flip_sheets.append({"t": 0.0, "dir": 1, "delay": 0.065, "speed": 2.15, "bend": 0.60, "text_tab": prev_tab, "text_page": prev_page, "has_text": false})
		_flip_sheets.append({"t": 0.0, "dir": 1, "delay": 0.130, "speed": 2.25, "bend": 0.66, "text_tab": prev_tab, "text_page": prev_page, "has_text": false})
	else:
		# Backward cascade: pages emerge from behind the back cover & settle onto the front!
		_under_tab = prev_tab
		_under_page = prev_page
		_flip_sheets.append({"t": 0.0, "dir": -1, "delay": 0.0,   "speed": 2.25, "bend": 0.64, "text_tab": active_tab, "text_page": active_page, "has_text": false})
		_flip_sheets.append({"t": 0.0, "dir": -1, "delay": 0.065, "speed": 2.15, "bend": 0.58, "text_tab": active_tab, "text_page": active_page, "has_text": false})
		_flip_sheets.append({"t": 0.0, "dir": -1, "delay": 0.130, "speed": 2.05, "bend": 0.52, "text_tab": active_tab, "text_page": active_page, "has_text": true})
	_flip_kick_vel = 5.5 * float(dir)
	page_flipped.emit(false)
	queue_redraw()


func turn_page(delta_page: int) -> void:
	var max_p: int = int(TAB_DEFS[active_tab].pages)
	var next_p := clampi(active_page + delta_page, 0, max_p - 1)
	if next_p == active_page:
		return
	var prev_p := active_page
	active_page = next_p
	_flip_sheets.clear()
	if delta_page > 0:
		# Forward: turning sheet carries OLD page text over spiral & tucks behind the back cover!
		_under_tab = active_tab
		_under_page = active_page
		_flip_sheets.append({"t": 0.0, "dir": 1, "delay": 0.0, "speed": 1.85, "bend": 0.58, "text_tab": active_tab, "text_page": prev_p, "has_text": true})
	else:
		# Backward: incoming sheet emerges from behind the back cover & carries NEW page text down onto front!
		_under_tab = active_tab
		_under_page = prev_p
		_flip_sheets.append({"t": 0.0, "dir": -1, "delay": 0.0, "speed": 1.85, "bend": 0.58, "text_tab": active_tab, "text_page": active_page, "has_text": true})
	_flip_kick_vel = 4.2 * float(signi(delta_page))
	page_flipped.emit(false)
	queue_redraw()


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	if _phase == "closed":
		return

	if _phase == "opening_rise":
		_rise_vel = UiSpring.step_velocity(_rise_t, _rise_vel, 1.0, 210.0, 19.0, dt)
		_rise_t += _rise_vel * dt
		if _rise_t >= 0.82:
			_phase = "opening_cover"
	elif _phase == "opening_cover":
		_rise_vel = UiSpring.step_velocity(_rise_t, _rise_vel, 1.0, 210.0, 19.0, dt)
		_rise_t += _rise_vel * dt
		_cover_t = move_toward(_cover_t, 1.0, dt * 2.25)
		if _cover_t >= 1.0:
			_cover_t = 1.0
			_phase = "open"
	elif _phase == "open":
		_rise_vel = UiSpring.step_velocity(_rise_t, _rise_vel, 1.0, 210.0, 19.0, dt)
		_rise_t += _rise_vel * dt
	elif _phase == "closing_cover":
		_cover_t = move_toward(_cover_t, 0.0, dt * 2.55)
		if _cover_t <= 0.0:
			_cover_t = 0.0
			_phase = "closing_drop"
			_rise_vel = -2.0
	elif _phase == "closing_drop":
		_rise_vel = UiSpring.step_velocity(_rise_t, _rise_vel, 0.0, 220.0, 20.0, dt)
		_rise_t += _rise_vel * dt
		if _rise_t <= 0.02 and absf(_rise_vel) < 0.25:
			_rise_t = 0.0
			_rise_vel = 0.0
			_phase = "closed"
			visible = false
			return

	# Subtle tactile spring recoil when flipping pages
	_flip_kick_vel = UiSpring.step_velocity(_flip_kick, _flip_kick_vel, 0.0, 165.0, 16.0, dt)
	_flip_kick += _flip_kick_vel * dt

	for i in range(_flip_sheets.size() - 1, -1, -1):
		var sh: Dictionary = _flip_sheets[i]
		if float(sh.delay) > 0.0:
			sh.delay = float(sh.delay) - dt
		else:
			sh.t = float(sh.t) + dt * float(sh.speed)
			if float(sh.t) >= 1.0:
				_flip_sheets.remove_at(i)
	if _flip_sheets.is_empty():
		_under_tab = active_tab
		_under_page = active_page

	for i in TAB_DEFS.size():
		var hov := (i < _tab_rects.size() and _tab_rects[i].has_point(_mouse_pos))
		var t_goal := 1.0 if (i == active_tab) else (0.55 if hov else 0.0)
		_tab_pull[i] = lerpf(_tab_pull[i], t_goal, minf(1.0, dt * 15.0))

	if visible:
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventMouseMotion:
		_mouse_pos = event.position
		queue_redraw()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE or event.physical_keycode == KEY_E or event.physical_keycode == KEY_F:
			close_manual()
			accept_event()
			return
	if event is InputEventMouseButton and event.pressed:
		_mouse_pos = event.position
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			turn_page(1)
			accept_event()
			return
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			turn_page(-1)
			accept_event()
			return
		elif event.button_index == MOUSE_BUTTON_LEFT:
			for i in _tab_rects.size():
				if _tab_rects[i].grow(4.0).has_point(_mouse_pos):
					switch_tab(i)
					accept_event()
					return
			if _next_corner_rect.has_point(_mouse_pos):
				turn_page(1)
				accept_event()
				return
			if _prev_corner_rect.has_point(_mouse_pos):
				turn_page(-1)
				accept_event()
				return
			if not _paper_rect.grow(16.0).has_point(_mouse_pos):
				close_manual()
				accept_event()
				return
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			close_manual()
			accept_event()
			return


# Unified page line-data builder so BOTH resting pages and 12-strip curling pages render identical ink!
func _build_page_entries(tab_idx: int, page_idx: int, alpha: float) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var ink := Color(0.18, 0.20, 0.24, alpha)
	var done_col := Color(0.24, 0.54, 0.32, alpha)
	var pg_str := "%d / %d" % [page_idx + 1, int(TAB_DEFS[tab_idx].pages)]

	if tab_idx == 0:
		var head_col := Color(0.76, 0.34, 0.16, alpha)
		entries.append({"x": -100.0, "y": -112.0, "txt": "生存任务清单", "size": 15, "col": head_col})
		entries.append({"x": 82.0,   "y": -112.0, "txt": pg_str, "size": 11, "col": Color(0.48, 0.46, 0.40, alpha)})
		entries.append({"line": true, "y": -104.0, "col": Color(0.76, 0.34, 0.16, 0.45 * alpha)})
		if page_idx == 0:
			var bp_placed := _rv != null and _rv.rain_mod_state != "none"
			var mats_ok := _rv != null and (_rv.rain_mod_state == "built" or _rv.all_rain_materials_ready())
			var built_ok := _rv != null and _rv.rain_mod_state == "built"
			var water_ok := _rv != null and _rv.rain_water >= 30.0
			var tasks := [
				[_has_blueprint or bp_placed, "搜寻「雨水收集蓝图」"],
				[bp_placed, "使用蓝图在房车部署虚影"],
				[mats_ok, "收集废料×5、电路板×1、海绵×1"],
				[built_ok, "靠近蓝图点击建造 5 次完工"],
				[water_ok, "雨天自动蓄水并接满水瓶"],
			]
			var y := -78.0
			for tk in tasks:
				var ok := bool(tk[0])
				entries.append({"x": -100.0, "y": y, "txt": ("☑ " if ok else "☐ ") + String(tk[1]), "size": 12, "col": done_col if ok else ink})
				y += 28.0
		else:
			entries.append({"x": -100.0, "y": -78.0, "txt": "【日常生存备忘】", "size": 12, "col": head_col})
			var notes := [
				"· 丧尸在阳光下 10 秒将被灼烧",
				"· 阴影中的丧尸仍会伺机扑击",
				"· 枪械需按住右键瞄准后射击",
				"· 长按左键 0.5 秒可竖掌捧取",
				"· 驾驶房车时长按 F 键离座",
			]
			var y := -50.0
			for n in notes:
				entries.append({"x": -100.0, "y": y, "txt": n, "size": 12, "col": ink})
				y += 28.0
	else:
		var blue_ink := Color(0.14, 0.42, 0.68, alpha)
		entries.append({"x": -100.0, "y": -112.0, "txt": "改装说明书 · 总览", "size": 15, "col": blue_ink})
		entries.append({"x": 82.0,   "y": -112.0, "txt": pg_str, "size": 11, "col": Color(0.48, 0.46, 0.40, alpha)})
		entries.append({"line": true, "y": -104.0, "col": Color(0.18, 0.48, 0.74, 0.45 * alpha)})
		if page_idx == 0:
			if not unlocked_water_manual:
				entries.append({"x": -100.0, "y": -68.0, "txt": "暂无已解锁的装置说明书", "size": 12, "col": Color(0.45, 0.44, 0.40, alpha)})
				entries.append({"x": -100.0, "y": -40.0, "txt": "完成房车蓝图建造后，对应", "size": 12, "col": ink})
				entries.append({"x": -100.0, "y": -14.0, "txt": "装置的操作说明将自动收录于此。", "size": 12, "col": ink})
			else:
				entries.append({"x": -100.0, "y": -82.0, "txt": "【废土雨水收集与蓄水装置】", "size": 12, "col": blue_ink})
				var lines := [
					"· 雨天屋顶导流槽自动集水",
					"· 蓄水会消耗顶部过滤海绵",
					"· 海绵随损耗变黄直至发黑",
					"· 悬停蓄水槽可查剩余海绵",
					"· 耗尽后在蓄水槽点击更换",
					"· 可用机械键接水或直接饮用",
				]
				var y := -54.0
				for ln in lines:
					entries.append({"x": -100.0, "y": y, "txt": ln, "size": 12, "col": ink})
					y += 28.0
		else:
			entries.append({"x": -100.0, "y": -82.0, "txt": "【房车操作与改装须知】", "size": 12, "col": blue_ink})
			var lines2 := [
				"· 车外主驾门可直接上车开车",
				"· 侧门进入车厢后会自动关闭",
				"· 右键切换车灯 · 空格手刹",
				"· 改装蓝图需投入废料/电路板",
				"· 后续新蓝图说明书将收录于此",
			]
			var y := -54.0
			for ln in lines2:
				entries.append({"x": -100.0, "y": y, "txt": ln, "size": 12, "col": ink})
				y += 28.0

	entries.append({"x": -100.0, "y": 128.0, "txt": "滚轮/点折角翻页 · 点左签换章", "size": 10, "col": Color(0.46, 0.44, 0.38, 0.85 * alpha)})
	return entries


func _draw() -> void:
	if _phase == "closed":
		return
	var prog := clampf(_rise_t, 0.0, 1.15)
	if prog <= 0.01:
		return
	var alpha := clampf(prog * 1.45, 0.0, 1.0)
	var vp := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.03, 0.04, 0.46 * alpha))

	var tex: Texture2D = WorldData.TEX_UI_MANUAL_PAPER
	var tab_tex: Texture2D = WorldData.TEX_UI_NOTEBOOK_TABS
	var sw := float(tex.get_width()) / 10.0
	var sh := float(tex.get_height())
	var sc_val := 5.6 * lerpf(0.72, 1.0, clampf(prog, 0.0, 1.08))
	var sc := Vector2(sc_val, sc_val)
	var center := vp * 0.5 + Vector2(22.0, (1.0 - minf(1.0, prog)) * 150.0 + _flip_kick * 2.2)
	var tilt := ((_mouse_pos - center) / Vector2(440.0, 340.0)).clamp(Vector2(-1.0, -1.0), Vector2(1.0, 1.0))
	var rot := tilt.x * 0.040 + (1.0 - minf(1.0, prog)) * -0.22 + _flip_kick * 0.012
	var step := Vector2(tilt.x * 0.9, -1.55 + tilt.y * 0.55)
	_paper_rect = Rect2(center.x - sw * sc.x * 0.5, center.y - sh * sc.y * 0.5, sw * sc.x, sh * sc.y)

	var top_page_c := center + step * 9.0
	var page_w := (sw - 4.0) * sc_val
	var page_h := (sh - 10.0) * sc_val
	var hinge_local_y := -sh * sc_val * 0.5 + 9.0 * sc_val

	var dst := Rect2(-sw * 0.5, -sh * 0.5, sw, sh)
	draw_set_transform(center + Vector2(10.0, 18.0), rot, sc)
	draw_texture_rect_region(tex, dst, Rect2(0.0, 0.0, sw, sh), Color(0.02, 0.03, 0.04, 0.26 * alpha))

	# PASS 0.5: BEHIND-THE-NOTEBOOK WRAP PASS (drawn UNDER back cover so pages genuinely flip & tuck behind!)
	if _cover_t < 0.995:
		var cov_e := _ease_page(_cover_t)
		var cov_dir := 1 if _phase != "closing_cover" else -1
		_draw_curling_sheet(top_page_c, rot, hinge_local_y, page_w + 6.0, page_h + 6.0, cov_e, 0.16, cov_dir, true, true, alpha, [])
	for idx in _flip_sheets.size():
		var sh_item: Dictionary = _flip_sheets[idx]
		if float(sh_item.delay) > 0.0:
			continue
		var raw_t := clampf(float(sh_item.t), 0.0, 1.0)
		var eased := _ease_page(raw_t)
		var dir_i := int(sh_item.dir)
		var flip_u := eased if dir_i > 0 else (1.0 - eased)
		_draw_curling_sheet(top_page_c, rot, hinge_local_y, page_w, page_h, flip_u, float(sh_item.bend), dir_i, false, true, alpha, [])

	# Subtle tucked-pages edge peeking behind the top spiral rings when pages have been flipped to the back
	if (active_page > 0 or active_tab > 0) and _cover_t > 0.75:
		draw_set_transform(center, rot, Vector2.ONE)
		var peek_w := page_w * 0.48
		draw_rect(Rect2(-peek_w, hinge_local_y - 12.0, peek_w * 2.0, 10.0), Color(0.70, 0.68, 0.61, 0.92 * alpha))
		draw_line(Vector2(-peek_w, hinge_local_y - 12.0), Vector2(peek_w, hinge_local_y - 12.0), Color(0.28, 0.26, 0.22, 0.9 * alpha), 2.0)

	# PASS 1: Notebook back cover & lower page stack (slices 0..5)
	for s_i in 6:
		var src := Rect2(float(s_i) * sw, 0.0, sw, sh)
		draw_set_transform(center + step * float(s_i), rot, sc)
		draw_texture_rect_region(tex, dst, src, Color(1.0, 1.0, 1.0, alpha))

	# PASS 2: Left-Side 6-Layer Pseudo-3D Colored Index Tabs
	_tab_rects.clear()
	var tsw := float(tab_tex.get_width()) / 6.0
	var tsh := float(tab_tex.get_height()) / 2.0
	var t_sc := Vector2(sc_val * 0.78, sc_val * 0.78)
	var t_dst := Rect2(-tsw * 0.5, -tsh * 0.5, tsw, tsh)
	var left_edge_local := Vector2(-sw * sc_val * 0.5, 0.0)
	for ti in TAB_DEFS.size():
		var td: Dictionary = TAB_DEFS[ti]
		var pull := _tab_pull[ti] * clampf(_cover_t * 1.4, 0.25, 1.0)
		var y_off := -76.0 + float(ti) * 62.0
		var tab_local := left_edge_local + Vector2(-tsw * t_sc.x * 0.34 - pull * 14.0, y_off)
		var tab_base := center + step * 5.0 + tab_local.rotated(rot)
		_tab_rects.append(Rect2(tab_base.x - tsw * t_sc.x * 0.55, tab_base.y - tsh * t_sc.y * 0.55 - 8.0, tsw * t_sc.x * 1.1, tsh * t_sc.y * 1.1))
		var row_i := int(td.row)
		var t_mod := Color(1.06, 1.06, 1.06, alpha) if ti == active_tab else Color(0.84, 0.86, 0.88, 0.94 * alpha)
		for s_i in 6:
			var tsrc := Rect2(float(s_i) * tsw, float(row_i) * tsh, tsw, tsh)
			draw_set_transform(tab_base + step * (float(s_i) * 0.72), rot, t_sc)
			draw_texture_rect_region(tab_tex, t_dst, tsrc, t_mod)
		var tab_top := tab_base + step * (5.0 * 0.72)
		draw_set_transform(tab_top, rot, Vector2.ONE)
		var lbl := String(td.label)
		var lsz := _font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
		draw_string(_font, Vector2(-lsz.x * 0.5 - 3.0, 4.5), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.10, 0.08, 0.06, alpha))

	# PASS 3: Upper resting page stack (slices 6..9)
	for s_i in range(6, 10):
		var src := Rect2(float(s_i) * sw, 0.0, sw, sh)
		draw_set_transform(center + step * float(s_i), rot, sc)
		draw_texture_rect_region(tex, dst, src, Color(1.0, 1.0, 1.0, alpha))

	# PASS 4: Resting page text (100% opaque — physically unveiled/covered by curling sheets & cover above it!)
	draw_set_transform(top_page_c, rot, Vector2.ONE)
	_draw_flat_page_entries(_build_page_entries(_under_tab, _under_page, alpha))
	var max_p: int = int(TAB_DEFS[active_tab].pages)
	if active_page < max_p - 1 and _cover_t > 0.75:
		_draw_corner_cue(Vector2(page_w * 0.5 - 12.0, page_h * 0.5 - 6.0), true, alpha)
		_next_corner_rect = Rect2(top_page_c + Vector2(page_w * 0.5 - 42.0, page_h * 0.5 - 36.0).rotated(rot), Vector2(44.0, 44.0))
	else:
		_next_corner_rect = Rect2()
	if active_page > 0 and _cover_t > 0.75:
		_draw_corner_cue(Vector2(-page_w * 0.5 + 12.0, page_h * 0.5 - 6.0), false, alpha)
		_prev_corner_rect = Rect2(top_page_c + Vector2(-page_w * 0.5 - 2.0, page_h * 0.5 - 36.0).rotated(rot), Vector2(44.0, 44.0))
	else:
		_prev_corner_rect = Rect2()

	# PASS 5: IN-FRONT CURLING PAGES (0°..180° arc up over top spiral WITH printed text curving on front face!)
	for idx in range(_flip_sheets.size() - 1, -1, -1):
		var sh_item: Dictionary = _flip_sheets[idx]
		if float(sh_item.delay) > 0.0:
			continue
		var raw_t := clampf(float(sh_item.t), 0.0, 1.0)
		var eased := _ease_page(raw_t)
		var dir_i := int(sh_item.dir)
		var flip_u := eased if dir_i > 0 else (1.0 - eased)
		var page_entries: Array[Dictionary] = []
		if bool(sh_item.get("has_text", false)):
			page_entries = _build_page_entries(int(sh_item.text_tab), int(sh_item.text_page), alpha)
		_draw_curling_sheet(top_page_c, rot, hinge_local_y, page_w, page_h, flip_u, float(sh_item.bend), dir_i, false, false, alpha, page_entries)

	# PASS 6: Stiff Olive-Kraft Hard Front Cover (in-front arc 0°..180° before wrapping to PASS 0.5 behind the book!)
	if _cover_t < 0.995:
		var cov_e := _ease_page(_cover_t)
		var cov_dir := 1 if _phase != "closing_cover" else -1
		_draw_curling_sheet(top_page_c, rot, hinge_local_y, page_w + 6.0, page_h + 6.0, cov_e, 0.16, cov_dir, true, false, alpha, [])

	# PASS 7: Re-stamp top metal twin-wire spiral rings over the hinge so pages genuinely pivot AROUND the rings!
	var wire_src := Rect2(9.0 * sw, 0.0, sw, 10.0)
	var wire_dst := Rect2(-sw * 0.5, -sh * 0.5, sw, 10.0)
	draw_set_transform(top_page_c + step * 0.5, rot, sc)
	draw_texture_rect_region(tex, wire_dst, wire_src, Color(1.0, 1.0, 1.0, alpha))

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _ease_page(t: float) -> float:
	var c := clampf(t, 0.0, 1.0)
	# Silky blend of cubic smoothstep & quintic smootherstep for handcrafted pixel-animation feel
	var s3 := c * c * (3.0 - 2.0 * c)
	var s5 := c * c * c * (c * (c * 6.0 - 15.0) + 10.0)
	return lerpf(s3, s5, 0.55)


func _draw_flat_page_entries(entries: Array[Dictionary]) -> void:
	for e in entries:
		if bool(e.get("line", false)):
			draw_line(Vector2(-102.0, float(e.y)), Vector2(114.0, float(e.y)), Color(e.col), 1.5)
		else:
			draw_string(_font, Vector2(float(e.x), float(e.y)), String(e.txt), HORIZONTAL_ALIGNMENT_LEFT, -1, int(e.size), Color(e.col))


func _draw_curling_sheet(
	page_c: Vector2, rot: float, hinge_y: float,
	w: float, h: float, flip_u: float, bend_amt: float, dir_sign_i: int,
	is_cover: bool, behind_pass: bool, alpha: float,
	entries: Array[Dictionary]
) -> void:
	var theta := flip_u * MAX_FLIP_ANGLE
	var dir_f := 1.0 if dir_sign_i >= 0 else -1.0
	var sin_abs := absf(sin(theta))
	var half_w := w * 0.5
	var z_lift := 0.30 if is_cover else 0.40
	# Subtle top spiral ring arc so the paper glides around the metal wire
	var ring_y := hinge_y - sin(clampf(theta, 0.0, TAU) * 0.5) * 4.5

	# Precompute 18 strip vertices with crisp 2px pixel-grid snapping for pixel-art animation look!
	var segs := 18
	var ys: PackedFloat32Array = PackedFloat32Array()
	var xs: PackedFloat32Array = PackedFloat32Array()
	var angs: PackedFloat32Array = PackedFloat32Array()
	ys.resize(segs + 1)
	xs.resize(segs + 1)
	angs.resize(segs + 1)
	ys[0] = snappedf(ring_y, 2.0)
	xs[0] = 1.0
	angs[0] = theta

	var has_front := false
	var has_behind := false
	for s in range(1, segs + 1):
		var u := float(s) / float(segs)
		var lag := bend_amt * sin_abs * pow(u, 1.45)
		var ang := clampf(theta - dir_f * lag, 0.0, MAX_FLIP_ANGLE)
		var y3d := (u * h) * cos(ang)
		var z3d := (u * h) * sin(ang)
		ys[s] = snappedf(ring_y + y3d - z3d * z_lift, 2.0)
		xs[s] = 1.0 + (z3d / maxf(1.0, h)) * 0.085
		angs[s] = ang
		if ang > PI:
			has_behind = true
		else:
			has_front = true

	if behind_pass and not has_behind:
		return
	if not behind_pass and not has_front:
		return

	draw_set_transform(page_c, rot, Vector2.ONE)

	# 1. Dynamic cast shadow sweeping across the resting page beneath (only in front pass before 135°)
	if not behind_pass and theta < PI * 0.78:
		var sin_t := maxf(0.0, sin(theta))
		var sh_y := hinge_y + h * clampf(cos(theta), 0.0, 1.0)
		var sh_h := (22.0 + 44.0 * sin_t) * (1.0 - (theta / (PI * 0.85)) * 0.80)
		var sh_pts := PackedVector2Array([
			Vector2(-half_w, snappedf(maxf(hinge_y, sh_y - 4.0), 2.0)),
			Vector2(half_w, snappedf(maxf(hinge_y, sh_y - 4.0), 2.0)),
			Vector2(half_w, snappedf(minf(hinge_y + h, sh_y + sh_h), 2.0)),
			Vector2(-half_w, snappedf(minf(hinge_y + h, sh_y + sh_h), 2.0)),
		])
		draw_colored_polygon(sh_pts, Color(0.04, 0.05, 0.08, (0.28 if is_cover else 0.20) * sin_t * alpha))

	# 2. 18-Strip Pixel-Art Cel-Shaded Paper Body
	var front_col := Color(0.30, 0.35, 0.28) if is_cover else Color(0.95, 0.93, 0.87)
	var back_col := Color(0.22, 0.25, 0.21) if is_cover else Color(0.84, 0.82, 0.74)
	var outline_col := Color(0.16, 0.19, 0.15, 0.95 * alpha) if is_cover else Color(0.32, 0.30, 0.25, 0.92 * alpha)
	var last_drawn_s := -1

	for s in range(1, segs + 1):
		var mid_ang := (angs[s - 1] + angs[s]) * 0.5
		var strip_behind := (mid_ang > PI)
		if strip_behind != behind_pass:
			continue
		last_drawn_s = s
		var is_back := (mid_ang > PI * 0.5 and mid_ang < PI * 1.5)

		# 4-step quantized pixel-art cel shading + deeper shadow once tucked behind the notebook
		var raw_lit := 0.74 + 0.26 * absf(cos(mid_ang)) + 0.10 * maxf(0.0, sin(mid_ang))
		var cel_lit := snappedf(raw_lit, 0.10)
		if strip_behind:
			# Smoothly darken as the page slips down behind the notebook body
			var tuck_dark := lerpf(0.90, 0.62, clampf((mid_ang - PI) / (PI * 0.55), 0.0, 1.0))
			cel_lit *= tuck_dark
		var col := (back_col if is_back else front_col) * cel_lit
		col.a = alpha

		var lx0 := snappedf(-half_w * xs[s - 1], 2.0)
		var rx0 := snappedf(half_w * xs[s - 1], 2.0)
		var lx1 := snappedf(-half_w * xs[s], 2.0)
		var rx1 := snappedf(half_w * xs[s], 2.0)
		var y0 := ys[s - 1]
		var y1 := ys[s]

		var strip_pts := PackedVector2Array([
			Vector2(lx0, y0), Vector2(rx0, y0), Vector2(rx1, y1), Vector2(lx1, y1),
		])
		draw_colored_polygon(strip_pts, col)

		# Crisp pixel-art side edge ink outlines
		draw_line(Vector2(lx0, y0), Vector2(lx1, y1), outline_col, 2.0)
		draw_line(Vector2(rx0, y0), Vector2(rx1, y1), outline_col, 2.0)

		if not is_cover:
			# Matching red vertical margin rule (left side) + subtle horizontal blue notebook lines
			var margin_x0 := snappedf(lx0 + 22.0 * xs[s - 1], 2.0)
			var margin_x1 := snappedf(lx1 + 22.0 * xs[s], 2.0)
			draw_line(Vector2(margin_x0, y0), Vector2(margin_x1, y1), Color(0.84, 0.44, 0.42, (0.55 if not is_back else 0.18) * alpha), 1.6)
			if s % 2 == 0:
				draw_line(Vector2(lx1 + 10.0, y1), Vector2(rx1 - 10.0, y1), Color(0.72, 0.77, 0.84, (0.48 if not is_back else 0.22) * alpha), 1.2)
		elif is_cover and s == 8 and not is_back and not strip_behind:
			var c_lbl := "FIELD NOTES"
			var csz := _font.get_string_size(c_lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, 13)
			var y_sc_cov := maxf(0.12, cos(mid_ang))
			draw_set_transform(page_c + Vector2(0.0, y1).rotated(rot), rot, Vector2(xs[s], y_sc_cov))
			draw_string(_font, Vector2(-csz.x * 0.5, 0.0), c_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.86, 0.80, 0.58, 0.90 * alpha))
			draw_set_transform(page_c, rot, Vector2.ONE)

	# Crisp pixel-art leading edge rim on the tip of the curling page
	if last_drawn_s == segs:
		var lx_tip := snappedf(-half_w * xs[segs], 2.0)
		var rx_tip := snappedf(half_w * xs[segs], 2.0)
		draw_line(Vector2(lx_tip, ys[segs]), Vector2(rx_tip, ys[segs]), outline_col, 2.5)

	# 3. Project every line of printed text ONTO the front surface of this curling paper sheet!
	if not behind_pass and not is_cover and not entries.is_empty():
		for e in entries:
			var orig_y: float = float(e.y)
			var u := clampf((orig_y - hinge_y) / maxf(1.0, h), 0.0, 1.0)
			var lag := bend_amt * sin_abs * pow(u, 1.45)
			var ang := clampf(theta - dir_f * lag, 0.0, MAX_FLIP_ANGLE)
			if ang >= PI * 0.47:
				continue  # Rolled past 85° onto back face -> hidden behind paper!
			var y3d := (u * h) * cos(ang)
			var z3d := (u * h) * sin(ang)
			var cur_y := ring_y + y3d - z3d * z_lift
			var x_sc := 1.0 + (z3d / maxf(1.0, h)) * 0.085
			var y_sc := maxf(0.08, cos(ang))
			var line_col := Color(e.col)
			line_col.a *= clampf(cos(ang) * 1.45, 0.0, 1.0)
			var line_world := page_c + Vector2(0.0, cur_y).rotated(rot)
			draw_set_transform(line_world, rot, Vector2(x_sc, y_sc))
			if bool(e.get("line", false)):
				draw_line(Vector2(-102.0, 0.0), Vector2(114.0, 0.0), line_col, 1.5)
			else:
				draw_string(_font, Vector2(float(e.x), 0.0), String(e.txt), HORIZONTAL_ALIGNMENT_LEFT, -1, int(e.size), line_col)
		draw_set_transform(page_c, rot, Vector2.ONE)


func _draw_corner_cue(pos: Vector2, is_next: bool, alpha: float) -> void:
	var dir := 1.0 if is_next else -1.0
	var tri := PackedVector2Array([
		pos, pos + Vector2(-18.0 * dir, 0.0), pos + Vector2(0.0, -18.0),
	])
	draw_colored_polygon(tri, Color(0.80, 0.76, 0.66, 0.85 * alpha))
	draw_line(pos + Vector2(-18.0 * dir, 0.0), pos + Vector2(0.0, -18.0), Color(0.56, 0.52, 0.44, 0.75 * alpha), 1.4)
	var sym := "▶" if is_next else "◀"
	draw_string(_font, pos + Vector2(-12.0 if is_next else 4.0, -4.0), sym, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.32, 0.34, 0.38, 0.85 * alpha))
