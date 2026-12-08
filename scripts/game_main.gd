extends Node2D

# Lean orchestrator connecting WorldData, StackRenderer2D, LightLayer2D,
# CrowdSystem, CombatSystem and HudController.

const SHADER_TILT := preload("res://shaders/tilt_shift.gdshader")
const SHADER_AIM_MASK := preload("res://shaders/aim_cone_mask.gdshader")
const SHADER_GROUND := preload("res://shaders/ground_lighting.gdshader")
const WEAPON_IDS := ["revolver", "pistol", "rifle", "shotgun", "smg"]
const SFX_PICKUP := preload("res://assets/audio/pickup.wav")
const SFX_DOOR := preload("res://assets/audio/door_open.wav")

static var peaceful_reset := false
static var saved_view := {}

var world := WorldData.new()
var crowd := CrowdSystem.new()
var combat := CombatSystem.new()
var rv := RvSystem.new()
var hud := HudController.new()
var _rv_view := RvInteriorView.new()

var _ground := Sprite2D.new()
var _shop_floor := Sprite2D.new()
var _ground_mat := ShaderMaterial.new()
var _renderer := StackRenderer2D.new()
var _light_layer := LightLayer2D.new()
var _camera := Camera2D.new()
var _tilt_mat := ShaderMaterial.new()
var _aim_mask_mat := ShaderMaterial.new()
var _shop_roof_alpha := 1.0

# Camera & view
var _cam_angle := 0.0
var _cam_zoom := 2.95
var _zoom_goal := 2.95
var _cam_pos := Vector2(-34.0, -34.0)
var _shake := 0.0
var _shake_dir := Vector2.ZERO
var _hitstop := 0.0

# Clock & atmosphere
var _hour := 16.58
var _night_mix := 0.12
var _clock_paused := false
var _gust := false
var _elapsed := 0.0
var _blur_enabled := true
var _leaves: Array[Dictionary] = []

# Player state (split upper/lower body for independent movement & mouse aim!)
var player_pos := Vector2(-34.0, -34.0)
var _player_vel := Vector2.ZERO
var _player_angle := 0.6       # Upper body / aim facing (tracks mouse)
var _lower_angle := 0.6        # Lower body / legs facing (tracks movement direction)
var _player_anim_t := 0.0
var _player_row := 0           # Lower body animation row
var _upper_row := 0            # Upper body animation row
var _interact_t := 0.0         # Universal upper-body interact reach timer
var _interact_angle := 0.0     # Target angle during interact reach
var _bag_open_delay := 0.0     # Pre-open character rummaging animation timer
var _player_lean := Vector2.ZERO
var _player_squash := Vector2.ONE
var _wear_bag_squash := Vector2.ONE
var _player_flash := 0.0
var _player_spacing := 1.0
var _speed_mode := 2
var model_index := 0
var health := 100
var stress := 12.0
var infection := 0.0
var bag := 0
var has_revolver := false
var has_flashlight := false
var flashlight_on := false
var flashlight_has_battery := false
var flashlight_battery := 0.0
var _dead := false
var _immunity := 0.0

# Action state machine (Anticipation -> Burst -> Recovery)
var _action_name := ""
var _action_t := 0.0
var _action_dur := 0.0
var _action_dir := Vector2.RIGHT
var _action_hit_done := false

# Input & interaction
var _aiming := false
var _aim_focus := 0.0          # Smooth 0.0 (120 deg hip) -> 1.0 (45 deg focused aim)
var _aim_mask_alpha := 0.0     # Smooth fade for peripheral dark sector mask
var _held := false
var _has_pointer := false
var _inventory_open := false
var _door_angle := 0.0
var _hovered_interact: Dictionary = {}
var _active_search: Dictionary = {}

# Pre-allocated draw buffers (zero GC churn per frame)
var _draw_items: Array[Dictionary] = []
var _light_items: Array[Dictionary] = []
var _flying_pickups: Array[Dictionary] = []


func _ready() -> void:
	_setup_input_actions()
	world.build_district()
	rv.setup()
	crowd.setup(world)

	_ground_mat.shader = SHADER_GROUND
	_ground.texture = WorldData.TEX_GROUND
	_ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ground.material = _ground_mat
	_ground.z_index = -100
	add_child(_ground)

	_shop_floor.texture = WorldData.TEX_SHOP_FLOOR
	_shop_floor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_shop_floor.material = _ground_mat
	_shop_floor.position = WorldData.SHOP_POS
	_shop_floor.z_index = -90
	add_child(_shop_floor)

	_renderer.z_index = 0
	add_child(_renderer)

	_light_layer.z_index = 20
	add_child(_light_layer)

	_rv_view.rv = rv
	_rv_view.z_index = 45
	add_child(_rv_view)

	_camera.ignore_rotation = false
	add_child(_camera)
	_camera.make_current()

	add_child(combat)
	combat.setup(world, crowd, _renderer)

	var post_layer := CanvasLayer.new()
	post_layer.layer = 1
	add_child(post_layer)
	_tilt_mat.shader = SHADER_TILT
	var tilt_rect := ColorRect.new()
	tilt_rect.material = _tilt_mat
	tilt_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tilt_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post_layer.add_child(tilt_rect)

	_aim_mask_mat.shader = SHADER_AIM_MASK
	var aim_rect := ColorRect.new()
	aim_rect.material = _aim_mask_mat
	aim_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	aim_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post_layer.add_child(aim_rect)

	add_child(hud)
	hud.action_key_pressed.connect(_trigger_key)
	hud.clock_pause_toggled.connect(func(): _clock_paused = not _clock_paused; _update_lighting())
	hud.clock_step_requested.connect(_advance_clock)
	hud.backpack_toggled.connect(_toggle_backpack)
	hud.hotbar.backpack_clicked.connect(_toggle_backpack)
	hud.hotbar.item_landed.connect(_on_hotbar_item_landed)
	hud.backpack.item_used.connect(_on_backpack_item_used)
	hud.backpack.item_dropped_to_world.connect(_on_backpack_item_dropped)
	hud.backpack.box_tapped.connect(func(opened: bool): combat.play_sfx(SFX_PICKUP, -2.5 if opened else -6.5, 0.12))
	hud.backpack.container_item_taken.connect(_on_container_item_taken)
	hud.backpack.container_item_stored.connect(_on_container_item_stored)
	hud.backpack.container_zone_revealed.connect(func(): combat.play_sfx(SFX_PICKUP, -3.5, 0.10))
	hud.backpack.try_load_revolver_cb = _try_manual_load_revolver
	hud.backpack.try_load_battery_cb = _try_load_battery_into_flashlight
	hud.quick_wheel.action_triggered.connect(_on_quick_wheel_action)
	hud.radio_menu.action_selected.connect(_on_radio_menu_action)

	for i in 56:
		_leaves.append({
			"pos": Vector2(randf_range(-420, 420), randf_range(-420, 420)),
			"z": randf_range(6.0, 36.0),
			"phase": randf_range(0.0, TAU),
			"col": Color(0.56, 0.42, 0.22, 0.85) if (i % 2 == 0) else Color(0.44, 0.34, 0.18, 0.85),
		})
	_renderer.leaves = _leaves

	if peaceful_reset and not saved_view.is_empty():
		player_pos = saved_view.point
		_player_angle = saved_view.facing
		_lower_angle = saved_view.facing
		_cam_angle = saved_view.yaw
		_cam_zoom = saved_view.zoom
		_zoom_goal = saved_view.zoom
		_hour = saved_view.hour
		_clock_paused = saved_view.paused
		_speed_mode = saved_view.speed
		_gust = saved_view.wind
		_blur_enabled = saved_view.blur
		model_index = saved_view.outfit
		saved_view.clear()

	crowd.populate_initial(player_pos, peaceful_reset)
	peaceful_reset = false

	_cam_pos = player_pos
	_camera.position = _cam_pos
	_camera.zoom = Vector2.ONE * _cam_zoom
	_camera.rotation = _cam_angle
	_update_lighting()


func _setup_input_actions() -> void:
	var bindings := {
		"walk_left": [KEY_A, KEY_LEFT],
		"walk_right": [KEY_D, KEY_RIGHT],
		"walk_up": [KEY_W, KEY_UP],
		"walk_down": [KEY_S, KEY_DOWN],
	}
	for action_name in bindings:
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		for code in bindings[action_name]:
			var ev := InputEventKey.new()
			ev.physical_keycode = code
			if not InputMap.action_has_event(action_name, ev):
				InputMap.action_add_event(action_name, ev)


func _trigger_key(code: int) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = true
	_unhandled_input(ev)


func _advance_clock(hours: float) -> void:
	_hour = fposmod(_hour + hours, 24.0)
	_update_lighting()


func _update_lighting() -> void:
	var sample := world.sample_lighting(_hour)
	RenderingServer.set_default_clear_color(sample.bg)
	_night_mix = sample.night_mix

	_renderer.sun_dir = sample.sun_dir
	_renderer.sun_color = sample.sun
	_renderer.ambient_color = sample.ambient
	_renderer.night_mix = _night_mix

	_tilt_mat.set_shader_parameter("blur_enabled", _blur_enabled)
	_tilt_mat.set_shader_parameter("night_mix", _night_mix)
	hud.update_clock(_hour, _clock_paused)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_has_pointer = true

	if event is InputEventKey and not event.echo:
		if event.physical_keycode == KEY_TAB:
			if event.pressed and not hud.backpack.is_open and not hud.radio_menu.is_open and not _dead:
				var xform := get_viewport().get_canvas_transform()
				hud.quick_wheel.open_wheel(xform * player_pos, hud.backpack.count_item_total("water"), combat.ammo[combat.selected], has_revolver)
			elif not event.pressed and hud.quick_wheel.is_open:
				hud.quick_wheel.release_and_close()
			return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			if rv.driving:
				player_pos = rv.exit_driving(world)
				return
			if hud.smartwatch.expanded:
				hud.smartwatch.close_closeup()
			elif hud.backpack.is_open:
				hud.backpack.close_bag()
			else:
				hud.radio_menu.toggle_radio(_blur_enabled)
			return
		if rv.driving:
			if event.physical_keycode == KEY_E:
				player_pos = rv.exit_driving(world)
				combat.play_sfx(SFX_DOOR, -4.0, 0.06)
			elif event.physical_keycode == KEY_F:
				rv.headlights_on = not rv.headlights_on
				combat.play_sfx(SFX_PICKUP, -7.0, 0.08)
			return
		if hud.radio_menu.is_open or hud.backpack.is_open or hud.smartwatch.expanded:
			return
		match event.physical_keycode:
			KEY_SPACE:
				_hour = 22.5 if (_hour >= 6.0 and _hour < 19.0) else 16.6
				_update_lighting()
			KEY_BRACKETLEFT:
				_advance_clock(-1.5)
			KEY_BRACKETRIGHT:
				_advance_clock(1.5)
			KEY_P:
				_clock_paused = not _clock_paused
				_update_lighting()
			KEY_1, KEY_2, KEY_3, KEY_4:
				hud.hotbar.select_slot(event.physical_keycode - KEY_1)
			KEY_MINUS:
				_zoom_goal = clampf(_zoom_goal - 0.35, 1.55, 5.5)
			KEY_EQUAL:
				_zoom_goal = clampf(_zoom_goal + 0.35, 1.55, 5.5)
			KEY_M:
				if not _dead:
					model_index = (model_index + 1) % WorldData.TEX_OUTFITS.size()
			KEY_C:
				if not _dead and _equipped_id() == "revolver":
					combat.switch_weapon()
			KEY_R:
				if not _dead and _equipped_id() == "revolver":
					_try_start_hotbar_reload()
			KEY_G:
				_blur_enabled = not _blur_enabled
				_update_lighting()
			KEY_F:
				_gust = not _gust
			KEY_I, KEY_B:
				_toggle_backpack()
			KEY_F3:
				hud.toggle_perf()
			KEY_U:
				crowd.queue_horde(16, 500)
			KEY_F8:
				crowd.stress_wave = true
				crowd.queue_horde(320, 500)
				_zoom_goal = 1.7
				hud.show_perf()
			KEY_N:
				saved_view = {
					"point": player_pos, "facing": _player_angle, "yaw": _cam_angle,
					"zoom": _cam_zoom, "hour": _hour, "paused": _clock_paused,
					"speed": _speed_mode, "wind": _gust, "blur": _blur_enabled, "outfit": model_index,
				}
				peaceful_reset = true
				get_tree().reload_current_scene.call_deferred()
			KEY_V: _start_action("roll", 0.36)
			KEY_H: _start_action("punch", 0.28)
			KEY_K: _start_action("kick", 0.34)
			KEY_T: _start_action("wave", 0.70)
			KEY_X:
				_dead = not _dead
				if not _dead:
					health = 100

	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			if event.pressed and not hud.backpack.is_open and not hud.radio_menu.is_open and not _dead:
				hud.quick_wheel.open_wheel(event.position, hud.backpack.count_item_total("water"), combat.ammo[combat.selected], has_revolver)
			elif not event.pressed and hud.quick_wheel.is_open:
				hud.quick_wheel.release_and_close()
			return
		if hud.radio_menu.is_open or hud.backpack.is_open or hud.quick_wheel.is_open:
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			if event.ctrl_pressed:
				_zoom_goal = clampf(_zoom_goal + 0.35, 1.55, 5.5)
			else:
				hud.hotbar.cycle_slot(-1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			if event.ctrl_pressed:
				_zoom_goal = clampf(_zoom_goal - 0.35, 1.55, 5.5)
			else:
				hud.hotbar.cycle_slot(1)
		elif event.button_index == MOUSE_BUTTON_RIGHT and not _dead:
			if rv.driving:
				if event.pressed:
					rv.headlights_on = not rv.headlights_on
					combat.play_sfx(SFX_PICKUP, -7.0, 0.08)
			elif _equipped_id() == "flashlight":
				if event.pressed:
					_toggle_flashlight()
			elif _is_weapon_equipped() and not rv.in_interior:
				_aiming = event.pressed
				if _aiming:
					_has_pointer = true
			elif not event.pressed:
				_aiming = false
		elif event.button_index == MOUSE_BUTTON_LEFT and not _dead:
			_has_pointer = true
			if event.pressed:
				if rv.driving:
					return
				if not _aiming and not _hovered_interact.is_empty():
					if _hovered_interact.in_range:
						do_interact(_hovered_interact)
				elif rv.in_interior:
					return
				elif _equipped_id() == "water":
					_use_equipped_water()
				else:
					_held = true
					try_fire()
			else:
				_held = false


func _start_action(kind: String, duration: float) -> void:
	if _dead and kind != "hit":
		return
	_action_name = kind
	_action_t = 0.0
	_action_dur = duration
	_action_hit_done = false
	_action_dir = Vector2.RIGHT.rotated(_player_angle)
	if kind == "roll":
		_immunity = maxf(_immunity, duration)
		_player_squash = Vector2(1.24, 0.78)
		_spawn_dust(player_pos, 6)
	elif kind == "hit":
		_player_flash = 0.85
		_shake = maxf(_shake, 3.5)
		_player_vel -= _action_dir * 48.0
	elif kind == "wave":
		crowd.alert(player_pos, 90.0, false)


func _equipped_id() -> String:
	return str(hud.hotbar.get_selected_item().id)


func _is_weapon_equipped() -> bool:
	return _equipped_id() in WEAPON_IDS


func _current_aim_half_rad() -> float:
	# Smooth ease-out curve from 120 deg total (60 deg half) -> 45 deg total (22.5 deg half)!
	var curve := 1.0 - pow(1.0 - clampf(_aim_focus, 0.0, 1.0), 2.4)
	return lerpf(deg_to_rad(60.0), deg_to_rad(22.5), curve)


func _on_hotbar_item_landed(_slot_idx: int, item_id: String) -> void:
	combat.play_sfx(SFX_PICKUP, -3.0, 0.08)
	if item_id == "revolver":
		has_revolver = true
		combat.play_sfx(CombatSystem.SFX_RELOADS[0], -7.0, 0.02)


func _toggle_backpack() -> void:
	if hud.radio_menu.is_open:
		return
	if hud.quick_wheel.is_open:
		hud.quick_wheel.release_and_close()
	if hud.backpack.is_open:
		_bag_open_delay = 0.0
		hud.backpack.close_bag()
		return
	if _bag_open_delay > 0.0:
		return
	# Seamless 2-stage montage: player character first hunches & rummages pack for 0.26s, then backpack swings open!
	_held = false
	_aiming = false
	_bag_open_delay = 0.26
	_interact_t = 0.36
	_interact_angle = _player_angle
	_player_squash = Vector2(1.12, 0.86)
	_player_lean = Vector2.RIGHT.rotated(_player_angle) * 0.95
	combat.play_sfx(SFX_PICKUP, -8.0, 0.06)


func _on_backpack_item_used(item_id: String) -> void:
	if item_id == "water":
		_consume_water_anywhere()


func _try_manual_load_revolver() -> bool:
	if combat.load_single_round():
		var xform := get_viewport().get_canvas_transform()
		var up_dir := Vector2.UP.rotated(_cam_angle)
		hud.spawn_float_toast(xform * (player_pos + up_dir * 26.0), "+1 发已压入弹巢", Color("f2d272"))
		return true
	return false


func _try_load_battery_into_flashlight() -> bool:
	if flashlight_has_battery and flashlight_battery >= 99.0:
		return false
	flashlight_has_battery = true
	flashlight_battery = 100.0
	combat.play_sfx(SFX_PICKUP, -3.5, 0.06)
	var xform := get_viewport().get_canvas_transform()
	var up_dir := Vector2.UP.rotated(_cam_angle)
	hud.spawn_float_toast(xform * (player_pos + up_dir * 26.0), "已装入电池 (100%)", Color("6ee89a"))
	return true


func _toggle_flashlight() -> void:
	if not flashlight_has_battery or flashlight_battery <= 0.0:
		flashlight_on = false
		combat.play_sfx(CombatSystem.SFX_RELOADS[0], -14.0, 0.25)
		var xform := get_viewport().get_canvas_transform()
		var up_dir := Vector2.UP.rotated(_cam_angle)
		hud.spawn_float_toast(xform * (player_pos + up_dir * 26.0), "手电筒未装电池或已耗尽", Color("e8846c"))
		return
	flashlight_on = not flashlight_on
	combat.play_sfx(SFX_PICKUP, -7.0, 0.08)


func _flashlight_active() -> bool:
	return (not _dead) and _equipped_id() == "flashlight" and flashlight_on and flashlight_has_battery and flashlight_battery > 0.0


func _segment_hits_rect(a: Vector2, b: Vector2, r: Rect2) -> bool:
	var d := b - a
	var t0 := 0.0
	var t1 := 1.0
	if absf(d.x) < 0.0001:
		if a.x < r.position.x or a.x > r.end.x:
			return false
	else:
		var inv_x := 1.0 / d.x
		var tx0 := (r.position.x - a.x) * inv_x
		var tx1 := (r.end.x - a.x) * inv_x
		if tx0 > tx1:
			var tmp := tx0
			tx0 = tx1
			tx1 = tmp
		t0 = maxf(t0, tx0)
		t1 = minf(t1, tx1)
		if t0 > t1:
			return false
	if absf(d.y) < 0.0001:
		if a.y < r.position.y or a.y > r.end.y:
			return false
	else:
		var inv_y := 1.0 / d.y
		var ty0 := (r.position.y - a.y) * inv_y
		var ty1 := (r.end.y - a.y) * inv_y
		if ty0 > ty1:
			var tmp2 := ty0
			ty0 = ty1
			ty1 = tmp2
		t0 = maxf(t0, ty0)
		t1 = minf(t1, ty1)
		if t0 > t1:
			return false
	return t1 >= 0.0 and t0 <= 1.0


func _has_line_of_sight(from_pos: Vector2, to_pos: Vector2, ignore_door: bool = false) -> bool:
	# Check structural store walls (0..4) and city buildings (>= 10), skipping interior furniture (5..9)
	for i in world.colliders.size():
		if i >= 5 and i <= 9:
			continue
		if _segment_hits_rect(from_pos, to_pos, world.colliders[i]):
			return false
	if not ignore_door and not world.door_open and not world.door_broken:
		var door_rect := Rect2(WorldData.DOOR_POS - Vector2(10.0, 3.0), Vector2(20.0, 6.0))
		if _segment_hits_rect(from_pos, to_pos, door_rect):
			return false
	return true


func _item_detect_range(item_pos: Vector2) -> float:
	# Strict wall occlusion: cannot see outline or interact with items through walls or closed door!
	if not _has_line_of_sight(player_pos, item_pos):
		return 0.0
	# Without active flashlight beam: only close items reveal outline & hover interact!
	# Inside active flashlight beam cone: items reveal from much farther away!
	if _flashlight_active():
		var to_item := item_pos - player_pos
		var d := to_item.length()
		if d > 1.0 and (to_item / d).dot(Vector2.RIGHT.rotated(_player_angle)) >= 0.76:
			return 145.0
	return 34.0


func _try_start_hotbar_reload() -> void:
	var has_hb_ammo := hud.hotbar.count_item_in_hotbar("ammo") > 0
	if not has_hb_ammo:
		var xform := get_viewport().get_canvas_transform()
		var up_dir := Vector2.UP.rotated(_cam_angle)
		hud.spawn_float_toast(xform * (player_pos + up_dir * 26.0), "请先将子弹拖入底部快捷栏", Color("e8846c"))
		return
	combat.start_reload(true)


func _on_backpack_item_dropped(item_id: String, item_name: String, count: int) -> void:
	var drop_dir := Vector2.RIGHT.rotated(_player_angle + randf_range(-0.55, 0.55))
	var drop_pos := player_pos + drop_dir * randf_range(12.0, 17.0)
	if world.collides(drop_pos, 4.0):
		drop_pos = player_pos
	if item_id == "water":
		bag = maxi(0, bag - count)
		world.bottles.append({"pos": drop_pos, "z_offset": 0.0, "collected": false})
	elif item_id == "ammo":
		world.ammo_pickups.append({"pos": drop_pos, "z_offset": 0.0, "count": count, "collected": false})
	elif item_id == "ammo_box":
		world.ammo_pickups.append({"pos": drop_pos, "z_offset": 0.0, "count": 6, "collected": false})
	elif item_id == "flashlight":
		world.flashlight_pickup = {"pos": drop_pos, "z_offset": 0.0, "collected": false}
		if hud.backpack.count_item_total("flashlight") <= 0:
			has_flashlight = false
			flashlight_on = false
	elif item_id == "battery":
		world.battery_pickups.append({"pos": drop_pos, "z_offset": 0.0, "collected": false})
	elif item_id == "revolver":
		world.revolver_pickup = {"pos": drop_pos, "z_offset": 0.0, "collected": false}
		if hud.backpack.count_item_total("revolver") <= 0:
			has_revolver = false
	_spawn_dust(drop_pos, 5)
	combat.play_sfx(SFX_PICKUP, -5.0, 0.14)
	var xform := get_viewport().get_canvas_transform()
	var up_dir := Vector2.UP.rotated(_cam_angle)
	hud.spawn_float_toast(xform * (drop_pos + up_dir * 14.0), "已丢弃 %s" % item_name, Color("e6c884"))


func _consume_water_anywhere() -> void:
	if hud.backpack.consume_item_anywhere("water"):
		bag = maxi(0, bag - 1)
		health = mini(100, health + 25)
		stress = maxf(0.0, stress - 18.0)
		combat.play_sfx(SFX_PICKUP, -4.0, 0.05)
		_interact_t = 0.28
		_interact_angle = _player_angle
		_player_squash = Vector2(1.08, 0.94)
		var xform := get_viewport().get_canvas_transform()
		var up_dir := Vector2.UP.rotated(_cam_angle)
		hud.spawn_float_toast(xform * (player_pos + up_dir * 26.0), "+25 生命", Color("6ee89a"))


func _on_quick_wheel_action(action_id: String) -> void:
	match action_id:
		"drink_water":
			_consume_water_anywhere()
		"reload_gun":
			if has_revolver:
				_try_start_hotbar_reload()
		"open_bag":
			_toggle_backpack()
		"equip_gun":
			for i in hud.hotbar.slots.size():
				if String(hud.hotbar.slots[i].id) == "revolver":
					hud.hotbar.select_slot(i)
					return


func _on_radio_menu_action(action_id: String) -> void:
	match action_id:
		"resume":
			pass
		"restart":
			saved_view = {
				"point": player_pos, "facing": _player_angle, "yaw": _cam_angle,
				"zoom": _cam_zoom, "hour": _hour, "paused": _clock_paused,
				"speed": _speed_mode, "wind": _gust, "blur": _blur_enabled, "outfit": model_index,
			}
			peaceful_reset = true
			get_tree().reload_current_scene.call_deferred()
		"toggle_blur":
			_blur_enabled = not _blur_enabled
			_update_lighting()
		"quit":
			get_tree().quit()


func _use_equipped_water() -> void:
	if hud.hotbar.consume_selected():
		bag = maxi(0, bag - 1)
		health = mini(100, health + 25)
		combat.play_sfx(SFX_PICKUP, -4.0, 0.05)
		_interact_t = 0.28
		_interact_angle = _player_angle
		_player_squash = Vector2(1.08, 0.94)
		var xform := get_viewport().get_canvas_transform()
		var up_dir := Vector2.UP.rotated(_cam_angle)
		hud.spawn_float_toast(xform * (player_pos + up_dir * 26.0), "+25 生命", Color("6ee89a"))


func _route_pickup(
	target_pos: Vector2, start_z: float, item_id: String, item_name: String,
	world_tex: Texture2D, world_slices: int, ui_tex: Texture2D, ui_slices: int,
	stackable: bool, toast_col: Color
) -> void:
	var xform := get_viewport().get_canvas_transform()
	var up_dir := Vector2.UP.rotated(_cam_angle)
	var start_screen := xform * (target_pos + up_dir * start_z)
	var screen_p := xform * (player_pos + up_dir * 26.0)
	_spawn_grab_ripple(target_pos, start_z)

	# Default ALL pickups to bottom hotbar first; if hotbar is full, automatically overflow into Backpack!
	if hud.hotbar.can_fit_in_hotbar(item_id, stackable):
		hud.hotbar.fly_pickup_to_slot(start_screen, item_id, item_name, ui_tex, ui_slices, stackable)
		hud.spawn_float_toast(screen_p, "获得 %s" % item_name, toast_col)
	else:
		hud.backpack.add_pouch_item(item_id, item_name, ui_tex, ui_slices)
		hud.hotbar.fly_pickup_to_bag(start_screen, item_id, ui_tex, ui_slices)
		_flying_pickups.append({
			"tex": world_tex, "slices": world_slices,
			"start_pos": target_pos, "start_z": start_z,
			"t": 0.0, "dur": 0.34, "rot": 0.2, "to_bag": true,
		})
		combat.play_sfx(SFX_PICKUP, -3.5, 0.08)
		hud.spawn_float_toast(screen_p, "快捷栏已满 · %s → 背包" % item_name, toast_col)


func do_interact(target: Dictionary) -> void:
	var target_pos: Vector2 = target.get("pos", WorldData.DOOR_POS)
	if target.kind != "door" and not _has_line_of_sight(player_pos, target_pos):
		return

	if target.kind == "door":
		target_pos = WorldData.DOOR_POS
		world.door_open = not world.door_open
		combat.play_sfx(SFX_DOOR, -4.0, 0.05)
	elif target.kind == "rv_driver":
		_aiming = false
		_held = false
		rv.enter_driving()
		combat.play_sfx(SFX_DOOR, -4.0, 0.05)
		var xp := get_viewport().get_canvas_transform() * (rv.pos + Vector2.UP.rotated(_cam_angle) * 26.0)
		hud.spawn_float_toast(xp, "驾驶房车 · WASD行驶 / 空格手刹 / E下车", Color("f4d474"))
		return
	elif target.kind == "rv_cabin":
		_aiming = false
		_held = false
		rv.enter_interior()
		combat.play_sfx(SFX_DOOR, -4.0, 0.05)
		var xp := get_viewport().get_canvas_transform() * (rv.pos + Vector2.UP.rotated(_cam_angle) * 26.0)
		hud.spawn_float_toast(xp, "进入房车内部 · 点击车门返回外部", Color("9ad8f4"))
		return
	elif target.kind == "rv_exit":
		player_pos = rv.exit_interior(world)
		combat.play_sfx(SFX_DOOR, -4.0, 0.05)
		return
	elif target.kind == "rv_cab":
		rv.enter_driving()
		combat.play_sfx(SFX_DOOR, -4.0, 0.05)
		var xp := get_viewport().get_canvas_transform() * (rv.pos + Vector2.UP.rotated(_cam_angle) * 26.0)
		hud.spawn_float_toast(xp, "进入主驾驶 · WASD行驶 / 空格手刹 / E下车", Color("f4d474"))
		return
	elif target.kind == "rv_container":
		# Exact same store container search logic: first search plays world SearchRingUI, subsequent clicks open immediately!
		var rc: Dictionary = target.ref
		if bool(rc.searched_world):
			_active_search = {}
			hud.backpack.set_player_state(health, model_index, has_revolver, combat.ammo[0], CombatSystem.AMMO_LIMITS[0], has_flashlight, flashlight_has_battery, flashlight_battery)
			hud.backpack.open_with_container(rc)
			combat.play_sfx(SFX_DOOR, -6.5, 0.08)
		else:
			_active_search = {
				"container": rc,
				"t": 0.0,
				"dur": float(rc.world_search_time),
			}
			combat.play_sfx(SFX_PICKUP, -8.0, 0.08)
		return
	elif target.kind == "rv_pickup":
		var pk: Dictionary = target.ref
		if not pk.collected:
			pk.collected = true
			var wp := rv.pos + Vector2(pk.pos)
			if String(pk.kind) == "bottle":
				bag += 1
				_route_pickup(wp, float(pk.z_offset), "water", "矿泉水", WorldData.TEX_BOTTLE, 5, WorldData.TEX_UI_WATER_HD, 15, true, Color("8cd8f8"))
			else:
				_route_pickup(wp, float(pk.z_offset), "battery", "干电池", WorldData.TEX_BATTERY, 4, WorldData.TEX_UI_BATTERY_HD, 10, false, Color("e8a864"))
		return
	elif target.kind == "revolver":
		if not world.revolver_pickup.collected:
			target_pos = world.revolver_pickup.pos
			world.revolver_pickup.collected = true
			has_revolver = true
			combat.selected = 0
			_route_pickup(target_pos, float(world.revolver_pickup.z_offset), "revolver", ".38 左轮手枪", WorldData.TEX_REVOLVER, 4, WorldData.TEX_UI_REVOLVER_HD, 12, false, Color("f6d878"))
	elif target.kind == "bottle":
		var b: Dictionary = target.ref
		if not b.collected:
			target_pos = b.pos
			b.collected = true
			bag += 1
			_route_pickup(target_pos, float(b.get("z_offset", 0.0)), "water", "矿泉水", WorldData.TEX_BOTTLE, 5, WorldData.TEX_UI_WATER_HD, 15, true, Color("8cd8f8"))
	elif target.kind == "ammo_box":
		var ab: Dictionary = target.ref
		if not ab.collected:
			target_pos = ab.pos
			ab.collected = true
			_route_pickup(target_pos, float(ab.get("z_offset", 0.0)), "ammo_box", ".38 弹药盒", WorldData.TEX_AMMO_BOX, 4, WorldData.TEX_UI_AMMO_BOX_HD, 10, false, Color("f0ce68"))
	elif target.kind == "flashlight":
		if not world.flashlight_pickup.collected:
			target_pos = world.flashlight_pickup.pos
			world.flashlight_pickup.collected = true
			has_flashlight = true
			_route_pickup(target_pos, float(world.flashlight_pickup.z_offset), "flashlight", "手电筒", WorldData.TEX_FLASHLIGHT, 3, WorldData.TEX_UI_FLASHLIGHT_HD, 10, false, Color("b8d8f0"))
	elif target.kind == "battery":
		var bt: Dictionary = target.ref
		if not bt.collected:
			target_pos = bt.pos
			bt.collected = true
			_route_pickup(target_pos, float(bt.get("z_offset", 0.0)), "battery", "干电池", WorldData.TEX_BATTERY, 4, WorldData.TEX_UI_BATTERY_HD, 10, false, Color("e8a864"))
	elif target.kind == "container":
		var cont: Dictionary = target.ref
		target_pos = cont.pos
		if bool(cont.searched_world):
			# Already searched before: skip world ring progress and open immediately!
			_active_search = {}
			hud.backpack.set_player_state(health, model_index, has_revolver, combat.ammo[0], CombatSystem.AMMO_LIMITS[0], has_flashlight, flashlight_has_battery, flashlight_battery)
			hud.backpack.open_with_container(cont)
			combat.play_sfx(SFX_DOOR, -6.5, 0.08)
		else:
			# First-time search: start circular ring progress bar at container position!
			_active_search = {
				"container": cont,
				"t": 0.0,
				"dur": float(cont.world_search_time),
			}
			combat.play_sfx(SFX_PICKUP, -8.0, 0.08)

	# Trigger expressive universal upper-body reach-and-grab animation
	var to_t := target_pos - player_pos
	if to_t.length_squared() > 1.0:
		_interact_angle = to_t.angle()
		_player_lean += to_t.normalized() * 1.45
	else:
		_interact_angle = _player_angle
	_interact_t = 0.34
	_player_squash = Vector2(1.10, 0.91)


func _on_container_item_taken(item_id: String, count: int) -> void:
	if item_id == "water":
		bag += count
	elif item_id == "revolver":
		has_revolver = true
	elif item_id == "flashlight":
		has_flashlight = true
	combat.play_sfx(SFX_PICKUP, -4.0, 0.08)


func _on_container_item_stored(item_id: String, count: int) -> void:
	if item_id == "water":
		bag = maxi(0, bag - count)
	elif item_id == "revolver":
		if hud.backpack.count_item_total("revolver") <= 0:
			has_revolver = false
	elif item_id == "flashlight":
		if hud.backpack.count_item_total("flashlight") <= 0:
			has_flashlight = false
			flashlight_on = false
	combat.play_sfx(SFX_PICKUP, -6.5, 0.12)


func _spawn_grab_ripple(start_pos: Vector2, start_z: float) -> void:
	_renderer.slashes.append({
		"pos": start_pos, "z": start_z + 2.0,
		"radius": 6.5, "a0": 0.0, "a1": TAU,
		"col": Color(0.96, 0.90, 0.62, 0.85), "width": 1.6,
		"life": 0.18, "max_life": 0.18,
	})
	_spawn_dust(start_pos, 6)


func try_fire() -> void:
	if _dead or not _is_weapon_equipped():
		return
	var res := combat.fire(player_pos, _player_angle, _aiming, _current_aim_half_rad())
	if res.is_empty():
		return
	_player_lean += res.recoil_vec
	_player_squash = Vector2(0.96, 1.04)
	_shake = maxf(_shake, res.shake)
	_shake_dir = res.shake_dir
	if res.hitstop > 0.0:
		_hitstop = maxf(_hitstop, res.hitstop)


func _on_player_hit(dmg: int) -> void:
	health = maxi(0, health - dmg)
	stress = minf(100.0, stress + 16.0)
	infection = minf(100.0, infection + 14.0)
	_start_action("hit", 0.25)
	if health <= 0:
		_dead = true


func _process(delta: float) -> void:
	_elapsed += delta
	if _hitstop > 0.0:
		_hitstop -= delta
		_render_frame()
		return

	# Pre-open character rummaging montage countdown -> seamless handoff into Backpack UI!
	if _bag_open_delay > 0.0:
		_bag_open_delay -= delta
		if _bag_open_delay <= 0.0:
			_bag_open_delay = 0.0
			hud.backpack.set_player_state(health, model_index, has_revolver, combat.ammo[0], CombatSystem.AMMO_LIMITS[0], has_flashlight, flashlight_has_battery, flashlight_battery)
			hud.backpack.open_bag()

	hud.backpack.set_player_state(health, model_index, has_revolver, combat.ammo[0], CombatSystem.AMMO_LIMITS[0], has_flashlight, flashlight_has_battery, flashlight_battery)
	hud.hotbar.set_bag_count(hud.backpack.pouch_items.size(), BackpackUI.MAX_CAPACITY)
	hud.smartwatch.set_metrics(float(health), stress, infection, _hour, _clock_paused)
	var h_info := hud.backpack.get_hand_cursor_info()
	hud.hand_cursor.set_hand_state(
		hud.backpack.is_open and not hud.smartwatch.expanded and not hud.radio_menu.is_open,
		int(h_info.pose),
		get_viewport().get_mouse_position(),
		Vector2(h_info.snap_pos),
		bool(h_info.has_snap)
	)

	# Diegetic UI time scaling:
	# - Radio Esc menu: pauses world cleanly
	# - Backpack / Pre-open montage / Watch close-up / Quick-Use Wheel: slight slow-motion preserving tension!
	var world_dt := delta
	if hud.radio_menu.is_open:
		world_dt = 0.0
	elif hud.backpack.is_open or _bag_open_delay > 0.0 or hud.smartwatch.expanded:
		world_dt = delta * 0.28
	elif hud.quick_wheel.is_open:
		world_dt = delta * 0.36

	if world_dt > 0.0:
		# Live survival physiology: nearby zombies & night raise stress; calm recovers; high infection slowly spreads
		var near_z := 0
		for a in crowd.residents:
			if a.infected and not a.fallen and a.pos.distance_squared_to(player_pos) < 8100.0:
				near_z += 1
		var stress_rate := float(near_z) * 2.8 + _night_mix * 0.8 - 2.2
		stress = clampf(stress + stress_rate * world_dt, 0.0, 100.0)
		if infection > 25.0:
			infection = minf(100.0, infection + 0.35 * world_dt)
		# Continuous battery drain while handheld flashlight is switched ON!
		if _flashlight_active():
			flashlight_battery = maxf(0.0, flashlight_battery - world_dt * 2.4)
			if flashlight_battery <= 0.0:
				flashlight_on = false
				combat.play_sfx(CombatSystem.SFX_RELOADS[0], -12.0, 0.2)
		if not _clock_paused:
			_hour = fposmod(_hour + world_dt * 0.08, 24.0)
			_update_lighting()
		combat.tick(
			world_dt,
			func(): return hud.hotbar.count_item_in_hotbar("ammo") > 0,
			func(): return hud.hotbar.consume_one_in_hotbar("ammo")
		)
		rv.tick_transition(delta)
		if rv.driving:
			var dres := rv.tick_driving(world_dt, world, crowd, combat, _renderer)
			player_pos = rv.pos
			_player_angle = rv.angle
			_lower_angle = rv.angle
			if float(dres.hitstop) > 0.0:
				_hitstop = maxf(_hitstop, float(dres.hitstop))
			if float(dres.shake) > 0.0:
				_shake = maxf(_shake, float(dres.shake))
				_shake_dir = Vector2(dres.shake_dir)
		elif rv.in_interior:
			player_pos = rv.pos
			if not hud.backpack.is_open:
				rv.tick_interior_player(world_dt, _cam_angle, get_global_mouse_position() - rv.pos, _has_pointer)
		elif not hud.backpack.is_open:
			_tick_player(world_dt)
		else:
			# Synchronize in-world character pose with BackpackUI: crouched, leaning forward & rummaging in low-poly bag!
			_interact_t = maxf(0.0, _interact_t - world_dt)
			_player_row = 0
			_upper_row = 14
			_player_spacing = lerpf(_player_spacing, 0.86, minf(1.0, delta * 10.0))
			var fwd := Vector2.RIGHT.rotated(_lower_angle)
			var rummage_sway := sin(_elapsed * 8.5) * 0.16 + hud.backpack._char_hand_cur.x * 0.35
			_player_angle = lerp_angle(_player_angle, _lower_angle + rummage_sway, minf(1.0, delta * 14.0))
			_player_lean = _player_lean.lerp(fwd * 1.35, minf(1.0, delta * 10.0))
		crowd.tick(world_dt, player_pos, _dead, _immunity > 0.0, _on_player_hit, _on_zombie_blood_drip)
		_tick_fx(world_dt)
		_tick_interaction()

	_tick_camera(delta)
	_render_frame()

	# Update Directional Aim-Cone Dark Mask shader (120 deg -> 45 deg smooth convergence around player's facing!)
	var vp_sz := get_viewport_rect().size
	var xform := get_viewport().get_canvas_transform()
	var up_dir := Vector2.UP.rotated(_cam_angle)
	var mask_a := _aim_mask_alpha if not (hud.backpack.is_open or hud.radio_menu.is_open or hud.smartwatch.expanded or _dead) else 0.0
	var p_screen := xform * (player_pos + up_dir * 12.0)
	var aim_scr_dir := Vector2.RIGHT.rotated(_player_angle - _cam_angle)
	_aim_mask_mat.set_shader_parameter("u_origin_uv", Vector2(p_screen.x / maxf(1.0, vp_sz.x), p_screen.y / maxf(1.0, vp_sz.y)))
	_aim_mask_mat.set_shader_parameter("u_aim_dir", aim_scr_dir)
	_aim_mask_mat.set_shader_parameter("u_half_angle", _current_aim_half_rad())
	_aim_mask_mat.set_shader_parameter("u_mask_alpha", mask_a)
	_aim_mask_mat.set_shader_parameter("u_aspect", vp_sz.x / maxf(1.0, vp_sz.y))

	var marker_world := (rv.pos + rv.inner_player_pos) if rv.in_interior else player_pos
	var top_p := marker_world + up_dir * (24.0 * 0.85 + 6.0)
	var prompt_txt: String = "按 N 恢复和平" if _dead else ""
	var eq := _equipped_id()
	hud.update_hud(
		combat.format_status(_blur_enabled, eq == "revolver"),
		bag, false, health, prompt_txt, xform * top_p,
		crowd.count_alive_zombies(), crowd.pending_spawn
	)
	# Anchor AmmoCylinderUI dynamically directly ABOVE the revolver slot — ONLY pops up from below when SELECTED!
	var weapon_slot := -1
	for si in hud.hotbar.slots.size():
		if String(hud.hotbar.slots[si].id) == "revolver":
			weapon_slot = si
			break
	var cyl_anchor := Vector2.ZERO
	if weapon_slot >= 0:
		var sr := hud.hotbar.get_slot_rect(weapon_slot)
		cyl_anchor = Vector2(sr.get_center().x, sr.position.y - 36.0)
	hud.ammo_cylinder.set_state(
		weapon_slot >= 0 and eq == "revolver" and not hud.backpack.is_open and not hud.quick_wheel.is_open,
		combat.ammo[combat.selected],
		CombatSystem.AMMO_LIMITS[combat.selected],
		hud.hotbar.count_item_in_hotbar("ammo"),
		combat.reloading_one,
		combat.get_reload_progress(),
		xform * top_p,
		cyl_anchor
	)

	# Anchor Phone-Style Battery Indicator directly ABOVE the flashlight slot — ONLY pops up from below when SELECTED & battery installed!
	var fl_slot := -1
	for si in hud.hotbar.slots.size():
		if String(hud.hotbar.slots[si].id) == "flashlight":
			fl_slot = si
			break
	var fl_anchor := Vector2.ZERO
	if fl_slot >= 0:
		var fsr := hud.hotbar.get_slot_rect(fl_slot)
		fl_anchor = Vector2(fsr.get_center().x, fsr.position.y - 28.0)
	hud.flashlight_battery.set_state(
		fl_slot >= 0 and eq == "flashlight" and flashlight_has_battery and not hud.backpack.is_open and not hud.quick_wheel.is_open,
		flashlight_battery,
		_flashlight_active(),
		fl_anchor
	)
	if not _hovered_interact.is_empty() and _active_search.is_empty():
		var tip_world: Vector2 = _hovered_interact.pos + up_dir * float(_hovered_interact.top_z)
		hud.update_hover_tooltip(true, xform * tip_world, _hovered_interact.name, _hovered_interact.action, _hovered_interact.in_range)
	else:
		hud.update_hover_tooltip(false, Vector2.ZERO, "", "", false)

	# World-space circular search progress ring (works identically in both Convenience Store AND RV interior!)
	if not _active_search.is_empty():
		var sc: Dictionary = _active_search.container
		var is_rv_c := bool(sc.get("is_rv", false))
		var dist_p := rv.inner_player_pos.distance_to(Vector2(sc.pos)) if is_rv_c else player_pos.distance_to(Vector2(sc.pos))
		var ring_base := (rv.pos + Vector2(sc.pos)) if is_rv_c else Vector2(sc.pos)
		if _dead or hud.backpack.is_open or hud.radio_menu.is_open or dist_p > 52.0 or (is_rv_c and not rv.in_interior):
			_active_search = {}
			hud.search_ring.set_search_state(false, Vector2.ZERO, 0.0)
		else:
			_active_search.t = float(_active_search.t) + world_dt
			var dur: float = maxf(0.05, float(_active_search.dur))
			var prog := clampf(float(_active_search.t) / dur, 0.0, 1.0)
			var ring_world: Vector2 = ring_base + up_dir * (10.0 if is_rv_c else float(sc.world_slices) * 0.55 * _renderer.layer_spacing)
			hud.search_ring.set_search_state(true, xform * ring_world, prog, "搜索中")
			if float(_active_search.t) >= dur:
				sc.searched_world = true
				_active_search = {}
				hud.search_ring.set_search_state(false, Vector2.ZERO, 0.0)
				_spawn_grab_ripple(ring_base, 10.0)
				combat.play_sfx(SFX_DOOR, -4.5, 0.08)
				hud.backpack.set_player_state(health, model_index, has_revolver, combat.ammo[0], CombatSystem.AMMO_LIMITS[0], has_flashlight, flashlight_has_battery, flashlight_battery)
				hud.backpack.open_with_container(sc)
	else:
		hud.search_ring.set_search_state(false, Vector2.ZERO, 0.0)


func _tick_player(delta: float) -> void:
	_immunity = maxf(0.0, _immunity - delta)
	_interact_t = maxf(0.0, _interact_t - delta)
	_player_flash = maxf(0.0, _player_flash - delta * 4.5)
	_player_squash = _player_squash.lerp(Vector2.ONE, minf(1.0, delta * 14.0))
	_wear_bag_squash = _wear_bag_squash.lerp(Vector2.ONE, minf(1.0, delta * 12.0))
	_player_lean = _player_lean.lerp(Vector2.ZERO, minf(1.0, delta * 11.0))
	_door_angle = lerpf(_door_angle, -1.45 if world.door_open else 0.0, minf(1.0, delta * 8.0))
	var inside_shop := WorldData.SHOP_INTERIOR_RECT.grow(6.0).has_point(player_pos)
	_shop_roof_alpha = lerpf(_shop_roof_alpha, 0.0 if inside_shop else 1.0, minf(1.0, delta * 9.0))

	if _held and not _dead and combat.fire_delay <= 0.0:
		try_fire()

	if _dead:
		_player_spacing = lerpf(_player_spacing, 0.16, minf(1.0, delta * 7.0))
		_player_vel = _player_vel.lerp(Vector2.ZERO, minf(1.0, delta * 8.0))
		_player_row = 0
		_upper_row = 0
		return
	_player_spacing = lerpf(_player_spacing, 1.0, minf(1.0, delta * 10.0))

	var raw := Vector2(Input.get_axis("walk_left", "walk_right"), Input.get_axis("walk_up", "walk_down"))
	var mode := 3 if Input.is_physical_key_pressed(KEY_SHIFT) else (0 if Input.is_physical_key_pressed(KEY_ALT) else _speed_mode)
	# Smooth ease-out aiming focus (120 deg -> 45 deg) + curved movement deceleration while aiming any weapon!
	var weapon_aim := _aiming and _is_weapon_equipped() and not _dead
	if not _is_weapon_equipped():
		_aiming = false
	if weapon_aim:
		_aim_focus = move_toward(_aim_focus, 1.0, delta * 1.65)
		_aim_mask_alpha = lerpf(_aim_mask_alpha, 1.0, minf(1.0, delta * 9.5))
	else:
		_aim_focus = move_toward(_aim_focus, 0.0, delta * 2.4)
		_aim_mask_alpha = lerpf(_aim_mask_alpha, 0.0, minf(1.0, delta * 11.0))
	var aim_curve := 1.0 - pow(1.0 - clampf(_aim_focus, 0.0, 1.0), 2.4)
	var aim_spd_mul := lerpf(1.0, 0.50, aim_curve)
	var world_move := raw.normalized().rotated(_cam_angle) if raw.length_squared() > 0.01 else Vector2.ZERO
	var target_vel: Vector2 = world_move * float(WorldData.SPEEDS[mode]) * aim_spd_mul

	var action_upper_override := -1
	var action_lower_override := -1
	if not _action_name.is_empty():
		_action_t += delta
		var p := _action_t / maxf(0.01, _action_dur)
		if _action_name == "roll":
			target_vel = _action_dir * 138.0 * (1.0 - p * 0.45)
			action_lower_override = 12
			action_upper_override = 12
			_lower_angle = _action_dir.angle()
		elif _action_name == "punch":
			target_vel *= 0.45
			if p < 0.22:
				_player_lean = -_action_dir * 1.4
				action_upper_override = 0
			elif p < 0.65:
				action_upper_override = 10
				_player_lean = _action_dir * 2.2
				if not _action_hit_done:
					_action_hit_done = true
					_player_squash = Vector2(1.16, 0.88)
					var mres := combat.melee(player_pos, _player_angle, false)
					if not mres.is_empty():
						_hitstop = maxf(_hitstop, mres.hitstop)
						_shake = maxf(_shake, mres.shake)
						_shake_dir = mres.shake_dir
			else:
				action_upper_override = 0
		elif _action_name == "kick":
			target_vel *= 0.25
			if p < 0.22:
				_player_lean = -_action_dir * 1.6
				action_lower_override = 0
			elif p < 0.65:
				action_lower_override = 11
				action_upper_override = 11
				_lower_angle = _player_angle
				_player_lean = _action_dir * 2.0
				if not _action_hit_done:
					_action_hit_done = true
					_player_squash = Vector2(1.18, 0.86)
					var mres := combat.melee(player_pos, _player_angle, true)
					if not mres.is_empty():
						_hitstop = maxf(_hitstop, mres.hitstop)
						_shake = maxf(_shake, mres.shake)
						_shake_dir = mres.shake_dir
			else:
				action_lower_override = 0
		elif _action_name == "wave":
			action_upper_override = 13
		elif _action_name == "hit":
			_player_lean = -_action_dir * 2.0
			action_upper_override = 0
		if _action_t >= _action_dur:
			_action_name = ""

	_player_vel = _player_vel.lerp(target_vel, minf(1.0, delta * 14.0))
	var step := _player_vel * delta
	if not world.collides(player_pos + Vector2(step.x, 0.0), 4.5) and not rv.collides_exterior(player_pos + Vector2(step.x, 0.0), 4.5):
		player_pos.x += step.x
	if not world.collides(player_pos + Vector2(0.0, step.y), 4.5) and not rv.collides_exterior(player_pos + Vector2(0.0, step.y), 4.5):
		player_pos.y += step.y

	# Split orientation:
	# - Upper body (_player_angle) tracks mouse cursor (or interacted object briefly)
	# - Lower body (_lower_angle) tracks movement velocity independently!
	if _interact_t > 0.0:
		_player_angle = lerp_angle(_player_angle, _interact_angle, minf(1.0, delta * 24.0))
	elif _has_pointer:
		var off := get_global_mouse_position() - player_pos
		if off.length_squared() > 16.0:
			_player_angle = lerp_angle(_player_angle, off.angle(), minf(1.0, delta * 22.0))
	elif _player_vel.length_squared() > 25.0:
		_player_angle = lerp_angle(_player_angle, _player_vel.angle(), minf(1.0, delta * 16.0))

	var spd := _player_vel.length()
	if spd > 8.0:
		if action_lower_override < 0:
			_lower_angle = lerp_angle(_lower_angle, _player_vel.angle(), minf(1.0, delta * 16.0))
		_player_anim_t += delta * (6.5 + spd * 0.085)
		_player_row = 1 + (int(floor(_player_anim_t)) % 8)
		_player_lean = _player_lean.lerp(_player_vel.normalized() * clampf(spd / 75.0, 0.0, 1.4), minf(1.0, delta * 10.0))
		if randf() < delta * 10.0:
			_spawn_dust(player_pos, 1)
	else:
		_lower_angle = lerp_angle(_lower_angle, _player_angle, minf(1.0, delta * 12.0))
		_player_row = 0

	if action_lower_override >= 0:
		_player_row = action_lower_override

	# Upper body animation selection (reflects currently selected hotbar item!)
	var eq_id := _equipped_id()
	if _interact_t > 0.0:
		_upper_row = 14
	elif action_upper_override >= 0:
		_upper_row = action_upper_override
	elif eq_id == "revolver":
		_upper_row = 9
	elif eq_id == "water" or eq_id == "flashlight":
		_upper_row = 14
	else:
		_upper_row = _player_row


func _on_zombie_blood_drip(pos: Vector2) -> void:
	if _renderer.blood_pools.size() >= 64:
		_renderer.blood_pools.pop_front()
	_renderer.blood_pools.append({
		"pos": pos + Vector2(randf_range(-2, 2), randf_range(-2, 2)),
		"radius": 1.0, "target_r": randf_range(2.2, 3.6),
	})


func _tick_fx(delta: float) -> void:
	# Smoothly expand ground blood pools!
	for bp in _renderer.blood_pools:
		if bp.radius < bp.target_r:
			bp.radius = lerpf(bp.radius, bp.target_r, minf(1.0, delta * 3.2))
	for i in range(_renderer.particles.size() - 1, -1, -1):
		var pt := _renderer.particles[i]
		pt.life -= delta
		if pt.life <= 0.0:
			_renderer.particles.remove_at(i)
			continue
		var drag: float = pt.get("drag", 4.5)
		var grav: float = pt.get("grav", 120.0)
		pt.pos += pt.vel * delta
		pt.vel *= exp(-delta * drag)
		pt.vz -= grav * delta
		pt.z = maxf(0.0, pt.z + pt.vz * delta)
		if pt.z <= 0.0 and grav > 0.0:
			pt.vz = -pt.vz * 0.35
			pt.vel *= 0.6
		var base_a: float = pt.get("base_a", 1.0)
		pt.col.a = clampf(pt.life / pt.max_life, 0.0, 1.0) * base_a

	for i in range(_renderer.tracers.size() - 1, -1, -1):
		var tr := _renderer.tracers[i]
		tr.travel = float(tr.travel) + float(tr.speed) * delta
		tr.smoke_life = float(tr.smoke_life) - delta
		if float(tr.travel) >= float(tr.dist) + float(tr.tail) and float(tr.smoke_life) <= 0.0:
			_renderer.tracers.remove_at(i)

	for i in range(_renderer.muzzle_flashes.size() - 1, -1, -1):
		var mf := _renderer.muzzle_flashes[i]
		mf.life = float(mf.life) - delta
		if float(mf.life) <= 0.0:
			_renderer.muzzle_flashes.remove_at(i)

	for i in range(_renderer.slashes.size() - 1, -1, -1):
		var sl := _renderer.slashes[i]
		sl.life -= delta
		if sl.life <= 0.0:
			_renderer.slashes.remove_at(i)
		else:
			sl.col.a = clampf(sl.life / sl.max_life, 0.0, 1.0)

	for i in range(_flying_pickups.size() - 1, -1, -1):
		var fp := _flying_pickups[i]
		fp.t += delta
		fp.rot += delta * 12.0
		if fp.t >= fp.dur:
			if bool(fp.get("to_bag", false)):
				_wear_bag_squash = Vector2(1.30, 0.74)
				_spawn_dust(player_pos - Vector2.RIGHT.rotated(_player_angle) * 3.8, 4)
			_flying_pickups.remove_at(i)

	var strong := _gust or fmod(_elapsed, 75.0) > 69.0
	var wind_x := 85.0 if strong else 14.0
	for lf in _leaves:
		lf.pos.x = wrapf(lf.pos.x + wind_x * delta, -440.0, 440.0)
		lf.pos.y = wrapf(lf.pos.y + sin(_elapsed * 1.8 + lf.phase) * 9.0 * delta, -440.0, 440.0)
		lf.z = 8.0 + (22.0 if strong else 9.0) * (0.5 + 0.5 * sin(_elapsed * 1.6 + lf.phase))


func _spawn_dust(pos: Vector2, count: int) -> void:
	for _i in count:
		_renderer.particles.append({
			"pos": pos + Vector2(randf_range(-3, 3), randf_range(-3, 3)),
			"vel": Vector2(randf_range(-16, 16), randf_range(-16, 16)),
			"z": 2.0, "vz": randf_range(8.0, 22.0), "life": 0.32, "max_life": 0.32,
			"size": 2.0, "col": Color(0.68, 0.64, 0.56, 0.55),
		})


func _tick_interaction() -> void:
	_hovered_interact = {}
	if _dead or _aiming or rv.driving:
		return
	var mouse_world := get_global_mouse_position()
	var best_d := 22.0

	# When inside the 3x HD RV interior, use IDENTICAL interaction logic to the convenience store!
	if rv.in_interior:
		var up_rv := Vector2.UP.rotated(_cam_angle)
		var m_loc := mouse_world - rv.pos
		var p_loc := rv.inner_player_pos
		for pk in rv.inner_pickups:
			if pk.collected:
				continue
			var pkp: Vector2 = pk.pos
			var pk_d := minf(m_loc.distance_to(pkp), m_loc.distance_to(pkp + up_rv * float(pk.z_offset)))
			if pk_d < 13.0 and p_loc.distance_to(pkp) <= 36.0:
				_hovered_interact = {
					"kind": "rv_pickup", "ref": pk, "name": String(pk.name), "action": "拾取",
					"in_range": p_loc.distance_to(pkp) <= 30.0,
					"pos": rv.pos + pkp, "top_z": float(pk.z_offset) + 6.0,
				}
				return
		var ex_p := rv.inner_exit_pos()
		if m_loc.distance_to(ex_p) < 16.0:
			_hovered_interact = {
				"kind": "rv_exit", "name": "房车车门", "action": "离开房车",
				"in_range": p_loc.distance_to(ex_p) <= 28.0,
				"pos": rv.pos + ex_p, "top_z": 6.0,
			}
			return
		var cab_p := rv.inner_cab_pos()
		if m_loc.distance_to(cab_p) < 18.0:
			_hovered_interact = {
				"kind": "rv_cab", "name": "主驾驶位", "action": "开始驾驶",
				"in_range": p_loc.distance_to(cab_p) <= 32.0,
				"pos": rv.pos + cab_p, "top_z": 8.0,
			}
			return
		for rc in rv.inner_containers:
			var rcp: Vector2 = rc.pos
			var rc_d := minf(m_loc.distance_to(rcp), m_loc.distance_to(rcp + up_rv * 8.0))
			if rc_d < 20.0:
				var act := "存取物资" if String(rc.id) == "rv_storage" else ("打开" if bool(rc.get("searched_world", false)) else "搜索")
				_hovered_interact = {
					"kind": "rv_container", "ref": rc, "name": String(rc.name), "action": act,
					"in_range": p_loc.distance_to(rcp) <= 34.0,
					"pos": rv.pos + rcp, "top_z": 12.0,
				}
				return
		return

	# Check RV Driver Door & RV Cabin Entry Door!
	var drv_p := rv.driver_door_pos()
	var drv_d := mouse_world.distance_to(drv_p)
	if drv_d < best_d:
		best_d = drv_d
		_hovered_interact = {
			"kind": "rv_driver", "name": "房车驾驶室", "action": "驾驶",
			"in_range": player_pos.distance_to(drv_p) <= 32.0,
			"pos": drv_p, "top_z": 18.0,
		}
	var cab_ext_p := rv.cabin_door_pos()
	var cab_ext_d := mouse_world.distance_to(cab_ext_p)
	if cab_ext_d < best_d:
		best_d = cab_ext_d
		_hovered_interact = {
			"kind": "rv_cabin", "name": "房车内部", "action": "进入",
			"in_range": player_pos.distance_to(cab_ext_p) <= 32.0,
			"pos": cab_ext_p, "top_z": 18.0,
		}

	# Check convenience store glass door (hoverable if line-of-sight is clear; shows 距离不够 if out of reach!)
	var door_d := mouse_world.distance_to(WorldData.DOOR_POS)
	if door_d < best_d and _has_line_of_sight(player_pos, WorldData.DOOR_POS, true):
		best_d = door_d
		_hovered_interact = {
			"kind": "door", "name": "玻璃门",
			"action": "关闭" if world.door_open else "打开",
			"in_range": player_pos.distance_to(WorldData.DOOR_POS) <= 42.0,
			"pos": WorldData.DOOR_POS, "top_z": 26.0 * _renderer.layer_spacing,
		}

	if not world.revolver_pickup.is_empty() and not world.revolver_pickup.collected:
		var rpos: Vector2 = world.revolver_pickup.pos
		var rd := mouse_world.distance_to(rpos)
		if rd < best_d and player_pos.distance_to(rpos) <= _item_detect_range(rpos):
			best_d = rd
			_hovered_interact = {
				"kind": "revolver", "name": ".38 左轮手枪", "action": "拾取",
				"in_range": player_pos.distance_to(rpos) <= 38.0,
				"pos": rpos, "top_z": float(world.revolver_pickup.z_offset) + 5.0,
			}

	if not world.flashlight_pickup.is_empty() and not world.flashlight_pickup.collected:
		var fpos: Vector2 = world.flashlight_pickup.pos
		var fd := mouse_world.distance_to(fpos)
		if fd < best_d and player_pos.distance_to(fpos) <= _item_detect_range(fpos):
			best_d = fd
			_hovered_interact = {
				"kind": "flashlight", "name": "手电筒", "action": "拾取",
				"in_range": player_pos.distance_to(fpos) <= 38.0,
				"pos": fpos, "top_z": float(world.flashlight_pickup.z_offset) + 5.0,
			}

	for b in world.bottles:
		if b.collected:
			continue
		var bd := mouse_world.distance_to(b.pos)
		if bd < best_d and player_pos.distance_to(b.pos) <= _item_detect_range(b.pos):
			best_d = bd
			_hovered_interact = {
				"kind": "bottle", "ref": b, "name": "矿泉水", "action": "拾取",
				"in_range": player_pos.distance_to(b.pos) <= 38.0,
				"pos": b.pos, "top_z": float(b.get("z_offset", 0.0)) + 6.0,
			}

	for ab in world.ammo_pickups:
		if ab.collected:
			continue
		var ad := mouse_world.distance_to(ab.pos)
		if ad < best_d and player_pos.distance_to(ab.pos) <= _item_detect_range(ab.pos):
			best_d = ad
			_hovered_interact = {
				"kind": "ammo_box", "ref": ab, "name": ".38 弹药盒", "action": "拾取",
				"in_range": player_pos.distance_to(ab.pos) <= 38.0,
				"pos": ab.pos, "top_z": float(ab.get("z_offset", 0.0)) + 5.0,
			}

	for bt in world.battery_pickups:
		if bt.collected:
			continue
		var btd := mouse_world.distance_to(bt.pos)
		if btd < best_d and player_pos.distance_to(bt.pos) <= _item_detect_range(bt.pos):
			best_d = btd
			_hovered_interact = {
				"kind": "battery", "ref": bt, "name": "干电池", "action": "拾取",
				"in_range": player_pos.distance_to(bt.pos) <= 38.0,
				"pos": bt.pos, "top_z": float(bt.get("z_offset", 0.0)) + 5.0,
			}

	for cont in world.searchable_containers:
		var cpos: Vector2 = cont.pos
		var cd := mouse_world.distance_to(cpos)
		var c_in_box := Rect2(cpos - Vector2(16.0, 20.0), Vector2(32.0, 32.0)).has_point(mouse_world)
		if (cd < best_d or c_in_box) and _has_line_of_sight(player_pos, cpos):
			var dist_p := player_pos.distance_to(cpos)
			if dist_p <= maxf(58.0, _item_detect_range(cpos)):
				best_d = minf(best_d, cd)
				_hovered_interact = {
					"kind": "container", "ref": cont,
					"name": String(cont.name),
					"action": "查看" if bool(cont.searched_world) else "搜索",
					"in_range": dist_p <= 44.0,
					"pos": cpos, "top_z": float(cont.world_slices) * _renderer.layer_spacing,
				}


func _tick_camera(delta: float) -> void:
	var cam_turn := 0.0
	if Input.is_physical_key_pressed(KEY_Q):
		cam_turn -= 1.0
	if Input.is_physical_key_pressed(KEY_E):
		cam_turn += 1.0
	_cam_angle = wrapf(_cam_angle + cam_turn * 1.55 * delta, -PI, PI)

	# Camera montage: silky zoom into 3x HD RV interior, smooth forward lead when driving, or bag rummaging zoom!
	var pre_zoom := (1.0 - _bag_open_delay / 0.26) * 0.35 if _bag_open_delay > 0.0 else 0.0
	var bag_zoom_boost := maxf(pre_zoom, hud.backpack.get_open_progress() * 0.65)
	var target_zoom := _zoom_goal + bag_zoom_boost
	var target_cam_pos := player_pos
	if rv.in_interior:
		target_zoom = lerpf(_zoom_goal, 4.25, clampf(rv.interior_t, 0.0, 1.0))
		target_cam_pos = rv.pos
	elif rv.driving:
		target_zoom = maxf(2.15, _zoom_goal - 0.35)
		target_cam_pos = rv.pos + Vector2.RIGHT.rotated(rv.angle) * clampf(rv.speed * 0.22, -16.0, 30.0)
	_cam_zoom = lerpf(_cam_zoom, target_zoom, minf(1.0, delta * 9.0))
	_cam_pos = _cam_pos.lerp(target_cam_pos, minf(1.0, delta * 8.5))
	_shake = maxf(0.0, _shake - delta * 22.0)
	var shake_off := (_shake_dir * _shake * 0.6) + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * (_shake * 0.45)

	_camera.position = _cam_pos + shake_off
	_camera.rotation = _cam_angle
	_camera.zoom = Vector2.ONE * _cam_zoom


func _render_frame() -> void:
	var vp := get_viewport_rect().size
	_renderer.camera_rotation = _cam_angle
	_renderer.view_center = _camera.position
	_renderer.view_half_extents = (vp * 0.5) / maxf(0.5, _cam_zoom)

	_draw_items.clear()
	var facing_dir := Vector2.RIGHT.rotated(_player_angle)

	for p in world.static_props:
		_draw_items.append(p)

	# Searchable containers (swap sprite-stack texture once searched_world == true!)
	for cont in world.searchable_containers:
		var cpos: Vector2 = cont.pos
		var is_hov: bool = (not _hovered_interact.is_empty() and _hovered_interact.kind == "container" and _hovered_interact.ref == cont)
		var is_searching_this: bool = (not _active_search.is_empty() and _active_search.container == cont)
		var cout := 1.0 if (is_hov or is_searching_this or (player_pos.distance_to(cpos) <= 38.0 and _has_line_of_sight(player_pos, cpos))) else 0.0
		_draw_items.append({
			"tex": cont.tex_opened if bool(cont.searched_world) else cont.tex_closed,
			"slices": int(cont.world_slices), "rows": 1, "row": 0,
			"pos": cpos, "rot": 0.0, "scale": Vector2.ONE,
			"spacing_mul": 1.0, "flash": 0.12 if is_searching_this else 0.0, "outline": cout,
			"lean_vec": Vector2.ZERO, "shadow_slice": 1, "lod_step": 1, "_depth": 0.0,
		})

	var door_off := WorldData.DOOR_POS - player_pos
	var door_out := 1.0 if (door_off.length() < 55.0 and door_off.normalized().dot(facing_dir) > 0.0) else 0.0
	_draw_items.append({
		"tex": WorldData.TEX_DOOR_BROKEN if world.door_broken else WorldData.TEX_DOOR,
		"slices": 26, "rows": 1, "row": 0,
		"pos": WorldData.DOOR_POS, "rot": _door_angle, "scale": Vector2.ONE,
		"spacing_mul": 1.0, "flash": 0.0, "outline": door_out,
		"lean_vec": Vector2.ZERO, "shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
	})

	# Revolver, Flashlight, Batteries & .38 ammo box pickups inside the convenience store
	# Outline only reveals when very close (<= 34 px) OR illuminated by active handheld flashlight beam (<= 145 px)!
	if not world.revolver_pickup.is_empty() and not world.revolver_pickup.collected:
		var rpos: Vector2 = world.revolver_pickup.pos
		var rout := 1.0 if player_pos.distance_to(rpos) <= _item_detect_range(rpos) else 0.0
		_draw_items.append({
			"tex": WorldData.TEX_REVOLVER, "slices": 4, "rows": 1, "row": 0,
			"pos": rpos, "rot": 0.35, "scale": Vector2.ONE,
			"spacing_mul": 1.0, "flash": 0.0, "outline": rout,
			"lean_vec": Vector2.ZERO, "shadow_slice": 0, "lod_step": 1,
			"z_offset": float(world.revolver_pickup.z_offset), "_depth": 0.0,
		})

	if not world.flashlight_pickup.is_empty() and not world.flashlight_pickup.collected:
		var fpos: Vector2 = world.flashlight_pickup.pos
		var fout := 1.0 if player_pos.distance_to(fpos) <= _item_detect_range(fpos) else 0.0
		_draw_items.append({
			"tex": WorldData.TEX_FLASHLIGHT, "slices": 3, "rows": 1, "row": 0,
			"pos": fpos, "rot": 0.25, "scale": Vector2.ONE,
			"spacing_mul": 1.0, "flash": 0.0, "outline": fout,
			"lean_vec": Vector2.ZERO, "shadow_slice": 0, "lod_step": 1,
			"z_offset": float(world.flashlight_pickup.z_offset), "_depth": 0.0,
		})

	for ab in world.ammo_pickups:
		if ab.collected:
			continue
		var apos: Vector2 = ab.pos
		var aout := 1.0 if player_pos.distance_to(apos) <= _item_detect_range(apos) else 0.0
		_draw_items.append({
			"tex": WorldData.TEX_AMMO_BOX, "slices": 4, "rows": 1, "row": 0,
			"pos": apos, "rot": 0.15, "scale": Vector2.ONE,
			"spacing_mul": 1.0, "flash": 0.0, "outline": aout,
			"lean_vec": Vector2.ZERO, "shadow_slice": 0, "lod_step": 1,
			"z_offset": float(ab.get("z_offset", 0.0)), "_depth": 0.0,
		})

	for bt in world.battery_pickups:
		if bt.collected:
			continue
		var btpos: Vector2 = bt.pos
		var btout := 1.0 if player_pos.distance_to(btpos) <= _item_detect_range(btpos) else 0.0
		_draw_items.append({
			"tex": WorldData.TEX_BATTERY, "slices": 4, "rows": 1, "row": 0,
			"pos": btpos, "rot": 0.4, "scale": Vector2.ONE,
			"spacing_mul": 1.0, "flash": 0.0, "outline": btout,
			"lean_vec": Vector2.ZERO, "shadow_slice": 0, "lod_step": 1,
			"z_offset": float(bt.get("z_offset", 0.0)), "_depth": 0.0,
		})

	# Convenience store roof + Chinese 2020s signboard (smoothly fades out when player enters!)
	if _shop_roof_alpha > 0.02:
		_draw_items.append({
			"tex": WorldData.TEX_SHOP_ROOF, "slices": 12, "rows": 1, "row": 0,
			"pos": WorldData.SHOP_POS, "rot": 0.0, "scale": Vector2.ONE,
			"spacing_mul": 1.0, "flash": 0.0, "outline": 0.0,
			"lean_vec": Vector2.ZERO, "shadow_slice": 0, "lod_step": 1,
			"z_offset": 32.0 * _renderer.layer_spacing, "opacity": _shop_roof_alpha,
			"depth_bias": 48.0, "_depth": 0.0,
		})

	for b in world.bottles:
		if b.collected:
			continue
		var bout := 1.0 if player_pos.distance_to(b.pos) <= _item_detect_range(b.pos) else 0.0
		_draw_items.append({
			"tex": WorldData.TEX_BOTTLE, "slices": 5, "rows": 1, "row": 0,
			"pos": b.pos, "rot": 0.0, "scale": Vector2.ONE,
			"spacing_mul": 1.0, "flash": 0.0, "outline": bout,
			"lean_vec": Vector2.ZERO, "shadow_slice": 0, "lod_step": 1,
			"z_offset": float(b.get("z_offset", 0.0)), "_depth": 0.0,
		})

	for car in crowd.cars:
		_draw_items.append({
			"tex": car.tex, "slices": 18, "rows": 1, "row": 0,
			"pos": car.pos, "rot": car.rot, "scale": Vector2.ONE,
			"spacing_mul": 1.0, "flash": 0.0, "outline": 0.0,
			"lean_vec": Vector2.ZERO, "shadow_slice": 4, "lod_step": 1, "_depth": 0.0,
		})

	# Flying picked-up items arcing smoothly into the player's worn backpack (or hand)!
	for fp in _flying_pickups:
		var k := clampf(float(fp.t) / float(fp.dur), 0.0, 1.0)
		var ease_k := k * k * (3.0 - 2.0 * k)
		var to_bag: bool = bool(fp.get("to_bag", false))
		var dst_pos := (player_pos - facing_dir * 2.2) if to_bag else (player_pos + facing_dir * 4.0)
		var cur_pos: Vector2 = fp.start_pos.lerp(dst_pos, ease_k)
		var arc_h := 14.0 if to_bag else 8.0
		var arc_z := lerpf(float(fp.start_z), 14.5, ease_k) + sin(k * PI) * arc_h
		var sc := Vector2.ONE * lerpf(1.18, 0.42, ease_k)
		_draw_items.append({
			"tex": fp.tex, "slices": fp.slices, "rows": 1, "row": 0,
			"pos": cur_pos, "rot": fp.rot, "scale": sc,
			"spacing_mul": 1.0, "flash": 0.25 * (1.0 - k), "outline": 0.0,
			"lean_vec": Vector2.ZERO, "z_offset": arc_z, "no_shadow": true,
			"shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
		})

	# Severed zombie limbs (arms/legs with exposed white bone!)
	for g in crowd.gibs:
		_draw_items.append({
			"tex": g.tex, "slices": 4, "rows": 1, "row": 0,
			"pos": g.pos, "rot": g.rot, "scale": Vector2.ONE,
			"spacing_mul": 1.0, "flash": 0.0, "outline": 0.0,
			"lean_vec": Vector2.ZERO, "z_offset": g.z, "no_shadow": true,
			"shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
		})

	# Always render full continuous slices (lod_step = 1) so hordes NEVER develop horizontal gaps!
	for actor in crowd.residents:
		var flat_corpse: bool = actor.fallen and float(actor.fall_t) >= 0.16
		var hit_k := clampf(float(actor.hit_t) / 0.24, 0.0, 1.0)
		var is_stagger: bool = actor.infected and hit_k > 0.0 and not actor.crawling and not actor.fallen
		_draw_items.append({
			"tex": actor.tex, "slices": 24, "rows": 23 if actor.infected else 15, "row": actor.row,
			"pos": actor.pos, "rot": actor.angle, "scale": actor.squash,
			"split_layer": 11 if is_stagger else -1,
			"upper_rot": float(actor.angle) + float(actor.hit_twist) * hit_k,
			"upper_row": actor.row,
			"spacing_mul": actor.spacing, "flash": 0.0, "outline": 0.0,
			"lean_vec": actor.lean, "z_offset": actor.climb_z,
			"depth_bias": -12.0 if flat_corpse else 0.0,
			"no_shadow": flat_corpse,
			"shadow_slice": 1, "lod_step": 1, "_depth": 0.0,
		})

	# Realistic Class-C Motorhome / RV parked centrally & drivable!
	var rv_out := 1.0 if (not rv.driving and not rv.in_interior and (_hovered_interact.get("kind", "") in ["rv_driver", "rv_cabin"])) else 0.0
	_draw_items.append({
		"tex": WorldData.TEX_RV_EXTERIOR, "slices": 28, "rows": 1, "row": 0,
		"pos": rv.pos, "rot": rv.angle, "scale": rv.squash,
		"spacing_mul": 1.0, "flash": 0.0, "outline": rv_out,
		"lean_vec": rv.suspension_lean, "shadow_slice": 6, "lod_step": 1, "_depth": 0.0,
	})

	if not rv.driving and not rv.in_interior:
		_draw_items.append({
			"tex": WorldData.TEX_OUTFITS[model_index], "slices": 24, "rows": 15, "row": _player_row,
			"pos": player_pos, "rot": _lower_angle, "scale": _player_squash,
			"split_layer": 12, "upper_rot": _player_angle, "upper_row": _upper_row,
			"spacing_mul": _player_spacing, "flash": _player_flash, "outline": 0.0,
			"lean_vec": _player_lean, "shadow_slice": 1, "lod_step": 1, "_depth": 0.0,
		})

	# Wearable tactical field backpack: on the player's back normally, OR placed on the ground right in front when rummaging!
	if not _dead and not rv.driving and not rv.in_interior:
		var down_dir := Vector2.DOWN.rotated(_cam_angle)
		if hud.backpack.is_open:
			var front_dir := Vector2.RIGHT.rotated(_lower_angle)
			_draw_items.append({
				"tex": WorldData.TEX_WEAR_BACKPACK, "slices": 6, "rows": 1, "row": 0,
				"pos": player_pos + front_dir * 6.2, "rot": _lower_angle,
				"scale": _wear_bag_squash,
				"spacing_mul": 1.0, "flash": 0.0, "outline": 0.0,
				"lean_vec": Vector2.ZERO, "z_offset": 0.0, "depth_bias": 0.0,
				"no_shadow": false, "shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
			})
		else:
			var back_dot := down_dir.dot(-facing_dir)
			var bag_bias := -10.5 * 0.65 + (0.6 if back_dot > 0.25 else -0.8)
			_draw_items.append({
				"tex": WorldData.TEX_WEAR_BACKPACK, "slices": 6, "rows": 1, "row": 0,
				"pos": player_pos - facing_dir * 1.9, "rot": _player_angle,
				"scale": Vector2(_player_squash.x * _wear_bag_squash.x, _player_squash.y * _wear_bag_squash.y),
				"spacing_mul": _player_spacing, "flash": _player_flash, "outline": 0.0,
				"lean_vec": _player_lean, "z_offset": 10.5, "depth_bias": bag_bias,
				"no_shadow": true, "shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
			})

	# Render held mineral water bottle OR compact handheld tactical flashlight right in the character's outstretched hand!
	if not _dead and _equipped_id() == "water":
		_draw_items.append({
			"tex": WorldData.TEX_BOTTLE, "slices": 5, "rows": 1, "row": 0,
			"pos": player_pos + facing_dir * 5.6, "rot": _player_angle, "scale": Vector2.ONE,
			"spacing_mul": 1.0, "flash": 0.0, "outline": 0.0,
			"lean_vec": _player_lean, "z_offset": 13.5, "no_shadow": true,
			"shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
		})
	elif not _dead and _equipped_id() == "flashlight":
		_draw_items.append({
			"tex": WorldData.TEX_FLASHLIGHT, "slices": 3, "rows": 1, "row": 0,
			"pos": player_pos + facing_dir * 5.8, "rot": _player_angle, "scale": Vector2.ONE,
			"spacing_mul": 1.0, "flash": 0.0, "outline": 0.0,
			"lean_vec": _player_lean, "z_offset": 13.5, "no_shadow": true,
			"shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
		})

	# Build true 3D dynamic light sources (illuminate sprite stacks, ground & cast swinging night shadows!)
	var shader_lights: Array[Dictionary] = []
	_light_items.clear()

	# Priority 0: Car-Headlight-Style Soft Tactical Flashlight (natural warm beam + casts real dynamic shadows on illuminated targets!)
	if _flashlight_active():
		var lens_z := 13.5 * _renderer.layer_spacing + 1.0
		var lens_pos := player_pos + facing_dir * 7.8
		# True 3D directional spotlight (matches car headlight softness, casts real elongated shadows on zombies & obstacles!)
		shader_lights.append({
			"pos": player_pos + facing_dir * 12.0, "z": 11.0, "radius": 172.0,
			"color": Color(1.42, 1.32, 0.96),
			"cone_cos": 0.68, "dir": facing_dir, "cast_shadow": true,
		})
		# Soft car-headlight-style feathered air haze from the handheld lens (zero harsh glare!)
		_light_items.append({
			"pos": lens_pos + facing_dir * 26.0, "z": lens_z, "radius": 28.0, "rot": _player_angle,
			"scale": Vector2(1.85, 0.68),
			"color": Color(1.0, 0.93, 0.72, 0.16),
		})
		_light_items.append({
			"pos": lens_pos, "z": lens_z, "radius": 6.5, "rot": _player_angle, "scale": Vector2.ONE,
			"color": Color(1.0, 0.96, 0.84, 0.28),
		})

	# Priority 1: Gunfire muzzle flash (illuminates nearby zombies & walls!)
	if combat.muzzle_flash_t > 0.0:
		var mf_k := combat.muzzle_flash_t / 0.065
		shader_lights.append({
			"pos": combat.muzzle_pos, "z": 16.0, "radius": 115.0,
			"color": Color(2.4, 1.75, 0.82) * mf_k,
			"cone_cos": -1.0, "dir": Vector2.RIGHT,
		})
		_light_items.append({
			"pos": combat.muzzle_pos, "z": 16.0, "radius": 44.0, "rot": 0.0, "scale": Vector2.ONE,
			"color": Color(1.0, 0.78, 0.38, 0.55 * mf_k),
		})

	# Priority 2: Night & Dusk dynamic lights (streetlights, shop interior, car headlights — no player flashlight!)
	if _night_mix > 0.05:
		for lp in world.lamps:
			shader_lights.append({
				"pos": lp, "z": 24.0, "radius": 148.0,
				"color": Color(1.85, 1.02, 0.42) * _night_mix,
				"cone_cos": -1.0, "dir": Vector2.RIGHT,
			})
			_light_items.append({
				"pos": lp, "z": 22.0, "radius": 52.0, "rot": 0.0, "scale": Vector2.ONE,
				"color": Color(1.0, 0.68, 0.28, 0.28 * _night_mix),
			})
		# Convenience store: warm ivory-amber ceiling light vs icy cyan beverage cooler LED (warm/cool contrast!)
		var shop_glow := maxf(0.45, _night_mix)
		shader_lights.append({
			"pos": Vector2(114, -134), "z": 26.0, "radius": 96.0,
			"color": Color(1.38, 1.06, 0.68) * shop_glow,
			"cone_cos": -1.0, "dir": Vector2.RIGHT,
		})
		shader_lights.append({
			"pos": Vector2(148, -148), "z": 18.0, "radius": 88.0,
			"color": Color(0.44, 1.06, 1.42) * shop_glow,
			"cone_cos": -1.0, "dir": Vector2.RIGHT,
		})
		# Car headlights (directional spotlight cones!)
		for car in crowd.cars:
			var head_pos: Vector2 = car.pos + car.dir * 16.0
			shader_lights.append({
				"pos": head_pos, "z": 8.0, "radius": 115.0,
				"color": Color(1.45, 1.32, 0.92) * _night_mix,
				"cone_cos": 0.64, "dir": car.dir,
			})
			_light_items.append({
				"pos": car.pos + car.dir * 26.0, "z": 6.0, "radius": 24.0, "rot": car.rot,
				"scale": Vector2(1.5, 0.65),
				"color": Color(1.0, 0.92, 0.68, 0.18 * _night_mix),
			})

	# RV Dual Headlights (powerful warm directional cones when driving or at night!)
	if rv.headlights_on and (rv.driving or _night_mix > 0.08):
		var rv_fwd := Vector2.RIGHT.rotated(rv.angle)
		var rv_head := rv.pos + rv_fwd * 28.0
		var rv_glow := 1.0 if rv.driving else _night_mix
		shader_lights.append({
			"pos": rv_head, "z": 9.0, "radius": 175.0,
			"color": Color(1.65, 1.50, 1.08) * rv_glow,
			"cone_cos": 0.62, "dir": rv_fwd,
		})
		_light_items.append({
			"pos": rv.pos + rv_fwd * 38.0, "z": 8.0, "radius": 32.0, "rot": rv.angle,
			"scale": Vector2(1.7, 0.72),
			"color": Color(1.0, 0.94, 0.72, 0.20 * rv_glow),
		})

	_renderer.items = _draw_items
	_renderer.active_lights = shader_lights
	_renderer.sync_and_redraw(_ground_mat)

	_light_layer.camera_rotation = _cam_angle
	_light_layer.lights = _light_items
	_light_layer.queue_redraw()

	_rv_view.model_index = model_index
	_rv_view.camera_rotation = _cam_angle
	_rv_view.elapsed = _elapsed
	var hkind := String(_hovered_interact.get("kind", ""))
	if hkind == "rv_container":
		var ref_c: Dictionary = _hovered_interact.ref
		hkind = "crates" if String(ref_c.id) == "rv_crates" else "kitchen"
	_rv_view.hovered_kind = hkind
	_rv_view.queue_redraw()
