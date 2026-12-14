extends SceneTree

# --fixed-fps 60 --script tools/bench_sky.gd -- unused_label
func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var label := args[0] if not args.is_empty() else "sky"
	var path := "res://audit/" + label + ".csv"
	if not label.is_valid_identifier() or FileAccess.file_exists(path):
		push_error("Supply an unused identifier")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://audit"))
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_line("scenario,us,cpu_ms,gpu_ms,draws")
	seed(114)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var g = current_scene
	g._clock_paused = true
	g._immunity = 9999.0
	g._rain_timer = 9999.0
	g._lightning_cd = 9999.0
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	for mode in ["sun", "rotation", "wide", "dusk", "night", "rain", "interior"]:
		g._hour = 12.2
		g._zoom_goal = 2.95
		g._cam_angle = 0.0
		match mode:
			"wide": g._zoom_goal = 1.55
			"dusk": g._hour = 17.8
			"night": g._hour = 0.0
			"rain":
				g._hour = 0.0
				g._rain_active = true
				g._rain_intensity = 1.0
				g._rain_wetness = 1.0
			"interior": g.player_pos = WorldData.SHOP_INTERIOR_RECT.get_center()
		g._update_lighting()
		var last := Time.get_ticks_usec()
		for i in 300:
			if mode == "rotation":
				g._cam_angle += 0.022
			await process_frame
			var now := Time.get_ticks_usec()
			if i >= 60:
				file.store_csv_line([mode, str(now-last),
					str(RenderingServer.viewport_get_measured_render_time_cpu(vp)),
					str(RenderingServer.viewport_get_measured_render_time_gpu(vp)),
					str(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
			last = now
		file.flush()
		print("PASS ", mode)
	file.close()
	RenderingServer.viewport_set_measure_render_time(vp, false)
	unload_current_scene()
	for i in 20:
		await process_frame
		OS.delay_msec(10)
	quit()
