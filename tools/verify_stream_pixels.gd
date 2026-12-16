extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var g=load("res://main.tscn").instantiate()
	g.chunk_store.set_world_seed(230)
	root.add_child(g)
	current_scene=g
	g.set_process(false)
	g.hud.hide()
	g._dbg_time_label.get_parent().get_parent().hide()
	g._rain_active=false
	g._rain_wetness=0.
	g._rain_intensity=0.
	g._blur_enabled=false
	var base := int(g.world.enterable_shops.size())
	g.city_stream.tick(g,Vector2(1560,220),true)
	assert(g.world.enterable_shops.size()>base)
	var sh = g.world.enterable_shops.back()
	g.player_pos=sh.door_center+Vector2(0,30)
	var z=1.7
	for view in range(6):
		g._hour=14. if view%2==0 else 0.
		g._cam_angle=.08+view*.91
		g._cam_zoom=z
		g._zoom_goal=z
		g._update_apartment(.016)
		g._update_lighting()
		for shop in g.world.enterable_shops:
			shop.tick(1.,g.player_pos)
		for i in 12:
			g._tick_camera(.05)
			g._camera.zoom=Vector2.ONE*z
			g._camera.position=g.player_pos
			g._render_frame()
			await process_frame
		await RenderingServer.frame_post_draw
		var fast = root.get_texture().get_image()
		g._renderer._fixed_enabled=false
		g._renderer.queue_redraw()
		g._renderer._static_node.queue_redraw()
		await RenderingServer.frame_post_draw
		var baseline = root.get_texture().get_image()
		assert(fast.get_data()==baseline.get_data(),"different at "+str(view))
		g._renderer._fixed_enabled=true
	# The player is behind a blade sign, 18 units clear of its post. The
	# image may cover the player, the walkable road must remain open.
	var checked := false
	for cell in g.city_stream.active.values():
		for item in cell.part.static_props:
			if item.get("art_id","") not in ["sign_pier","sign_quay"] or absf(item.rot)>.01:
				continue
			g.player_pos=item.anchor+Vector2(18,-28)
			if g.world.collides(g.player_pos,5.): continue
			g._cam_angle=0.
			g._update_apartment(.016)
			for i in 12:
				g._tick_camera(.05)
				g._camera.position=g.player_pos
				g._render_frame()
				await process_frame
			assert(g._renderer.lens.opening>.9,"sign above player did not open")
			checked=true
			break
		if checked: break
	assert(checked,"missing roadside sign")
	print("PASS streamed facade pixels and sign aperture")
	quit()
