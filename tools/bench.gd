extends SceneTree

# Run with --fixed-fps 60 --script tools/bench.gd -- label 180
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var label := args[0] if args.size() else "run"
	var frames := int(args[1]) if args.size() > 1 else 180
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://audit"))
	var file := FileAccess.open("res://audit/" + label + ".csv", FileAccess.WRITE)
	file.store_line("scenario,us,draw_calls,objects,static_bytes,video_bytes,items,visible")
	seed(114)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var g = current_scene
	g._clock_paused = true
	g._immunity = 99999.0
	print("viewport ",root.size," props ",g.world.static_props.size()," containers ",g.world.searchable_containers.size())
	for mode in ["idle","walk","turn","wide","night","inside","bag","search","trade","drive","crowd","sustain"]:
		match mode:
			"walk": Input.action_press("walk_right")
			"turn": Input.action_release("walk_right")
			"wide":
				g._cam_angle = 0.0
				g._zoom_goal = 1.55
			"night":
				g._hour = 0.5
				g._update_lighting()
				g.has_flashlight = true
				g.flashlight_has_battery = true
				g.flashlight_battery = 100.0
				g.flashlight_on = true
				g.hud.hotbar._commit_to_slot(0,"flashlight","test",ItemCatalog.spec("flashlight").world_tex,ItemCatalog.spec("flashlight").world_slices)
				g.hud.hotbar.select_slot(0)
				print("flashlight ",g._flashlight_active())
			"inside":
				g._zoom_goal = 2.95
				g._hour = 12.0
				g._update_lighting()
				g.player_pos = WorldData.SHOP_INTERIOR_RECT.get_center()
			"bag": g.hud.backpack.open_bag()
			"search": g.hud.backpack.open_with_container(g.world.searchable_containers[0])
			"trade":
				g.hud.backpack.close_bag()
				g._open_merchant_trade_now(g.npc_manager.get_target("shop_seller"))
			"drive":
				g.hud.backpack.close_bag()
				g.rv.driving = true
				Input.action_press("walk_up")
			"crowd":
				Input.action_release("walk_up")
				g.rv.driving = false
				g.player_pos = Vector2(90,90)
				for j in 80:
					g.crowd.spawn_resident(true,false,g.player_pos)
			"sustain": g._zoom_goal = 1.55
		var times: Array[int] = []
		var count := frames * (4 if mode == "sustain" else 1)
		var last := Time.get_ticks_usec()
		for i in count + 60:
			if mode == "turn": g._cam_angle += 0.025
			await process_frame
			var now := Time.get_ticks_usec()
			if i >= 60:
				times.append(now-last)
				file.store_csv_line([mode,str(now-last),str(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),str(Performance.get_monitor(Performance.OBJECT_COUNT)),str(OS.get_static_memory_usage()),str(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)),str(g._draw_items.size()),str(g._renderer._visible_cache.size())])
			last = now
		times.sort()
		print(mode," us ",times[count/2]," ",times[int(count*0.95)]," ",times[int(count*0.99)]," pos ",g.player_pos," n ",g.crowd.residents.size())
		file.flush()
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://audit/"+label+"_"+mode+".png")
	file.close()
	# Drain deferred audio frees in real time even when --fixed-fps is used.
	unload_current_scene()
	for frame in 20:
		await process_frame
		OS.delay_msec(10)
	quit()
