extends SceneTree

# Isolate viewport render timers from the main frame timing run.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	seed(114)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp,true)
	for mode in ["idle","wide","crowd"]:
		if mode == "wide": current_scene._zoom_goal = 1.55
		if mode == "crowd":
			for j in 80: current_scene.crowd.spawn_resident(true,false,current_scene.player_pos)
		var cpu: Array[float] = []
		var gpu: Array[float] = []
		for i in 180:
			await process_frame
			if i >= 60:
				cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vp))
				gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
		cpu.sort()
		gpu.sort()
		print(mode," viewport median ms CPU ",cpu[60]," GPU ",gpu[60])
	RenderingServer.viewport_set_measure_render_time(vp,false)
	unload_current_scene()
	for i in 20:
		await process_frame
		OS.delay_msec(10)
	quit()
