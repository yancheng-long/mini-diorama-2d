extends SceneTree

# --fixed-fps 60 --script tools/bench_lens.gd -- fresh_id [verify | scene ...]
# Deterministic framing for the street cutaway, materials and focus at different heights.
func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not args[0].is_valid_identifier() or DisplayServer.get_name() == "headless":
		quit(1)
		return
	var prefix := "res://audit/" + args[0]
	var verify := "verify" in args
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://audit"))
	seed(114)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var g = current_scene
	g._clock_paused = true
	g._blur_enabled = true
	g._immunity = 999999.0
	g._lightning_cd = 9999.0
	g._rain_timer = 9999.0
	for i in 4:
		await process_frame
	g.set_process(false)
	# The paused HUD would show stale real-time counters during a still.
	g.hud._fps_label.hide()
	g._dbg_time_label.get_parent().get_parent().hide()
	# Wait for the spawn HUD (stamina and hotbar) to finish fading before
	# comparing identical submissions. Gameplay and lighting remain frozen.
	for i in 90:
		await process_frame
	var apt: ApartmentBuildingSystem = g.apt
	var bridge:Rect2 = g.world.terrain.overpass_decks[0].rect
	var views := [
		["street", Vector2(162, 36), 0.0, 3.35],
		["corner", Vector2(211, 71), .28, 3.1],
		["clear", Vector2(162, 36), PI, 3.35],
		["canopy", Vector2(-74, -44), PI, 3.6],
		["pole", Vector2(-202,-44), PI, 3.6],
		["van", Vector2(2,-30), 0.0, 4.05],
		["block", Vector2(-320,-57), PI, 2.65],
		["facade", Vector2(445, -51), -.18, 3.75],
		["tiles", Vector2(392, 51), PI, 2.85],
		["clay", Vector2(398, 269), PI + .22, 3.05],
		["arcade", Vector2(473, -72), .21, 5.35],
		["glass", Vector2(353, -63), 0.0, 4.25],
		["wet", Vector2(354, -66), -.32, 4.25],
		["night", Vector2(162, 60), 0.0, 3.35],
		["under", Vector2(0, bridge.position.y-21), 0.0, 3.55],
		["ramp_edge", Vector2(160, bridge.position.y-22), .2, 3.55],
		["pier", Vector2(86, bridge.get_center().y-50), 0.0, 3.75],
		["bridge", Vector2(0, bridge.get_center().y-32), .39, 2.05],
		["ramp", Vector2(217, bridge.get_center().y+4), -.55, 2.15],
		["shop", WorldData.SHOP_INTERIOR_RECT.get_center(), .24, 3.0],
		["stairs", apt.APT_POS + Vector2(-9,-26), .18, 3.0],
		["flat", apt.APT_POS + Vector2(57,-31), -.2, 3.1],
		["roof", apt.APT_POS + Vector2(90,54), .12, 1.95],
	]
	# Keep the original quality route unchanged. Optional comparison frames
	# pan up from the player to include the full roof and the south doorway.
	if "lane" in args or "oldcourt" in args:
		g.hud.hide()
		views.append(["lane", Vector2(383, -245), .23, 1.55])
		views.append(["oldcourt", Vector2(-257, -61), .23, 1.55])
	for view in views:
		var scene: String = view[0]
		if args.size() > 1 and not verify and not scene in args:
			continue
		var filename := prefix + "_" + scene + ".png"
		if FileAccess.file_exists(filename):
			push_error("Use a fresh lens capture ID")
			quit(1)
			return
		var p: Vector2 = view[1]
		g.player_pos = p
		g.player_road_layer = int(scene in ["bridge", "ramp"])
		g.player_terrain_z = g.world.terrain.get_elevation(p, g.player_road_layer)
		g.world.terrain.tick_cutaways(1.0, p, g.player_road_layer)
		g._hour = 12.3
		g._cam_angle = view[2]
		g._cam_turn_remaining = 0.0
		g._cam_turn_velocity = 0.0
		g._zoom_goal = view[3]
		g._cam_zoom = view[3]
		g._player_angle = view[2] + .42
		g._lower_angle = g._player_angle
		g._rain_intensity = 1.0 if scene in ["wet", "night"] else 0.0
		g._rain_wetness = g._rain_intensity
		if scene == "night":
			g._hour = 1.0
		apt.in_building = scene in ["stairs","flat","roof"]
		apt.active_unit_id = 402 if scene == "flat" else 0
		apt.on_roof = scene == "roof"
		apt.stair_stage = 7 if apt.in_building else 0
		apt.current_floor = 4 if apt.in_building else 0
		apt.update(p, 1.0, g._renderer.layer_spacing)
		g._shop_roof_alpha = 0.0 if scene == "shop" else 1.0
		g._shelter = float(g._under_roof())
		g._cam_pos = p + Vector2.UP.rotated(g._cam_angle) * g._current_actor_z()
		g._update_lighting()
		for i in 12:
			g._tick_camera(1.0 / 20.0)
			if scene in ["lane", "oldcourt"]:
				g._camera.position = p + Vector2(9, -110) + Vector2.UP.rotated(g._cam_angle) * 75.0
				g._renderer.lens.update(.05, g.world, apt, g.rv, g.crowd.cars, Vector3(p.x, p.y, 0.0),
					false, Vector2.DOWN.rotated(g._cam_angle), g._camera.position, Vector2(root.size) * (.5 / g._cam_zoom),
					g._tilt_mat, g._renderer.layer_spacing)
			# Hold the four-frame lobby extras still even though the source
			# animation uses wall-clock time and not the paused game clock.
			for lobby in g.world.trapped_lobbies:
				lobby.phase = 1.5 - float(Time.get_ticks_msec()) * 0.0034
			g._render_frame()
			# Keep the player marker attached to the current zoom and floor.
			g._update_hud_and_holds(0.0)
			await process_frame
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		if frame.save_png(filename) != OK:
			quit(1)
			return
		if verify:
			await verify_frame(g, scene, frame)
		print("PASS ", scene, " z ", g._current_actor_z(), " pos ", g.player_pos, " angle ", g._cam_angle)
	if verify:
		verify_motion(g)
		print("PASS street lens, focus, cache and transitions")
	unload_current_scene()
	for i in 20:
		await process_frame
		OS.delay_msec(10)
	quit()


func capture() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


# RGB mean changes in world-space rings, excluding the HUD and the pointer.
func difference(a: Image, b: Image, center: Vector2, zoom: float, inner: float, outer: float) -> float:
	var total := 0.0
	var count := 0
	var stride := 2 if outer < 30.0 else 9
	var radius := ceili(zoom * outer)
	for y in range(maxi(0, int(center.y) - radius), mini(a.get_height() - 90, int(center.y) + radius), stride):
		for x in range(maxi(0, int(center.x) - radius), mini(a.get_width(), int(center.x) + radius), stride):
			var distance := Vector2(x,y).distance_to(center) / zoom
			if distance < inner or distance > outer:
				continue
			var d := a.get_pixel(x,y) - b.get_pixel(x,y)
			total += absf(d.r) + absf(d.g) + absf(d.b)
			count += 1
	assert(count > 0)
	return total / (3 * count)


func verify_frame(g, scene: String, frame: Image) -> void:
	var r: StackRenderer2D = g._renderer
	var lens := r.lens
	var tilt: ShaderMaterial = g._tilt_mat
	var z: float = g._current_actor_z()
	var center: Vector2 = r.get_canvas_transform() * (g.player_pos + r._view_up * (z + 9.0))
	var canvas_scale := Vector2(frame.get_size()) / root.get_visible_rect().size
	center *= canvas_scale
	var zoom: float = g._cam_zoom * canvas_scale.x
	assert(lens._count > 0 and lens._count <= lens.MAX_BLOCKS)
	assert(is_equal_approx(r.player_pos_3d.z, z))
	print("STATE ", scene, " open ", lens.opening, " indoors ", lens.indoors, " boxes ", lens._count, " cache ", r._reuse_upper)
	if scene in ["street", "corner", "block", "pier", "under", "ramp_edge", "van", "pole"]:
		assert(lens.opening > .9, scene + " failed to open")
		r._stack_mat.set_shader_parameter("u_opening", 0.0)
		var closed := await capture()
		r._stack_mat.set_shader_parameter("u_opening", lens.opening)
		var core := difference(frame, closed, center, zoom, 0, 13)
		var outside := difference(frame, closed, center, zoom, 74, 135)
		print("APERTURE ", scene, " core ", core, " outside ", outside)
		assert(core > .003 and outside < .002, scene + " missing or leaking aperture")
	elif scene in ["clear", "clay", "bridge", "ramp", "flat", "stairs", "roof", "shop"]:
		assert(lens.opening < .01, scene + " false opening")
	if scene == "ramp":
		assert(g._edge.visible)
	elif scene == "street":
		assert(not g._edge.visible)
	if scene in ["flat", "stairs", "shop"]:
		assert(lens.indoors > .96)
	elif scene in ["clear", "roof", "street"]:
		assert(lens.indoors < .04)
	if scene in ["block", "flat", "shop", "roof", "bridge"]:
		tilt.set_shader_parameter("blur_enabled", false)
		var sharp := await capture()
		tilt.set_shader_parameter("blur_enabled", true)
		var actor := difference(frame, sharp, center, zoom, 0, 20)
		var distant := difference(frame, sharp, center, zoom, 65, 245)
		print("FOCUS ", scene, " actor ", actor, " far ", distant)
		assert(actor < .0001 and distant > .001, scene + " focus protection")
		if scene in ["block", "roof", "flat"]:
			tilt.set_shader_parameter("block_count", 0)
			var no_heights := await capture()
			tilt.set_shader_parameter("block_count", lens._count)
			var effect := difference(frame, no_heights, center, zoom, 34, 229)
			print("HEIGHT ", scene, " ", effect)
			assert(effect > .0001, scene + " height ignored")
		if scene in ["flat", "shop"]:
			tilt.set_shader_parameter("lens_indoor", 0.0)
			var outdoors := await capture()
			tilt.set_shader_parameter("lens_indoor", lens.indoors)
			assert(difference(frame, outdoors, center, zoom, 40, 200) > .0001, "Indoor profile ignored")
	# Redraw exactly the same submitted scene, including pose, gust and lamp
	# uniforms, as a single uninterrupted list of Z buckets.
	if scene in ["street", "corner", "block", "van", "glass", "clay", "night", "under", "ramp_edge", "ramp"]:
		assert(r._reuse_upper and r._static_node.visible, scene + " skipped upper-slice replay")
	if r._reuse_upper and r._static_node.visible:
		r._reuse_upper = false
		r._static_node.hide()
		r.queue_redraw()
		var unified := await capture()
		assert(frame.get_data() == unified.get_data(), scene + " cached slices changed the image")
	# Compare a real submission with its tagged material replaced by a
	# plain prop. Only change the scene's selected surface, not lighting,
	# weather, geometry or focus. The upper cache is already out of the way.
	if scene in ["glass", "wet", "arcade", "clay"]:
		var tag := lens.SHOPFRONT
		if scene == "arcade":
			tag = lens.WALL
		elif scene == "clay":
			tag = lens.TILE
		var original := lens.surface
		lens.surface = original.duplicate()
		for tex in original:
			if original[tex] == tag or (tag == lens.WALL and original[tex] == lens.FACADE):
				lens.surface[tex] = lens.PROP
		r.queue_redraw()
		var plain := await capture()
		lens.surface = original
		var material := difference(frame, plain, center, zoom, 27, 194)
		print("MATERIAL ", scene, " delta ", material)
		assert(material > .0001, scene + " lost material detail")
		assert(difference(frame, plain, center, zoom, 0, 10) < .0001, scene + " repainted the player")


func verify_motion(g) -> void:
	var r: StackRenderer2D = g._renderer
	var lens := r.lens
	assert(lens.coverage(Vector2(0,24), Vector2(8,9), Vector2.DOWN, 40) == 1)
	assert(lens.coverage(Vector2(0,24), Vector2(8,9), Vector2.UP, 40) == 0)
	assert(lens.coverage(Vector2(0,24), Vector2(8,9), Vector2.DOWN, 0) == 0)
	assert(lens.coverage(Vector2(3,27), Vector2(4,4), Vector2(1,1).normalized(), 45) == 0)
	g.apt.on_roof = false
	g.apt.in_building = false
	g.player_terrain_z = 0.0
	g.player_pos = Vector2(162,36)
	var prior := -1.0
	for fps in [30, 60, 120]:
		g._cam_angle = 0.0
		lens.opening = 0.0
		for i in int(fps / 10):
			var previous := lens.opening
			g._tick_camera(1.0 / fps)
			assert(lens.opening > previous and lens.opening < 1.0)
		assert(prior < 0.0 or absf(prior - lens.opening) < .00001)
		prior = lens.opening
		g._cam_angle = PI
		for i in int(fps / 2):
			var previous := lens.opening
			g._tick_camera(1.0 / fps)
			assert(lens.opening <= previous)
		assert(lens.opening < .01)
	g._cam_angle = 0.0
	g.rv.driving = true
	g._tick_camera(1.0)
	assert(lens.opening < .01)
	g.rv.driving = false
	# Turn through both axes and the angle wrap. At a fixed 60 Hz the
	# opening may travel at most 1-exp(-27/60) in a single step.
	for i in 181:
		g._cam_angle = wrapf(TAU * i / 180.0, -PI, PI)
		var previous := lens.opening
		g._tick_camera(1.0 / 60.0)
		assert(is_finite(lens.opening) and absf(lens.opening - previous) < .363)
		if i == 90:
			assert(lens.opening < .05)
	assert(lens.opening > .94)
	g.player_pos = WorldData.SHOP_INTERIOR_RECT.get_center()
	for i in 30:
		var previous := lens.indoors
		g._tick_camera(1.0 / 60.0)
		assert(lens.indoors > previous and lens.indoors - previous < .104)
	assert(lens.indoors > .96 and lens.opening < .01)
