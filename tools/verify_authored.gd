extends SceneTree

# Blank map must not inherit any fixed shop, apartment, NPC, invisible door or
# street light. Crossing a region seam twice must not duplicate or leak props.
func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	change_scene_to_file("res://levels/blank.tscn")
	await scene_changed
	var game = current_scene
	await process_frame
	var w:WorldData = game.world
	assert(w.authored and game.hand != null)
	assert(w.apartments.is_empty() and w.enterable_shops.is_empty())
	assert(w.static_props.is_empty() and w.lamps.is_empty())
	assert(w.shop_door.is_empty() and w.chunks.all_props.is_empty())
	assert(not w.collides(WorldData.DOOR_POS,3))
	assert(not w.collides(BarberShop.DOOR_CENTER,3))
	assert(not game._under_roof())
	assert(game.crowd.cars.is_empty() and game.crowd.residents.is_empty())
	for i in 4:
		for x in [0,740,768,850,2010,1020,0]:
			game.player_pos = Vector2(x,-90)
			game.hand.tick(game,game.player_pos,true)
			assert(not w.collides(game.player_pos,4))
			assert(w.ready_districts.size() == game.hand.active.size())
			assert(not game.hand.active.has("extension") if x==0 else true)
			assert(not game.hand.active.has("plot") if x==2010 else true)
			assert(game.city_stream.active.is_empty())
			await process_frame
	assert(w.collides(Vector2(-920,330),3))
	game.player_pos = WorldData.SHOP_INTERIOR_RECT.get_center()
	assert(not game._under_roof())
	assert(game._has_line_of_sight(WorldData.DOOR_POS-Vector2(0,8),WorldData.DOOR_POS+Vector2(0,8)))
	print("PASS authored blank, no phantom shops, 28 seam visits")
	quit()
