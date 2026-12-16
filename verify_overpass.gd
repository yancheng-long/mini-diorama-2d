extends SceneTree
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game = current_scene
	game.set_process(false)
	var road = game.world.terrain
	var deck:Rect2 = road.overpass_decks[0].rect
	var exit_y:=deck.end.y+16.0
	game.rv.pos = Vector2(-620,deck.get_center().y-deck.size.y*.25)
	game.rv.angle = 0.0
	game.rv.driving = true
	game.player_pos = game.rv.pos
	Input.action_press("walk_up")
	var highest := 0.0
	var previous_z := 0.0
	var max_step := 0.0
	var reached_bridge := false
	var frames := 0
	while game.rv.pos.x < 615.0 and frames < 2600:
		game._process(1.0 / 60.0)
		var z: float = game.rv.terrain_z
		highest = maxf(highest, z)
		max_step = maxf(max_step, absf(z - previous_z))
		reached_bridge = reached_bridge or (absf(game.rv.pos.x) < 70 and game.rv.road_layer == 1)
		previous_z = z
		frames += 1
	Input.action_release("walk_up")
	print("RV path: x=", game.rv.pos.x, " end_z=", game.rv.terrain_z, " highest_z=", highest, " max_step_z=", max_step, " on_deck=", reached_bridge)
	var failed: bool = game.rv.pos.x < 615.0 or not reached_bridge or max_step > 1.0 or absf(game.rv.terrain_z) > 0.01

	game.rv.pos = Vector2(0, 250)
	game.rv.angle = PI / 2.0
	game.rv.speed = 0.0
	game.rv.road_layer = 0
	game.player_pos = game.rv.pos
	Input.action_press("walk_up")
	var lowest_alpha := 1.0
	var underneath_z := 0.0
	frames = 0
	while game.rv.pos.y < exit_y and frames < 900:
		game._process(1.0 / 60.0)
		lowest_alpha = minf(lowest_alpha, float(road.overpass_decks[0].deck_alpha))
		underneath_z = maxf(underneath_z, absf(game.rv.terrain_z))
		frames += 1
	Input.action_release("walk_up")
	print("RV underneath: y=", game.rv.pos.y, " max_z=", underneath_z, " min_alpha=", lowest_alpha)
	failed = failed or game.rv.pos.y < exit_y or underneath_z > 0.01 or not is_zero_approx(lowest_alpha)
	for i in 60:
		road.tick_cutaways(1.0 / 60.0, game.rv.pos, game.rv.road_layer)
	failed = failed or not is_equal_approx(float(road.overpass_decks[0].deck_alpha), 1.0)
	if failed:
		push_error("Overpass route verification failed")
	else:
		print("PASS overpass routes and cutaway recovery")
	# Allow the mixer to finish deferred voice releases, as in verify.gd.
	unload_current_scene()
	for frame in 20:
		await process_frame
		OS.delay_msec(10)
	quit(int(failed))
