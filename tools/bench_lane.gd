extends SceneTree

# Use tools.check.run with QUIET=True on Windows. Captures are actual frames
# of main.tscn with the HUD hidden. "survey" is a raised camera with the
# game's tilt-shift toggle off for reviewing the tile courses and balconies.
func _initialize() -> void:
	_run.call_deferred()


# Derive the inspection point from the fitted room. Coordinates from a
# previous seed can land inside the sofa, a new partition or the wrong room.
func _inside_point(b: LaneResidence, uid: int, label: String) -> Vector2:
	var u: Dictionary = b.units[uid]
	var l: Dictionary = u.layout
	var room := "living"
	match label:
		"master": room = "master_bed"
		"desk": room = "second_bed"
		"bath": room = "bath"
		"kitchen", "kitchenB": room = "kitchen"
	var area := b._world_rect(u.is_east, l.balcony if label == "balcony" else l.interiors[room])
	var goal := area.get_center()
	if label in ["lounge", "livingB"]:
		goal = b._world_rect(u.is_east, l.furniture.tea).get_center()
	elif label == "balcony":
		goal = b._world_rect(u.is_east, l.gap).get_center()
	var best := Vector2.INF
	var score := INF
	for y in range(int(area.position.y)+4, int(area.end.y)-3):
		for x in range(int(area.position.x)+4, int(area.end.x)-3):
			var p := Vector2(x, y)
			var distance := goal.distance_squared_to(p)
			if distance < score and not b.collides_for_actor(p, 4.5, u.floor*2-1, uid):
				best = p
				score = distance
	assert(best.is_finite(), "No standing space for " + label)
	return best


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not args[0].is_valid_identifier() or DisplayServer.get_name() == "headless":
		quit(1)
		return
	seed(114)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var g = current_scene
	g._clock_paused = true
	g._immunity = 99999
	g._lightning_cd = 99999.0
	g._rain_timer = 99999.0
	for i in 4:
		await process_frame
	if "play" in args:
		await _play(g, args[0])
		unload_current_scene()
		for i in 18:
			await process_frame
		quit()
		return
	g.set_process(false)
	g.hud.hide()
	g._dbg_time_label.get_parent().get_parent().hide()
	var b: LaneResidence = g.world.apartments[3 if "loft" in args else (2 if "garden" in args else 1)]
	if "alternate" in args:
		var source := WorldChunkStore.new(WorldChunkStore.parse_seed_code("BLOOM"))
		b.build(LaneResidence.P.generate(source, b.building_id, b.origin, b.floor_count, b.garden))
	g.player_pos = b.origin + Vector2(-9, 75)
	g._update_apartment(.016)
	assert(g.apt == b)
	# Each free camera uses a separate player position on the actual footpath.
	var frames := [
		["approach",Vector2(-182,114),.28,2.05,15.4,0,0,0],
		["turn",Vector2(-137,114),.06,3.75,14.4,0,0,0],
		["bikes",Vector2(-184,12),-.48,4.8,13.6,0,0,0],
		["survey",Vector2(-9,111),.24,1.50,14.7,0,0,-206],
		["east",Vector2(-9,111),-.37,1.42,9.4,0,0,-200],
		["street",Vector2(-9,109),.23,2.12,16.3,0,0,-83],
		["gate",Vector2(-9,102),-.12,3.45,14.7,0,0,0],
		["wet",Vector2(-9,102),-.12,3.45,17.8,0,0,0],
		["night",Vector2(-9,102),-.12,3.45,21.0,0,0,0],
		["stairs",Vector2(-11,-25),.12,2.95,13.0,5,0,0],
		["home",Vector2.ZERO,-.14,2.95,13.0,11,601,0],
		["lounge",Vector2.ZERO,-.30,3.72,14.3,11,601,0],
		["kitchen",Vector2.ZERO,.26,3.6,10.0,11,601,0],
		["kitchenB",Vector2.ZERO,-.37,3.25,14.0,11,601,0],
		["livingB",Vector2.ZERO,-2.71,3.45,14.5,11,601,0],
		["balcony",Vector2.ZERO,2.84,3.2,16.0,11,601,0],
		["bath",Vector2.ZERO,.13,4.8,11.0,11,601,0],
		["master",Vector2.ZERO,-.18,5.3,11.0,11,601,0],
		["desk",Vector2.ZERO,.1,5.4,10.0,11,601,0],
		["eastflat",Vector2.ZERO,.3,2.95,10.0,7,402,0],
		["section",Vector2.ZERO,.22,2.9,12.0,11,601,0],
		["reverse",Vector2.ZERO,-2.72,2.85,10.5,11,601,0],
		["exit",Vector2(-11,-25),.15,3.15,15.0,13,0,0],
		["roof",Vector2(54,7),.15,3.15,15.0,13,0,0],
		["roofwet",Vector2(54,7),.43,3.45,17.3,13,0,0],
		["rear",Vector2(145,-32),2.64,1.50,10.0,0,0,-120],
	]
	for view in frames:
		var label: String = view[0]
		if args.size() > 1 and label not in args:
			continue
		var file := "res://audit/%s_%s.png" % [args[0], label]
		assert(not FileAccess.file_exists(file))
		if b.garden and label == "survey":
			view[3] = 1.80
			view[7] = -146
		var p: Vector2 = b.origin + view[1]
		if view[6] > 0:
			var floor_no := mini(b.floor_count, int(view[6])/100)
			view[6] = floor_no*100 + (2 if b.loft else int(view[6])%100)
			view[5] = floor_no*2-1
			p = _inside_point(b, view[6], label)
		elif view[5] == 13:
			view[5] = b.top_stage
		g.player_pos = p
		g.player_road_layer = 0
		g.player_terrain_z = 0.0
		g._hour = view[4]
		g._cam_angle = view[2]
		g._cam_zoom = view[3]
		g._zoom_goal = view[3]
		g._player_angle = view[2] + .4
		g._lower_angle = g._player_angle
		g._rain_intensity = float(label in ["wet", "roofwet"])
		g._rain_wetness = g._rain_intensity
		g._rain_active = label in ["wet", "roofwet"]
		g._blur_enabled = view[7] == 0
		b.in_building = view[5] > 0
		b.on_roof = label in ["roof", "roofwet"]
		b.stair_stage = view[5]
		b.active_unit_id = view[6]
		b.current_floor = (b.stair_stage + 1) / 2
		if b.active_unit_id:
			b.units[b.active_unit_id].door_open = true
			for d in b.units[b.active_unit_id].room_doors:
				d.door_open = d.room == b._room_at_world(b.units[b.active_unit_id].is_east, p)
		b.update(p, 1.0)
		assert(not b.collides(p, 4.5), label + " intersects building")
		g._shelter = float(g._under_roof())
		g._simulate(0.0, 0.0)
		# Inspection-only cutaway to compare the five rooms in a single image.
		# All other views use the real one-room-at-a-time gameplay caps.
		if label in ["section", "reverse"]:
			g._blur_enabled = false
			for room in b.room_cap_alpha:
				b.room_cap_alpha[room] = 0.0
			for d in b.units[b.active_unit_id].room_doors:
				d.door_open = false
				d.door_angle = 0.0
		var up := Vector2.UP.rotated(g._cam_angle)
		g._cam_pos = p + up * g._current_actor_z()
		g._update_lighting()
		for i in 12:
			g._tick_camera(1.0 / 20.0)
			if label in ["section", "reverse"]:
				g._camera.position = b._world_rect(b.units[b.active_unit_id].is_east, b.units[b.active_unit_id].layout.frame).get_center() + up * (b.player_z + 11)
				g._renderer.lens.opening = 0.0
			if view[7] != 0:
				g._camera.position = b.origin - up * (111.0 + view[7])
				g._renderer.lens.update(.05, g.world, b, g.rv, g.crowd.cars, Vector3(p.x, p.y, 0.0),
					false, -up, g._camera.position, Vector2(root.size) * (.5 / g._cam_zoom),
					g._tilt_mat, g._renderer.layer_spacing)
			g._render_frame()
			await process_frame
		await RenderingServer.frame_post_draw
		if "no_capture" in args:
			print("PASS ", label, " ", b.get_location_label(), " ", b.active_room)
			continue
		var frame := root.get_texture().get_image()
		var result := frame.save_png(file)
		assert(result == OK)
		# A full draw must match even on the rain, glass and roof cutaways.
		# Keep time, pose, camera, lights and all other uniforms unchanged.
		var mat: ShaderMaterial = g._renderer._stack_mat
		var run: Vector4 = mat.get_shader_parameter("u_plate_run")
		if run.w > 0.0:
			mat.set_shader_parameter("u_plate_run", Vector4.ZERO)
			g._renderer._fixed_enabled = false
			g._renderer.queue_redraw()
			g._renderer._static_node.queue_redraw()
			await RenderingServer.frame_post_draw
			var whole := root.get_texture().get_image()
			if whole.get_data() != frame.get_data():
				whole.save_png("res://audit/%s_%s_reference.png" % [args[0], label])
				push_error("Covered floors changed " + label)
				quit(1)
				return
			mat.set_shader_parameter("u_plate_run", run)
			g._renderer._fixed_enabled = true
			g._renderer.queue_redraw()
			g._renderer._static_node.queue_redraw()
		print("PASS ", label, " z=", b.player_z, " ", b.get_location_label(), " ",b.active_room)
	unload_current_scene()
	for i in 12:
		await process_frame
	quit()


# Same main loop, HUD, actors and 60 Hz simulation as the district benchmark.
# Measure actual walking through the front door (including the first cutaway)
# separately from the warmed turnarounds. No screenshot readback during a run.
func _play(g, label: String) -> void:
	var path := "res://audit/%s.csv" % label
	assert(not FileAccess.file_exists(path))
	var log := FileAccess.open(path, FileAccess.WRITE)
	log.store_line("scenario,us,cpu_ms,gpu_ms,draw_calls,items,visible")
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var b: LaneResidence = g.world.apartments[1]
	g._hour = 13.0
	g._update_lighting()
	g.player_pos = b.origin + Vector2(-9, 114)
	for route in ["courtyard", "entrance", "landing", "flat", "terrace"]:
		g._cam_angle = 0.0
		g._zoom_goal = 2.95
		match route:
			"courtyard":
				g._zoom_goal = 1.55
			"entrance":
				Input.action_press("walk_up")
			"landing":
				assert(g.apt == b and b.stair_stage == 1)
				g.player_pos = b.origin + Vector2(-11, -26)
				b.stair_stage = 7
			"flat":
				b.units[601].door_open = true
				b.stair_stage = 11
				b.active_unit_id = 601
				g.player_pos = b.units[601].door_pos + Vector2(-12, 0)
			"terrace":
				b.stair_stage = b.top_stage
				b.active_unit_id = 0
				b.on_roof = true
				g.player_pos = b.origin + Vector2(54, 7)
		var warm := 0 if route == "entrance" else 60
		var last := Time.get_ticks_usec()
		var times: Array[int] = []
		for i in 180 + warm:
			if route == "entrance":
				if g.player_pos.y < b.origin.y - 26:
					Input.action_release("walk_up")
			elif i >= warm:
				g._cam_angle += TAU / 180.0
			await process_frame
			var now := Time.get_ticks_usec()
			if i >= warm:
				times.append(now - last)
				log.store_csv_line([route, str(now - last),
					str(RenderingServer.viewport_get_measured_render_time_cpu(vp)),
					str(RenderingServer.viewport_get_measured_render_time_gpu(vp)),
					str(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
					str(g._draw_items.size()), str(g._renderer._visible_cache.size())])
			last = now
		Input.action_release("walk_up")
		times.sort()
		print("PASS ", route, " us ", times[90], " ", times[171], " ", times[178], " max ", times.back(),
			" ", g.player_pos - b.origin, " ", b.get_location_label())
		log.flush()
	log.close()
