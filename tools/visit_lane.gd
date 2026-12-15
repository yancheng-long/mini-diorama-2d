extends "res://scripts/game_main.gd"

## Optional review scene. No changes to the normal spawn or saved world.
## godot --path . res://tools/visit_lane.tscn [-- BLOOM | -- --shuffle]
const PLAN := preload("res://scripts/slab_plan.gd")
const ARRIVAL := 3.6
const WALK_ZOOM := 2.85
var _arrival := 0.0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var reset := peaceful_reset
	if not reset:
		if not args.is_empty():
			if args[0] == "--shuffle":
				var rng := RandomNumberGenerator.new()
				rng.randomize()
				chunk_store.set_world_seed(rng.randi())
			else:
				chunk_store.set_world_seed(WorldChunkStore.parse_seed_code(args[0]))
		player_pos = PLAN.LANE_CENTER + Vector2(PLAN.ENTRY.x, 105)
		_cam_angle = .24
		_cam_zoom = 1.50
		_zoom_goal = WALK_ZOOM
		_hour = 14.5
	super()
	get_window().title = "桂花里 6 号   ·   " + chunk_store.export_seed_code()
	_dbg_time_label.get_parent().get_parent().hide()
	if reset:
		_arrival = ARRIVAL
	else:
		hud.hide()
		_tick_camera(0.0)
		_update_apartment(0.0)
		var block: ApartmentBuildingSystem = world.chunks.apartment_at(PLAN.LANE_CENTER)
		assert(block is LaneResidence and not block.in_building)
		assert(not world.collides(player_pos, 4.5))
		print("PASS visit ", block.building_name, " seed ", chunk_store.export_seed_code(),
			" 101 ", block.units[101].name)


func _finish_arrival() -> void:
	_arrival = ARRIVAL
	_cam_angle = 0.0
	_cam_zoom = WALK_ZOOM
	_zoom_goal = WALK_ZOOM
	_cam_pos = player_pos
	_tilt_mat.set_shader_parameter("focus_amount", 1.0)
	hud.show()
	super._tick_camera(0.0)
	print("PASS arrival ", chunk_store.export_seed_code(), " ", player_pos)


func _unhandled_input(event: InputEvent) -> void:
	if _arrival < ARRIVAL and (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed():
		_finish_arrival()
	super(event)


func _tick_camera(delta: float) -> void:
	if _arrival >= ARRIVAL:
		super(delta)
		return
	_arrival += minf(delta, .05)
	if _arrival >= ARRIVAL or not Input.get_vector("walk_left", "walk_right", "walk_up", "walk_down").is_zero_approx():
		_finish_arrival()
		return
	# Let the canopy and number plate guide the eye down to the playable
	# entrance. Clicking or moving returns control on that very frame.
	var t := smoothstep(.8, ARRIVAL, _arrival)
	_cam_angle = .24 * (1.0 - t)
	_cam_zoom = lerpf(1.50, WALK_ZOOM, t)
	var high := PLAN.LANE_CENTER + Vector2.UP.rotated(_cam_angle) * 95.0
	_cam_pos = high.lerp(player_pos, t)
	_tilt_mat.set_shader_parameter("focus_amount", smoothstep(.42, .96, t))
	super(0.0)
