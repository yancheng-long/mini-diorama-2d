extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	seed(114)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var g = current_scene
	g._immunity = 99999
	var samples: Array[int] = []
	var start := Time.get_ticks_msec()
	for i in 10800:
		if i % 600 == 0:
			g.hud.backpack.open_bag()
		elif i % 600 == 150:
			g.hud.backpack.close_bag()
		if i % 1200 == 0:
			g._hour = 12.0 if i % 2400 == 0 else 23.0
			g._update_lighting()
		if i % 600 > 300:
			g._cam_angle += 0.012
		await process_frame
		if i % 600 == 599:
			samples.append(OS.get_static_memory_usage())
			print("sample ",i+1," bytes ",samples.back()," objects ",Performance.get_monitor(Performance.OBJECT_COUNT)," render ",Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
	print("PASS soak elapsed_ms ",Time.get_ticks_msec()-start," warm_change_bytes ",samples.back()-samples[3])
	# Drain deferred audio frees in real time even when --fixed-fps is used.
	unload_current_scene()
	for frame in 20:
		await process_frame
		OS.delay_msec(10)
	quit()
