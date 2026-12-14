class_name CassetteDeck
extends Node

const PLAYER := "cassette_player"
const RED := "cassette_red"
const BLUE := "cassette_blue"
const HOME := "cassette_home"
const ASH := "cassette_ash"
const ELEGY := "cassette_elegy"
const NEON := "cassette_neon"
const ALLEY := "cassette_alley"
const MIST := "cassette_mist"
const FERRY := "cassette_ferry"
const REQUIEM := "cassette_requiem"
const GUOFENG := "cassette_guofeng"
const MANDOPOP := "cassette_mandopop"
const COUNTRY := "cassette_country"
const BLUES := "cassette_blues"
const JPOP := "cassette_jpop"
const ANIME := "cassette_anime"
const BODY := preload("res://assets/sprites/cassette_body.png")
const LID := preload("res://assets/sprites/cassette_lid.png")
const RED_TAPE := preload("res://assets/sprites/cassette_tape_red.png")
const BLUE_TAPE := preload("res://assets/sprites/cassette_tape_blue.png")
const HOME_TAPE := preload("res://assets/sprites/cassette_tape_home.png")
const ASH_TAPE := preload("res://assets/sprites/cassette_tape_ash.png")
const ELEGY_TAPE := preload("res://assets/sprites/cassette_tape_elegy.png")
const NEON_TAPE := preload("res://assets/sprites/cassette_tape_neon.png")
const ALLEY_TAPE := preload("res://assets/sprites/cassette_tape_alley.png")
const MIST_TAPE := preload("res://assets/sprites/cassette_tape_mist.png")
const FERRY_TAPE := preload("res://assets/sprites/cassette_tape_ferry.png")
const REQUIEM_TAPE := preload("res://assets/sprites/cassette_tape_requiem.png")
const GUOFENG_TAPE := preload("res://assets/sprites/cassette_tape_guofeng.png")
const MANDOPOP_TAPE := preload("res://assets/sprites/cassette_tape_mandopop.png")
const COUNTRY_TAPE := preload("res://assets/sprites/cassette_tape_country.png")
const BLUES_TAPE := preload("res://assets/sprites/cassette_tape_blues.png")
const JPOP_TAPE := preload("res://assets/sprites/cassette_tape_jpop.png")
const ANIME_TAPE := preload("res://assets/sprites/cassette_tape_anime.png")
const RED_TRACK := preload("res://assets/audio/mix/cassette_red.wav")
const BLUE_TRACK := preload("res://assets/audio/mix/cassette_blue.wav")
const CLICK := preload("res://assets/audio/mix/cassette_click.wav")
const LATCH := preload("res://assets/audio/mix/cassette_latch.wav")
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
var score := preload("res://scripts/adaptive_score.gd").new()
var _music := AudioStreamPlayer.new()
var _previous := AudioStreamPlayer.new()
var _swap_time := 0.0
var _previous_id := ""
var _loop_count := 0
const SWAP_SECONDS := 1.65
var _mechanism := preload("res://scripts/voice_pool.gd").new()
var _badge := Control.new()
var _slot_indicator := Control.new()
var _slot_shown := false
var _slot_vis_t := 0.0
var _slot_vis_vel := 0.0
var _slot_anchor := Vector2.ZERO
var _slot_cur_anchor := Vector2.ZERO
var _slot_anchor_ready := false

static func is_tape(id: String) -> bool:
	return id in [RED, BLUE, HOME, ASH, ELEGY, NEON, ALLEY, MIST, FERRY, REQUIEM, GUOFENG, MANDOPOP, COUNTRY, BLUES, JPOP, ANIME]


static func title_for(id: String) -> String:
	match id:
		ELEGY: return "余烬挽歌"
		NEON: return "霓虹停电夜"
		ALLEY: return "旧弄堂的夏天"
		MIST: return "铁轨尽头的雾"
		FERRY: return "末班渡轮"
		REQUIEM: return "焚城史诗"
		GUOFENG: return "山河月明"
		MANDOPOP: return "风吹老磁带"
		COUNTRY: return "尘土公路"
		BLUES: return "锈铁酒馆"
		JPOP: return "东京末班电车"
		ANIME: return "破晓之翼"
		ASH: return "无人归来"
		HOME: return "回家以前"
		RED: return "弄堂晚班"
		_: return "雨后末班车"


static func name_for(id: String) -> String:
	return "银灰磁带随身听" if id == PLAYER else "磁带 · " + title_for(id)


static func icon_for(id: String) -> Texture2D:
	match id:
		PLAYER: return preload("res://assets/sprites/cassette_player_inventory.png")
		RED: return preload("res://assets/sprites/cassette_tape_red_inventory.png")
		BLUE: return preload("res://assets/sprites/cassette_tape_blue_inventory.png")
		HOME: return preload("res://assets/sprites/cassette_tape_home_inventory.png")
		ASH: return preload("res://assets/sprites/cassette_tape_ash_inventory.png")
		ELEGY: return preload("res://assets/sprites/cassette_tape_elegy_inventory.png")
		NEON: return preload("res://assets/sprites/cassette_tape_neon_inventory.png")
		ALLEY: return preload("res://assets/sprites/cassette_tape_alley_inventory.png")
		MIST: return preload("res://assets/sprites/cassette_tape_mist_inventory.png")
		FERRY: return preload("res://assets/sprites/cassette_tape_ferry_inventory.png")
		REQUIEM: return preload("res://assets/sprites/cassette_tape_requiem_inventory.png")
		GUOFENG: return preload("res://assets/sprites/cassette_tape_guofeng_inventory.png")
		MANDOPOP: return preload("res://assets/sprites/cassette_tape_mandopop_inventory.png")
		COUNTRY: return preload("res://assets/sprites/cassette_tape_country_inventory.png")
		BLUES: return preload("res://assets/sprites/cassette_tape_blues_inventory.png")
		JPOP: return preload("res://assets/sprites/cassette_tape_jpop_inventory.png")
		ANIME: return preload("res://assets/sprites/cassette_tape_anime_inventory.png")
	return null


static func world_icon(id: String) -> Texture2D:
	match id:
		PLAYER: return preload("res://assets/sprites/cassette_player_world.png")
		RED: return preload("res://assets/sprites/cassette_tape_red_world.png")
		BLUE: return preload("res://assets/sprites/cassette_tape_blue_world.png")
		HOME: return preload("res://assets/sprites/cassette_tape_home_world.png")
		ASH: return preload("res://assets/sprites/cassette_tape_ash_world.png")
		ELEGY: return preload("res://assets/sprites/cassette_tape_elegy_world.png")
		NEON: return preload("res://assets/sprites/cassette_tape_neon_world.png")
		ALLEY: return preload("res://assets/sprites/cassette_tape_alley_world.png")
		MIST: return preload("res://assets/sprites/cassette_tape_mist_world.png")
		FERRY: return preload("res://assets/sprites/cassette_tape_ferry_world.png")
		REQUIEM: return preload("res://assets/sprites/cassette_tape_requiem_world.png")
		GUOFENG: return preload("res://assets/sprites/cassette_tape_guofeng_world.png")
		MANDOPOP: return preload("res://assets/sprites/cassette_tape_mandopop_world.png")
		COUNTRY: return preload("res://assets/sprites/cassette_tape_country_world.png")
		BLUES: return preload("res://assets/sprites/cassette_tape_blues_world.png")
		JPOP: return preload("res://assets/sprites/cassette_tape_jpop_world.png")
		ANIME: return preload("res://assets/sprites/cassette_tape_anime_world.png")
	return null


static func icon_slices(id: String) -> int:
	return 4 if id == PLAYER else 3


static func world_slices(id: String) -> int:
	return 2 if id == PLAYER else 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music.volume_db = 0.0
	_music.bus = &"Music"
	add_child(_music)
	_mechanism.setup(self, 3)
	_previous.bus = &"Music"
	add_child(_previous)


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
	_mechanism.play(stream, -8.0, 0.024)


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
	if not owned and (playing or _music.stream_paused or rewind_left > 0.0):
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
	rewind_left = maxf(0.0, rewind_left - delta)
	if _music.has_stream_playback():
		var loops := _music.get_stream_playback().get_loop_count()
		if loops > _loop_count:
			# The mechanism rewinds while the synchronized audio wraps in place.
			rewind_left = REWIND_TIME
		_loop_count = loops
		score.advance(delta, _music.get_playback_position())
	if _swap_time > 0.0:
		_swap_time = maxf(0.0, _swap_time - delta)
		var angle := smoothstep(0.0, 1.0, 1.0 - _swap_time / SWAP_SECONDS) * PI * .5
		_music.volume_linear = maxf(.00001, sin(angle))
		_previous.volume_linear = maxf(.00001, cos(angle))
		if _swap_time == 0.0:
			_clear_previous()
	_badge.queue_redraw()


func _clear_previous() -> void:
	_previous.stop()
	_previous.stream_paused = false
	_previous.stream = null
	_previous_id = ""
	_swap_time = 0.0


func _stop() -> void:
	playing = false
	rewind_left = 0.0
	_clear_previous()
	_music.stop()
	_music.stream_paused = false
	_music.volume_db = 0.0
	_loop_count = 0
	_badge.queue_redraw()


func load_tape(id: String, from: Vector2) -> void:
	assert(is_tape(id))
	_drop_from = from
	insertion_left = 0.47
	_sound(CLICK)
	if playing and id == loaded_id:
		return
	if playing:
		var reverse := _swap_time > 0.0 and _previous_id == id
		var old := _music
		_music = _previous
		_previous = old
		_previous_id = loaded_id
		rewind_left = 0.0
		if reverse:
			_swap_time = maxf(.001, SWAP_SECONDS - _swap_time)
			score.resume_album(id, _music.stream)
		else:
			_swap_time = SWAP_SECONDS
			_music.stream = score.album(id)
			_music.volume_db = -100.0
			_music.play()
		_loop_count = _music.get_stream_playback().get_loop_count() if _music.has_stream_playback() else 0
	else:
		_stop()
		_music.stream = score.album(id)
	loaded_id = id


func eject() -> void:
	_stop()
	loaded_id = ""
	_music.stream = null
	score.stream = null
	_press = 1.0
	_lid_velocity += 5.0
	_sound(LATCH)


func toggle_play() -> void:
	if loaded_id.is_empty() or insertion_left > 0.0 or not _has_player:
		return
	_press = 1.0
	if playing:
		playing = false
		_music.stream_paused = true
		if _swap_time > 0.0:
			_previous.stream_paused = true
	else:
		playing = true
		if _music.stream_paused:
			_music.stream_paused = false
			if _swap_time > 0.0:
				_previous.stream_paused = false
		else:
			score.snap()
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
		_stack(canvas, {RED: RED_TAPE, BLUE: BLUE_TAPE, HOME: HOME_TAPE, ASH: ASH_TAPE, ELEGY: ELEGY_TAPE, NEON: NEON_TAPE, ALLEY: ALLEY_TAPE, MIST: MIST_TAPE, FERRY: FERRY_TAPE, REQUIEM: REQUIEM_TAPE, GUOFENG: GUOFENG_TAPE, MANDOPOP: MANDOPOP_TAPE, COUNTRY: COUNTRY_TAPE, BLUES: BLUES_TAPE, JPOP: JPOP_TAPE, ANIME: ANIME_TAPE}[visible_tape], 6, TAPE_SIZE, 2.0, tint, false, offset)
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
		canvas.draw_string(GameFonts.ui(), _origin() + Vector2(-52, 115), "松手装入磁带", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.91, 0.83, 0.58, a))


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
	if loaded_id == ASH:
		accent = Color("#88b8a7")
	elif loaded_id == HOME:
		accent = Color("#d59c46")
	_badge.draw_rect(Rect2(0, 0, 39, 25), Color("#404c4a"))
	_badge.draw_rect(Rect2(2, 2, 35, 21), accent)
	_badge.draw_rect(Rect2(6, 8, 27, 10), Color("#252e2d"))
	for x in [13.0, 26.0]:
		_draw_reel(_badge, Vector2(x, 13), 4.2, 1.0)
	var text: String = title_for(loaded_id) + "  ·  " + ("倒带" if rewind_left > 0.0 else ("留白" if score.presence < .01 else score.LABELS[score.mood]))
	_badge.draw_string(GameFonts.ui(), Vector2(45, 17), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#e3dcca"))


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
