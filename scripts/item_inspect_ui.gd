class_name ItemInspectUI
extends Control

# 16x Ultra-HD Pseudo-3D Sprite-Stacking Collectible Inspector:
# - Renders 96-layer 64x64 sprite stacks with full 360° yaw + pitch (-74° base view to +74° cap view)
# - Automatically flips slice draw order when pitch < 0 so players can inspect the bottom kiln mark!
# - Pure visual appraisal (never spoils real vs fake; authenticity is judged by eye until sold).

signal closed

var is_open: bool = false
var _item_id: String = ""
var _item_name: String = ""
var _rarity: String = "red"
var _is_fake: bool = false
var _base_value: int = 2800
var _tex: Texture2D
var _slices: int = 96
var _allow_flip := true
const CASSETTE_INSPECT_LAYERS := 48
const CASSETTE_INSPECT_TEXTURES := {
	CassetteDeck.RED: preload("res://assets/sprites/ui_inspect_cassette_red.png"),
	CassetteDeck.BLUE: preload("res://assets/sprites/ui_inspect_cassette_blue.png"),
	CassetteDeck.HOME: preload("res://assets/sprites/ui_inspect_cassette_home.png"),
	CassetteDeck.ASH: preload("res://assets/sprites/ui_inspect_cassette_ash.png"),
	CassetteDeck.ELEGY: preload("res://assets/sprites/ui_inspect_cassette_elegy.png"),
	CassetteDeck.NEON: preload("res://assets/sprites/ui_inspect_cassette_neon.png"),
	CassetteDeck.ALLEY: preload("res://assets/sprites/ui_inspect_cassette_alley.png"),
	CassetteDeck.MIST: preload("res://assets/sprites/ui_inspect_cassette_mist.png"),
	CassetteDeck.FERRY: preload("res://assets/sprites/ui_inspect_cassette_ferry.png"),
	CassetteDeck.REQUIEM: preload("res://assets/sprites/ui_inspect_cassette_requiem.png"),
	CassetteDeck.GUOFENG: preload("res://assets/sprites/ui_inspect_cassette_guofeng.png"),
	CassetteDeck.MANDOPOP: preload("res://assets/sprites/ui_inspect_cassette_mandopop.png"),
	CassetteDeck.COUNTRY: preload("res://assets/sprites/ui_inspect_cassette_country.png"),
	CassetteDeck.BLUES: preload("res://assets/sprites/ui_inspect_cassette_blues.png"),
	CassetteDeck.JPOP: preload("res://assets/sprites/ui_inspect_cassette_jpop.png"),
	CassetteDeck.ANIME: preload("res://assets/sprites/ui_inspect_cassette_anime.png"),
}
const EXTRA_INSPECT_SPECS := {
	"turntable": {"tex": preload("res://assets/sprites/ui_inspect_turntable.png"), "slices": 28},
	"vinyl_warm": {"tex": preload("res://assets/sprites/ui_inspect_vinyl_warm.png"), "slices": 5},
	"vinyl_cream": {"tex": preload("res://assets/sprites/ui_inspect_vinyl_cream.png"), "slices": 5},
	"vinyl_soda": {"tex": preload("res://assets/sprites/ui_inspect_vinyl_soda.png"), "slices": 5},
	"vinyl_jade": {"tex": preload("res://assets/sprites/ui_inspect_vinyl_jade.png"), "slices": 5},
	"vinyl_disco": {"tex": preload("res://assets/sprites/ui_inspect_vinyl_disco.png"), "slices": 5},
	"vinyl_coffee": {"tex": preload("res://assets/sprites/ui_inspect_vinyl_coffee.png"), "slices": 5},
	"vinyl_sunset": {"tex": preload("res://assets/sprites/ui_inspect_vinyl_sunset.png"), "slices": 5},
	"vinyl_kpop": {"tex": preload("res://assets/sprites/ui_inspect_vinyl_kpop.png"), "slices": 5},
	"vinyl_rap": {"tex": preload("res://assets/sprites/ui_inspect_vinyl_rap.png"), "slices": 5},
}

var _open_t: float = 0.0
var _open_vel: float = 0.0
var _yaw: float = 0.18
var _yaw_vel: float = 0.0
var _pitch: float = 0.30        # Clamped to golden sweet-spot (upright: 0.22..1.18, flipped-base: -1.18..-0.55)
var _pitch_vel: float = 0.0
var _flipped_base: bool = false
var _flip_anim_t: float = 0.0   # 0.0 = upright, 1.0 = flipped upside-down to inspect base!
var _zoom: float = 1.0
var _zoom_goal: float = 1.0
var _dragging: bool = false
var _last_mouse: Vector2 = Vector2.ZERO
var _mouse_pos: Vector2 = Vector2.ZERO
var _anim_t: float = 0.0
var _flip_rect: Rect2 = Rect2()
var _reset_rect: Rect2 = Rect2()
var _close_rect: Rect2 = Rect2()
var _flip_press: float = 0.0
var _reset_press: float = 0.0
var _close_press: float = 0.0
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = GameFonts.ui()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func open_inspect(item_id: String, item_name: String, rarity: String, is_fake: bool, base_value: int = 2800) -> void:
	_item_id = item_id
	_item_name = item_name
	_rarity = rarity
	_is_fake = is_fake
	_base_value = base_value
	_tex = _inspect_tex_for(item_id, is_fake)
	var cassette := CASSETTE_INSPECT_TEXTURES.has(item_id)
	var extra: bool = EXTRA_INSPECT_SPECS.has(item_id)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if (cassette or extra) else CanvasItem.TEXTURE_FILTER_PARENT_NODE
	_slices = CASSETTE_INSPECT_LAYERS if cassette else (int(EXTRA_INSPECT_SPECS[item_id].slices) if extra else 144)
	_allow_flip = not (cassette or extra)
	_flip_rect = Rect2()
	is_open = true
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_open_t = 0.0
	_open_vel = 4.4
	_yaw = -0.10
	_yaw_vel = -1.25
	_pitch = 0.94 if cassette else 0.68
	_pitch_vel = 0.0
	_flipped_base = false
	_flip_anim_t = 0.0
	_zoom = 1.48
	_zoom_goal = 1.48
	_dragging = false
	queue_redraw()


func close_inspect() -> void:
	if not is_open:
		return
	is_open = false
	_dragging = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	closed.emit()
	queue_redraw()


func _inspect_tex_for(item_id: String, fake: bool) -> Texture2D:
	if CASSETTE_INSPECT_TEXTURES.has(item_id):
		return CASSETTE_INSPECT_TEXTURES[item_id]
	if EXTRA_INSPECT_SPECS.has(item_id):
		return EXTRA_INSPECT_SPECS[item_id].tex
	if item_id == "moutai":
		return WorldData.TEX_UI_INSPECT_MOUTAI_FAKE if fake else WorldData.TEX_UI_INSPECT_MOUTAI_REAL
	return WorldData.TEX_UI_INSPECT_MOUTAI_REAL


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_anim_t += dt

	var goal := 1.0 if is_open else 0.0
	_open_vel = UiSpring.step_velocity(_open_t, _open_vel, goal, 210.0, 18.0, dt)
	_open_t += _open_vel * dt

	if not is_open and _open_t <= 0.01 and absf(_open_vel) < 0.05:
		_open_t = 0.0
		_open_vel = 0.0
		visible = false
		return

	if not _dragging:
		_yaw = wrapf(_yaw + _yaw_vel * dt, -PI, PI)
		_yaw_vel *= exp(-dt * 2.15)
		var p_lo := -1.18 if _flipped_base else 0.64
		var p_hi := -0.62 if _flipped_base else 1.18
		_pitch = clampf(_pitch + _pitch_vel * dt, p_lo, p_hi)
		_pitch_vel *= exp(-dt * 3.2)

	_flip_anim_t = lerpf(_flip_anim_t, 1.0 if _flipped_base else 0.0, minf(1.0, dt * 11.0))
	_zoom = lerpf(_zoom, _zoom_goal, minf(1.0, dt * 12.0))
	_flip_press = maxf(0.0, _flip_press - dt * 6.0)
	_reset_press = maxf(0.0, _reset_press - dt * 6.0)
	_close_press = maxf(0.0, _close_press - dt * 6.0)

	if visible:
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE or event.physical_keycode == KEY_E or event.physical_keycode == KEY_B:
			close_inspect()
			accept_event()
			return
	if event is InputEventMouseMotion:
		_mouse_pos = event.position
		if _dragging:
			var d: Vector2 = event.position - _last_mouse
			_last_mouse = event.position
			var yaw_sign := 1.0 if _flipped_base else -1.0
			_yaw = wrapf(_yaw + d.x * 0.012 * yaw_sign, -PI, PI)
			var p_lo := -1.18 if _flipped_base else 0.64
			var p_hi := -0.62 if _flipped_base else 1.18
			_pitch = clampf(_pitch + d.y * 0.009, p_lo, p_hi)
			_yaw_vel = lerpf(_yaw_vel, clampf(d.x * 0.36 * yaw_sign, -11.5, 11.5), 0.58)
			_pitch_vel = lerpf(_pitch_vel, clampf(d.y * 0.22, -5.5, 5.5), 0.55)
			queue_redraw()
		accept_event()
		return
	if event is InputEventMouseButton:
		_mouse_pos = event.position
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_zoom_goal = clampf(_zoom_goal + 0.14, 0.85, 1.48)
			accept_event()
			return
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_zoom_goal = clampf(_zoom_goal - 0.14, 0.85, 1.48)
			accept_event()
			return
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			close_inspect()
			accept_event()
			return
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				if _allow_flip and _flip_rect.has_point(event.position):
					_flip_press = 1.0
					_flipped_base = not _flipped_base
					_pitch = -1.04 if _flipped_base else 0.68
					_pitch_vel = 0.0
					accept_event()
					return
				if _reset_rect.has_point(event.position):
					_reset_press = 1.0
					_flipped_base = false
					_yaw = -0.10
					_yaw_vel = 0.0
					_pitch = 0.94 if CASSETTE_INSPECT_TEXTURES.has(_item_id) else 0.68
					_pitch_vel = 0.0
					_zoom_goal = 1.48
					accept_event()
					return
				if _close_rect.has_point(event.position):
					_close_press = 1.0
					close_inspect()
					accept_event()
					return
				_dragging = true
				_last_mouse = event.position
				_yaw_vel = 0.0
				_pitch_vel = 0.0
			else:
				_dragging = false
			accept_event()
			return


func _draw() -> void:
	var prog := clampf(_open_t, 0.0, 1.15)
	if prog <= 0.02 or _tex == null:
		return
	var alpha := clampf(prog * 1.4, 0.0, 1.0)
	var is_tape := CassetteDeck.is_tape(_item_id)
	var vp := get_viewport_rect().size
	var center := vp * 0.5 + Vector2(0.0, -16.0)

	# 1. Deep dark studio backdrop so the 16x collectible stands out like a museum appraisal table
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.025, 0.035, 0.78 * alpha))

	var rdef: Dictionary = WorldData.RARITY_DEFS.get(_rarity, WorldData.RARITY_DEFS["red"])
	var r_col: Color = rdef.col
	var r_glow: Color = rdef.glow
	var pulse := 0.88 + 0.12 * sin(_anim_t * 2.8)

	# 2. Layered radial rarity studio aura behind the collectible
	for gi in 5:
		var rad := (210.0 - float(gi) * 32.0) * prog
		var ga := (0.045 + float(gi) * 0.018) * pulse * alpha
		draw_circle(center, rad, Color(r_glow.r, r_glow.g, r_glow.b, ga))

	# 3. Subtle circular turntable reticle on the appraisal desk
	var ring_r := 132.0 * _zoom * prog
	var ring_sy := clampf(absf(sin(_pitch)) * 0.65 + 0.18, 0.18, 0.78)
	draw_set_transform(center + Vector2(0.0, 118.0 * _zoom * cos(_pitch)), 0.0, Vector2(1.0, ring_sy))
	draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 48, Color(r_col.r, r_col.g, r_col.b, 0.34 * alpha), 2.0)
	draw_arc(Vector2.ZERO, ring_r * 0.78, 0.0, TAU, 36, Color(0.75, 0.78, 0.84, 0.20 * alpha), 1.2)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 4. 16x ULTRA-HD 144-LAYER PSEUDO-3D SPRITE STACK (TRUE T * S_screen * R_yaw Matrix — ZERO scanline gaps!)
	var sw := float(_tex.get_width()) / float(_slices)
	var sh := float(_tex.get_height())
	var dst := Rect2(-sw * 0.5, -sh * 0.5, sw, sh)
	var base_sc := 3.05 * _zoom * lerpf(0.68, 1.0, clampf(prog, 0.0, 1.08))
	var cos_p := cos(_pitch)
	var sin_p := sin(_pitch)
	var step_y := (0.62 if is_tape else 1.78) * _zoom * cos_p * lerpf(0.7, 1.0, clampf(prog, 0.0, 1.0))
	var slice_sy := maxf(0.56, absf(sin_p)) * base_sc
	var half_layers := float(_slices - 1) * 0.5

	# Precompute exact screen-space foreshortened rotation basis: rotate by _yaw FIRST, THEN squash in screen-Y!
	var rot_xf := Transform2D(_yaw, Vector2.ZERO)
	var squash_xf := Transform2D(Vector2(base_sc, 0.0), Vector2(0.0, slice_sy), Vector2.ZERO)
	var slice_basis := squash_xf * rot_xf

	# Upright (pitch >= 0): draw 0 -> 95 (cap on top). Flipped-base (pitch < 0): draw 95 -> 0 (base kiln mark on top!).
	var start_i := 0 if _pitch >= 0.0 else (_slices - 1)
	var end_i := _slices if _pitch >= 0.0 else -1
	var dir_i := 1 if _pitch >= 0.0 else -1
	var cur_i := start_i
	while cur_i != end_i:
		var src := Rect2(float(cur_i) * sw, 0.0, sw, sh)
		var y_off := (float(cur_i) - half_layers) * step_y
		var lp := center + Vector2(0.0, -y_off)
		var v_f := float(cur_i) / float(_slices - 1)
		var lit := lerpf(0.88, 1.04, v_f if _pitch >= 0.0 else (1.0 - v_f))
		var xf := Transform2D(slice_basis.x, slice_basis.y, lp)
		draw_set_transform_matrix(xf)
		draw_texture_rect_region(_tex, dst, src, Color(lit, lit, lit, alpha))
		cur_i += dir_i
	draw_set_transform_matrix(Transform2D.IDENTITY)

	# 5. Top Title Plaque: Rarity Badge + Item Name + Reference Value (NO real/fake spoiler!)
	var top_y := 52.0
	var badge_txt := "【盒式磁带】" if is_tape else "【%s收藏品】" % String(rdef.label)
	var bsz := _font.get_string_size(badge_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 13)
	var nsz := _font.get_string_size(_item_name, HORIZONTAL_ALIGNMENT_CENTER, -1, 20)
	draw_string(_font, Vector2(vp.x * 0.5 - bsz.x * 0.5, top_y), badge_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(r_col.r, r_col.g, r_col.b, alpha))
	draw_string(_font, Vector2(vp.x * 0.5 - nsz.x * 0.5, top_y + 26.0), _item_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.96, 0.95, 0.92, alpha))
	var val_txt := "双轴磁带 · 使用磁带随身听播放" if is_tape else "市面参考价：¥%d   ·   真伪需自行甄别（售出时检验）" % _base_value
	var vsz := _font.get_string_size(val_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
	draw_string(_font, Vector2(vp.x * 0.5 - vsz.x * 0.5, top_y + 48.0), val_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.84, 0.80, 0.68, 0.92 * alpha))

	# 6. Angle readout & tactile hint at bottom
	var face_hint := "正标面"
	var deg_y := rad_to_deg(_yaw)
	if _pitch > 0.85:
		face_hint = "顶盖封口"
	elif _pitch < -0.75:
		face_hint = "瓶底窑印"
	elif absf(deg_y) > 135.0:
		face_hint = "背标防伪区"
	elif absf(deg_y) > 45.0:
		face_hint = "侧面 / 丝带"
	if is_tape:
		face_hint = "背面" if _pitch < 0.0 else "标签与卷轴"
	var interaction_hint := "左键拖拽旋转 · 滚轮缩放" if not _allow_flip else "左键拖拽 360° 翻转检视 · 滚轮缩放"
	var tip_txt := "当前视角：%s   |   %s" % [face_hint, interaction_hint]
	var tsz := _font.get_string_size(tip_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
	draw_string(_font, Vector2(vp.x * 0.5 - tsz.x * 0.5, vp.y - 98.0), tip_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.76, 0.80, 0.86, 0.90 * alpha))

	# 7. Reusable 8-Layer 3D Mechanical Switch Buttons ("翻看瓶底" & "重置视角" & "收起")
	var btn_y := vp.y - 54.0
	var flip_c := Vector2(vp.x * 0.5 - 148.0, btn_y)
	var reset_c := Vector2(vp.x * 0.5 - (0.0 if _allow_flip else 74.0), btn_y)
	var close_c := Vector2(vp.x * 0.5 + (148.0 if _allow_flip else 74.0), btn_y)
	_reset_rect = Rect2(reset_c - Vector2(64.0, 22.0), Vector2(128.0, 44.0))
	_close_rect = Rect2(close_c - Vector2(64.0, 22.0), Vector2(128.0, 44.0))
	if _allow_flip:
		_flip_rect = Rect2(flip_c - Vector2(64.0, 22.0), Vector2(128.0, 44.0))
		var flip_lbl := "正放酒瓶" if _flipped_base else "翻看瓶底"
		StackedButtonHelper.draw_button(self, _font, _flip_rect, flip_lbl, {"hover": 1.0 if _flip_rect.has_point(_mouse_pos) else 0.0, "press": _flip_press}, true, r_col, alpha)
	StackedButtonHelper.draw_button(self, _font, _reset_rect, "重置视角", {"hover": 1.0 if _reset_rect.has_point(_mouse_pos) else 0.0, "press": _reset_press}, true, Color(0.98, 0.88, 0.54), alpha)
	StackedButtonHelper.draw_button(self, _font, _close_rect, "收起", {"hover": 1.0 if _close_rect.has_point(_mouse_pos) else 0.0, "press": _close_press}, true, Color(0.98, 0.88, 0.54), alpha)
