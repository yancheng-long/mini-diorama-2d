extends SceneTree
# Reproducible, off-screen camera checks. Use --no-save and the quiet launcher.
const VIEWS:=[
	["yard",27,26,.17,2.72,16.3,"clear"],
	["camp",110,56,-.18,3.03,21.3,"rain"],
	["supplies",106,73,.18,2.8,15.85,"clear"],
	["high",-27,-153,-.13,.89,14.55,"clear"],
	["door",-79,-128,.17,2.65,15.4,"clear"],
	["west",-408,12,.19,2.28,16.5,"clear"],
	["road",82,187,-.12,2.13,17.15,"clear"],
	["snow",14,81,.26,1.83,10.3,"snow"],
	["bridge",612,474,.30,1.91,14.1,"clear"],
	["east",156,-179,.29,2.3,17.2,"clear"]
]

func _initialize() -> void: call_deferred("_run")


func _run() -> void:
	var args:=OS.get_cmdline_user_args()
	assert(args.has("--no-save"))
	change_scene_to_file("res://levels/courtyard.tscn")
	await scene_changed
	var g=current_scene
	g._clock_paused=true
	await process_frame
	print("ACTIVE ",g.hand.active.keys(), " sections ",g.world.apartments.size()," props ",g.world.static_props.size()," cabinets ",g.world.searchable_containers.size()," lamps ",g.world.lamps.size())
	g.hud.hide()
	g._dbg_time_label.get_parent().get_parent().hide()
	g._lightning_cd=9999.
	var views:=[["entry",g.player_pos.x,g.player_pos.y,g._cam_angle,g._cam_zoom,g._hour,"clear"]]+VIEWS
	var clean:Array=views[0].duplicate()
	clean[0]="clean"
	views.append(clean)
	var measures:FileAccess
	if args.has("--measure"):
		measures=FileAccess.open("res://audit/"+args[0]+"_hand.csv",FileAccess.WRITE)
		measures.store_line("scenario,frame,us,calls")
	for v in views:
		if args.size()>(3 if measures else 2) and v[0] not in args: continue
		if v[0]=="clean": g.hand.climate.toggle_clean()
		g.player_pos=Vector2(v[1],v[2])
		g.hand.tick(g,g.player_pos,true)
		g._cam_angle=v[3]
		g._cam_zoom=v[4]
		g._zoom_goal=v[4]
		g._cam_pos=g.player_pos
		g._camera.position=g.player_pos
		g._camera.rotation=g._cam_angle
		g._hour=v[5]
		g.hand.climate.set_weather(g,v[6],1.,true)
		g._update_lighting()
		for i in 9: await process_frame
		await RenderingServer.frame_post_draw
		var image:=root.get_texture().get_image()
		assert(image.save_png("res://audit/"+args[0]+"_hand_"+v[0]+".png")==OK)
		print(v[0]," ",g.player_pos," ",g._cam_zoom," ",g._draw_items.size()," ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		if measures and v[0] in ["entry","camp","snow","bridge","road","door"]:
			g.hud.show()
			g._dbg_time_label.get_parent().get_parent().show()
			for i in 24: await process_frame
			var previous:=Time.get_ticks_usec()
			for i in 180:
				await process_frame
				var stamp:=Time.get_ticks_usec()
				measures.store_line("%s,%d,%d,%d"%[v[0],i,stamp-previous,RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
				previous=stamp
			g.hud.hide()
			g._dbg_time_label.get_parent().get_parent().hide()
	if measures: measures.close()
	print("PASS manual camera route")
	quit()
