extends SceneTree

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	seed(114)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var g = current_scene
	test_world(g.world)
	test_chunks()
	test_store()
	await test_bag(g.hud.backpack)
	test_full_storage(g)
	test_trade(g)
	print("PASS storage rollback, trade cancellation, spatial, shade, persistence, inventory and drag")
	# Drain deferred audio frees in real time even when --fixed-fps is used.
	unload_current_scene()
	for frame in 20:
		await process_frame
		OS.delay_msec(10)
	quit()


func test_world(world: WorldData) -> void:
	var grid := world.chunks
	var rng := RandomNumberGenerator.new()
	rng.seed = 147
	for i in 5000:
		var p := Vector2(rng.randf_range(-720,720),rng.randf_range(-500,500))
		var q := p + Vector2.RIGHT.rotated(rng.randf_range(-PI,PI)) * 145.0
		var rad := rng.randf_range(0.01,14.0)
		var hit := false
		var blocked := false
		for j in world.colliders.size():
			var r := world.colliders[j]
			hit = hit or r.grow(rad).has_point(p)
			if j < 5 or j > 9:
				blocked = blocked or WorldChunkManager._segment_hits_rect(p,q,r)
		assert(hit == grid.hits_wall(p,rad))
		assert(blocked == grid.blocks_sight(p,q))
		for layer in 2:
			if world.terrain.collides_layer(p,rad,layer):
				assert(grid.collides(p,rad,layer))
		var dir := Vector3(q.x-p.x,q.y-p.y,rng.randf_range(10.0,170.0)).normalized()
		var proj := WorldData.shadow_proj_vec(dir)
		var shaded := false
		for sc in world.shadow_casters:
			var shift := proj * (float(sc.height)*0.85)
			for k in [0.22,0.48,0.74,1.0]:
				if sc.rect.has_point(p-shift*k):
					shaded = true
					break
			if shaded: break
		assert(shaded == grid.in_static_shadow(p,proj))
	for coord in [-512.001,-512.0,-64.0,-0.001,0.0,512.0]:
		var p := Vector2(coord,coord)
		assert(grid.world_to_chunk(p) == WorldChunkStore.chunk_coord_for(p))
		assert(grid.get_active_chunks(p,0).size() == 1)
		assert(grid.get_active_chunks(p,2).size() == 25)
	print("5000 reference queries passed")


func test_chunks() -> void:
	var grid := WorldChunkManager.new()
	var containers: Array[Dictionary] = []
	for i in 10000:
		var p := Vector2(i%100-50,i/100-50)*256.0
		var prop := {"pos":p,"id":i}
		containers.append(prop)
		grid.register_container(i,p)
		grid.register_prop(prop)
		grid.register_wall(Rect2(p,Vector2(8,8)))
	var start := Time.get_ticks_usec()
	for i in 1000:
		var origin := Vector2(i%6,0)
		var nearby := grid.containers_near(containers,origin,145)
		assert(nearby.size() == 1 and nearby[0].id == 5050)
		assert(grid.hits_wall(origin,1.0))
		assert(grid.props_in_view(origin,580).size() == 64)
	print("10000 objects / 1000 local query groups us ",Time.get_ticks_usec()-start)
	grid.register_prop({"pos":Vector2.ZERO})
	assert(grid.props_in_view(Vector2.ZERO,580).size() == 65)
	grid.clear()
	assert(grid.props_in_view(Vector2.ZERO,580).is_empty())
	assert(not grid.hits_wall(Vector2.ZERO,1.0))


func test_store() -> void:
	var store := WorldChunkStore.new(9007199254740993)
	assert(store.update_active_chunks(Vector2.ZERO).entered.size() == 9)
	assert(store.update_active_chunks(Vector2.ZERO).entered.is_empty())
	assert(store.update_active_chunks(Vector2.ZERO,2).entered.size() == 16)
	var coord := Vector2i(-1,1)
	var key := WorldChunkStore.building_key(coord,"house")
	store.record_delta(key,"door_broken",true)
	store.update_active_chunks(Vector2(20000,10000))
	assert(store.resolve_building_state(coord,"house",[]).door_broken)
	var path := "user://verify-delta-%d.json" % Time.get_ticks_usec()
	assert(store.save_to_file(path))
	store.record_delta(key,"looted_containers",{"a":true})
	assert(store.save_to_file(path))
	var loaded := WorldChunkStore.new()
	assert(loaded.load_from_file(path))
	assert(loaded.world_seed == store.world_seed)
	assert(loaded.resolve_building_state(coord,"house",[]).looted_containers.a)
	var f := FileAccess.open(path,FileAccess.WRITE)
	f.store_string("{}")
	f.close()
	assert(not loaded.load_from_file(path) and loaded.world_seed == store.world_seed)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_bag(bag: BackpackUI) -> void:
	bag.open_bag()
	for i in 90: await process_frame
	assert(not bag.pouch_items.is_empty())
	var count := bag.pouch_items.size()
	var weight := bag.total_weight_g()
	var volume := bag.used_capacity()
	for i in 24:
		bag._mouse_pos = bag._pouch_rect.get_center()+Vector2(bag.pouch_items.back().pos)
		bag._try_grab()
		assert(bag.is_dragging())
		assert(bag.used_capacity()+bag.held_pouch_vol() == volume)
		assert(bag.total_weight_g() == weight)
		bag._mouse_pos += Vector2(5,3)
		await process_frame
		if i%2 == 0: bag._cancel_drag()
		else: bag._try_release()
		assert(bag.pouch_items.size() == count and bag.total_weight_g() == weight)
	var contents := bag.extract_bag_contents_for_drop()
	assert(bag.pouch_items.is_empty())
	bag.restore_bag_contents(contents)
	assert(bag.used_capacity() == volume and bag.total_weight_g() == weight)
	bag.close_bag()
	for i in 100: await process_frame
	assert(not bag.visible)


func test_full_storage(game) -> void:
	var bar: StackedHotbar = game.hud.hotbar
	var bag: BackpackUI = game.hud.backpack
	var snapshot := bar.slots.duplicate(true)
	for sl in bar.slots:
		sl.id = "scrap"
		sl.count = 1
	var before := bag.pouch_items.duplicate(true)
	while bag.can_add_item("water"):
		assert(bag.add_pouch_item("water","bottle",ItemCatalog.hd_tex("water",null),15))
	game.rv.rain_water = 50.0
	var bottles: int = game.bag
	game._on_water_tank_fill_bottle()
	assert(game.rv.rain_water == 50.0 and game.bag == bottles)
	bar.slots.assign(snapshot)
	bag.pouch_items.assign(before)
	game._on_water_tank_fill_bottle()
	assert(game.rv.rain_water == 25.0 and game.bag == bottles+1)


func test_trade(game) -> void:
	var bag: BackpackUI = game.hud.backpack
	game._open_merchant_trade_now(game.npc_manager.get_target("shop_seller"))
	var before := bag.pouch_items.duplicate(true)
	var trade: MerchantTradeUI = game.hud.merchant_trade
	assert(trade.is_open)
	var stock: Array = trade.trade_container.zones[0].items
	var old_stock := stock.duplicate(true)
	assert(not stock.is_empty())
	bag._mouse_pos = bag._pouch_rect.get_center()+Vector2(bag.pouch_items.back().pos)
	bag._try_grab()
	assert(bag.is_dragging())
	bag.pouch_items.append(stock.pop_back())
	game._on_merchant_trade_cancelled()
	assert(not trade.is_open and bag.pouch_items == before)
	assert(stock == old_stock)
