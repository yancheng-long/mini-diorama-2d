extends Node2D

# Lean orchestrator connecting WorldData, StackRenderer2D, LightLayer2D,
# CrowdSystem, CombatSystem and HudController.

const SHADER_TILT := preload("res://shaders/tilt_shift.gdshader")
const SHADER_AIM_MASK := preload("res://shaders/aim_cone_mask.gdshader")
const SHADER_GROUND := preload("res://shaders/ground_lighting.gdshader")
const SHADER_RAIN_SCREEN := preload("res://shaders/rain_screen.gdshader")
const WEAPON_IDS := ["revolver", "pistol", "rifle", "shotgun", "smg"]
const SPRINT_MUL := 1.40
const DOUBLE_TAP_MS := 250

var stamina := PlayerStamina.new()
var _last_shift_ms := -1000
var _sprint_held := false
var _stamina_spent_frame := false
var _world_music := preload("res://scripts/world_music.gd").new()
var _field_audio := preload("res://scripts/field_audio.gd").new()
var _shelter := 0.0
var _rain_wind := 0.16
var _weather_time := 0.0
const SFX_PICKUP := preload("res://assets/audio/field/take.wav")
const SFX_PAPER := preload("res://assets/audio/field/paper.wav")
const SFX_BOX := preload("res://assets/audio/field/box.wav")
const SFX_COIN := preload("res://assets/audio/field/coin.wav")
const SFX_CLOSE := preload("res://assets/audio/mix/door_close.wav")
const SFX_EQUIP := preload("res://assets/audio/mix/pickup.wav")
const SFX_SCRAPE := preload("res://assets/audio/mix/scrape.wav")
const SFX_SWITCH := preload("res://assets/audio/mix/switch.wav")
const SFX_WATER := preload("res://assets/audio/mix/water.wav")
const SFX_DOOR := preload("res://assets/audio/mix/door_open.wav")
const SFX_DOOR_BANG := preload("res://assets/audio/mix/door_bang.wav")
const SFX_DOOR_BREAK := preload("res://assets/audio/mix/door_break.wav")
const SFX_ZOMBIE_SHRIEK := preload("res://assets/audio/mix/zombie_shriek.wav")
const SFX_LOCK_CLICK := preload("res://assets/audio/mix/lock_click.wav")
const SFX_LOCK_UNLOCK := preload("res://assets/audio/mix/lock_unlock.wav")

static var peaceful_reset := false
static var saved_view := {}

var world := WorldData.new()
const HandLevel := preload("res://scripts/hand/level.gd")
@export_file("*.json") var level_path := ""
var hand:HandLevel
var city_stream := preload("res://scripts/city_stream.gd").new()
var chunk_store := WorldChunkStore.new()
var crowd := CrowdSystem.new()
var npc_manager := NpcManager.new()
var _trade_merchant: MerchantNpc = null
var _trade_phase: String = ""   # "" | "open"
var _world_view := preload("res://scripts/world_view.gd").new()
var combat := CombatSystem.new()
var rv := RvSystem.new()
var apt: ApartmentBuildingSystem
var light_probe := LightingProbe.new()
var hud := HudController.new()

var _ground := Sprite2D.new()
var _edge := Node2D.new()
var _edge_mat := ShaderMaterial.new()
var _shop_floor := Sprite2D.new()
var _ground_mat := ShaderMaterial.new()
var _renderer := StackRenderer2D.new()
var _light_layer := LightLayer2D.new()
var _camera := Camera2D.new()
var _tilt_mat := ShaderMaterial.new()
var _aim_mask_mat := ShaderMaterial.new()
var _guard_roof_t := 1.0
var _shop_roof_t := 1.0
var _shop_roof_alpha := 1.0

# Camera & view
const CAMERA_WHEEL_STEP := PI / 12.0
const CAMERA_TURN_RESPONSE := 18.0
var _cam_angle := 0.0
var _cam_turn_remaining := 0.0
var _cam_turn_velocity := 0.0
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
var _time_speed_mul := 1.0
var _dbg_time_label: Label = null
var _gust := false
var _blur_enabled := true
var _leaves: Array[Dictionary] = []
var _rain_active := false
var _rain_intensity := 0.0
var _rain_wetness := 0.0
var _rain_lightning := 0.0
var _lightning_cd := 14.0
var _rain_splash_acc := 0.0
var _rain_timer := 38.0
var _rain_mat := ShaderMaterial.new()
var _rain_overlay: ColorRect

# Player state (split upper/lower body for independent movement & mouse aim!)
var player_pos := Vector2(-34.0, -34.0)
var player_road_layer: int = 0
var player_terrain_z: float = 0.0
var _player_vel := Vector2.ZERO
var _player_angle := 0.6       # Upper body / aim facing (tracks mouse)
var _lower_angle := 0.6        # Lower body / legs facing (tracks movement direction)
var _gait := preload("res://scripts/locomotion_pose.gd").new()
var _player_anim_t := 0.0
var _player_row := 0           # Lower body animation row
var _upper_row := 0            # Upper body animation row
var _interact_t := 0.0         # Universal upper-body interact reach timer
var _interact_angle := 0.0     # Target angle during interact reach
var _drag_table: Dictionary = {}  # Active movable furniture being dragged by the player
var _drag_sfx_t := 0.0
var _step_noise_t := 0.0
var _stealth_crouch := false
var _startle_sfx_cd := 0.0
var _bag_open_delay := 0.0     # Pre-open character rummaging animation timer
var _axe_pose := preload("res://scripts/axe_pose.gd").new()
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
var _tt_place_hold_t := 0.0
var _tt_noise_cd := 0.0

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
var _exit_drive_hold_t: float = 0.0

# Pre-allocated draw buffers (zero GC churn per frame)
var _draw_items: Array[Dictionary] = []
var _light_items: Array[Dictionary] = []
var _flying_pickups: Array[Dictionary] = []


func _ready() -> void:
	_setup_input_actions()
	if peaceful_reset and saved_view.has("seed"):
		chunk_store.set_world_seed(saved_view.seed)
	_ground_mat.shader = SHADER_GROUND if level_path.is_empty() else preload("res://shaders/hand_ground.gdshader")
	city_stream.Surface.prepare_tiles()
	if level_path.is_empty():
		world.build_district(chunk_store)
		apt = world.apartments[0]
		_setup_original_ground()
	else:
		hand = HandLevel.new()
		hand.setup(self,level_path)
		# The streamed floor pieces own the ground material on this path.
		add_child(_ground)
		add_child(_edge)
		add_child(_shop_floor)
		_edge.hide()
		hand.tick(self,player_pos,true)
	_renderer.power_wires = world.power_wire_spans
	_renderer.bind_district(world)
	rv.setup()
	crowd.setup(world,rv,apt)

	_renderer.z_index = 0
	add_child(_renderer)

	_light_layer.z_index = 20
	add_child(_light_layer)

	_camera.ignore_rotation = false
	add_child(_camera)
	_camera.make_current()

	add_child(combat)
	combat.setup(world, crowd, _renderer)
	add_child(_field_audio)
	add_child(_world_music)
	combat.gold_dropped.connect(_collect_ground_gold)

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

	_rain_mat.shader = SHADER_RAIN_SCREEN
	_rain_overlay = ColorRect.new()
	_rain_overlay.material = _rain_mat
	_rain_overlay.visible = false
	_rain_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rain_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post_layer.add_child(_rain_overlay)
	if hand != null: hand.climate.setup(self,post_layer,hand.data.get("surface",{}))
	var sr := Rect2(-1e8,-1e8,0,0) if world.authored else WorldData.SHOP_INTERIOR_RECT
	_ground_mat.set_shader_parameter("u_shop_rect", Vector4(sr.position.x, sr.position.y, sr.size.x, sr.size.y))

	add_child(hud)
	hud.backpack.cassette_deck.attach_badge(hud)
	combat.enemy_defeated.connect(hud.backpack.cassette_deck.score.on_defeat)
	hud.backpack.turntable_deck.attach_badge(hud)
	_build_debug_time_ui()
	hud.action_key_pressed.connect(_trigger_key)
	hud.backpack_toggled.connect(_toggle_backpack)
	hud.backpack.closed.connect(func(): hud.blueprint_build.close_ui(); hud.lockpick_ui.close_ui(); if hud.merchant_trade.is_open: _on_merchant_trade_cancelled())
	hud.backpack.try_drop_blueprint_cb = func(iid: String, sp: Vector2): return hud.blueprint_build.try_drop_from_backpack(iid, sp)
	hud.backpack.try_drop_lockpick_cb = func(iid: String, sp: Vector2): return hud.lockpick_ui.try_insert_lockpick(iid, sp)
	hud.merchant_trade.trade_confirmed.connect(_on_merchant_trade_confirmed)
	hud.merchant_trade.trade_cancelled.connect(_on_merchant_trade_cancelled)
	hud.merchant_trade.cancel_animation_finished.connect(_exit_merchant_trade)
	hud.lockpick_ui.lock_click_sfx.connect(func(c: float): combat.play_sfx(SFX_LOCK_CLICK, lerpf(-9.0, -2.5, c), 0.10))
	hud.lockpick_ui.door_unlocked.connect(_on_lockpick_door_unlocked)
	hud.lockpick_ui.lockpick_returned.connect(func(): hud.backpack.add_pouch_item("lockpick", "开锁器", ItemCatalog.world_tex("lockpick"), ItemCatalog.world_slices("lockpick")))
	hud.lockpick_ui.closed.connect(func(): if hud.backpack.is_open: hud.backpack.close_bag())
	hud.water_tank.bottle_fill_completed.connect(_on_water_tank_fill_bottle)
	hud.water_tank.direct_drink_requested.connect(_on_water_tank_direct_drink)
	hud.water_tank.sponge_replace_requested.connect(_on_water_tank_replace_sponge)
	hud.blueprint_build.build_click_sfx.connect(_on_blueprint_build_sfx)
	hud.blueprint_build.build_completed.connect(_on_blueprint_build_completed)
	hud.manual_paper.page_flipped.connect(func(is_cover: bool): combat.play_sfx(SFX_PAPER, -4.5 if is_cover else -7.5, 0.14))
	# Survival Pocket Notebook is docked permanently at the TOP of the Tab wheel.
	# Starter pack for immediate testing: 1 Water (right-click Drink) + 1 Authentic & 1 Counterfeit Feitian Moutai (Red collectible, right-click Inspect!)
	hud.backpack.add_pouch_item("water", "矿泉水", WorldData.TEX_BOTTLE, 5, Vector2(-52.0, 12.0))
	hud.backpack.add_pouch_item("moutai", "飞天陈酿", WorldData.TEX_MOUTAI, 5, Vector2(6.0, -14.0), {"is_fake": false})
	hud.backpack.add_pouch_item("moutai", "飞天陈酿", WorldData.TEX_MOUTAI, 5, Vector2(54.0, 22.0), {"is_fake": true})
	hud.backpack.add_pouch_item("lockpick", "开锁器", ItemCatalog.world_tex("lockpick"), ItemCatalog.world_slices("lockpick"), Vector2(-18.0, 32.0))
	hud.backpack.add_pouch_item("fire_axe", "消防斧", ItemCatalog.world_tex("fire_axe"), ItemCatalog.world_slices("fire_axe"), Vector2(22.0, -32.0))
	hud.backpack.item_inspect_requested.connect(_on_item_inspect_requested)
	hud.hotbar.backpack_clicked.connect(_toggle_backpack)
	hud.hotbar.item_landed.connect(_on_hotbar_item_landed)
	hud.backpack.item_used.connect(_on_backpack_item_used)
	hud.backpack.item_dropped_to_world.connect(_on_backpack_item_dropped)
	hud.backpack.box_tapped.connect(func(opened: bool): combat.play_sfx(SFX_BOX, -2.5 if opened else -6.5, 0.12))
	hud.backpack.container_item_taken.connect(_on_container_item_taken)
	hud.backpack.container_item_stored.connect(_on_container_item_stored)
	hud.backpack.container_zone_revealed.connect(func(): combat.play_sfx(SFX_PAPER, -3.5, 0.10))
	hud.backpack.collectible_revealed.connect(_on_collectible_revealed)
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
		_stream_at_player(true)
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
		var location: Dictionary = saved_view.get("visitor", {})
		if not location.is_empty():
			var block := world.chunks.apartment_at(player_pos)
			if block != null and block.building_id == location.building:
				apt = block
				crowd._apt = apt
				player_pos = apt.restore_visitor(player_pos, location, _renderer.layer_spacing)
		saved_view.clear()

	crowd.populate_initial(player_pos, peaceful_reset or world.authored)
	crowd.set_npc_manager(npc_manager)
	npc_manager.clear()
	if not world.authored:
		npc_manager.spawn(LittleGirlNpc.new())
		npc_manager.spawn(MerchantNpc.new())
		npc_manager.spawn(MerchantNpc.make_seller())
		npc_manager.spawn(MerchantNpc.make_order_vendor("order_supply", Vector2(-28, -10), 1))
		npc_manager.spawn(MerchantNpc.make_order_vendor("order_repair", Vector2(14, 4), 3))
	else:
		hand.survivors(self)
	peaceful_reset = false

	_cam_pos = player_pos + Vector2.UP.rotated(_cam_angle) * _current_actor_z()
	_camera.position = _cam_pos
	_camera.zoom = Vector2.ONE * _cam_zoom
	_camera.rotation = _cam_angle
	_update_lighting()


func _setup_original_ground() -> void:
	_ground.texture = preload("res://scripts/city_surface.gd").main_texture()
	_ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ground.material = _ground_mat
	_ground.z_index = -100
	add_child(_ground)
	_edge_mat.shader = preload("res://shaders/district_edge.gdshader")
	_edge_mat.set_shader_parameter("map_half", _ground.texture.get_size() * .5)
	_edge.material = _edge_mat
	_edge.show_behind_parent = true
	_edge.draw.connect(_draw_district_edge)
	_ground.add_child(_edge)

	if not world.south_block.is_empty():
		var loop := Sprite2D.new()
		var surface := preload("res://scripts/city_surface.gd")
		loop.texture = surface.loop_texture(world.south_block)
		loop.centered = false
		loop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		loop.material = _ground_mat
		loop.position = surface.extent(world.south_block).position
		loop.z_index = -96
		add_child(loop)
	for street:Dictionary in [world.west_street,world.south_street]:
		if street.is_empty():
			continue
		var paving := Sprite2D.new()
		paving.texture = WorldData.StreetPlan.surface(street)
		paving.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		paving.material = _ground_mat
		paving.position = street.edge+street.axis*street.length*.5-street.normal*street.half
		paving.rotation = street.axis.angle()
		paving.scale.y = street.axis.cross(street.normal)
		paving.z_index = -95
		add_child(paving)

	_shop_floor.texture = WorldData.TEX_SHOP_FLOOR
	_shop_floor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_shop_floor.material = _ground_mat
	_shop_floor.position = WorldData.SHOP_POS
	_shop_floor.z_index = -90
	add_child(_shop_floor)

	var barber_floor := Sprite2D.new()
	barber_floor.texture = BarberShop.FLOOR
	barber_floor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	barber_floor.material = _ground_mat
	barber_floor.position = BarberShop.CENTER
	barber_floor.z_index = _shop_floor.z_index
	add_child(barber_floor)

	for sh in world.enterable_shops:
		var sf := Sprite2D.new()
		sf.texture = sh.floor_tex
		sf.vframes = sh.floor_rows
		sf.frame = sh.finish_row
		sf.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sf.material = _ground_mat
		sf.position = sh.center
		sf.z_index = _shop_floor.z_index
		add_child(sf)

	for block in world.apartments:
		if block is LaneResidence and block.has_court:
			var path := Sprite2D.new()
			path.texture = LaneResidence.GARDEN_PATH if block.garden else LaneResidence.PAVING
			path.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			path.material = _ground_mat
			var lot: Rect2i = LaneResidence.P.GARDEN_PATH if block.garden else LaneResidence.P.PAVING
			path.position = block.origin + Vector2(lot.get_center())
			path.z_index = _shop_floor.z_index
			add_child(path)

	if not world.court.is_empty():
		var drive := Sprite2D.new()
		drive.texture = WorldData.COURT_GROUND
		drive.vframes = 2
		drive.frame = int(world.court.extra)
		drive.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		drive.material = _ground_mat
		drive.position = Vector2(world.court.origin + WorldData.Court.SIZE/2)
		drive.z_index = _shop_floor.z_index
		add_child(drive)


func _stream_at_player(force:=false) -> void:
	if hand != null:
		hand.tick(self,player_pos,force)
	else:
		city_stream.tick(self,player_pos,force)


func _exit_tree() -> void:
	if hand != null:
		hand.save(self)


# Four strips outside the playable sprite. Geometry is recorded once.
func _draw_district_edge() -> void:
	var size := _ground.texture.get_size()
	var corner := -size * .5
	const PAD := 256.0
	var span := Vector2(size.x + 2.0 * PAD, PAD)
	_edge.draw_rect(Rect2(corner - Vector2.ONE * PAD, span), Color.WHITE)
	_edge.draw_rect(Rect2(corner + Vector2(-PAD, size.y), span), Color.WHITE)
	_edge.draw_rect(Rect2(corner - Vector2(PAD, 0.0), Vector2(PAD, size.y)), Color.WHITE)
	_edge.draw_rect(Rect2(corner + Vector2(size.x, 0.0), Vector2(PAD, size.y)), Color.WHITE)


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
	if hand != null: hand.climate.advance(hours)
	_hour = fposmod(_hour + hours, 24.0)
	_update_lighting()


func _update_lighting() -> void:
	var sample := world.sample_lighting(_hour, _rain_intensity)
	_renderer.shadow_gain = sample.shadow_gain
	RenderingServer.set_default_clear_color(sample.bg)
	_edge.self_modulate = sample.bg
	_night_mix = sample.night_mix

	_renderer.sun_dir = sample.sun_dir
	_renderer.sun_color = sample.sun
	_renderer.ambient_color = sample.ambient
	_renderer.night_mix = _night_mix
	_renderer.clock_hour = _hour

	_tilt_mat.set_shader_parameter("blur_enabled", _blur_enabled)
	_tilt_mat.set_shader_parameter("night_mix", _night_mix)
	_tilt_mat.set_shader_parameter("mist", _rain_intensity)
	var atmo: Color = sample.atmo_tint
	_tilt_mat.set_shader_parameter("atmo_tint", Vector3(atmo.r, atmo.g, atmo.b))
	hud.update_clock(_hour, _clock_paused)


func _build_debug_time_ui() -> void:
	# Simple bottom-left debug time fast-forward bar for testing lighting & day/night transitions
	var dbg_layer := CanvasLayer.new()
	dbg_layer.layer = 12
	add_child(dbg_layer)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	panel.offset_left = 10.0
	panel.offset_bottom = -10.0
	panel.offset_top = -42.0
	panel.offset_right = 430.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.07, 0.09, 0.78)
	sb.border_color = Color(0.35, 0.40, 0.46, 0.75)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	panel.add_theme_stylebox_override("panel", sb)
	dbg_layer.add_child(panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	panel.add_child(row)

	_dbg_time_label = Label.new()
	_dbg_time_label.text = "测试时间 16:35 [1x]"
	_dbg_time_label.add_theme_font_size_override("font_size", 12)
	_dbg_time_label.add_theme_color_override("font_color", Color(0.92, 0.90, 0.80))
	row.add_child(_dbg_time_label)

	var add_btn := func(txt: String, cb: Callable) -> void:
		var b := Button.new()
		b.text = txt
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(cb)
		row.add_child(b)

	add_btn.call("暂停", func():
		_clock_paused = not _clock_paused
		_update_lighting()
	)
	for mul in [1.0, 10.0, 60.0, 300.0]:
		var m: float = mul
		add_btn.call("%dx" % int(m), func():
			_clock_paused = false
			_time_speed_mul = m
		)
	add_btn.call("+1h", func(): _advance_clock(1.0))
	add_btn.call("+3h", func(): _advance_clock(3.0))


func _is_any_modal_ui_open() -> bool:
	return hud.backpack.is_open or hud.item_inspect.is_open or hud.manual_paper.is_open or hud.water_tank.is_open or hud.blueprint_build.is_open or hud.lockpick_ui.is_open or hud.merchant_trade.is_open or (not _trade_phase.is_empty()) or hud.radio_menu.is_open or hud.smartwatch.expanded


func _camera_input_locked() -> bool:
	return (
		_is_any_modal_ui_open() or hud.quick_wheel.is_open or _bag_open_delay > 0.0
		or _interact_t > 0.0 or not _active_search.is_empty() or not _drag_table.is_empty()
		or _aiming or rv.is_in_transit() or _exit_drive_hold_t > 0.0
	)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_has_pointer = true

	if event is InputEventKey and not event.echo:
		if event.physical_keycode == KEY_TAB:
			if event.pressed and not _is_any_modal_ui_open() and not _dead:
				var xform := get_viewport().get_canvas_transform()
				hud.quick_wheel.open_wheel(xform * player_pos, hud.backpack.count_item_total("water"), combat.ammo[combat.selected], has_revolver)
			elif not event.pressed and hud.quick_wheel.is_open:
				hud.quick_wheel.release_and_close()
			return

	if event is InputEventKey and not event.echo and event.physical_keycode == KEY_SHIFT and not _dead and not rv.driving and not _is_any_modal_ui_open():
		if event.pressed:
			# Pressing Shift immediately interrupts axe charge (spent stamina is NOT refunded!)
			combat.cancel_axe_charge()
			var now_ms := Time.get_ticks_msec()
			_sprint_held = (now_ms - _last_shift_ms <= DOUBLE_TAP_MS)
			_last_shift_ms = -1000 if _sprint_held else now_ms
		else:
			_sprint_held = false
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			if not _drag_table.is_empty():
				_release_drag_table(true)
				return
			if hud.item_inspect.is_open:
				hud.item_inspect.close_inspect()
				return
			if hud.manual_paper.is_open:
				hud.manual_paper.close_manual()
				return
			if hud.water_tank.is_open:
				hud.water_tank.close_tank()
				return
			if hud.blueprint_build.is_open:
				hud.blueprint_build.close_ui()
				hud.backpack.close_bag()
				return
			if rv.driving:
				rv.start_sit_out_transit()
				combat.play_sfx(SFX_DOOR, -5.5, 0.06)
				return
			if hud.smartwatch.expanded:
				hud.smartwatch.close_closeup()
			elif hud.backpack.is_open:
				hud.backpack.close_bag()
			else:
				hud.radio_menu.toggle_radio(_blur_enabled)
			return
		if rv.driving:
			return
		if _is_any_modal_ui_open():
			return
		match event.physical_keycode:
			KEY_Q:
				if hand != null and hand.discovery.applies(apt) and not _camera_input_locked():
					hand.discovery.next_target = true
			KEY_1, KEY_2, KEY_3, KEY_4:
				hud.hotbar.select_slot(event.physical_keycode - KEY_1)
			KEY_MINUS, KEY_EQUAL:
				if not _camera_input_locked():
					var zoom_step := 0.35 if event.physical_keycode == KEY_EQUAL else -0.35
					_zoom_goal = clampf(_zoom_goal + zoom_step, 1.55, 5.5)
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
			KEY_F4:
				if hand != null:
					hand.climate.toggle_clean()
			KEY_F7:
				if hand != null:
					hand.climate.set_weather(self,"clear" if hand.climate.snow_target>0. else "snow")
			KEY_F6:
				_rain_active = not _rain_active
				_rain_timer = 75.0 if _rain_active else 60.0
				var xform_r := get_viewport().get_canvas_transform()
				hud.spawn_float_toast(xform_r * (player_pos + Vector2.UP.rotated(_cam_angle) * 28.0), "暴雨降临" if _rain_active else "雨渐停歇", Color("7ec8f6"))
			KEY_U:
				crowd.queue_horde(16, 500)
			KEY_F8:
				crowd.stress_wave = true
				crowd.queue_horde(320, 500)
				_zoom_goal = 1.7
				hud.show_perf()
			KEY_N:
				_restart_in_place()
			KEY_SPACE:
				if not _drag_table.is_empty():
					_release_drag_table(true)
			KEY_V:
				if _drag_table.is_empty(): _start_action("roll", 0.36)
			KEY_H:
				if _drag_table.is_empty(): _start_action("punch", 0.28)
			KEY_K:
				if _drag_table.is_empty(): _start_action("kick", 0.34)
			KEY_T:
				if _drag_table.is_empty(): _start_action("wave", 0.70)
			KEY_X:
				_dead = not _dead
				if not _dead:
					health = 100

	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			if event.pressed and not _is_any_modal_ui_open() and not _dead:
				hud.quick_wheel.open_wheel(event.position, hud.backpack.count_item_total("water"), combat.ammo[combat.selected], has_revolver)
			elif not event.pressed and hud.quick_wheel.is_open:
				hud.quick_wheel.release_and_close()
			return
		if _is_any_modal_ui_open() or hud.quick_wheel.is_open:
			return
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and event.pressed:
			if _camera_input_locked():
				return
			var direction := 1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1
			if event.ctrl_pressed:
				_zoom_goal = clampf(_zoom_goal + direction * 0.35, 1.55, 5.5)
			else:
				var steps: float = event.factor if event.factor > 0.0 else 1.0
				_cam_turn_remaining -= direction * CAMERA_WHEEL_STEP * steps
		elif event.button_index == MOUSE_BUTTON_RIGHT and not _dead:
			if rv.driving:
				if event.pressed:
					rv.headlights_on = not rv.headlights_on
					combat.play_sfx(SFX_SWITCH, -7.0, 0.08)
			elif _equipped_id() == "flashlight":
				if event.pressed:
					_toggle_flashlight()
			elif _equipped_id() == "manual_water":
				if event.pressed:
					hud.manual_paper.open_manual(rv, hud.backpack.count_item_total("blueprint_rain") > 0)
					combat.play_sfx(SFX_PAPER, -5.0, 0.08)
			elif bool(ItemCatalog.spec(_equipped_id()).get("is_axe", false)):
				if event.pressed:
					if stamina.value >= PlayerStamina.AXE_COST and not Input.is_physical_key_pressed(KEY_SHIFT) and not combat.axe_charging:
						_has_pointer = true
						combat.begin_axe_charge(_equipped_id())
				else:
					if combat.axe_charging:
						if combat.is_axe_ready():
							_execute_axe_swing()
						else:
							# Tap RMB: automatically finish charging to 100% and release!
							combat.axe_auto_release = true
			elif _is_weapon_equipped():
				_aiming = event.pressed
				if _aiming:
					_has_pointer = true
				else:
					_held = false
			elif not event.pressed:
				_aiming = false
				_held = false
		elif event.button_index == MOUSE_BUTTON_LEFT and not _dead:
			_has_pointer = true
			if event.pressed:
				if rv.driving:
					return
				if not _drag_table.is_empty():
					_release_drag_table(true)
					return
				if not _aiming and not _hovered_interact.is_empty():
					if _hovered_interact.in_range:
						do_interact(_hovered_interact)
				elif _equipped_id() == "water":
					_use_equipped_water()
				elif _equipped_id() == "blueprint_rain":
					_use_blueprint_rain()
				elif _aiming and _is_weapon_equipped():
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


func _show_axe_pose(held_id: String) -> bool:
	return not _dead and not rv.driving and not hud.backpack.is_open and bool(ItemCatalog.spec(held_id).get("is_axe", false))


func _execute_axe_swing() -> void:
	var ares := combat.release_axe(player_pos, _player_angle, _current_actor_z(), Callable(self, "_has_line_of_sight"))
	if not ares.is_empty():
		_axe_pose.release()
		_hitstop = maxf(_hitstop, float(ares.get("hitstop", 0.0)))
		_shake = maxf(_shake, float(ares.get("shake", 0.0)))
		_shake_dir = ares.get("shake_dir", Vector2.ZERO)
		if bool(ares.get("did_damage", false)):
			var d_res := hud.hotbar.spend_selected_durability()
			if bool(d_res.get("degraded", false)):
				combat.play_sfx(SFX_BOX, -1.5, 0.25)
				hud.spawn_float_toast(get_viewport().get_visible_rect().size * 0.5 + Vector2(0.0, -56.0), "斧子磨损严重！" if String(d_res.id) == "fire_axe_worn" else "斧子已损坏！", Color("f2c14e") if String(d_res.id) == "fire_axe_worn" else Color("e05248"))


func _equipped_id() -> String:
	return str(hud.hotbar.get_selected_item().id)


func _find_hotbar_slot_anchor(item_id: String, y_offset: float) -> Vector2:
	for si in hud.hotbar.slots.size():
		if String(hud.hotbar.slots[si].id) == item_id:
			var sr := hud.hotbar.get_slot_rect(si)
			return Vector2(sr.get_center().x, sr.position.y - y_offset)
	return Vector2.ZERO


func _is_weapon_equipped() -> bool:
	return _equipped_id() in WEAPON_IDS


func _current_aim_half_rad() -> float:
	# Smooth ease-out curve from 120 deg total (60 deg half) -> 45 deg total (22.5 deg half)!
	var curve := 1.0 - pow(1.0 - clampf(_aim_focus, 0.0, 1.0), 2.4)
	return lerpf(deg_to_rad(60.0), deg_to_rad(22.5), curve)


func _on_hotbar_item_landed(_slot_idx: int, item_id: String) -> void:
	combat.play_sfx(SFX_EQUIP, -3.0, 0.08)
	if item_id == "revolver":
		has_revolver = true
		combat.play_sfx(CombatSystem.SFX_RELOADS[0], -7.0, 0.02)


func _release_drag_table(show_toast: bool = true) -> void:
	if _drag_table.is_empty():
		return
	var tpos := Vector2(_drag_table.pos)
	_drag_table = {}
	_player_spacing = 1.0
	combat.play_sfx(SFX_BOX, -7.0, 0.08)
	if show_toast:
		var xp := get_viewport().get_canvas_transform() * (tpos + Vector2.UP.rotated(_cam_angle) * (apt.player_z + 14.0))
		hud.spawn_float_toast(xp, "已放置木餐桌", Color("d8ccb0"))


func _toggle_backpack() -> void:
	_release_drag_table(false)
	if hud.radio_menu.is_open:
		return
	if hud.quick_wheel.is_open:
		hud.quick_wheel.release_and_close()
	if hud.backpack.is_open:
		if hud.merchant_trade.is_open and (hud.merchant_trade.is_cancelling() or hud.merchant_trade.is_celebrating() or hud.merchant_trade.start_cancel_rollback()):
			return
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
	combat.play_sfx(SFX_BOX, -8.0, 0.06)


func _on_backpack_item_used(item_id: String) -> void:
	if item_id == "water":
		_consume_water_anywhere()
	elif item_id == "blueprint_rain":
		_use_blueprint_rain()
	elif item_id == "manual_water":
		hud.backpack.close_bag()
		hud.manual_paper.open_manual(rv, hud.backpack.count_item_total("blueprint_rain") > 0)
		combat.play_sfx(SFX_PAPER, -5.0, 0.08)


func _use_blueprint_rain() -> void:
	var xform := get_viewport().get_canvas_transform()
	var up_dir := Vector2.UP.rotated(_cam_angle)
	if rv.rain_mod_state != "none":
		hud.spawn_float_toast(xform * (player_pos + up_dir * 26.0), "房车已有雨水收集蓝图或已建成", Color("e8b864"))
		return
	if hud.backpack.consume_item_anywhere("blueprint_rain"):
		rv.place_rain_blueprint()
		combat.play_sfx(SFX_PAPER, -3.5, 0.08)
		_spawn_grab_ripple(rv.water_tank_pos(), 14.0)
		hud.spawn_float_toast(xform * (rv.pos + up_dir * 32.0), "蓝图虚影已部署到房车！靠近交互并投入材料修理建造", Color("72d8ff"))


func _open_merchant_trade_now(m: MerchantNpc) -> void:
	if m != null and m.order != null:
		m.sync_order_stock()
	if m == null or not m.alive or m.has_traded:
		return
	_trade_merchant = m
	_trade_phase = "open"
	m.is_trading = true
	m.vel = Vector2.ZERO
	_player_vel = Vector2.ZERO
	var m_tex := preload("res://assets/sprites/ui_merchant_suitcase_hd.png")
	var m_cont := SearchableContainer.create_instance("merchant_suitcase_" + m.id, "merchant_suitcase", m.pos, Vector2(12, 8), m_tex, m_tex, m_tex)
	m_cont["name"] = "商人手提箱"
	if m.order != null:
		m_cont["name"] = m.display_name + " · " + m.order.action_label()
		m_cont["order_issuer"] = m.id
		if not m.order.is_pickup() and not m.order.is_complete():
			m_cont["delivery_ticket"] = m.order.ticket
	m_cont["searched_world"] = true
	m_cont["zones"][0]["state"] = "revealed"
	var z_items: Array[Dictionary] = []
	if m.mode == MerchantNpc.TradeMode.SELL:
		var spread := m.stock_items.size()
		for si in spread:
			var sid := String(m.stock_items[si])
			var ox := (float(si) - float(spread - 1) * 0.5) * 44.0
			z_items.append({
				"id": sid, "count": 1,
				"pos": Vector2(ox, sin(float(si) * 1.9) * 10.0),
				"vel": Vector2.ZERO, "rot": randf_range(-0.18, 0.18),
				"vrot": 0.0, "lift": 0.0, "z_order": si + 1,
			})
	m_cont["zones"][0]["items"] = z_items
	_sync_backpack()
	hud.backpack.open_with_container(m_cont)
	hud.merchant_trade.open_trade(m, m_cont)
	combat.play_sfx(SFX_PAPER, -5.0, 0.08)


func _tick_merchant_trade(_dt: float) -> void:
	if _trade_merchant == null or _trade_phase.is_empty():
		return
	if not _trade_merchant.alive:
		_on_merchant_trade_cancelled()


func _on_merchant_trade_confirmed(_btn_pos: Vector2, payout: int) -> void:
	var ui := hud.merchant_trade
	if payout < 0:
		hud.gold_hud.spend_to(ui._last_port_c, -payout, ItemCatalog.hd_tex("gold_nugget_3"), ItemCatalog.hd_slices("gold_nugget_3"))
	ui.get_staged_items().clear()
	ui.begin_receipt(payout)


func _on_merchant_trade_cancelled() -> void:
	if hud.merchant_trade.settled:
		_exit_merchant_trade()
		return
	if hud.merchant_trade.is_cancelling():
		return
	# Atomic rollback with return bounce animation whenever misplaced items exist!
	if hud.merchant_trade.is_open:
		hud.merchant_trade.restore_snapshots()
	_exit_merchant_trade()


func _exit_merchant_trade() -> void:
	if hud.merchant_trade.collecting and _trade_merchant != null:
		hud.backpack._cancel_drag()
		hud.backpack._cancel_scoop()
		_trade_merchant.finish_collection()
	if _trade_merchant != null and _trade_merchant.order != null:
		_trade_merchant.sync_order_stock()
	if _trade_merchant != null:
		_trade_merchant.is_trading = false
		_trade_merchant.is_waving_player = false
	_trade_merchant = null
	_trade_phase = ""
	_player_spacing = 1.0
	if hud.merchant_trade.is_open:
		hud.merchant_trade.close_trade()
	if hud.backpack.is_open:
		hud.backpack.close_bag()


func _on_lockpick_door_unlocked(door_ref: Dictionary) -> void:
	combat.play_sfx(SFX_LOCK_UNLOCK, -1.0, 0.05)
	var dpos := Vector2(door_ref.get("door_pos", door_ref.get("pos", player_pos)))
	crowd.emit_noise(dpos, 45.0, apt.player_z if apt.in_building else 0.0, false)
	var xp := get_viewport().get_canvas_transform() * (dpos + Vector2.UP.rotated(_cam_angle) * (apt.player_z + 20.0))
	hud.spawn_float_toast(xp, "门锁已解开", Color("a4f2b4"))


func _on_blueprint_build_sfx(step: int, completed: bool) -> void:
	if completed:
		combat.play_sfx(SFX_BOX, -1.5, 0.04)
		combat.play_sfx(SFX_PICKUP, -2.0, 0.04)
	else:
		# Escalating excitement pitch on each of the 5 build clicks!
		combat.play_sfx(SFX_EQUIP, -5.0, 0.008, pow(2.0, float(step) / 12.0))


func _on_blueprint_build_completed() -> void:
	_rain_active = true
	_rain_timer = 65.0
	_spawn_grab_ripple(rv.water_tank_pos(), 16.0)
	# Unlock the Water System Manual chapter directly inside the player's unique Survival Pocket Notebook!
	hud.manual_paper.unlocked_water_manual = true
	var xform := get_viewport().get_canvas_transform()
	var up_dir := Vector2.UP.rotated(_cam_angle)
	hud.spawn_float_toast(xform * (rv.pos + up_dir * 34.0), "生存笔记本已解锁新章节：《蓄水系统说明书》", Color("f6e094"))


func _on_water_tank_replace_sponge() -> void:
	if hud.backpack.consume_item_anywhere("sponge"):
		rv.replace_sponge()
		combat.play_sfx(SFX_BOX, -3.5, 0.06)
		var xform := get_viewport().get_canvas_transform()
		var up_dir := Vector2.UP.rotated(_cam_angle)
		hud.spawn_float_toast(xform * (player_pos + up_dir * 26.0), "已更换全新过滤海绵 (100%)", Color("f6dc74"))


func _on_water_tank_fill_bottle() -> void:
	if rv.rain_water < 25.0:
		return
	if not _route_pickup(rv.water_tank_pos(), 12.0, "water", "矿泉水", WorldData.TEX_BOTTLE, 5, WorldData.TEX_UI_WATER_HD, 15, true, Color("8cd8f8")):
		return
	rv.rain_water = maxf(0.0, rv.rain_water - 25.0)
	bag += 1


func _on_water_tank_direct_drink() -> void:
	if rv.rain_water < 15.0:
		return
	rv.rain_water = maxf(0.0, rv.rain_water - 15.0)
	health = mini(100, health + 25)
	stress = maxf(0.0, stress - 18.0)
	combat.play_sfx(SFX_WATER, -4.0, 0.05)
	var xform := get_viewport().get_canvas_transform()
	var up_dir := Vector2.UP.rotated(_cam_angle)
	hud.spawn_float_toast(xform * (player_pos + up_dir * 26.0), "饮用雨水 · +25 生命", Color("6ee89a"))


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
	combat.play_sfx(SFX_BOX, -3.5, 0.06)
	var xform := get_viewport().get_canvas_transform()
	var up_dir := Vector2.UP.rotated(_cam_angle)
	hud.spawn_float_toast(xform * (player_pos + up_dir * 26.0), "已装入电池 (100%)", Color("6ee89a"))
	return true


func _toggle_flashlight() -> void:
	if not flashlight_has_battery or flashlight_battery <= 0.0:
		flashlight_on = false
		combat.play_sfx(SFX_SWITCH, -11.0, 0.03, 0.82)
		var xform := get_viewport().get_canvas_transform()
		var up_dir := Vector2.UP.rotated(_cam_angle)
		hud.spawn_float_toast(xform * (player_pos + up_dir * 26.0), "手电筒未装电池或已耗尽", Color("e8846c"))
		return
	flashlight_on = not flashlight_on
	combat.play_sfx(SFX_SWITCH, -7.0, 0.08)


func _flashlight_active() -> bool:
	return (not _dead) and _equipped_id() == "flashlight" and flashlight_on and flashlight_has_battery and flashlight_battery > 0.0


func _has_line_of_sight(from_pos: Vector2, to_pos: Vector2, ignore_door: bool = false) -> bool:
	if world.chunks.blocks_sight(from_pos, to_pos):
		return false
	if not world.authored and not ignore_door and not world.barber.door_open and WorldChunkManager._segment_hits_rect(from_pos, to_pos, BarberShop.DOOR_RECT):
		return false
	var segment := Rect2(from_pos,to_pos-from_pos).abs()
	for sh in world.enterable_shops:
		if sh.local_mask and not segment.intersects(Rect2(sh.corner,sh.size).grow(4.0),true):
			continue
		if sh.local_mask and not apt.in_building:
			for wall in sh.sight_walls:
				if WorldChunkManager._segment_hits_rect(from_pos,to_pos,wall):
					return false
		if not ignore_door and not sh.door_open and WorldChunkManager._segment_hits_rect(from_pos, to_pos, sh.door_rect):
			return false
	if not world.authored and not ignore_door and not world.door_open and not world.door_broken:
		var door_rect := Rect2(WorldData.DOOR_POS - Vector2(10.0, 3.0), Vector2(20.0, 6.0))
		if WorldChunkManager._segment_hits_rect(from_pos, to_pos, door_rect):
			return false
	return true


const MAX_DETECT_RANGE := 145.0

func _item_detect_range(item_pos: Vector2, sight_checked := false) -> float:
	# Strict wall occlusion: cannot see outline or interact with items through walls or closed door!
	if not sight_checked and not _has_line_of_sight(player_pos, item_pos):
		return 0.0
	# Without active flashlight beam: only close items reveal outline & hover interact!
	# Inside active flashlight beam cone: items reveal from much farther away!
	if _flashlight_active():
		var to_item := item_pos - player_pos
		var d := to_item.length()
		if d > 1.0 and (to_item / d).dot(Vector2.RIGHT.rotated(_player_angle)) >= 0.76:
			return MAX_DETECT_RANGE
	return 34.0


func _try_start_hotbar_reload() -> void:
	var has_hb_ammo := hud.hotbar.count_item_in_hotbar("ammo") > 0
	if not has_hb_ammo:
		var xform := get_viewport().get_canvas_transform()
		var up_dir := Vector2.UP.rotated(_cam_angle)
		hud.spawn_float_toast(xform * (player_pos + up_dir * 26.0), "请先将子弹拖入底部快捷栏", Color("e8846c"))
		return
	combat.start_reload(true)


# Only the nearby stair core owns the player's room, camera and interaction.
# The inactive building keeps its opened doors and searched containers.
func _update_apartment(dt: float) -> void:
	if not apt.in_building:
		var nearby := world.chunks.apartment_at(player_pos, 24.0)
		if nearby != null and apt != nearby:
			apt = nearby
			crowd._apt = apt
	if apt.in_building or apt.roof_alpha < .9999 or apt.bounds.has_point(player_pos):
		apt.update(player_pos, dt, _renderer.layer_spacing)


func _current_actor_z() -> float:
	# Rule 17: Single global elevation source of truth for ALL systems (drops, pickups, aim, camera, lighting, audio, zombie isolation).
	return apt.player_z if apt.in_building else player_terrain_z


func _on_backpack_item_dropped(item_id: String, item_name: String, count: int) -> void:
	if ItemCatalog.spec(item_id).has("currency_value"):
		_collect_ground_gold(item_id, player_pos, _current_actor_z(), count)
		return
	var drop_dir := Vector2.RIGHT.rotated(_player_angle + randf_range(-0.55, 0.55))
	var in_rv := rv.is_point_inside(player_pos)
	var drop_pos: Vector2
	if in_rv:
		# Strictly keep items dropped inside the RV on the RV interior floor (local coords + terrain_z that move with the RV!)
		drop_pos = player_pos + drop_dir * randf_range(5.0, 9.0)
		if rv.collides_world(drop_pos, 3.0) or not rv.is_point_inside(drop_pos):
			drop_pos = player_pos
		if item_id == "water":
			bag = maxi(0, bag - count)
		elif item_id == "flashlight" and hud.backpack.count_item_total("flashlight") <= 0:
			has_flashlight = false
			flashlight_on = false
		elif item_id == "revolver" and hud.backpack.count_item_total("revolver") <= 0:
			has_revolver = false
		rv.inner_pickups.append({
			"kind": item_id, "name": item_name,
			"local_pos": rv.to_local(drop_pos), "pos": drop_pos,
			"z_offset": 0.5, "count": count, "collected": false,
		})
	else:
		# Rule 17: Global Elevation-Aware Drop Rule (Street, Overpass, Hills, Convenience Store, Stairwells, Apartments!)
		var in_apt := apt.in_building
		var drop_dist := randf_range(7.0, 11.0) if in_apt else randf_range(12.0, 17.0)
		drop_pos = player_pos + drop_dir * drop_dist
		if world.collides(drop_pos, 4.0, player_road_layer) or rv.collides_world(drop_pos, 4.0) or apt.collides(drop_pos, 4.0):
			drop_pos = player_pos
		var drop_z := _current_actor_z() + 0.5
		if item_id == "water":
			bag = maxi(0, bag - count)
		elif item_id == "flashlight" and hud.backpack.count_item_total("flashlight") <= 0:
			has_flashlight = false
			flashlight_on = false
		elif item_id == "revolver" and hud.backpack.count_item_total("revolver") <= 0:
			has_revolver = false
		var drop_contents: Array = hud.backpack.take_last_dropped_bag_contents() if String(ItemCatalog.spec(item_id).get("equip_slot", "")) == "backpack" else []
		world.misc_pickups.append({
			"kind": item_id, "name": item_name,
			"pos": drop_pos, "z_offset": drop_z, "count": count, "collected": false,
			"bag_contents": drop_contents,
			"apt_building": apt.building_id if in_apt else "",
			"apt_floor": apt.current_floor if in_apt else 0,
			"apt_roof": in_apt and apt.on_roof,
			"apt_unit": apt.active_unit_id if in_apt else 0,
			"apt_room": apt.active_room if in_apt else "",
		})
	_spawn_dust(drop_pos, 5)
	combat.play_sfx(SFX_BOX, -5.0, 0.14)
	var xform := get_viewport().get_canvas_transform()
	var up_dir := Vector2.UP.rotated(_cam_angle)
	var toast_z := (rv.terrain_z + 14.0) if in_rv else (_current_actor_z() + 14.0)
	hud.spawn_float_toast(xform * (drop_pos + up_dir * toast_z), "已丢弃 %s" % item_name, Color("e6c884"))


func _consume_water_anywhere() -> void:
	if hud.backpack.consume_item_anywhere("water"):
		bag = maxi(0, bag - 1)
		health = mini(100, health + 25)
		stress = maxf(0.0, stress - 18.0)
		combat.play_sfx(SFX_WATER, -4.0, 0.05)
		_interact_t = 0.28
		_interact_angle = _player_angle
		_player_squash = Vector2(1.08, 0.94)
		var xform := get_viewport().get_canvas_transform()
		var up_dir := Vector2.UP.rotated(_cam_angle)
		hud.spawn_float_toast(xform * (player_pos + up_dir * 26.0), "+25 生命", Color("6ee89a"))


func _on_collectible_revealed(rarity: String) -> void:
	# A tuned interval keeps successive reveal tones consonant.
	if rarity not in ["green", "blue", "purple", "gold", "red"]:
		return
	combat.play_sfx(SFX_PICKUP, -3.0, 0.01)
	if rarity in ["purple", "gold", "red"]:
		var ratio := 1.25 if rarity == "purple" else 1.5
		get_tree().create_timer(0.12).timeout.connect(func(): combat.play_sfx(SFX_PICKUP, -3.0, 0.01, ratio))
	if rarity == "red":
		get_tree().create_timer(0.25).timeout.connect(func(): combat.play_sfx(SFX_PICKUP, -4.0, 0.01, 2.0))


func _on_item_inspect_requested(info: Dictionary) -> void:
	hud.item_inspect.open_inspect(
		String(info.get("item_id", "moutai")),
		String(info.get("item_name", "飞天陈酿")),
		String(info.get("rarity", "red")),
		bool(info.get("is_fake", false)),
		int(info.get("base_value", 2800))
	)
	combat.play_sfx(SFX_EQUIP, -5.0, 0.10)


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
		"open_notebook":
			hud.manual_paper.open_manual(rv, hud.backpack.count_item_total("blueprint_rain") > 0)
		"open_watch":
			hud.smartwatch.open_closeup()


func _restart_in_place() -> void:
	saved_view = {
		"point": player_pos, "facing": _player_angle, "yaw": _cam_angle,
		"zoom": _zoom_goal if apt.in_building else _cam_zoom, "hour": _hour, "paused": _clock_paused,
		"speed": _speed_mode, "wind": _gust, "blur": _blur_enabled, "outfit": model_index,
		"seed": chunk_store.world_seed, "visitor": apt.visitor_state(),
	}
	peaceful_reset = true
	get_tree().reload_current_scene.call_deferred()


func _on_radio_menu_action(action_id: String) -> void:
	match action_id:
		"resume":
			pass
		"restart":
			_restart_in_place()
		"toggle_blur":
			_blur_enabled = not _blur_enabled
			_update_lighting()
		"quit":
			get_tree().quit()


func _use_equipped_water() -> void:
	if hud.hotbar.consume_selected():
		bag = maxi(0, bag - 1)
		health = mini(100, health + 25)
		combat.play_sfx(SFX_WATER, -4.0, 0.05)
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
) -> bool:
	var xform := get_viewport().get_canvas_transform()
	var up_dir := Vector2.UP.rotated(_cam_angle)
	var start_screen := xform * (target_pos + up_dir * start_z)
	var screen_p := xform * (player_pos + up_dir * 26.0)

	# Default ALL pickups to bottom hotbar first; if hotbar is full, automatically overflow into Backpack!
	if hud.hotbar.can_fit_in_hotbar(item_id, stackable):
		hud.hotbar.fly_pickup_to_slot(start_screen, item_id, item_name, ui_tex, ui_slices, stackable)
		hud.spawn_float_toast(screen_p, "获得 %s" % item_name, toast_col)
	else:
		if not hud.backpack.add_pouch_item(item_id, item_name, ui_tex, ui_slices):
			hud.spawn_float_toast(screen_p, "空间不足，无法拾取", Color("e8846c"))
			return false
		hud.hotbar.fly_pickup_to_bag(start_screen, item_id, ui_tex, ui_slices)
		_flying_pickups.append({
			"tex": world_tex, "slices": world_slices,
			"start_pos": target_pos, "start_z": start_z,
			"t": 0.0, "dur": 0.34, "rot": 0.2, "to_bag": true,
		})
		combat.play_sfx(SFX_PICKUP, -3.5, 0.08)
		hud.spawn_float_toast(screen_p, "快捷栏已满 · %s → 背包" % item_name, toast_col)
	_spawn_grab_ripple(target_pos, start_z)
	return true


func do_interact(target: Dictionary) -> void:
	if hand != null and target.has("discovered") and not hand.discovery.can_commit(self, target):
		return
	var target_pos: Vector2 = target.get("pos", WorldData.DOOR_POS)
	if target.kind=="container" and target.ref.has("market_interior"):
		if apt.in_building or not target.ref.market_interior.contains_point(player_pos):
			return
	if target.kind != "door" and target.kind != "barber_door" and target.kind != "shop_door" and target.kind != "locked_door" and target.kind != "apt_door" and target.kind != "apt_roof_door" and not _has_line_of_sight(player_pos, target_pos):
		return
	if _target_requires_light(String(target.kind)):
		var tz := _current_actor_z() + 6.0
		if not _is_target_lit_enough(target_pos, tz):
			return

	if target.kind == "locked_door":
		var ld: Dictionary = target.ref
		if player_pos.distance_to(Vector2(ld.pos)) > 36.0:
			return
		ld["rattle_t"] = 0.45
		combat.play_sfx(SFX_CLOSE, -6.5, 0.08)
		var l_idx := int(ld.get("lobby_idx", -1))
		if l_idx >= 0 and l_idx < world.trapped_lobbies.size():
			world.trapped_lobbies[l_idx]["rattle_t"] = 1.65
			_spawn_sound_ripple(Vector2(ld.pos), 0.0, 22.0, Color(0.86, 0.56, 0.24), 0.52, true)
			crowd.emit_noise(Vector2(ld.pos), 48.0, 0.0, false)
		return

	if target.kind == "shop_door":
		var sh: EnterableShop = target.ref
		if player_pos.distance_to(sh.door_center) > 28.0 or not _has_line_of_sight(player_pos, sh.door_center, true):
			return
		if sh.door_open and sh.door_rect.grow(5.0).has_point(player_pos):
			return
		sh.door_open = not sh.door_open
		combat.play_sfx(SFX_DOOR if sh.door_open else SFX_CLOSE, -4.0, 0.045)
		crowd.emit_noise(sh.door_center, 75.0, 0.0, false)
		return

	if target.kind in ["door", "barber_door"]:
		if target.kind == "barber_door":
			target_pos = BarberShop.DOOR_CENTER
			if player_pos.distance_to(target_pos) > 26.0 or not _has_line_of_sight(player_pos, target_pos, true):
				return
			if world.barber.door_open and BarberShop.DOOR_RECT.grow(5.0).has_point(player_pos):
				return
			world.barber.door_open = not world.barber.door_open
		else:
			target_pos = WorldData.DOOR_POS
			world.door_open = not world.door_open
		var opened := world.barber.door_open if target.kind == "barber_door" else world.door_open
		combat.play_sfx(SFX_DOOR if opened else SFX_CLOSE, -4.0, 0.045)
		crowd.emit_noise(target_pos, 75.0, 0.0, false)
	elif target.kind == "apt_door":
		var u: Dictionary = target.ref
		if u.door_open and Rect2(u.door_pos - u.half, u.half * 2.0).grow(4.5).has_point(player_pos):
			return
		if bool(u.get("locked", false)) and not bool(u.get("broken", false)):
			_aiming = false
			_held = false
			_sync_backpack()
			hud.backpack.open_bag()
			hud.lockpick_ui.open_for_door(u)
			combat.play_sfx(SFX_LOCK_CLICK, -6.0, 0.08)
			return
		apt.toggle_door(u)
		combat.play_sfx(SFX_DOOR if u.door_open else SFX_CLOSE, -4.0, 0.045)
		crowd.emit_noise(Vector2(u.door_pos), 75.0, apt.player_z, false)
		var xp := get_viewport().get_canvas_transform() * (Vector2(u.door_pos) + Vector2.UP.rotated(_cam_angle) * (apt.player_z + 18.0))
		hud.spawn_float_toast(xp, "%s · %s" % [String(u.name), "已推开" if bool(u.door_open) else "已关闭"], Color("f4d474"))
		return
	elif target.kind == "apt_dining_table":
		_aiming = false
		_held = false
		_action_name = ""
		_drag_table = target.ref
		_drag_sfx_t = 0.0
		_player_squash = Vector2(1.08, 0.92)
		combat.play_sfx(SFX_BOX, -5.5, 0.06)
		var xp := get_viewport().get_canvas_transform() * (Vector2(_drag_table.pos) + Vector2.UP.rotated(_cam_angle) * (apt.player_z + 18.0))
		hud.spawn_float_toast(xp, "拖动木餐桌 · WASD移动 / 左键或空格放下", Color("f4d474"))
		return
	elif target.kind == "apt_roof_door":
		player_pos = apt.toggle_roof_access(player_pos, _renderer.layer_spacing)
		combat.play_sfx(SFX_DOOR, -4.0, 0.06)
		var xp := get_viewport().get_canvas_transform() * (player_pos + Vector2.UP.rotated(_cam_angle) * (apt.player_z + 20.0))
		var landing := "天台门厅" if apt.north_roof_landing else "%d.5F 楼道" % apt.floor_count
		hud.spawn_float_toast(xp, "已上楼顶天台" if apt.on_roof else "已返回 " + landing, Color("8ce0ff"))
		return
	elif target.kind == "rv_door":
		_aiming = false
		_held = false
		if rv.is_point_inside(player_pos):
			rv.start_exit_transit(player_pos)
		else:
			rv.start_enter_transit(player_pos)
		combat.play_sfx(SFX_DOOR, -4.0, 0.05)
		return
	elif target.kind == "rv_blueprint_site":
		if rv.rain_mod_state == "blueprint":
			_sync_backpack()
			hud.backpack.open_bag()
			hud.blueprint_build.open_for_rv(rv, hud.backpack)
			combat.play_sfx(SFX_PAPER, -5.0, 0.08)
		return
	elif target.kind == "rv_water_tank":
		if rv.has_rain_collector:
			hud.water_tank.open_tank(rv.rain_water, rv.sponge_durability, hud.backpack.count_item_total("sponge") > 0, _rain_active, rv.water_slosh)
			combat.play_sfx(SFX_SWITCH, -6.0, 0.10)
		return
	elif target.kind == "npc_merchant":
		var m: MerchantNpc = target.ref as MerchantNpc
		if m != null and m.alive and not m.has_traded and _trade_phase.is_empty():
			_active_search = {
				"kind": "npc_merchant",
				"ref": m,
				"pos": m.pos,
				"t": 0.0,
				"dur": 0.5,
				"label": "交易",
				"ring_h": m.climb_z + 20.0,
			}
			combat.play_sfx(SFX_PICKUP, -8.0, 0.08)
		return
	elif target.kind == "rv_turntable":
		_sync_backpack()
		hud.backpack.open_turntable_panel()
		combat.play_sfx(SFX_BOX, -6.5, 0.08)
		return
	elif target.kind == "rv_cab_door":
		_aiming = false
		_held = false
		rv.start_cab_enter_transit(player_pos)
		combat.play_sfx(SFX_DOOR, -4.5, 0.06)
		return
	elif target.kind == "rv_driver_seat":
		_aiming = false
		_held = false
		rv.start_sit_in_transit(player_pos)
		combat.play_sfx(SFX_BOX, -6.5, 0.08)
		return
	elif target.kind == "rv_pickup":
		var pk: Dictionary = target.ref
		if not pk.collected:
			var wp: Vector2 = rv.to_world(Vector2(pk.local_pos))
			var vis := RvSystem.pickup_visual(String(pk.kind))
			var iid := String(vis.id)
			if not _route_pickup(wp, float(pk.z_offset), iid, String(vis.name), vis.tex, int(vis.slices), vis.ui_tex, int(vis.ui_slices), bool(vis.stack), vis.col):
				return
			pk.collected = true
			if iid == "water":
				bag += 1
			elif iid == "revolver":
				has_revolver = true
				combat.selected = 0
			elif iid == "flashlight":
				has_flashlight = true
		return
	elif target.kind == "revolver":
		if not world.revolver_pickup.collected:
			target_pos = world.revolver_pickup.pos
			if not _route_pickup(target_pos, float(world.revolver_pickup.z_offset), "revolver", ".38 左轮手枪", ItemCatalog.world_tex("revolver"), ItemCatalog.world_slices("revolver"), ItemCatalog.hd_tex("revolver"), ItemCatalog.hd_slices("revolver"), false, Color("f6d878")):
				return
			world.revolver_pickup.collected = true
			has_revolver = true
			combat.selected = 0
	elif target.kind == "bottle":
		var b: Dictionary = target.ref
		if not b.collected:
			target_pos = b.pos
			if not _route_pickup(target_pos, float(b.get("z_offset", 0.0)), "water", "矿泉水", WorldData.TEX_BOTTLE, 5, WorldData.TEX_UI_WATER_HD, 15, true, Color("8cd8f8")):
				return
			b.collected = true
			bag += 1
	elif target.kind == "ammo_box":
		var ab: Dictionary = target.ref
		if not ab.collected:
			target_pos = ab.pos
			if not _route_pickup(target_pos, float(ab.get("z_offset", 0.0)), "ammo_box", ".38 弹药盒", ItemCatalog.world_tex("ammo_box"), ItemCatalog.world_slices("ammo_box"), ItemCatalog.hd_tex("ammo_box"), ItemCatalog.hd_slices("ammo_box"), false, Color("f0ce68")):
				return
			ab.collected = true
	elif target.kind == "flashlight":
		if not world.flashlight_pickup.collected:
			target_pos = world.flashlight_pickup.pos
			if not _route_pickup(target_pos, float(world.flashlight_pickup.z_offset), "flashlight", "手电筒", ItemCatalog.world_tex("flashlight"), ItemCatalog.world_slices("flashlight"), ItemCatalog.hd_tex("flashlight"), ItemCatalog.hd_slices("flashlight"), false, Color("b8d8f0")):
				return
			world.flashlight_pickup.collected = true
			has_flashlight = true
	elif target.kind == "misc_pickup":
		var mp: Dictionary = target.ref
		if not mp.collected:
			target_pos = Vector2(mp.pos)
			var vis := RvSystem.pickup_visual(String(mp.kind))
			var cur_val := int(ItemCatalog.spec(String(vis.id)).get("currency_value", 0))
			if cur_val > 0:
				mp.collected = true
				_collect_ground_gold(String(vis.id), target_pos, float(mp.get("z_offset", 0.0)), int(mp.get("count", 1)))
			elif ItemCatalog.spec(String(vis.id)).get("equip_slot", "") == "backpack" and not hud.backpack.has_backpack_equipped():
				# No backpack equipped -> auto-equip the picked-up backpack variant and restore its contents!
				var bag_id := String(vis.id)
				mp.collected = true
				hud.backpack.equip_panel.equipment.equip("backpack", EquipmentSystem._make_worn_item(bag_id))
				hud.backpack.restore_bag_contents(mp.get("bag_contents", []))
				hud.backpack.equip_panel.trigger_lock_pulse("backpack")
				combat.play_sfx(SFX_BOX, -4.0, 0.08)
				var xf := get_viewport().get_canvas_transform()
				hud.spawn_float_toast(xf * (target_pos + Vector2.UP.rotated(_cam_angle) * (float(mp.get("z_offset", 0.0)) + 14.0)), "已装备 %s" % String(vis.name), Color("8ad890"))
			else:
				if not mp.get("bag_contents", []).is_empty():
					hud.spawn_float_toast(get_viewport().get_canvas_transform() * target_pos, "请先卸下背包，再换上这个背包", Color("e8846c"))
					return
				if not _route_pickup(target_pos, float(mp.get("z_offset", 0.0)), String(vis.id), String(vis.name), vis.tex, int(vis.slices), vis.ui_tex, int(vis.ui_slices), bool(vis.stack), vis.col):
					return
				mp.collected = true
	elif target.kind == "battery":
		var bt: Dictionary = target.ref
		if not bt.collected:
			target_pos = bt.pos
			if not _route_pickup(target_pos, float(bt.get("z_offset", 0.0)), "battery", "干电池", ItemCatalog.world_tex("battery"), ItemCatalog.world_slices("battery"), ItemCatalog.hd_tex("battery"), ItemCatalog.hd_slices("battery"), false, Color("e8a864")):
				return
			bt.collected = true
	elif target.kind == "container":
		var cont: Dictionary = target.ref
		target_pos = cont.pos
		cont.searched_world = true
		_active_search = {}
		_sync_backpack()
		hud.backpack.open_with_container(cont)
		combat.play_sfx(SFX_BOX, -6.5, 0.08)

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
	combat.play_sfx(SFX_EQUIP, -4.0, 0.08)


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
	combat.play_sfx(SFX_BOX, -6.5, 0.12)


func _spawn_grab_ripple(start_pos: Vector2, start_z: float) -> void:
	_renderer.slashes.append({
		"pos": start_pos, "z": start_z + 2.0,
		"radius": 6.5, "a0": 0.0, "a1": TAU,
		"col": Color(0.96, 0.90, 0.62, 0.85), "width": 1.6,
		"life": 0.18, "max_life": 0.18,
	})
	_spawn_dust(start_pos, 6)


func try_fire() -> void:
	if _dead or not _is_weapon_equipped() or not _aiming:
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
	hud.backpack.cassette_deck.score.on_hurt()
	health = maxi(0, health - dmg)
	stress = minf(100.0, stress + 16.0)
	infection = minf(100.0, infection + 14.0)
	_start_action("hit", 0.25)
	if health <= 0:
		_dead = true


func _sync_backpack() -> void:
	hud.backpack.set_player_state(health, model_index, has_revolver, combat.ammo[0], CombatSystem.AMMO_LIMITS[0], has_flashlight, flashlight_has_battery, flashlight_battery)


func _process(delta: float) -> void:
	if _hitstop > 0.0:
		_hitstop -= delta
		_render_frame()
		return

	_tick_ui_input(delta)
	var world_dt := _simulation_delta(delta)
	if world_dt > 0.0:
		_stream_at_player()
		if hand != null: hand.autosave(self,world_dt)
		_simulate(world_dt, delta)
	elif hand != null:
		hand.discovery.clear()
		_hovered_interact = {}
	_world_music.update_score(delta, hud.backpack.cassette_deck, hud.backpack.turntable_deck, world_dt <= 0.0)
	_field_audio.update_mix(delta, _night_mix, _rain_intensity, _shelter, world_dt <= 0.0, combat)
	_tick_camera(delta)
	_render_frame()
	_update_hud_and_holds(world_dt)


func _tick_ui_input(delta: float) -> void:
	# Pre-open character rummaging montage countdown -> seamless handoff into Backpack UI!
	if _bag_open_delay > 0.0:
		_bag_open_delay -= delta
		if _bag_open_delay <= 0.0:
			_bag_open_delay = 0.0
			_sync_backpack()
			hud.backpack.open_bag()

	if hud.backpack.visible or hud.backpack.is_open:
		_sync_backpack()
	hud.smartwatch.set_metrics(float(health), stress, infection, _hour, _clock_paused)
	if hud.smartwatch.expanded and hud.quick_wheel.is_open:
		hud.quick_wheel.is_open = false
	_world_view.tick_hover(delta, _hovered_interact)
	if hud.item_inspect.is_open:
		var insp_pose := 2 if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else 0
		hud.hand_cursor.set_hand_state(true, insp_pose, get_viewport().get_mouse_position(), Vector2.ZERO, false, 0.0, true, false)
	elif hud.backpack.is_open and not hud.smartwatch.expanded and not hud.radio_menu.is_open:
		var h_info := hud.backpack.get_hand_cursor_info()
		hud.hand_cursor.set_hand_state(
			true,
			int(h_info.pose),
			get_viewport().get_mouse_position(),
			Vector2(h_info.snap_pos),
			bool(h_info.has_snap),
			float(h_info.get("scoop_prog", 0.0)),
			true,
			false
		)
	else:
		var world_hov := (not _hovered_interact.is_empty()) and (not hud.smartwatch.expanded) and (not hud.radio_menu.is_open)
		var h_kind := String(_hovered_interact.get("kind", "")) if world_hov else ""
		var c_mode := "trade" if h_kind == "npc_merchant" else ("search" if h_kind == "container" else "default")
		hud.hand_cursor.set_hand_state(
			true,
			0 if c_mode == "trade" else (1 if world_hov else 0),
			get_viewport().get_mouse_position(),
			Vector2.ZERO,
			false,
			0.0,
			true,
			world_hov,
			c_mode
		)


func _simulation_delta(delta: float) -> float:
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
	return world_dt


func _under_roof() -> bool:
	if not world.court.is_empty() and world.court.interior.has_point(player_pos):
		return true
	for sh in world.enterable_shops:
		if not (sh.mixed and apt.in_building) and sh.contains_point(player_pos):
			return true
	return (rv.is_point_inside(player_pos) or (not world.authored and (WorldData.SHOP_INTERIOR_RECT.has_point(player_pos)
		or BarberShop.INTERIOR.has_point(player_pos))) or (apt.is_player_inside() and not apt.on_roof))


func _simulate(world_dt: float, delta: float) -> void:
	# Live survival physiology: nearby zombies & night raise stress; calm recovers; high infection slowly spreads
	var near_z := 0
	var threat := false
	var listener_z := _current_actor_z()
	for a in crowd.residents:
		if a.infected and not a.fallen and a.pos.distance_squared_to(player_pos) < 8100.0:
			near_z += 1
			if absf(float(a.climb_z) - listener_z) < 16.0:
				if float(a.chase_mem_t) > 0.0 or a.pos.distance_squared_to(player_pos) < 1600.0:
					threat = true
	var stress_rate := float(near_z) * 2.8 + _night_mix * 0.8 - 2.2
	stress = clampf(stress + stress_rate * world_dt, 0.0, 100.0)
	if infection > 25.0:
		infection = minf(100.0, infection + 0.35 * world_dt)
	# Continuous battery drain while handheld flashlight is switched ON!
	if _flashlight_active():
		flashlight_battery = maxf(0.0, flashlight_battery - world_dt * 2.4)
		if flashlight_battery <= 0.0:
			flashlight_on = false
			combat.play_sfx(SFX_SWITCH, -10.0, 0.03, 0.82)
	if not _clock_paused:
		# Daytime (06:00..18:00) = 12 real minutes (12h / 720s); Nighttime (18:00..06:00) = 5 real minutes (12h / 300s)!
		var hour_rate := (12.0 / 720.0) if (_hour >= 6.0 and _hour < 18.0) else (12.0 / 300.0)
		if hand != null: hand.climate.advance(world_dt * hour_rate * _time_speed_mul)
		_hour = fposmod(_hour + world_dt * hour_rate * _time_speed_mul, 24.0)
	if _dbg_time_label != null:
		var hh := int(floor(_hour)) % 24
		var mm := int(floor((_hour - floor(_hour)) * 60.0)) % 60
		var spd_s := "暂停" if _clock_paused else ("%dx" % int(_time_speed_mul))
		_dbg_time_label.text = "测试时间 %02d:%02d [%s]" % [hh, mm, spd_s]
	_stamina_spent_frame = false
	if combat.axe_charging:
		if _dead or _equipped_id() != combat.axe_item_id or rv.driving or _is_any_modal_ui_open() or not _drag_table.is_empty():
			combat.cancel_axe_charge()
		else:
			var a_spec := ItemCatalog.spec(combat.axe_item_id)
			var min_c := maxf(0.05, float(a_spec.get("min_charge", 0.35)))
			var a_cost := stamina.axe_cost(world_dt, combat.axe_charge_t, min_c, combat.axe_auto_release)
			if a_cost > 0.0:
				_stamina_spent_frame = true
			if not stamina.spend(a_cost):
				combat.cancel_axe_charge()
	combat.tick(
		world_dt,
		func(): return hud.hotbar.count_item_in_hotbar("ammo") > 0,
		func(): return hud.hotbar.consume_one_in_hotbar("ammo")
	)
	_axe_pose.update(world_dt, combat, _show_axe_pose(_equipped_id()))
	rv.tick_visuals(delta, player_pos)
	_update_apartment(world_dt)
	_rain_timer -= world_dt
	if _rain_timer <= 0.0 and (hand == null or hand.climate.snow_target <= .0):
		_rain_active = not _rain_active
		_rain_timer = randf_range(38.0, 68.0) if _rain_active else randf_range(55.0, 95.0)
	var prior_rain := _rain_intensity
	_rain_intensity = lerpf(_rain_intensity, 1.0 if _rain_active else 0.0, 1.0 - exp(-world_dt * 0.72))
	_weather_time += world_dt
	var gust := _gust or fmod(_weather_time, 75.0) > 69.0
	_renderer.advance_wind(world_dt, _weather_time, gust)
	var indoors := _under_roof()
	var protected := rv.driving or rv.is_point_inside(player_pos)
	hud.backpack.cassette_deck.score.observe(delta, indoors, rv.speed if rv.driving else 0.0,
		threat and not protected, stress)
	_shelter = lerpf(_shelter, float(indoors), 1.0 - exp(-delta * 5.0))
	_rain_wind = lerpf(_rain_wind, 0.28 if gust else 0.16, 1.0 - exp(-world_dt * 1.6))
	if not _clock_paused or prior_rain != _rain_intensity:
		_update_lighting()
	if _rain_intensity > 0.005:
		_ground_mat.set_shader_parameter("u_weather_time", _weather_time)
	# Ground wets smoothly during rain and dries slowly afterward so puddles linger naturally!
	if _rain_active:
		_rain_wetness = minf(1.0, _rain_wetness + world_dt * 0.18 * _rain_intensity)
	else:
		_rain_wetness = maxf(0.0, _rain_wetness - world_dt * 0.045)
	# Occasional soft distant thunderstorm flash during heavy rain
	if _rain_intensity > 0.65:
		_lightning_cd -= world_dt
		if _lightning_cd <= 0.0:
			_rain_lightning = 1.0
			_field_audio.lightning()
			_lightning_cd = randf_range(11.0, 24.0)
	_rain_lightning *= exp(-world_dt * 6.0)
	# Ultra-lightweight world-space pixel raindrop splashes on wet road & RV roof (capped pool, zero GC spike)
	if _rain_intensity > 0.15 and _renderer.particles.size() < 96:
		_rain_splash_acc += world_dt * (22.0 * _rain_intensity)
		while _rain_splash_acc >= 1.0:
			_rain_splash_acc -= 1.0
			var sp_pos := _camera.position + Vector2(randf_range(-190.0, 190.0), randf_range(-125.0, 125.0))
			if world.authored or (not WorldData.SHOP_INTERIOR_RECT.has_point(sp_pos) and not BarberShop.INTERIOR.has_point(sp_pos)):
				var on_rv := rv.is_point_inside(sp_pos)
				var splash_z := 24.0 if on_rv else 0.5
				var sc_col := Color(0.76, 0.88, 0.98, 0.72).lerp(Color(0.58, 0.76, 0.96, 0.65), _night_mix)
				sc_col.a *= _rain_intensity
				_renderer.particles.append({
					"pos": sp_pos, "vel": Vector2(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0)),
					"z": splash_z, "vz": randf_range(12.0, 22.0), "size": randf_range(1.2, 2.0),
					"col": sc_col, "life": randf_range(0.14, 0.24), "max_life": 0.24,
				})
	if hand != null: hand.frame(self,world_dt)
	_ground_mat.set_shader_parameter("u_rain_intensity", _rain_intensity)
	_ground_mat.set_shader_parameter("u_wetness", _rain_wetness)
	# Fully dry frames are transparent in rain_screen.gdshader.
	_rain_overlay.visible = _rain_intensity > 0.005
	if _rain_overlay.visible:
		_rain_mat.set_shader_parameter("u_fall", _rain_phase(_weather_time))
		_rain_mat.set_shader_parameter("u_mist_offset", Vector2(fposmod(_weather_time * 0.09, 1024.0), fposmod(_weather_time * 0.03, 1024.0)))
		var wind_slant := _rain_wind + sin(_weather_time * 0.65) * 0.025
		_rain_mat.set_shader_parameter("u_rain_intensity", _rain_intensity)
		_rain_mat.set_shader_parameter("u_wind", wind_slant)
		_rain_mat.set_shader_parameter("u_indoor_mix", _shelter)
		_rain_mat.set_shader_parameter("u_night_mix", _night_mix)
		_rain_mat.set_shader_parameter("u_lightning", _rain_lightning)
	if rv.tick_rain_and_water(world_dt, _rain_intensity):
		var xp_spg := get_viewport().get_canvas_transform() * (rv.water_tank_pos() + Vector2.UP.rotated(_cam_angle) * 28.0)
		hud.spawn_float_toast(xp_spg, "蓄水过滤海绵已耗尽！请更换新海绵", Color("f26854"))
	if hud.water_tank.is_open:
		hud.water_tank.sync_live(rv.rain_water, rv.sponge_durability, hud.backpack.count_item_total("sponge") > 0, _rain_active, rv.water_slosh)
	if rv.driving or rv.is_in_transit() or hud.backpack.is_open:
		_gait.reset()
	if rv.driving:
		# Hold F for 0.55s to smoothly exit driver's seat (E stays free for camera rotation; RMB toggles headlights)
		if Input.is_physical_key_pressed(KEY_F) and not hud.radio_menu.is_open:
			_exit_drive_hold_t += delta
			if _exit_drive_hold_t >= 0.55:
				_exit_drive_hold_t = 0.0
				rv.start_sit_out_transit()
				combat.play_sfx(SFX_DOOR, -5.0, 0.06)
		else:
			_exit_drive_hold_t = maxf(0.0, _exit_drive_hold_t - delta * 3.0)
		var dres := rv.tick_driving(world_dt, world, crowd, combat, _renderer)
		player_pos = rv.driver_seated_world_pos()
		_lower_angle = rv.angle
		_player_angle = rv.angle + rv.steer * 0.28
		_player_row = 0
		_upper_row = 14
		_player_spacing = rv.seat_spacing_mul
		_player_lean = rv.suspension_lean * 0.55 + Vector2.RIGHT.rotated(rv.angle) * 0.65
		if float(dres.hitstop) > 0.0:
			_hitstop = maxf(_hitstop, float(dres.hitstop))
		if float(dres.shake) > 0.0:
			_shake = maxf(_shake, float(dres.shake))
			_shake_dir = Vector2(dres.shake_dir)
	elif rv.is_in_transit():
		var tres := rv.tick_transit(world_dt)
		player_pos = Vector2(tres.pos)
		var tdir: Vector2 = tres.dir
		var sitting_pose := bool(tres.get("is_sitting", false))
		if sitting_pose:
			_lower_angle = lerp_angle(_lower_angle, rv.angle, minf(1.0, world_dt * 16.0))
			_player_angle = lerp_angle(_player_angle, rv.angle, minf(1.0, world_dt * 18.0))
			_player_row = 0
			_upper_row = 14
			_player_spacing = rv.seat_spacing_mul
			_player_lean = Vector2.RIGHT.rotated(rv.angle) * 0.65
		else:
			if tdir.length_squared() > 0.01:
				_lower_angle = lerp_angle(_lower_angle, tdir.angle(), minf(1.0, world_dt * 18.0))
				_player_angle = lerp_angle(_player_angle, tdir.angle(), minf(1.0, world_dt * 18.0))
			_player_anim_t += world_dt * 11.0
			_player_row = 1 + (int(floor(_player_anim_t)) % 8)
			_upper_row = _player_row
			_player_spacing = rv.seat_spacing_mul
			_player_lean = _player_lean.lerp(Vector2.ZERO, minf(1.0, world_dt * 10.0))
		var fin := String(tres.get("finished_mode", ""))
		if fin == "enter":
			combat.play_sfx(SFX_CLOSE, -6.0, 0.08)
		elif fin == "sit_in" or fin == "cab_enter":
			_player_squash = Vector2(1.12, 0.88)
			combat.play_sfx(SFX_CLOSE, -5.0, 0.06)
			var xp := get_viewport().get_canvas_transform() * (rv.pos + Vector2.UP.rotated(_cam_angle) * 26.0)
			hud.spawn_float_toast(xp, "驾驶房车 · WASD行驶 / 空格手刹 / 右键大灯 / 长按F离开", Color("f4d474"))
		elif fin == "sit_out":
			_player_squash = Vector2(0.92, 1.10)
	elif not hud.backpack.is_open:
		_tick_player(world_dt)
	else:
		_interact_t = maxf(0.0, _interact_t - world_dt)
		_player_row = 0
		_upper_row = 0
		_player_spacing = 1.0
		_player_lean = Vector2.ZERO
		_player_angle = _lower_angle
	var sun_active := (_hour >= 6.0 and _hour < 18.0)
	rv.road_layer = world.terrain.update_road_layer(rv.pos, rv.road_layer)
	rv.terrain_z = world.terrain.get_elevation(rv.pos, rv.road_layer)
	rv.slope_vec = rv.slope_vec.lerp(world.terrain.get_slope_vec(rv.pos, rv.road_layer), minf(1.0, world_dt * 10.0))
	player_road_layer = rv.road_layer if rv.driving else world.terrain.update_road_layer(player_pos, player_road_layer)
	player_terrain_z = rv.terrain_z if rv.driving else world.terrain.get_elevation(player_pos, player_road_layer)
	world.terrain.tick_cutaways(world_dt, player_pos, player_road_layer)
	_startle_sfx_cd = maxf(0.0, _startle_sfx_cd - world_dt)
	if not world.shop_door.is_empty() and float(world.shop_door.hit_t) > 0.0:
		world.shop_door.hit_t = maxf(0.0, float(world.shop_door.hit_t) - world_dt)
	var actor_z := _current_actor_z()
	var player_lit := _flashlight_active() or light_probe.can_interact_at(player_pos, actor_z + 8.0)
	crowd.tick(world_dt, player_pos, _dead, _immunity > 0.0, _on_player_hit, _on_zombie_blood_drip, sun_active, _renderer.sun_dir, _on_zombie_sun_burn_fx, _on_destructible_bashed, player_lit, _on_zombie_startle, _on_zombie_dark_sound, _on_zombie_wall_slam, actor_z)
	_tick_merchant_trade(world_dt)
	npc_manager.tick(world_dt, crowd, combat, world)
	_tick_fx(world_dt)
	_tick_interaction(world_dt)


func _update_hud_and_holds(world_dt: float) -> void:
	# Update Directional Aim-Cone Dark Mask shader (120 deg -> 45 deg smooth convergence around player's facing!)
	var vp_sz := get_viewport_rect().size
	var xform := get_viewport().get_canvas_transform()
	var up_dir := Vector2.UP.rotated(_cam_angle)
	var cur_z := _current_actor_z()
	var mask_a := _aim_mask_alpha if not (hud.backpack.is_open or hud.radio_menu.is_open or hud.smartwatch.expanded or _dead) else 0.0
	var p_screen := xform * (player_pos + up_dir * (12.0 + cur_z))
	var aim_scr_dir := Vector2.RIGHT.rotated(_player_angle - _cam_angle)
	_aim_mask_mat.set_shader_parameter("u_origin_uv", Vector2(p_screen.x / maxf(1.0, vp_sz.x), p_screen.y / maxf(1.0, vp_sz.y)))
	_aim_mask_mat.set_shader_parameter("u_aim_dir", aim_scr_dir)
	_aim_mask_mat.set_shader_parameter("u_half_angle", _current_aim_half_rad())
	_aim_mask_mat.set_shader_parameter("u_mask_alpha", mask_a)
	_aim_mask_mat.set_shader_parameter("u_aspect", vp_sz.x / maxf(1.0, vp_sz.y))

	var top_p := player_pos + up_dir * (cur_z + 24.0 * 0.85 * rv.player_scale + 5.0 * rv.player_scale)
	var prompt_txt: String = "按 N 恢复和平" if _dead else ""
	var eq := _equipped_id()
	chunk_store.update_active_chunks(player_pos, 1)
	hud.update_hud(
		combat.format_status(_blur_enabled, eq == "revolver"),
		bag, false, health, prompt_txt, xform * top_p,
		crowd.count_alive_zombies(), crowd.pending_spawn,
		chunk_store.active_chunk_count(), chunk_store.delta_count()
	)
	# Anchor loadable-item indicators directly ABOVE the selected hotbar slot (ItemCatalog.LoadReadout)
	var overlay_hidden := not hud.backpack.is_open and not hud.quick_wheel.is_open
	var cyl_anchor := _find_hotbar_slot_anchor("revolver", 36.0)
	hud.ammo_cylinder.set_state(
		cyl_anchor != Vector2.ZERO and eq == "revolver" and overlay_hidden,
		combat.ammo[combat.selected],
		CombatSystem.AMMO_LIMITS[combat.selected],
		hud.hotbar.count_item_in_hotbar("ammo"),
		combat.reloading_one,
		combat.get_reload_progress(),
		xform * top_p,
		cyl_anchor
	)
	var fl_anchor := _find_hotbar_slot_anchor("flashlight", 28.0)
	hud.flashlight_battery.set_state(
		fl_anchor != Vector2.ZERO and eq == "flashlight" and flashlight_has_battery and overlay_hidden,
		flashlight_battery,
		_flashlight_active(),
		fl_anchor
	)
	var tape_anchor := _find_hotbar_slot_anchor(CassetteDeck.PLAYER, 28.0)
	hud.backpack.cassette_deck.set_slot_indicator(
		tape_anchor != Vector2.ZERO and eq == CassetteDeck.PLAYER and overlay_hidden,
		tape_anchor
	)
	var tt_anchor := _find_hotbar_slot_anchor(TurntableDeck.PLAYER, 30.0)
	hud.backpack.turntable_deck.set_slot_indicator(
		tt_anchor != Vector2.ZERO and eq == TurntableDeck.PLAYER and overlay_hidden,
		tt_anchor
	)
	if not _hovered_interact.is_empty() and _active_search.is_empty():
		var tip_world: Vector2 = _hovered_interact.pos + up_dir * float(_hovered_interact.top_z)
		var tip_outline := _hover_text_outline_color_for(_hovered_interact)
		var tip_item_id := _hover_item_id_for(_hovered_interact)
		hud.update_hover_tooltip(true, xform * tip_world, _hovered_interact.name, _hovered_interact.action, _hovered_interact.in_range, tip_outline, tip_item_id)
	else:
		hud.update_hover_tooltip(false, Vector2.ZERO, "", "", false)
	var st_world := player_pos + up_dir * (_current_actor_z() + 12.0)
	var ring_pos := xform * st_world
	var clearance := 13.0 if _show_axe_pose(_equipped_id()) else 9.0
	ring_pos.x += maxf(0.0, clearance * _cam_zoom - 24.0)
	hud.stamina_ring.set_state(stamina.ratio(), ring_pos, _stamina_spent_frame and not _dead and not rv.driving, _dead or rv.driving or _is_any_modal_ui_open())

	# Placed RV Turntable: persistent proximity audio + zombie-attracting sound source!
	hud.backpack.turntable_deck.installed = rv.turntable_placed
	if rv.turntable_placed and hud.backpack.turntable_deck.playing:
		var tt_pos := rv.turntable_world_pos()
		hud.backpack.turntable_deck.update_proximity_audio(player_pos, tt_pos)
		_tt_noise_cd -= world_dt
		if _tt_noise_cd <= 0.0:
			_tt_noise_cd = 1.35
			crowd.emit_noise(tt_pos, 220.0, rv.terrain_z + RvSystem.TURNTABLE_Z, false)
	else:
		_tt_noise_cd = 0.0

	# Holding turntable inside RV shows blue hologram ghost; hold LMB to place!
	rv.show_turntable_ghost = (not rv.turntable_placed) and rv.is_point_inside(player_pos) and (not rv.driving) and _equipped_id() == TurntableDeck.PLAYER and (not _dead) and (not _aiming) and (not _is_any_modal_ui_open())
	if rv.show_turntable_ghost and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_tt_place_hold_t = minf(0.65, _tt_place_hold_t + world_dt)
		var gpos := rv.turntable_world_pos() + up_dir * (rv.terrain_z + RvSystem.TURNTABLE_Z + 10.0)
		hud.search_ring.set_search_state(true, xform * gpos, clampf(_tt_place_hold_t / 0.65, 0.0, 1.0), "摆放中")
		if _tt_place_hold_t >= 0.65:
			_tt_place_hold_t = 0.0
			hud.hotbar.consume_selected()
			rv.place_turntable()
			combat.play_sfx(SFX_BOX, -3.0, 0.05)
			hud.spawn_float_toast(xform * gpos, "胡桃木唱片机已摆放", Color("f4d474"))
	elif not rv.show_turntable_ghost or not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_tt_place_hold_t = 0.0

	# World-space circular HOLD progress ring (0.5s hold-to-trade with MerchantNpc only; search/lockpick open on click!)
	if not _active_search.is_empty():
		var mr: MerchantNpc = _active_search.get("ref") as MerchantNpc
		var holding_lmb := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		if mr == null or not mr.alive or mr.has_traded or _dead or hud.backpack.is_open or hud.radio_menu.is_open or player_pos.distance_to(mr.pos) > 52.0 or not holding_lmb:
			if mr != null:
				mr.is_waving_player = false
			_active_search = {}
			hud.search_ring.set_search_state(false, Vector2.ZERO, 0.0)
		else:
			mr.is_waving_player = true
			mr.vel = Vector2.ZERO
			mr.angle = lerp_angle(mr.angle, (player_pos - mr.pos).angle(), minf(1.0, world_dt * 14.0))
			_active_search.t = float(_active_search.t) + world_dt
			var dur: float = maxf(0.05, float(_active_search.dur))
			var ring_world: Vector2 = mr.pos + up_dir * (mr.climb_z + 20.0)
			hud.search_ring.set_search_state(true, xform * ring_world, clampf(float(_active_search.t) / dur, 0.0, 1.0), "交易")
			if float(_active_search.t) >= dur:
				_active_search = {}
				hud.search_ring.set_search_state(false, Vector2.ZERO, 0.0)
				_spawn_grab_ripple(mr.pos, 10.0)
				mr.is_waving_player = false
				_open_merchant_trade_now(mr)
	elif rv.driving and _exit_drive_hold_t > 0.02:
		var exit_world: Vector2 = rv.driver_seated_world_pos() + up_dir * (26.0 + rv.terrain_z)
		hud.search_ring.set_search_state(true, xform * exit_world, clampf(_exit_drive_hold_t / 0.55, 0.0, 1.0), "长按F离座")
	elif _tt_place_hold_t <= 0.01:
		hud.search_ring.set_search_state(false, Vector2.ZERO, 0.0)


func _tick_player(delta: float) -> void:
	_immunity = maxf(0.0, _immunity - delta)
	_interact_t = maxf(0.0, _interact_t - delta)
	_player_flash = maxf(0.0, _player_flash - delta * 4.5)
	_player_squash = _player_squash.lerp(Vector2.ONE, minf(1.0, delta * 14.0))
	_wear_bag_squash = _wear_bag_squash.lerp(Vector2.ONE, minf(1.0, delta * 12.0))
	_player_lean = _player_lean.lerp(Vector2.ZERO, minf(1.0, delta * 11.0))
	_door_angle = WorldData.step_shop_door(_door_angle, world.door_open, delta)
	if not world.authored: world.barber.tick(delta, player_pos)
	for sh in world.enterable_shops:
		sh.tick(delta, Vector2.INF if sh.mixed and apt.in_building else player_pos)
	var inside_shop := not world.authored and WorldData.SHOP_INTERIOR_RECT.has_point(player_pos)
	if not world.court.is_empty():
		_guard_roof_t = WorldData.step_shop_roof(_guard_roof_t,world.court.interior.grow(3).has_point(player_pos),delta)
	_shop_roof_t = WorldData.step_shop_roof(_shop_roof_t, inside_shop, delta)
	_shop_roof_alpha = WorldData.shop_roof_opacity(_shop_roof_t)

	if _held and _aiming and not _dead and combat.fire_delay <= 0.0:
		try_fire()

	if _dead:
		_gait.reset()
		combat.cancel_axe_charge()
		_sprint_held = false
		_last_shift_ms = -1000
		_player_spacing = lerpf(_player_spacing, 0.16, minf(1.0, delta * 7.0))
		_player_vel = _player_vel.lerp(Vector2.ZERO, minf(1.0, delta * 8.0))
		_player_row = 0
		_upper_row = 0
		return
	_player_spacing = lerpf(_player_spacing, 1.0, minf(1.0, delta * 10.0))

	var raw := Vector2(Input.get_axis("walk_left", "walk_right"), Input.get_axis("walk_up", "walk_down"))
	_stealth_crouch = (not _dead) and _drag_table.is_empty() and (Input.is_physical_key_pressed(KEY_CTRL) or Input.is_physical_key_pressed(KEY_ALT))
	var shift_held := Input.is_physical_key_pressed(KEY_SHIFT)
	if not shift_held:
		_sprint_held = false
	var moving_input := raw.length_squared() > 0.01
	var running := shift_held and moving_input and (not _stealth_crouch) and (not combat.axe_charging) and stamina.value > 0.0
	var sprinting := running and _sprint_held
	if running:
		var drain_rate := PlayerStamina.SPRINT_DRAIN if sprinting else PlayerStamina.RUN_DRAIN
		_stamina_spent_frame = true
		if not stamina.spend(drain_rate * delta):
			running = false
			sprinting = false
			_sprint_held = false
	elif not _stamina_spent_frame:
		stamina.recover(delta, true)
	var mode := 3 if running else (0 if _stealth_crouch else _speed_mode)
	# Smooth ease-out aiming focus (120 deg -> 45 deg) + curved movement deceleration while aiming any weapon!
	if combat.axe_charging and (_equipped_id() != combat.axe_item_id or rv.driving or _is_any_modal_ui_open() or not _drag_table.is_empty()):
		combat.cancel_axe_charge()
	if combat.axe_charging and combat.axe_auto_release and combat.is_axe_ready():
		_execute_axe_swing()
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
	var move_spd := float(WorldData.SPEEDS[mode]) * (SPRINT_MUL if sprinting else 1.0)
	var target_vel: Vector2 = world_move * move_spd * aim_spd_mul * hud.backpack.get_weight_speed_mul() * rv.player_scale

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

	if not _drag_table.is_empty():
		if _dead or bool(_drag_table.get("broken", false)) or apt.active_unit_id != int(_drag_table.get("unit_id", -1)):
			_release_drag_table(false)
		else:
			# Heavier movable props move proportionally slower (mathematical weight-drag curve!)
			var prop_w := float(_drag_table.get("weight", 6.0))
			target_vel *= clampf(1.0 / (1.0 + prop_w * 0.16), 0.22, 0.78)

	_player_vel = _player_vel.lerp(target_vel, minf(1.0, delta * 14.0))
	var step := _player_vel * delta
	var col_rad := 4.5 * rv.player_scale
	if not _drag_table.is_empty():
		_gait.reset()
		# Coupled axis-separated drag collision: BOTH player AND table must be clear -> ZERO wall clipping or trapping!
		var uid := int(_drag_table.unit_id)
		var tpos := Vector2(_drag_table.pos)
		var moved := Vector2.ZERO
		if absf(step.x) > 0.0001:
			var np_x := player_pos + Vector2(step.x, 0.0)
			var nt_x := tpos + Vector2(step.x, 0.0)
			if not apt.collides(np_x, col_rad, true) and not apt.collides_dining_table(nt_x, uid):
				player_pos.x = np_x.x
				tpos.x = nt_x.x
				moved.x = step.x
		if absf(step.y) > 0.0001:
			var np_y := player_pos + Vector2(0.0, step.y)
			var nt_y := tpos + Vector2(0.0, step.y)
			if not apt.collides(np_y, col_rad, true) and not apt.collides_dining_table(nt_y, uid):
				player_pos.y = np_y.y
				tpos.y = nt_y.y
				moved.y = step.y
		_drag_table.pos = tpos
		# Dedicated gripping/dragging character animation: arms outstretched gripping table, legs braced & stepping!
		var to_tb := tpos - player_pos
		var grip_ang := to_tb.angle() if to_tb.length_squared() > 0.1 else _player_angle
		_player_angle = lerp_angle(_player_angle, grip_ang, minf(1.0, delta * 24.0))
		var m_spd := moved.length() / maxf(0.001, delta)
		if m_spd > 4.0:
			_lower_angle = lerp_angle(_lower_angle, moved.angle(), minf(1.0, delta * 14.0))
			_player_anim_t += delta * (4.8 + m_spd * 0.08)
			_player_row = 1 + (int(floor(_player_anim_t)) % 8)
			_player_spacing = lerpf(_player_spacing, 0.91 + sin(_player_anim_t * 1.4) * 0.03, minf(1.0, delta * 14.0))
			_player_lean = _player_lean.lerp(Vector2.RIGHT.rotated(grip_ang) * 1.25, minf(1.0, delta * 12.0))
			_drag_sfx_t -= delta
			if _drag_sfx_t <= 0.0:
				_drag_sfx_t = 0.28
				combat.play_sfx(SFX_SCRAPE, -11.5, 0.14)
				crowd.emit_noise(tpos, 85.0, apt.player_z, false)
				_spawn_dust(tpos, 2)
		else:
			_lower_angle = lerp_angle(_lower_angle, grip_ang, minf(1.0, delta * 12.0))
			_player_row = 0
			_player_spacing = lerpf(_player_spacing, 0.93, minf(1.0, delta * 12.0))
			_player_lean = _player_lean.lerp(Vector2.RIGHT.rotated(grip_ang) * 0.85, minf(1.0, delta * 10.0))
		_upper_row = 14
		return
	var before_step := player_pos
	if not world.collides(player_pos + Vector2(step.x, 0.0), col_rad, player_road_layer) and not rv.collides_world(player_pos + Vector2(step.x, 0.0), col_rad) and not apt.collides(player_pos + Vector2(step.x, 0.0), col_rad):
		player_pos.x += step.x
	if not world.collides(player_pos + Vector2(0.0, step.y), col_rad, player_road_layer) and not rv.collides_world(player_pos + Vector2(0.0, step.y), col_rad) and not apt.collides(player_pos + Vector2(0.0, step.y), col_rad):
		player_pos.y += step.y

	# Split orientation:
	# - Upper body (_player_angle) tracks mouse cursor (or interacted object briefly)
	# - Lower body (_lower_angle) tracks movement velocity independently!
	if _interact_t > 0.0:
		_player_angle = lerp_angle(_player_angle, _interact_angle, minf(1.0, delta * 24.0))
	elif _has_pointer:
		var cur_z := _current_actor_z()
		var aim_origin := player_pos + Vector2.UP.rotated(_cam_angle) * (cur_z + (10.0 if cur_z > 1.0 else 0.0))
		var off := get_global_mouse_position() - aim_origin
		if off.length_squared() > 16.0:
			_player_angle = lerp_angle(_player_angle, off.angle(), minf(1.0, delta * 22.0))
	elif _player_vel.length_squared() > 25.0:
		_player_angle = lerp_angle(_player_angle, _player_vel.angle(), minf(1.0, delta * 16.0))

	var travel := (player_pos - before_step) / maxf(rv.player_scale, 0.01)
	if action_lower_override >= 0:
		_gait.reset()
	else:
		_gait.advance(delta, travel, running, sprinting, _stealth_crouch)
	_player_row = _gait.row
	var target_sp := 0.87 if _stealth_crouch else 1.0
	_player_spacing = lerpf(_player_spacing, target_sp, minf(1.0, delta * 12.0))
	if _gait.row != 0:
		_lower_angle = lerp_angle(_lower_angle, travel.angle(), minf(1.0, delta * 16.0))
		# Audible steps follow actual post-collision travel, alongside dust.
		# Leave AI hearing on its gameplay timer and radii below.
		if _gait.landed:
			_field_audio.step(combat, _under_roof(), _rain_wetness, sprinting, _stealth_crouch)
			if not _stealth_crouch:
				_spawn_dust(player_pos, 1)
	elif action_lower_override < 0:
		_lower_angle = lerp_angle(_lower_angle, _player_angle, minf(1.0, delta * 12.0))
	if _player_vel.length_squared() > 64.0:
		# Periodic footstep noise emission: Ctrl stealth = almost silent (12u), normal walk = 42u, Shift sprint = loud (95u)!
		_step_noise_t -= delta
		if _step_noise_t <= 0.0:
			_step_noise_t = 0.26 if sprinting else (0.55 if _stealth_crouch else 0.42)
			var n_rad := 95.0 if sprinting else (12.0 if _stealth_crouch else 42.0)
			crowd.emit_noise(player_pos, n_rad, _current_actor_z(), false)

	if action_lower_override >= 0:
		_player_row = action_lower_override

	# Upper body animation selection (reflects currently selected hotbar item!)
	var eq_id := _equipped_id()
	if _interact_t > 0.0:
		_upper_row = 14
	elif _show_axe_pose(_equipped_id()) and (_axe_pose.pull > 0.0 or _axe_pose.age < CombatSystem.AXE_SWING_DUR):
		_upper_row = 10
	elif action_upper_override >= 0:
		_upper_row = action_upper_override
	elif eq_id == "revolver":
		_upper_row = 9
	elif eq_id == "water" or eq_id == "flashlight":
		_upper_row = 14
	else:
		_upper_row = _player_row


func _spawn_sound_ripple(pos: Vector2, z_h: float, max_r: float, col: Color, dur: float = 0.44, loud: bool = false) -> void:
	if _renderer.sound_ripples.size() >= 18:
		_renderer.sound_ripples.pop_front()
	_renderer.sound_ripples.append({
		"pos": pos, "z": z_h + 6.0, "max_r": max_r, "col": col,
		"life": dur, "max_life": dur, "loud": loud,
	})


func _on_zombie_dark_sound(pos: Vector2, z_h: float, frantic: bool) -> void:
	if player_pos.distance_to(pos) >= 165.0:
		return
	# Show auditory sound ripple ONLY when the zombie is hidden in darkness (below interactable light threshold!)
	if light_probe.can_interact_at(pos, z_h + 8.0):
		return
	var max_r := 17.0 if frantic else 11.5
	var col := Color(0.76, 0.42, 0.38, 0.56) if frantic else Color(0.62, 0.72, 0.84, 0.44)
	_spawn_sound_ripple(pos, z_h, max_r, col, 0.46 if frantic else 0.38, frantic)


func _on_zombie_wall_slam(pos: Vector2, z_h: float, slam_dir: Vector2) -> void:
	# Tactile concussion feedback when a lunging zombie smashes into a wall and gets stunned for 1.0s!
	for _i in 6:
		var ang := (-slam_dir).angle() + randf_range(-1.2, 1.2)
		var spd := randf_range(10.0, 32.0)
		_renderer.particles.append({
			"pos": pos + slam_dir * 4.0 + Vector2(randf_range(-2.0, 2.0), randf_range(-2.0, 2.0)),
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"z": z_h + randf_range(6.0, 15.0), "vz": randf_range(8.0, 24.0),
			"drag": 4.5, "grav": 110.0, "life": 0.36, "max_life": 0.36,
			"size": 1.8, "col": Color(0.68, 0.65, 0.60, 0.72), "base_a": 0.72,
		})
	var dist_p := player_pos.distance_to(pos)
	if dist_p < 220.0:
		var att_db := lerpf(-2.0, -16.0, clampf(dist_p / 220.0, 0.0, 1.0))
		_field_audio.play_at(SFX_DOOR_BANG, pos, att_db - 2.0)
		if dist_p < 175.0 and not light_probe.can_interact_at(pos, z_h + 8.0):
			_spawn_sound_ripple(pos, z_h, 20.0, Color(0.76, 0.72, 0.66, 0.62), 0.44, true)
		if dist_p < 95.0:
			_shake = maxf(_shake, 1.8)
			_shake_dir = slam_dir


func _on_zombie_startle(pos: Vector2, z_h: float, is_sight: bool) -> void:
	var dist_p := player_pos.distance_to(pos)
	var dz := absf(z_h - _current_actor_z())
	if dist_p < 190.0 and dz < 42.0:
		if _startle_sfx_cd <= 0.0:
			_startle_sfx_cd = 0.72
			var att_db := lerpf(-2.0, -15.0, clampf(dist_p / 190.0, 0.0, 1.0))
			_field_audio.play_at(SFX_ZOMBIE_SHRIEK, pos, att_db - 3.5)
		if dist_p < 175.0 and not light_probe.can_interact_at(pos, z_h + 8.0):
			_spawn_sound_ripple(pos, z_h, 24.0, Color(0.88, 0.24, 0.22, 0.74), 0.50, true)
		if is_sight and dist_p < 120.0:
			_shake = maxf(_shake, 1.9)
			_shake_dir = (player_pos - pos).normalized()
			stress = minf(100.0, stress + 4.5)


func _on_destructible_bashed(pos: Vector2, z_h: float, broken_now: bool, braced: bool, hit_dir: Vector2) -> void:
	crowd.emit_noise(pos, 110.0 if broken_now else 85.0, z_h, broken_now)
	# Juicy wood/metal impact splinters + heavy thud/shatter SFX + nearby camera micro-shake!
	var cnt := 16 if broken_now else (5 if braced else 8)
	for i in cnt:
		var ang := hit_dir.angle() + randf_range(-1.3, 1.3)
		var spd := randf_range(22.0, 68.0) if broken_now else randf_range(12.0, 38.0)
		var col := Color(0.56, 0.40, 0.26, 0.95) if (i % 2 == 0) else Color(0.36, 0.26, 0.18, 0.92)
		_renderer.particles.append({
			"pos": pos + Vector2(randf_range(-3.0, 3.0), randf_range(-3.0, 3.0)),
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"z": z_h + randf_range(4.0, 16.0), "vz": randf_range(14.0, 48.0),
			"drag": 4.2, "grav": 130.0,
			"life": randf_range(0.32, 0.68), "max_life": 0.68,
			"size": randf_range(1.6, 2.8) if broken_now else randf_range(1.2, 2.0),
			"col": col, "base_a": col.a,
		})
	var dist_p := player_pos.distance_to(pos)
	if dist_p < 260.0:
		var att_db := lerpf(0.0, -15.0, clampf(dist_p / 260.0, 0.0, 1.0))
		_field_audio.play_at(SFX_DOOR_BREAK if broken_now else SFX_DOOR_BANG, pos, att_db - (1.0 if broken_now else 2.5))
		if dist_p < 195.0 and not light_probe.can_interact_at(pos, z_h + 8.0):
			_spawn_sound_ripple(pos, z_h, 28.0 if broken_now else 22.0, Color(0.84, 0.68, 0.44, 0.72), 0.52, true)
		if dist_p < 110.0:
			_shake = maxf(_shake, 3.8 if broken_now else 1.6)
			_shake_dir = hit_dir


func _on_zombie_blood_drip(pos: Vector2) -> void:
	if _renderer.blood_pools.size() >= 64:
		_renderer.blood_pools.pop_front()
	_renderer.blood_pools.append({
		"pos": pos + Vector2(randf_range(-2, 2), randf_range(-2, 2)),
		"radius": 1.0, "target_r": randf_range(2.2, 3.6),
	})


func _on_zombie_sun_burn_fx(pos: Vector2, transformed: bool) -> void:
	if transformed:
		# Dramatic sulfuric acid-burn steam & bleached white bone-ash burst when flesh melts into white skeleton!
		for i in 14:
			var ang := randf_range(0.0, TAU)
			var spd := randf_range(12.0, 42.0)
			var col := Color(0.84, 0.94, 0.34, 0.92) if (i % 3 == 0) else (Color(0.95, 0.94, 0.86, 0.85) if (i % 3 == 1) else Color(0.24, 0.22, 0.18, 0.78))
			_renderer.particles.append({
				"pos": pos + Vector2(randf_range(-3.0, 3.0), randf_range(-3.0, 3.0)),
				"vel": Vector2(cos(ang), sin(ang)) * spd,
				"z": randf_range(4.0, 16.0), "vz": randf_range(18.0, 44.0),
				"drag": 3.2, "grav": -12.0, "life": randf_range(0.38, 0.68), "max_life": 0.68,
				"size": randf_range(1.8, 3.0), "col": col, "base_a": col.a,
			})
		_renderer.slashes.append({
			"pos": pos, "z": 5.0, "radius": 8.5, "a0": 0.0, "a1": TAU,
			"col": Color(0.86, 0.96, 0.42, 0.72), "width": 1.5, "life": 0.28, "max_life": 0.28,
		})
	else:
		# Continuous sizzling sulfuric-acid bubbles, pale yellow-green smoke & charred flecks rising off burning skin!
		for i in 2:
			var col := Color(0.78, 0.92, 0.28, 0.88) if (i == 0) else Color(0.88, 0.90, 0.76, 0.58)
			_renderer.particles.append({
				"pos": pos + Vector2(randf_range(-3.5, 3.5), randf_range(-3.5, 3.5)),
				"vel": Vector2(randf_range(-8.0, 8.0), randf_range(-8.0, 8.0)),
				"z": randf_range(6.0, 18.0), "vz": randf_range(14.0, 28.0),
				"drag": 2.4, "grav": -8.0, "life": randf_range(0.28, 0.48), "max_life": 0.48,
				"size": randf_range(1.4, 2.4), "col": col, "base_a": col.a,
			})


func _tick_fx(delta: float) -> void:
	for ld in world.locked_doors:
		if float(ld.rattle_t) > 0.0:
			ld["rattle_t"] = maxf(0.0, float(ld.rattle_t) - delta)
	for lobby in world.trapped_lobbies:
		if float(lobby.rattle_t) > 0.0:
			lobby["rattle_t"] = maxf(0.0, float(lobby.rattle_t) - delta)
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

	for i in range(_renderer.sound_ripples.size() - 1, -1, -1):
		var sr := _renderer.sound_ripples[i]
		sr.life = float(sr.life) - delta
		if float(sr.life) <= 0.0:
			_renderer.sound_ripples.remove_at(i)

	for i in range(_flying_pickups.size() - 1, -1, -1):
		var fp := _flying_pickups[i]
		fp.t += delta
		fp.rot += delta * 12.0
		if fp.t >= fp.dur:
			if bool(fp.get("to_bag", false)):
				_wear_bag_squash = Vector2(1.30, 0.74)
				_spawn_dust(player_pos - Vector2.RIGHT.rotated(_player_angle) * 3.8, 4)
			_flying_pickups.remove_at(i)

	var gust := clampf((_renderer.wind_strength - 1.0) / 0.85, 0.0, 1.0)
	var wind_x := lerpf(14.0, 85.0, gust)
	for lf in _leaves:
		lf.pos.x = wrapf(lf.pos.x + wind_x * delta, -440.0, 440.0)
		lf.pos.y = wrapf(lf.pos.y + sin(_weather_time * 1.8 + lf.phase) * 9.0 * delta, -440.0, 440.0)
		lf.z = 8.0 + (lerpf(9.0, 22.0, gust)) * (0.5 + 0.5 * sin(_weather_time * 1.6 + lf.phase))


func _spawn_dust(pos: Vector2, count: int) -> void:
	for _i in count:
		_renderer.particles.append({
			"pos": pos + Vector2(randf_range(-3, 3), randf_range(-3, 3)),
			"vel": Vector2(randf_range(-16, 16), randf_range(-16, 16)),
			"z": 2.0, "vz": randf_range(8.0, 22.0), "life": 0.32, "max_life": 0.32,
			"size": 2.0, "col": Color(0.68, 0.64, 0.56, 0.55),
		})


var _stack_alpha_cache: Dictionary = {}  # tex_instance_id -> Image (lazy, zero per-frame alloc)


func _get_cached_tex_image(tex: Texture2D) -> Image:
	if tex == null:
		return null
	var tid := tex.get_instance_id()
	if _stack_alpha_cache.has(tid):
		return _stack_alpha_cache[tid] as Image
	var img := tex.get_image()
	_stack_alpha_cache[tid] = img
	return img


func _mouse_in_stack(
	mouse_world: Vector2,
	pos: Vector2,
	rot: float,
	tex: Texture2D,
	slices: int,
	sc: Vector2 = Vector2.ONE,
	spacing_mul: float = 1.0,
	z_offset: float = 0.0,
	pad: float = 2.0,
	lean_vec: Vector2 = Vector2.ZERO,
	rows: int = 1,
	row: int = 0,
	crop: Rect2 = Rect2()
) -> bool:
	# EXACT pixel-accurate 2.5D stacked-volume hit test matching StackRenderer2D:727!
	# - Properly divides texture height by `rows` (fixes 15x multi-row character sheets!)
	# - Uses exact `lean_vec * 5.0` multiplier (fixes RV/slope offset!)
	# - Rejects empty transparent corners (fixes bottom-left ghost hover permanently!)
	if tex == null:
		return false
	var n_slices := maxi(1, slices)
	var n_rows := maxi(1, rows)
	var tw := tex.get_width()
	var th := tex.get_height()
	var f_sw := float(tw) / float(n_slices)
	var f_sh := float(th) / float(n_rows)
	var cropped := crop.has_area()
	var cell := crop.size if cropped else Vector2(f_sw, f_sh)
	var sw := cell.x * sc.x
	var sh := cell.y * sc.y
	var up_dir := Vector2.UP.rotated(_cam_angle)
	var step_h := _renderer.layer_spacing * spacing_mul * sc.y
	var p_bot := pos + up_dir * z_offset
	var p_top := p_bot + up_dir * (step_h * float(n_slices - 1)) + lean_vec * 5.0

	# Bound both endpoints in local sprite axes. Testing a single cross
	# section at the nearest point on the centre line drops rotated corners.
	var tight_pad := minf(pad, 1.0)
	var local_mouse := (mouse_world - (p_bot + p_top) * .5).rotated(-rot).abs()
	var extent := (Vector2(sw, sh) + (p_top - p_bot).rotated(-rot).abs()) * .5
	if local_mouse.x > extent.x + tight_pad or local_mouse.y > extent.y + tight_pad:
		return false

	# Exact per-slice pixel alpha check (top-to-bottom): ONLY true if cursor is over real opaque pixels!
	var img := _get_cached_tex_image(tex)
	if img == null or img.is_empty():
		return not cropped
	var inv_max := 1.0 / float(maxi(1, n_slices - 1))
	var inv_sx := 1.0 / maxf(0.001, sc.x)
	var inv_sy := 1.0 / maxf(0.001, sc.y)
	var i := n_slices - 1
	while i >= 0:
		var frac := float(i) * inv_max
		var lp := p_bot + up_dir * (step_h * float(i)) + lean_vec * (frac * 5.0)
		var l_d := (mouse_world - lp).rotated(-rot)
		var lx := l_d.x * inv_sx + cell.x * 0.5
		var ly := l_d.y * inv_sy + cell.y * 0.5
		if lx >= 0.0 and lx < cell.x and ly >= 0.0 and ly < cell.y:
			var px := clampi(floori(float(i) * f_sw + crop.position.x + lx), 0, tw - 1)
			var py := clampi(floori(float(row) * f_sh + crop.position.y + ly), 0, th - 1)
			if img.get_pixel(px, py).a > 0.15:
				return true
		i -= 1
	return false


func _hover_item_id_for(hov: Dictionary) -> String:
	if hov.is_empty():
		return ""
	var kind := String(hov.get("kind", ""))
	var item_id := kind
	if kind == "bottle":
		item_id = "water"
	elif kind == "rv_turntable":
		item_id = TurntableDeck.PLAYER
	elif kind == "misc_pickup" or kind == "rv_pickup":
		var r = hov.get("ref", {})
		if r is Dictionary:
			item_id = String(r.get("kind", ""))
			if item_id == "bottle":
				item_id = "water"
	return item_id if ItemCatalog.SPECS.has(item_id) else ""


func _hover_rarity_for(hov: Dictionary) -> String:
	var item_id := _hover_item_id_for(hov)
	return String(ItemCatalog.SPECS.get(item_id, {}).get("rarity", "")) if not item_id.is_empty() else ""


func _hover_outline_color_for(hov: Dictionary) -> Color:
	var rar := _hover_rarity_for(hov)
	if rar != "" and WorldData.RARITY_DEFS.has(rar):
		var c: Color = WorldData.RARITY_DEFS[rar].col
		return Color(c.r, c.g, c.b, 0.98)
	# Lowest-tier / no-rarity ground items & general interactables -> crisp white outline!
	return Color(0.96, 0.97, 0.99, 0.96)


func _hover_text_outline_color_for(hov: Dictionary) -> Color:
	var rar := _hover_rarity_for(hov)
	if rar != "" and WorldData.RARITY_DEFS.has(rar):
		var c: Color = WorldData.RARITY_DEFS[rar].col.darkened(0.22)
		return Color(c.r, c.g, c.b, 0.98)
	return Color("10131c")


func _target_requires_light(kind: String) -> bool:
	# Doors remain tactilely usable so the player never gets trapped in a pitch-black room;
	# ALL items, containers, pickups, and equipment strictly require sufficient luminance!
	return not (kind in ["door", "barber_door", "shop_door", "locked_door", "rv_door", "rv_cab_door", "apt_door", "apt_roof_door"])


func _is_target_lit_enough(target_pos: Vector2, z_h: float) -> bool:
	if light_probe.can_interact_at(target_pos, z_h):
		return true
	# Also check the front face facing the player (for wall-flush wardrobes/fridges/cabinets lit by flashlight!)
	var front_p := target_pos.lerp(player_pos, 0.35)
	return light_probe.can_interact_at(front_p, z_h)


func _tick_interaction(dt := 0.0) -> void:
	_hovered_interact = {}
	if hand != null:
		if hand.discovery.applies(apt):
			_hovered_interact = hand.discovery.step(self, dt, get_global_mouse_position(),
				Input.is_physical_key_pressed(KEY_Z), _has_pointer and get_window().has_focus())
			return
		hand.discovery.clear()
	if _dead or _aiming or rv.driving or not _drag_table.is_empty() or _is_any_modal_ui_open() or hud.quick_wheel.is_open:
		return
	_find_hover_candidate(get_global_mouse_position())
	if not _hovered_interact.is_empty():
		var hkind := String(_hovered_interact.get("kind", ""))
		if _target_requires_light(hkind):
			var hpos: Vector2 = Vector2(_hovered_interact.get("pos", player_pos))
			var hz := _current_actor_z() + 6.0
			if not _is_target_lit_enough(hpos, hz):
				_hovered_interact = {}


func _collect_ground_gold(item_id: String, pos: Vector2, elevation: float, count: int = 1) -> void:
	var amount := int(ItemCatalog.spec(item_id).get("currency_value", 0)) * count
	if amount <= 0:
		return
	var world_pos := pos + Vector2.UP.rotated(_cam_angle) * elevation
	var screen_pos := get_viewport().get_canvas_transform() * world_pos
	hud.gold_hud.collect_from(screen_pos, amount, ItemCatalog.hd_tex(item_id), ItemCatalog.hd_slices(item_id), true)
	combat.play_sfx(SFX_COIN, -4.0, 0.14)


func _is_misc_pickup_hoverable(mp: Dictionary) -> bool:
	var af := int(mp.get("apt_floor", 0))
	if af <= 0:
		if apt.in_building and apt.player_z > 4.0:
			return false
		return absf(float(mp.get("z_offset", 0.0)) - _current_actor_z()) <= 14.0
	if not apt.owns_drop(mp):
		return false
	if apt.is_roof_drop(mp):
		return apt.on_roof
	if not apt.in_building or apt.on_roof:
		return false
	var au := int(mp.get("apt_unit", 0))
	if apt.active_unit_id != au:
		return false
	var ar := String(mp.get("apt_room", ""))
	if au > 0 and ar != "" and apt.active_room != ar:
		return false
	return absf(float(mp.get("z_offset", 0.0)) - apt.player_z) <= 14.0


func _find_hover_candidate(mouse_world: Vector2) -> void:
	var inside_rv := rv.is_point_inside(player_pos)

	# The active building supplies the hit volumes for this floor and room.
	if apt.in_building:
		# Check dropped items on the current stairwell / apartment floor FIRST!
		for mp in world.misc_pickups:
			if mp.collected or not _is_misc_pickup_hoverable(mp):
				continue
			var vis := RvSystem.pickup_visual(String(mp.kind))
			var mp_z := float(mp.get("z_offset", 0.0))
			if _mouse_in_stack(mouse_world, Vector2(mp.pos), 0.2, vis.tex, int(vis.slices), Vector2.ONE, 1.0, mp_z, 4.0) and player_pos.distance_to(Vector2(mp.pos)) <= 56.0:
				_hovered_interact = {
					"kind": "misc_pickup", "ref": mp, "name": String(vis.name), "action": "拾取",
					"in_range": player_pos.distance_to(Vector2(mp.pos)) <= 44.0,
					"pos": Vector2(mp.pos), "top_z": mp_z + 5.0,
				}
				return
		for c in apt.get_interactable_candidates(player_pos, _renderer.layer_spacing):
			if _mouse_in_stack(
				mouse_world, Vector2(c.pos), float(c.rot), c.tex, int(c.slices),
				Vector2.ONE, float(c.spacing_mul), float(c.z_offset), 3.5
			):
				_hovered_interact = {
					"kind": String(c.kind),
					"ref": c.ref,
					"name": String(c.get("name", c.get("label", ""))),
					"action": String(c.get("action", "交互")),
					"in_range": bool(c.in_range),
					"pos": Vector2(c.interact_pos),
					"top_z": float(c.z_offset) + 18.0,
				}
				return
		# Inside the apartment building -> never leak hover/interact through exterior walls to outdoor objects!
		if apt.active_unit_id > 0 or apt.player_z > 4.0:
			return

	# 1. RV Side Entry Door (exact elevation-, pitch-, and lean-aware door-leaf stacked silhouette hit test!)
	var rv_z := rv.terrain_z
	var rv_draw_ang := rv.get_draw_angle(_cam_angle)
	var rv_draw_lean := rv.get_draw_lean()
	var up_dir := Vector2.UP.rotated(_cam_angle)
	var rv_same_elev := absf(rv_z - _current_actor_z()) <= 16.0
	if rv_same_elev:
		var rv_door_p := rv.cabin_door_pos()
		var rv_door_hinge := Vector2(10.5, 21.0)
		var rv_door_center := rv.to_world(rv_door_hinge + Vector2(6.0, 0.0).rotated(rv.door_angle))
		var hit_rv_door := _mouse_in_stack(
			mouse_world, rv_door_center, rv_draw_ang + rv.door_angle,
			WorldData.TEX_RV_DOOR, 40, Vector2.ONE * RvSystem.RV_SCALE, RvSystem.RV_SP_MUL, rv_z, 2.0,
			rv_draw_lean * (40.0 / 48.0)
		)
		if hit_rv_door:
			_hovered_interact = {
				"kind": "rv_door", "name": "门",
				"action": "离开" if inside_rv else "进入",
				"in_range": player_pos.distance_to(rv_door_p) <= (32.0 if inside_rv else 44.0),
				"pos": rv_door_p, "top_z": rv_z + (18.0 if inside_rv else 24.0),
			}
			return

		# 1b. RV Exterior Driver Cab Door -> direct board & immediately start driving!
		if not inside_rv:
			var cab_p := rv.cab_door_pos()
			var cab_local := rv.to_local(mouse_world - up_dir * rv_z)
			var hit_cab := (cab_local.x >= 14.0 and cab_local.x <= 35.0 and cab_local.y >= -26.0 and cab_local.y <= -14.0)
			if hit_cab or _mouse_in_stack(mouse_world, cab_p, rv_draw_ang, WorldData.TEX_RV_DOOR, 40, Vector2(0.42, 0.35), RvSystem.RV_SP_MUL, rv_z, 4.0, rv_draw_lean * (40.0 / 48.0)):
				_hovered_interact = {
					"kind": "rv_cab_door", "name": "门", "action": "驾驶",
					"in_range": player_pos.distance_to(cab_p) <= 44.0,
					"pos": cab_p, "top_z": rv_z + 22.0,
				}
				return
			# 1c. RV Exterior Blueprint Ghost OR Built Wasteland Water Tank!
			if rv.rain_mod_state != "none":
				var tank_p := rv.water_tank_pos()
				if _mouse_in_stack(mouse_world, tank_p, rv_draw_ang, WorldData.TEX_RV_MOD_WATER_TANK, 36, Vector2.ONE * RvSystem.RV_SCALE, RvSystem.RV_SP_MUL, rv_z + 2.0, 4.0, rv_draw_lean * (36.0 / 48.0)):
					if rv.rain_mod_state == "blueprint":
						_hovered_interact = {
							"kind": "rv_blueprint_site",
							"name": "蓝图",
							"action": "建造",
							"in_range": player_pos.distance_to(tank_p) <= 44.0,
							"pos": tank_p, "top_z": rv_z + 22.0,
						}
						return
					else:
						_hovered_interact = {
							"kind": "rv_water_tank",
							"name": "蓄水槽",
							"action": "查看",
							"in_range": player_pos.distance_to(tank_p) <= 44.0,
							"pos": tank_p, "top_z": rv_z + 22.0,
						}
						return

	# 2. RV Interior Interactions (exact elevation-, pitch-, and lean-aware stacked silhouette hit test!)
	if inside_rv and rv_same_elev:
		var seat_p := rv.driver_seat_pos()
		if _mouse_in_stack(mouse_world, seat_p, rv_draw_ang, WorldData.TEX_RV_SEAT, 32, Vector2.ONE * RvSystem.RV_SCALE, RvSystem.RV_SP_MUL, rv_z, 2.0, rv_draw_lean * (32.0 / 48.0)):
			_hovered_interact = {
				"kind": "rv_driver_seat", "name": "驾驶位", "action": "驾驶",
				"in_range": player_pos.distance_to(seat_p) <= 32.0,
				"pos": seat_p, "top_z": rv_z + 18.0,
			}
			return
		if rv.turntable_placed:
			var ttp := rv.turntable_world_pos()
			if _mouse_in_stack(mouse_world, ttp, rv_draw_ang, ItemCatalog.world_tex(TurntableDeck.PLAYER), ItemCatalog.world_slices(TurntableDeck.PLAYER), Vector2.ONE, 1.0, rv_z + RvSystem.TURNTABLE_Z, 3.0):
				_hovered_interact = {
					"kind": "rv_turntable", "name": "胡桃木唱片机", "action": "操作",
					"in_range": player_pos.distance_to(ttp) <= 44.0,
					"pos": ttp, "top_z": rv_z + RvSystem.TURNTABLE_Z + 12.0,
				}
				return
		for pk in rv.inner_pickups:
			if pk.collected:
				continue
			var pkp: Vector2 = rv.to_world(Vector2(pk.local_pos))
			var vis := RvSystem.pickup_visual(String(pk.kind))
			var pk_z := rv_z + float(pk.z_offset)
			if _mouse_in_stack(mouse_world, pkp, rv_draw_ang + 0.25, vis.tex, int(vis.slices), Vector2.ONE, 1.0, pk_z, 3.0):
				_hovered_interact = {
					"kind": "rv_pickup", "ref": pk, "name": String(vis.name), "action": "拾取",
					"in_range": player_pos.distance_to(pkp) <= 30.0,
					"pos": pkp, "top_z": pk_z + 6.0,
				}
				return
		for rc in rv.inner_containers:
			var rcp: Vector2 = rv.to_world(Vector2(rc.local_pos))
			var rc_slices := int(rc.world_slices)
			if _mouse_in_stack(mouse_world, rcp, rv_draw_ang, rc.tex_closed, rc_slices, Vector2.ONE * RvSystem.RV_SCALE, RvSystem.RV_SP_MUL, rv_z, 2.0, rv_draw_lean * (float(rc_slices) / 48.0)):
				var act := "存取物资" if String(rc.id) == "rv_storage" else ("查看" if bool(rc.get("searched_world", false)) else "搜索")
				_hovered_interact = {
					"kind": "container", "ref": rc, "name": String(rc.name), "action": act,
					"in_range": player_pos.distance_to(rcp) <= 34.0,
					"pos": rcp, "top_z": rv_z + 18.0,
				}
				return
		return

	# Merchant NPC interaction (supports BOTH BUY & SELL merchants in npc_manager!)
	if _trade_phase.is_empty():
		for npc in npc_manager.npcs:
			if npc is MerchantNpc and npc.alive and not (npc as MerchantNpc).has_traded:
				var mpos := npc.pos
				if _mouse_in_stack(mouse_world, mpos, npc.angle, npc.tex, 24, Vector2.ONE, npc.height_scale, npc.climb_z, 1.5, Vector2.ZERO, 15) and _has_line_of_sight(player_pos, mpos, true):
					var md := player_pos.distance_to(mpos)
					if md <= 72.0:
						_hovered_interact = {
							"kind": "npc_merchant", "ref": npc,
							"name": npc.display_name, "action": "交易",
							"in_range": md <= 44.0,
							"pos": mpos, "top_z": npc.climb_z + 22.0,
						}
						return

	var barber := world.barber
	if not world.authored and _mouse_in_stack(mouse_world, barber.door_leaf_center(), barber.door_angle, BarberShop.DOOR, BarberShop.DOOR_SLICES) and _has_line_of_sight(player_pos, BarberShop.DOOR_CENTER, true):
		_hovered_interact = {
			"kind": "barber_door", "name": "门", "action": "关闭" if barber.door_open else "打开",
			"in_range": player_pos.distance_to(BarberShop.DOOR_CENTER) <= 26.0,
			"pos": BarberShop.DOOR_CENTER, "top_z": BarberShop.DOOR_SLICES * _renderer.layer_spacing,
		}
		return

	for sh in world.enterable_shops:
		if _mouse_in_stack(mouse_world, sh.door_leaf_center(), sh.door_angle, sh.door_tex, EnterableShop.DOOR_SLICES) and _has_line_of_sight(player_pos, sh.door_center, true):
			_hovered_interact = {
				"kind": "shop_door", "name": "门", "action": "关闭" if sh.door_open else "打开",
				"in_range": player_pos.distance_to(sh.door_center) <= 28.0,
				"pos": sh.door_center, "top_z": EnterableShop.DOOR_SLICES * _renderer.layer_spacing,
				"ref": sh,
			}
			return

	# 3. Convenience Store Glass Door (exact stacked silhouette hit test!)
	var door_tex: Texture2D = WorldData.TEX_DOOR_BROKEN if world.door_broken else WorldData.TEX_DOOR
	if not world.authored and _mouse_in_stack(mouse_world, WorldData.DOOR_POS, _door_angle, door_tex, 26, Vector2.ONE, 1.0, 0.0, 2.5) and _has_line_of_sight(player_pos, WorldData.DOOR_POS, true):
		_hovered_interact = {
			"kind": "door", "name": "门",
			"action": "关闭" if world.door_open else "打开",
			"in_range": player_pos.distance_to(WorldData.DOOR_POS) <= 42.0,
			"pos": WorldData.DOOR_POS, "top_z": 26.0 * _renderer.layer_spacing,
		}
		return

	# 3b. Yongjia Rd Atmospheric Shell Locked Doors & Trapped-Zombie Glass Lobbies (Rule 13 & Rule 17)
	if absf(_current_actor_z()) <= 16.0:
		for ld in world.locked_doors:
			var lpos: Vector2 = ld.pos
			if player_pos.distance_squared_to(lpos) > 36000.0:
				continue
			var hit_ld := false
			if bool(ld.is_glass):
				hit_ld = _mouse_in_stack(mouse_world, lpos, float(ld.rot), WorldData.TEX_BLDG_YJ_LOBBY_GLASS_FRONT, 29, Vector2.ONE, 1.0, 0.0, 2.5)
			else:
				var ld_up := Vector2.UP.rotated(_cam_angle)
				var d_mid := lpos + ld_up * (11.0 * _renderer.layer_spacing)
				hit_ld = mouse_world.distance_to(d_mid) <= 13.0
			if hit_ld:
				_hovered_interact = {
					"kind": "locked_door", "name": "门", "action": "已锁死",
					"in_range": player_pos.distance_to(lpos) <= 36.0,
					"pos": lpos, "top_z": 24.0 * _renderer.layer_spacing, "ref": ld,
				}
				return

	# 4. Small World Pickups (exact stacked silhouette hit test matching live 1.3x enlarged scale!)
	if not world.revolver_pickup.is_empty() and not world.revolver_pickup.collected:
		var rpos: Vector2 = world.revolver_pickup.pos
		if _mouse_in_stack(mouse_world, rpos, 0.35, ItemCatalog.world_tex("revolver"), ItemCatalog.world_slices("revolver"), _world_view.pickup_scale("revolver"), 1.0, float(world.revolver_pickup.z_offset), 3.0) and player_pos.distance_to(rpos) <= _item_detect_range(rpos):
			_hovered_interact = {
				"kind": "revolver", "name": ".38 左轮手枪", "action": "拾取",
				"in_range": player_pos.distance_to(rpos) <= 38.0,
				"pos": rpos, "top_z": float(world.revolver_pickup.z_offset) + 5.0,
			}
			return

	if not world.flashlight_pickup.is_empty() and not world.flashlight_pickup.collected:
		var fpos: Vector2 = world.flashlight_pickup.pos
		if _mouse_in_stack(mouse_world, fpos, 0.25, ItemCatalog.world_tex("flashlight"), ItemCatalog.world_slices("flashlight"), _world_view.pickup_scale("flashlight"), 1.0, float(world.flashlight_pickup.z_offset), 3.0) and player_pos.distance_to(fpos) <= _item_detect_range(fpos):
			_hovered_interact = {
				"kind": "flashlight", "name": "手电筒", "action": "拾取",
				"in_range": player_pos.distance_to(fpos) <= 38.0,
				"pos": fpos, "top_z": float(world.flashlight_pickup.z_offset) + 5.0,
			}
			return

	for b in world.bottles:
		if b.collected:
			continue
		if _mouse_in_stack(mouse_world, b.pos, 0.0, WorldData.TEX_BOTTLE, 5, _world_view.pickup_scale("bottle", b), 1.0, float(b.get("z_offset", 0.0)), 3.0) and player_pos.distance_to(b.pos) <= _item_detect_range(b.pos):
			_hovered_interact = {
				"kind": "bottle", "ref": b, "name": "矿泉水", "action": "拾取",
				"in_range": player_pos.distance_to(b.pos) <= 38.0,
				"pos": b.pos, "top_z": float(b.get("z_offset", 0.0)) + 6.0,
			}
			return

	for ab in world.ammo_pickups:
		if ab.collected:
			continue
		if _mouse_in_stack(mouse_world, ab.pos, 0.15, ItemCatalog.world_tex("ammo_box"), ItemCatalog.world_slices("ammo_box"), _world_view.pickup_scale("ammo_box", ab), 1.0, float(ab.get("z_offset", 0.0)), 3.0) and player_pos.distance_to(ab.pos) <= _item_detect_range(ab.pos):
			_hovered_interact = {
				"kind": "ammo_box", "ref": ab, "name": ".38 弹药盒", "action": "拾取",
				"in_range": player_pos.distance_to(ab.pos) <= 38.0,
				"pos": ab.pos, "top_z": float(ab.get("z_offset", 0.0)) + 5.0,
			}
			return

	for bt in world.battery_pickups:
		if bt.collected:
			continue
		if _mouse_in_stack(mouse_world, bt.pos, 0.4, ItemCatalog.world_tex("battery"), ItemCatalog.world_slices("battery"), _world_view.pickup_scale("battery", bt), 1.0, float(bt.get("z_offset", 0.0)), 3.0) and player_pos.distance_to(bt.pos) <= _item_detect_range(bt.pos):
			_hovered_interact = {
				"kind": "battery", "ref": bt, "name": "干电池", "action": "拾取",
				"in_range": player_pos.distance_to(bt.pos) <= 38.0,
				"pos": bt.pos, "top_z": float(bt.get("z_offset", 0.0)) + 5.0,
			}
			return

	for mp in world.misc_pickups:
		if mp.collected or not _is_misc_pickup_hoverable(mp):
			continue
		var vis := RvSystem.pickup_visual(String(mp.kind))
		if _mouse_in_stack(mouse_world, Vector2(mp.pos), 0.2, vis.tex, int(vis.slices), _world_view.pickup_scale("misc_pickup", mp), 1.0, float(mp.get("z_offset", 0.0)), 3.0) and player_pos.distance_to(Vector2(mp.pos)) <= _item_detect_range(Vector2(mp.pos)):
			_hovered_interact = {
				"kind": "misc_pickup", "ref": mp, "name": String(vis.name), "action": "拾取",
				"in_range": player_pos.distance_to(Vector2(mp.pos)) <= 38.0,
				"pos": Vector2(mp.pos), "top_z": float(mp.get("z_offset", 0.0)) + 5.0,
			}
			return

	# 5. Convenience Store Searchable Containers (exact stacked silhouette hit test!)
	for cont in world.chunks.containers_near(world.searchable_containers, player_pos, MAX_DETECT_RANGE):
		if cont.has("market_interior") and not cont.market_interior.contains_point(player_pos):
			continue
		var cpos: Vector2 = cont.pos
		var ctex: Texture2D = cont.tex_opened if bool(cont.searched_world) else cont.tex_closed
		if _mouse_in_stack(mouse_world, cpos, 0.0, ctex, int(cont.world_slices), Vector2.ONE, 1.0, 0.0, 2.0) and _has_line_of_sight(player_pos, cpos):
			var dist_p := player_pos.distance_to(cpos)
			if dist_p <= maxf(58.0, _item_detect_range(cpos, true)):
				_hovered_interact = {
					"kind": "container", "ref": cont,
					"name": String(cont.name),
					"action": "查看" if bool(cont.searched_world) else "搜索",
					"in_range": dist_p <= 44.0,
					"pos": cpos, "top_z": float(cont.world_slices) * _renderer.layer_spacing,
				}
				return


func _tick_camera_turn(delta: float) -> void:
	if _cam_turn_remaining == 0.0 and _cam_turn_velocity == 0.0:
		return
	if _camera_input_locked():
		_cam_turn_remaining = 0.0
		_cam_turn_velocity = 0.0
		return

	# Closed-form critically damped spring. Remaining angle is relative to
	# the current yaw, so crossing ±PI does not change the turn direction.
	var remaining := _cam_turn_remaining
	var response := CAMERA_TURN_RESPONSE
	var decay := exp(-response * delta)
	var slope := response * remaining - _cam_turn_velocity
	_cam_turn_remaining = (remaining + slope * delta) * decay
	_cam_turn_velocity = (_cam_turn_velocity + response * slope * delta) * decay
	if absf(_cam_turn_remaining) < 0.0004 and absf(_cam_turn_velocity) < 0.005:
		_cam_turn_remaining = 0.0
		_cam_turn_velocity = 0.0
	_cam_angle = wrapf(_cam_angle + remaining - _cam_turn_remaining, -PI, PI)


func _tick_camera(delta: float) -> void:
	_tick_camera_turn(delta)
	# Universal smooth interior camera zoom + Rule 17 unified elevation tracking!
	var up_dir := Vector2.UP.rotated(_cam_angle)
	var pre_zoom := (1.0 - _bag_open_delay / 0.26) * 0.35 if _bag_open_delay > 0.0 else 0.0
	var bag_zoom_boost := maxf(pre_zoom, hud.backpack.get_open_progress() * 0.65)
	var target_zoom := _zoom_goal + bag_zoom_boost
	var target_cam_pos := player_pos + up_dir * _current_actor_z()
	var in_or_entering_rv := (not rv.driving) and (rv.is_point_inside(player_pos) or rv.transit_mode in ["enter", "sit_in", "sit_out"])
	var shop_roof_alpha := _shop_roof_alpha
	var active_shop_center := WorldData.SHOP_POS
	if world.barber.roof_alpha < shop_roof_alpha:
		shop_roof_alpha = world.barber.roof_alpha
		active_shop_center = BarberShop.CENTER
	for sh in world.enterable_shops:
		if sh.roof_alpha < shop_roof_alpha:
			shop_roof_alpha = sh.roof_alpha
			active_shop_center = sh.center
	var shop_k := clampf(1.0 - shop_roof_alpha, 0.0, 1.0)
	if in_or_entering_rv:
		var rv_k := clampf(1.0 - rv.roof_alpha, 0.0, 1.0)
		if rv.transit_mode == "enter":
			rv_k = maxf(rv_k, clampf(rv.transit_t / maxf(0.01, rv.transit_dur), 0.0, 1.0))
		target_zoom = lerpf(_zoom_goal, maxf(_zoom_goal, 4.35), rv_k) + bag_zoom_boost
		target_cam_pos = player_pos.lerp(rv.pos, 0.35 * rv_k) + up_dir * rv.terrain_z
	elif rv.driving:
		target_zoom = clampf(_zoom_goal - 0.95, 1.58, 1.92)
		target_cam_pos = rv.pos + Vector2.RIGHT.rotated(rv.angle) * clampf(rv.speed * 0.30, -22.0, 42.0) + up_dir * rv.terrain_z
	elif shop_k > 0.01:
		target_zoom = lerpf(_zoom_goal, maxf(_zoom_goal, 4.05), shop_k) + bag_zoom_boost
		target_cam_pos = player_pos.lerp(active_shop_center, 0.22 * shop_k)
	elif apt.in_building or apt.roof_alpha < 0.99:
		var apt_k := clampf(1.0 - apt.roof_alpha, 0.0, 1.0)
		var focus := maxf(_zoom_goal, 2.85)
		if apt is LaneResidence:
			# Leave the widest zoom available for orientation. At normal zoom
			# follow the smaller rooms closely enough to read their furnishings.
			var lift := 1.25 if apt.active_unit_id > 0 else .55
			focus = minf(5.5, _zoom_goal + lift * smoothstep(1.55, 2.95, _zoom_goal))
		target_zoom = lerpf(_zoom_goal, focus, apt_k) + bag_zoom_boost
		target_cam_pos = player_pos + up_dir * apt.player_z
	_cam_zoom = lerpf(_cam_zoom, target_zoom, minf(1.0, delta * 5.2))
	_cam_pos = _cam_pos.lerp(target_cam_pos, minf(1.0, delta * 8.5))
	_shake = maxf(0.0, _shake - delta * 22.0)
	var shake_off := (_shake_dir * _shake * 0.6) + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * (_shake * 0.45)

	_camera.position = _cam_pos + shake_off
	_camera.rotation = _cam_angle
	_camera.zoom = Vector2.ONE * _cam_zoom
	var eye := Vector3(player_pos.x, player_pos.y, _current_actor_z())
	var half_view := get_viewport_rect().size * (.5 / _cam_zoom)
	var bounds := _camera.position.abs() + up_dir.orthogonal().abs() * half_view.x + up_dir.abs() * half_view.y
	var extent := Vector2.INF if world.authored else _ground.texture.get_size() * .5
	_edge.visible = bounds.x >= extent.x - 1.0 or bounds.y >= extent.y - 1.0
	if _edge.visible:
		_edge_mat.set_shader_parameter("down", -up_dir)
	_renderer.lens.update(delta, world, apt, rv, crowd.cars, eye,
		_under_roof() and not apt.on_roof and not rv.driving, -up_dir, _camera.position,
		half_view, _tilt_mat, _renderer.layer_spacing)


# Vertical speed in cells per second for the three layers of rain_screen.
# Reduce the 64-bit simulation time before sending 32-bit uniforms to the GPU.
static func _rain_phase(t: float) -> Vector3:
	return Vector3(fposmod(t * 17.05, 1024.0), fposmod(t * 16.92, 1024.0), fposmod(t * 15.18, 1024.0))


func _render_frame() -> void:
	var vp := get_viewport_rect().size
	if _rain_overlay.visible:
		_rain_mat.set_shader_parameter("u_cam_pos", _camera.position)
	_renderer.camera_rotation = _cam_angle
	_renderer.view_center = _camera.position
	_renderer.view_half_extents = (vp * 0.5) / maxf(0.5, _cam_zoom)
	_renderer.clouds.advance(_weather_time, _renderer.shadow_gain, _night_mix, WorldData.shadow_proj_vec(_renderer.sun_dir))
	_renderer.wetness = _rain_wetness

	_draw_items.clear()
	var facing_dir := Vector2.RIGHT.rotated(_player_angle)

	_draw_items.append_array(world.chunks.props_in_view(_camera.position, _renderer.view_radius()))
	if not world.guard_cover.is_empty() and _guard_roof_t > .001 and _camera.position.distance_to(world.guard_cover.pos) < _renderer.view_radius()+72:
		world.guard_cover.z_offset = 30*_renderer.layer_spacing
		world.guard_cover.opacity = WorldData.shop_roof_opacity(_guard_roof_t)
		_draw_items.append(world.guard_cover)

	_world_view.append_district(_draw_items, world, apt, _renderer, _hovered_interact, _active_search, _door_angle, _shop_roof_alpha)
	for car in crowd.cars:
		VehicleVisuals.append_traffic_car(_draw_items, car, _renderer.layer_spacing)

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

	var dark_z_list := _world_view.append_crowd(_draw_items, crowd, apt, player_pos, light_probe)
	# Hollow Cutaway 3x HD Class-C Motorhome: render floor INSIDE Z-bucketed sprite stack so it ALWAYS sits cleanly above overpass/hills!
	_draw_items.append({
		"tex": WorldData.TEX_RV_FLOOR, "slices": 1, "rows": 1, "row": 0,
		"pos": rv.pos, "rot": rv.angle + rv.get_visual_pitch(_cam_angle),
		"scale": Vector2.ONE * RvSystem.RV_SCALE,
		"spacing_mul": 1.0, "flash": 0.0, "outline": 0.0, "opacity": 1.0,
		"lean_vec": Vector2.ZERO, "z_offset": rv.terrain_z + 0.05, "depth_bias": -8.0,
		"no_shadow": true, "shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
	})
	rv.append_draw_items(_draw_items, _renderer.layer_spacing, _hovered_interact, _active_search, player_pos, _cam_angle)
	for block in world.apartments:
		if _renderer.apartment_in_view(block):
			if block==apt and block is LaneResidence: block.wall_view=Vector2.DOWN.rotated(_cam_angle)
			if world.authored and apt.in_building and block is LaneResidence:
				hand.draw_home(self,block,_draw_items,_renderer.layer_spacing)
			else:
				block.append_draw_items(_draw_items, _renderer.layer_spacing, _hovered_interact, _active_search)
	npc_manager.append_draw_items(_draw_items)
	# Outer silhouette outline when hovering or actively holding to trade with ANY MerchantNpc!
	for npc in npc_manager.npcs:
		if npc is MerchantNpc and npc.alive:
			var m_hov_now: bool = (not _hovered_interact.is_empty() and String(_hovered_interact.kind) == "npc_merchant" and _hovered_interact.ref == npc)
			var m_hold_now: bool = (not _active_search.is_empty() and String(_active_search.get("kind", "")) == "npc_merchant" and _active_search.get("ref") == npc)
			if m_hov_now or m_hold_now:
				var md := npc.to_draw_item()
				md["outline"] = 1.0 if m_hold_now else 0.85
				md["outline_only"] = true
				md["depth_bias"] = 0.6
				_draw_items.append(md)
	_world_view.append_overpass(_draw_items, world, _renderer.layer_spacing)

	# Always render the player in world space (including seated at the steering wheel while driving for multiplayer readability!)
	var p_sc := rv.player_scale
	var rummaging := hud.backpack.is_open and not _dead and not rv.driving and not rv.is_in_transit()
	var pose = hud.backpack.rummage
	if hud.backpack.is_open:
		# Project the same axis used to draw the actor, including camera rotation.
		var actor_axis := Vector2.RIGHT.rotated(_lower_angle)
		hud.backpack.portrait_facing = get_viewport().get_canvas_transform().basis_xform(actor_axis).angle()
	var p_seated := rv.driving or rv.seat_z_offset > 0.05
	var p_elev_z := _current_actor_z()
	var p_base_z := rv.seat_z_offset + p_elev_z + _gait.lift * p_sc
	var held_id := _equipped_id()
	var axe_visible := _show_axe_pose(held_id)
	var p_upper_rot := _player_angle + (_axe_pose.twist if axe_visible else 0.0)
	if held_id.is_empty() and _upper_row == _player_row and not _aiming:
		p_upper_rot += _gait.twist
	var body_lean := _player_lean + _gait.lean
	var body_spacing := _player_spacing * (1.0 - _gait.compression)
	if axe_visible:
		body_lean += _axe_pose.lean.rotated(_player_angle)
		body_spacing *= 1.0 - _axe_pose.compression
	_draw_items.append({
		"tex": pose.texture if rummaging else hud.backpack.get_player_tex(),
		"slices": pose.LAYERS if rummaging else 24, "rows": 1 if rummaging else 15, "row": 0 if rummaging else _player_row,
		"pos": player_pos, "rot": _lower_angle + _gait.hip_turn,
		"scale": _player_squash * p_sc * Vector2(_gait.stride_scale, 1.0), "upper_scale": _player_squash * p_sc,
		"split_layer": -1 if rummaging else 12, "upper_rot": p_upper_rot, "upper_row": 0 if rummaging else _upper_row,
		"spacing_mul": pose.spacing if rummaging else body_spacing, "flash": _player_flash, "outline": 0.0,
		"lean_vec": body_lean * p_sc, "z_offset": p_base_z,
		"no_shadow": p_seated or apt.in_building or player_terrain_z > 2.0,
		"indoor_shadow": (not p_seated) and (apt.in_building or rv.is_point_inside(player_pos) or player_terrain_z > 2.0),
		"shadow_slice": 1, "lod_step": 1, "_depth": 0.0,
	})

	# Wearable tactical field backpack: on the player's back normally, OR placed on the ground right in front when rummaging!
	if not _dead and not rv.driving and hud.backpack.has_backpack_equipped():
		var down_dir := Vector2.DOWN.rotated(_cam_angle)
		var worn_bag_tex := ItemCatalog.world_tex(hud.backpack.current_bag_id(), WorldData.TEX_WEAR_BACKPACK)
		if rummaging:
			var front_dir := Vector2.RIGHT.rotated(_lower_angle)
			_draw_items.append({
				"tex": worn_bag_tex, "slices": ItemCatalog.world_slices(hud.backpack.current_bag_id(), 6), "rows": 1, "row": 0,
				"pos": player_pos + front_dir * (pose.BAG_X * p_sc), "rot": _lower_angle,
				"scale": _wear_bag_squash * p_sc,
				"spacing_mul": 1.0, "flash": 0.0, "outline": 0.0,
				"lean_vec": Vector2.ZERO, "z_offset": p_elev_z, "depth_bias": 0.0,
				"no_shadow": apt.in_building or player_terrain_z > 2.0, "shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
			})
		else:
			var shoulders := Vector2.RIGHT.rotated(p_upper_rot)
			var back_dot := down_dir.dot(-shoulders)
			var bag_z := (10.5 * (1.0 - _gait.compression) + _gait.pack_bob + _gait.lift) * p_sc + p_elev_z
			var bag_bias := -10.5 * p_sc * 0.65 + (0.6 if back_dot > 0.25 else -0.8)
			_draw_items.append({
				"tex": worn_bag_tex, "slices": ItemCatalog.world_slices(hud.backpack.current_bag_id(), 6), "rows": 1, "row": 0,
				"pos": player_pos - shoulders * (1.9 * p_sc) + (body_lean if axe_visible else _gait.lean) * 2.8 * p_sc, "rot": p_upper_rot,
				"scale": Vector2(_player_squash.x * _wear_bag_squash.x, _player_squash.y * _wear_bag_squash.y) * p_sc,
				"spacing_mul": body_spacing, "flash": _player_flash, "outline": 0.0,
				"lean_vec": Vector2.ZERO if axe_visible else _player_lean * p_sc, "z_offset": bag_z, "depth_bias": bag_bias,
				"no_shadow": true, "shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
			})

	# Render ALL equipped hotbar items in the player's outstretched hand in overhead view!
	if rummaging and not pose.item_id.is_empty():
		var wrist: Vector3 = pose.hand
		var prop := ItemCatalog.world_tex(pose.item_id, null)
		if prop != null:
			_draw_items.append({
				"tex": prop, "slices": ItemCatalog.world_slices(pose.item_id), "rows": 1, "row": 0,
				"pos": player_pos + Vector2(wrist.x, wrist.y).rotated(_lower_angle) * p_sc,
				"rot": _lower_angle, "scale": Vector2.ONE * p_sc * 0.65,
				"spacing_mul": 1.0, "flash": 0.0, "outline": 0.0, "lean_vec": Vector2.ZERO,
				"z_offset": p_elev_z + wrist.z * pose.spacing * p_sc * _renderer.layer_spacing,
				"no_shadow": true, "shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
			})
	elif not rummaging and not _dead and not rv.driving and not held_id.is_empty() and held_id != "revolver":
		var hand_origin := player_pos + _gait.lean * (3.0 * p_sc)
		var hand_z := 13.5 * (1.0 - _gait.compression) * p_sc + p_base_z
		var held_sp := ItemCatalog.spec(held_id)
		var right_dir := facing_dir.orthogonal()
		if axe_visible:
			# Match the torso displacement at hand height. Keep the prop rigid.
			var axe_ang := _player_angle + PI + _axe_pose.tool_angle
			var wrist := _axe_pose.grip.rotated(_player_angle) + body_lean * 3.15
			var axe_off := (wrist + Vector2.RIGHT.rotated(axe_ang + PI) * 2.45) * p_sc
			var axe_z := (13.6 * body_spacing + _axe_pose.lift) * p_sc + p_base_z
			_draw_items.append({
				"tex": ItemCatalog.world_tex(held_id), "slices": ItemCatalog.world_slices(held_id), "rows": 1, "row": 0,
				"pos": player_pos + axe_off, "rot": axe_ang, "scale": Vector2.ONE * (p_sc * 1.15),
				"spacing_mul": 1.0, "flash": 0.0, "outline": 0.0,
				"lean_vec": Vector2.ZERO, "z_offset": axe_z, "no_shadow": true,
				"shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
			})
		elif held_id == "water":
			_draw_items.append({
				"tex": WorldData.TEX_BOTTLE, "slices": 5, "rows": 1, "row": 0,
				"pos": hand_origin + facing_dir * (5.6 * p_sc), "rot": _player_angle, "scale": Vector2.ONE * p_sc,
				"spacing_mul": 1.0, "flash": 0.0, "outline": 0.0,
				"lean_vec": _player_lean * p_sc, "z_offset": hand_z, "no_shadow": true,
				"shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
			})
		elif held_id == "flashlight":
			_draw_items.append({
				"tex": ItemCatalog.world_tex("flashlight"), "slices": ItemCatalog.world_slices("flashlight"), "rows": 1, "row": 0,
				"pos": hand_origin + facing_dir * (5.8 * p_sc), "rot": _player_angle, "scale": Vector2.ONE * p_sc,
				"spacing_mul": 1.0, "flash": 0.0, "outline": 0.0,
				"lean_vec": _player_lean * p_sc, "z_offset": hand_z, "no_shadow": true,
				"shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
			})
		elif not bool(held_sp.get("is_axe", false)):
			var h_tex := ItemCatalog.world_tex(held_id, null)
			if h_tex != null:
				_draw_items.append({
					"tex": h_tex, "slices": ItemCatalog.world_slices(held_id, 2), "rows": 1, "row": 0,
					"pos": hand_origin + facing_dir * (5.4 * p_sc) + right_dir * (1.2 * p_sc),
					"rot": _player_angle, "scale": Vector2.ONE * p_sc,
					"spacing_mul": 1.0, "flash": 0.0, "outline": 0.0,
					"lean_vec": _player_lean * p_sc, "z_offset": hand_z, "no_shadow": true,
					"shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
				})

	# Build true 3D dynamic light sources (illuminate sprite stacks, ground & cast swinging night shadows!)
	var shader_lights: Array[Dictionary] = []
	_light_items.clear()

	# Unified Mathematical Occupancy-Map Lighting EVERYWHERE:
	# Priority: Active Apartment Unit -> Inside RV (rotated 1:1!) -> Street & Convenience Store!
	var occ_p := apt.get_occ_lighting_params(_renderer.layer_spacing)
	_renderer.room_extent = occ_p.get("room", Vector4.ZERO)
	_renderer.room_annexes = occ_p.get("annexes", PackedVector4Array())
	_renderer.room_reveal = occ_p.get("reveal", 0.0)
	if float(occ_p.active) > 0.5:
		var r4: Vector4 = Vector4(occ_p.rect)
		_renderer.occ_tex = occ_p.tex
		_renderer.occ_origin = Vector2(r4.x, r4.y)
		_renderer.occ_ax = Vector2.RIGHT
		_renderer.occ_ay = Vector2.DOWN
		_renderer.occ_size = Vector2(r4.z, r4.w)
		_renderer.occ_params = Vector4(float(occ_p.floor_z), float(occ_p.ceil_z), 2.0, float(occ_p.active))
	elif rv.is_point_inside(player_pos) and not rv.driving:
		var inv_sc := 1.0 / RvSystem.RV_SCALE
		var ax := Vector2.RIGHT.rotated(rv.angle) * inv_sc
		var ay := Vector2.DOWN.rotated(rv.angle) * inv_sc
		var half_world := Vector2(105.0, 45.0) * RvSystem.RV_SCALE
		_renderer.occ_tex = WorldData.TEX_RV_OCC
		_renderer.occ_origin = rv.pos - Vector2.RIGHT.rotated(rv.angle) * half_world.x - Vector2.DOWN.rotated(rv.angle) * half_world.y
		_renderer.occ_ax = ax
		_renderer.occ_ay = ay
		_renderer.occ_size = Vector2(210.0, 90.0)
		_renderer.occ_params = Vector4(rv.terrain_z, rv.terrain_z + 47.0 * RvSystem.RV_SP_MUL * RvSystem.RV_SCALE * _renderer.layer_spacing, 1.6, 1.0)
	else:
		# Shared district occupancy with a native-resolution facade and switchable doorway.
		var active_occ: Texture2D = BarberShop.OCC_OPEN if world.barber.door_open else BarberShop.OCC_CLOSED
		var best_shop_d := INF if world.authored else player_pos.distance_squared_to(BarberShop.CENTER)
		var local_shop: EnterableShop
		for sh in world.enterable_shops:
			var sd := player_pos.distance_squared_to(sh.center)
			if sh.local_mask and not Rect2(sh.corner,sh.size).grow(12).has_point(player_pos):
				continue
			if sh.contains_point(player_pos) or sd < best_shop_d:
				best_shop_d = sd
				local_shop = sh if sh.local_mask else null
				active_occ = sh.occ_open if sh.door_open else sh.occ_closed
				if sh.contains_point(player_pos):
					break
		_renderer.occ_tex = active_occ
		_renderer.occ_origin = local_shop.corner if local_shop else Vector2(-480.0, -480.0)
		_renderer.occ_ax = Vector2.RIGHT
		_renderer.occ_ay = Vector2.DOWN
		_renderer.occ_size = local_shop.size if local_shop else Vector2(960.0, 960.0)
		_renderer.occ_params = Vector4(0.0, 32.0 * _renderer.layer_spacing, 3.2, 0.0 if world.authored and local_shop==null else 1.0)

	# Priority 0: Car-Headlight-Style Soft Tactical Flashlight (natural warm beam + casts real dynamic shadows on illuminated targets!)
	if _flashlight_active():
		var lens_z := 13.5 * _renderer.layer_spacing + 1.0 + p_elev_z
		var lens_pos := player_pos + facing_dir * 7.8
		# True 3D directional spotlight anchored right at player's hand (+2u, NOT +12u!) so close-up items NEVER fall behind the lens!
		shader_lights.append({
			"pos": player_pos + facing_dir * 2.0, "z": 11.0 + p_elev_z, "radius": 176.0,
			"color": Color(1.46, 1.35, 0.98),
			"cone_cos": 0.64, "dir": facing_dir, "cast_shadow": true, "held": _equipped_id(),
			"reveal": ItemCatalog.spec(_equipped_id()).get("reveal", {}),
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

	var priority_count:=shader_lights.size()
	# Priority 2: Night & Dusk dynamic lights (streetlights, shop interior, car headlights — no player flashlight!)
	if _night_mix > 0.005:
		var lamp_gain := smoothstep(0.005, 0.55, _night_mix) * (0.32 + 0.68 * _night_mix)
		for lp in world.lamps:
			# Authored lamps use layer 26. Other models carry the actual bulb pivot.
			if world.lamp_angles.has(lp) and lp.distance_squared_to(_renderer.view_center)>pow(_renderer.view_radius()+160.0,2):
				continue
			var lamp_angle:float = world.lamp_angles.get(lp,(-lp).angle())
			var head:Vector3 = world.lamp_heads.get(lp,Vector3(2.0,-.5,26.0))
			var bulb := lp + Vector2(head.x,head.y).rotated(lamp_angle)
			var bulb_z := head.z * _renderer.layer_spacing
			_light_items.append({
				"pos": bulb, "z": bulb_z, "radius": 4.8, "rot": lamp_angle,
				"scale": Vector2(1.25, 0.90), "color": Color(1.0, 0.86, 0.54, lamp_gain),
			})
			_light_items.append({
				"pos": bulb, "z": bulb_z, "radius": 18.0 + _rain_intensity * 6.0, "rot": 0.0,
				"scale": Vector2.ONE, "color": Color(1.0, 0.62, 0.24, 0.42 * lamp_gain),
			})
			shader_lights.append({
				"pos": bulb if world.lamp_heads.has(lp) else lp,
				"z": bulb_z if world.lamp_heads.has(lp) else 24.0, "radius": 148.0,
				"color": Color(1.85, 1.02, 0.42) * lamp_gain,
				"cone_cos": -1.0, "dir": Vector2.RIGHT,
			})
			_light_items.append({
				"pos": bulb if world.lamp_heads.has(lp) else lp,
				"z": bulb_z if world.lamp_heads.has(lp) else 22.0, "radius": 52.0, "rot": 0.0, "scale": Vector2.ONE,
				"color": Color(1.0, 0.68, 0.28, 0.20 * lamp_gain),
			})
		if not world.authored:
			# Convenience store: warm ivory-amber ceiling light vs icy cyan beverage cooler LED (warm/cool contrast!)
			var shop_glow := maxf(0.45, _night_mix) * smoothstep(0.005, 0.17, _night_mix)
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
			var nose: float = float(VehicleVisuals.MODELS[int(car.model)].length) * 0.5
			var head_pos: Vector2 = car.pos + car.dir * nose
			shader_lights.append({
				"pos": head_pos, "z": 8.0, "radius": 115.0,
				"color": Color(1.45, 1.32, 0.92) * _night_mix,
				"cone_cos": 0.64, "dir": car.dir,
			})
			_light_items.append({
				"pos": head_pos + car.dir * 10.0, "z": 6.0, "radius": 24.0, "rot": car.rot,
				"scale": Vector2(1.5, 0.65),
				"color": Color(1.0, 0.92, 0.68, 0.18 * _night_mix),
			})

	# RV Warm Interior Cabin Dome Light (always illuminates the cozy 3x interior when open or at night!)
	# RV interior now uses the EXACT same unified occupancy-map daylight/night lighting as Apartments & Shop!
	# (No forced artificial night bulb -> daytime naturally bright, nighttime uniformly dark requiring flashlight!)
	if rv.headlights_on and (rv.driving or _night_mix > 0.08):
		var rv_fwd := Vector2.RIGHT.rotated(rv.angle)
		var rv_head := rv.pos + rv_fwd * 36.0
		var rv_glow := 1.0 if rv.driving else _night_mix
		shader_lights.append({
			"pos": rv_head, "z": 9.0 + rv.terrain_z, "radius": 175.0,
			"color": Color(1.65, 1.50, 1.08) * rv_glow,
			"cone_cos": 0.62, "dir": rv_fwd,
		})
		_light_items.append({
			"pos": rv.pos + rv_fwd * 46.0, "z": 8.0 + rv.terrain_z, "radius": 32.0, "rot": rv.angle,
			"scale": Vector2(1.7, 0.72),
			"color": Color(1.0, 0.94, 0.72, 0.20 * rv_glow),
		})

	_renderer.reserve_climb = crowd.climb_reserve_time>0.0
	_renderer.deck_plane = apt.static_floor_limit(_renderer.layer_spacing) if apt.in_building else 0.
	if hand != null: hand.lights(self,_draw_items,shader_lights,_light_items)
	_renderer.items = _draw_items
	_renderer.dark_zombies = dark_z_list
	if _night_mix>.005:
		city_stream.night_lights(shader_lights,_light_items,world,_renderer.view_center,priority_count,_night_mix)
	_renderer.active_lights = shader_lights
	_renderer.player_pos_3d = Vector3(player_pos.x, player_pos.y, p_elev_z)
	_renderer.outline_color = _hover_outline_color_for(_hovered_interact)
	_renderer.sync_and_redraw(_ground_mat)
	light_probe.sync_from_renderer(_renderer, occ_p.get("image"))

	_light_layer.camera_rotation = _cam_angle
	_light_layer.lights = _light_items
	_light_layer.queue_redraw()
