class_name CassetteDeck
extends Node

const PLAYER := "cassette_player"
const RED := "cassette_red"
const BLUE := "cassette_blue"
const BODY := preload("res://assets/sprites/cassette_body.png")
const LID := preload("res://assets/sprites/cassette_lid.png")
const RED_TAPE := preload("res://assets/sprites/cassette_tape_red.png")
const BLUE_TAPE := preload("res://assets/sprites/cassette_tape_blue.png")
const RED_TRACK := preload("res://assets/audio/cassette_red.wav")
const BLUE_TRACK := preload("res://assets/audio/cassette_blue.wav")
const CLICK := preload("res://assets/audio/cassette_click.wav")
const LATCH := preload("res://assets/audio/cassette_latch.wav")
const REWIND_TIME := 0.83
const PLAY_KEY := Vector3(8, -31, 5)
const EJECT_KEY := Vector3(29, -31, 5)
const KEY_SIZE := Vector2(32, 18)
const HINGE := Vector3(0, 28, 3)
const BOX := Vector2(82, 60)
const TAPE_SIZE := Vector2(60, 38)

var loaded_id := ""
var playing := false
var rewind_left := 0.0
var lid_open := 0.0
var panel_open := 0.0
var insertion_left := 0.0
var _panel_velocity := 0.0
var _lid_velocity := 0.0
var _press := 0.0
var _reel := 0.0
var _tilt := Vector2.ZERO
var _center := Vector2.ZERO
var _drop_from := Vector2.ZERO
var _pointer := Vector2.ZERO
var _viewport := Vector2(1280.0, 720.0)
var _drag_id := ""
var _has_player := false
var _music := AudioStreamPlayer.new()
var _mechanism := AudioStreamPlayer.new()
var _badge := Control.new()
var _slot_indicator := Control.new()
var _slot_shown := false
var _slot_vis_t := 0.0
var _slot_vis_vel := 0.0
var _slot_anchor := Vector2.ZERO
var _slot_cur_anchor := Vector2.ZERO
var _slot_anchor_ready := false

static func is_tape(id: String) -> bool:
	return id == RED or id == BLUE


static func title_for(id: String) -> String:
	return "弄堂晚班" if id == RED else "雨后末班车"


static func name_for(id: String) -> String:
	return "银灰磁带随身听" if id == PLAYER else "磁带 · " + title_for(id)


static func icon_for(id: String) -> Texture2D:
	match id:
		PLAYER: return preload("res://assets/sprites/cassette_player_inventory.png")
		RED: return preload("res://assets/sprites/cassette_tape_red_inventory.png")
		BLUE: return preload("res://assets/sprites/cassette_tape_blue_inventory.png")
	return null


static func world_icon(id: String) -> Texture2D:
	match id:
		PLAYER: return preload("res://assets/sprites/cassette_player_world.png")
		RED: return preload("res://assets/sprites/cassette_tape_red_world.png")
		BLUE: return preload("res://assets/sprites/cassette_tape_blue_world.png")
	return null


static func icon_slices(id: String) -> int:
	return 4 if id == PLAYER else 3


static func world_slices(id: String) -> int:
	return 2 if id == PLAYER else 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music.volume_db = 2.0
	_mechanism.volume_db = -14.0
	add_child(_music)
	add_child(_mechanism)
	_music.finished.connect(_start_rewind)


func attach_badge(hud: Node) -> void:
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.draw.connect(_draw_badge)
	hud.add_child(_badge)
	_badge.position = Vector2(27, 48)
	_slot_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slot_indicator.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_slot_indicator.draw.connect(_draw_slot_indicator)
	hud.add_child(_slot_indicator)


func set_slot_indicator(is_shown: bool, slot_anchor: Vector2) -> void:
	_slot_shown = is_shown and not loaded_id.is_empty()
	if slot_anchor != Vector2.ZERO:
		_slot_anchor = slot_anchor


func _sound(stream: AudioStream) -> void:
	_mechanism.stream = stream
	_mechanism.play()


func tick_inventory(delta: float, inventory_open: bool, owned: bool, drag_id: String, pointer: Vector2, viewport: Vector2, beside_container := false) -> void:
	var dt := minf(delta, 0.035)
	_has_player = owned
	_drag_id = drag_id if is_tape(drag_id) else ""
	_pointer = pointer
	_center = viewport * Vector2(0.205 if beside_container else 0.375, 0.58)
	_viewport = viewport
	var show := inventory_open and owned and (not _drag_id.is_empty() or not loaded_id.is_empty() or insertion_left > 0.0)
	var panel_target := 1.0 if show else 0.0
	_panel_velocity = UiSpring.step_velocity(panel_open, _panel_velocity, panel_target, 195.0, 17.0, dt)
	panel_open = clampf(panel_open + _panel_velocity * dt, 0.0, 1.14)
	var lid_target := 1.0 if show and (not _drag_id.is_empty() or insertion_left > 0.18) else 0.0
	_lid_velocity = UiSpring.step_velocity(lid_open, _lid_velocity, lid_target, 160.0, 15.0, dt)
	lid_open = clampf(lid_open + _lid_velocity * dt, 0.0, 1.12)
	var target_tilt := ((pointer - _center) / Vector2(370, 340)).clamp(Vector2(-1, -1), Vector2.ONE)
	_tilt = _tilt.lerp(target_tilt, 1.0 - exp(-12.0 * dt))
	if insertion_left > 0.0:
		var before := insertion_left
		insertion_left = maxf(0, insertion_left - dt)
		if before > 0.18 and insertion_left <= 0.18:
			_sound(LATCH)
	if not owned and playing:
		_stop()
	_press = move_toward(_press, 0.0, dt * 6.5)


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
	elif _slot_indicator.visible:
		_slot_indicator.queue_redraw()
	if not playing:
		return
	_reel = fposmod(_reel + delta * (-28.0 if rewind_left > 0.0 else 7.0), TAU)
	if rewind_left > 0.0:
		rewind_left = maxf(0.0, rewind_left - delta)
		if rewind_left == 0.0 and _has_player:
			_music.play()
	_badge.queue_redraw()


func _start_rewind() -> void:
	if playing and not loaded_id.is_empty():
		rewind_left = REWIND_TIME


func _stop() -> void:
	playing = false
	rewind_left = 0.0
	_music.stop()
	_badge.queue_redraw()


func load_tape(id: String, from: Vector2) -> void:
	assert(is_tape(id))
	_stop()
	loaded_id = id
	_drop_from = from
	insertion_left = 0.47
	_music.stream = RED_TRACK if id == RED else BLUE_TRACK
	_sound(CLICK)


func eject() -> void:
	_stop()
	loaded_id = ""
	_press = 1.0
	_lid_velocity += 5.0
	_sound(LATCH)


func toggle_play() -> void:
	if loaded_id.is_empty() or insertion_left > 0.0 or not _has_player:
		return
	_press = 1.0
	if playing:
		_stop()
	else:
		playing = true
		_music.play()
	_sound(CLICK)
	_badge.queue_redraw()


func _origin() -> Vector2:
	return _center + Vector2(-65.0 * (1.0 - panel_open), 17.0 * (1.0 - panel_open))


func _project(point: Vector3) -> Vector2:
	var radial := UiStackDraw.radial_tilt_angles(_center, _viewport, 0.28, 0.06)
	var pose := Basis(Vector3.BACK, _tilt.x * 0.10) * Basis(Vector3.UP, radial.x + _tilt.x * 0.32) * Basis(Vector3.RIGHT, -0.29 + radial.y + _tilt.y * 0.24)
	var result := pose * point
	return _origin() + Vector2(result.x, result.y) * (2.25 * (0.80 + 0.20 * panel_open))


func accepts_tape(pointer: Vector2) -> bool:
	if not _has_player or _drag_id.is_empty() or panel_open < 0.18 or insertion_left > 0.0:
		return false
	var slot := PackedVector2Array([
		_project(Vector3(-34, -22, 3)), _project(Vector3(34, -22, 3)),
		_project(Vector3(34, 22, 3)), _project(Vector3(-34, 22, 3)),
	])
	return Geometry2D.is_point_in_polygon(pointer, slot)


func button_at(pointer: Vector2) -> String:
	if panel_open < 0.45 or not _has_player or loaded_id.is_empty() or insertion_left > 0 or not _drag_id.is_empty():
		return ""
	if _key_rect(PLAY_KEY).grow(3.0).has_point(pointer):
		return "play"
	if _key_rect(EJECT_KEY).grow(3.0).has_point(pointer):
		return "eject"
	return ""


func _key_rect(key: Vector3) -> Rect2:
	var pos := _project(key) + Vector2(0, _press * 2.0)
	return Rect2(pos - KEY_SIZE * 0.5, KEY_SIZE)


func _stack(canvas: CanvasItem, texture: Texture2D, count: int, size: Vector2, depth: float, tint: Color, hinged := false, offset := Vector2.ZERO) -> void:
	var half := size * 0.5
	for i in count:
		var thickness := depth * float(i) / float(maxi(1, count - 1))
		var points := PackedVector2Array()
		for point in [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)]:
			var p := Vector3(point.x, point.y, thickness + (HINGE.z if hinged else 0.0))
			if hinged:
				p = HINGE + (p - HINGE).rotated(Vector3.RIGHT, -1.93 * lid_open)
			points.append(_project(p) + offset)
		if absf((points[1] - points[0]).cross(points[3] - points[0])) <= 0.002:
			continue
		var u0 := (float(i) + 0.005) / float(count)
		var u1 := (float(i + 1) - 0.005) / float(count)
		var uvs := PackedVector2Array([Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, 1), Vector2(u0, 1)])
		canvas.draw_polygon(points, PackedColorArray([tint]), uvs, texture)


func draw_showcase(canvas: CanvasItem, alpha: float) -> void:
	if panel_open < 0.023:
		return
	var a := alpha * clampf(panel_open, 0.0, 1.0)
	var tint := Color(1, 1, 1, a)
	canvas.draw_set_transform(Vector2.ZERO)
	canvas.draw_circle(_origin() + Vector2(7, 21), 69, Color(0.02, 0.03, 0.034, a * 0.25))
	_stack(canvas, BODY, 10, BOX, 3.0, tint)
	var visible_tape := loaded_id
	var offset := Vector2.ZERO
	if insertion_left > 0.0:
		var t := smoothstep(0.0, 0.29, insertion_left - 0.18)
		offset = (_drop_from - _project(Vector3.ZERO)) * t
		offset.y += sin(t * PI) * -15.0
	elif accepts_tape(_pointer):
		visible_tape = _drag_id
		offset = (_pointer - _project(Vector3.ZERO)) * 0.20
	if not visible_tape.is_empty():
		_stack(canvas, RED_TAPE if visible_tape == RED else BLUE_TAPE, 6, TAPE_SIZE, 2.0, tint, false, offset)
		for x in [-15.0, 15.0]:
			_draw_reel(canvas, _project(Vector3(x, -1, 2.15)) + offset, 6.2, a)
	_stack(canvas, LID, 4, BOX, 2.0, tint, true)
	for key in [PLAY_KEY, EJECT_KEY]:
		var key_rect := _key_rect(key)
		var pos := key_rect.get_center()
		canvas.draw_rect(key_rect.grow(1.0), Color(0.19, 0.24, 0.25, a))
		canvas.draw_rect(key_rect, Color(0.56, 0.65, 0.63, a))
		var c := Color(0.18, 0.23, 0.23, a)
		if key == PLAY_KEY:
			canvas.draw_colored_polygon(PackedVector2Array([pos + Vector2(-4, -5), pos + Vector2(-4, 5), pos + Vector2(6, 0)]), c)
		else:
			canvas.draw_line(pos + Vector2(-5, 4), pos + Vector2(5, 4), c, 2.0)
			canvas.draw_line(pos + Vector2(-5, 0), pos + Vector2(0, -5), c, 2.0)
			canvas.draw_line(pos + Vector2(0, -5), pos + Vector2(5, 0), c, 2.0)
	if accepts_tape(_pointer):
		canvas.draw_string(ThemeDB.fallback_font, _origin() + Vector2(-52, 115), "松手装入磁带", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.91, 0.83, 0.58, a))


func _draw_reel(canvas: CanvasItem, center: Vector2, radius: float, alpha: float) -> void:
	canvas.draw_circle(center, radius, Color(0.18, 0.23, 0.23, alpha))
	canvas.draw_arc(center, radius - 0.8, 0.0, TAU, 16, Color(0.70, 0.75, 0.69, alpha), 1.2)
	for i in 3:
		var p := center + Vector2.RIGHT.rotated(_reel + i * TAU / 3.0) * (radius * 0.61)
		canvas.draw_circle(p, 1.1, Color(0.73, 0.72, 0.62, alpha))


func _draw_badge() -> void:
	if not playing:
		return
	var accent := Color("#a56553") if loaded_id == RED else Color("#647f91")
	_badge.draw_rect(Rect2(0, 0, 39, 25), Color("#404c4a"))
	_badge.draw_rect(Rect2(2, 2, 35, 21), accent)
	_badge.draw_rect(Rect2(6, 8, 27, 10), Color("#252e2d"))
	for x in [13.0, 26.0]:
		_draw_reel(_badge, Vector2(x, 13), 4.2, 1.0)
	var text := title_for(loaded_id) + ("  ·  倒带" if rewind_left > 0.0 else "")
	_badge.draw_string(ThemeDB.fallback_font, Vector2(45, 17), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#e3dcca"))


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
	_slot_indicator.draw_circle(c + Vector2(0.0, 3.0), 16.0 * sc, Color(0.02, 0.03, 0.04, 0.32 * a))
	UiStackDraw.draw_icon(_slot_indicator, tex, slices, c, 2.25 * sc, 0.0, 1.15 * sc, Color(1.0, 1.0, 1.0, a))
