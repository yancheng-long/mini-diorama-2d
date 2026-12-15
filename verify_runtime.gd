extends SceneTree

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	seed(114)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var g = current_scene
	test_locomotion()
	test_rummage_pose(g.hud.backpack.get_player_tex())
	test_world(g.world)
	test_chunks()
	test_store()
	await test_bag(g.hud.backpack)
	test_full_storage(g)
	test_trade(g)
	test_order_merchants(g)
	print("PASS storage rollback, trade cancellation, spatial, shade, persistence, inventory and drag")
	# Drain deferred audio frees in real time even when --fixed-fps is used.
	unload_current_scene()
	for frame in 20:
		await process_frame
		OS.delay_msec(10)
	quit()


func test_rummage_pose(outfit: Texture2D) -> void:
	var pose := preload("res://scripts/rummage_pose.gd").new()
	pose.start(outfit, true)
	var shared := pose.texture
	var brace := pose.support
	var idle := pose.hand
	for target in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		pose.update(outfit, true, target, "water", 0.0, 0.0, 0.0, 0.5)
		assert(pose.texture == shared and pose.support == brace)
		assert(pose.item_id.is_empty())
		if target.x != 0.0:
			assert((idle.y - pose.hand.y) * target.x > 0.0)
		else:
			assert((idle.z - pose.hand.z) * target.y > 0.0)
	pose.update(outfit, true, Vector2.ZERO, "water", 1.0, 0.0, 0.0, 0.5)
	assert(pose.item_id == "water" and pose.hand.z > idle.z)
	pose.start(outfit, false)
	assert(pose.item_id.is_empty() and pose.support != brace)
	pose.start(outfit, true)
	assert(pose.hand == idle and pose.support == brace)
	print("PASS shared rummage pose, hand tracking and reset")


func test_order_merchants(g) -> void:
	var needs := {"water": 2, "sponge": 1}
	var loose := [{"id": "water", "count": 1}, {"id": "water", "count": 3}, {"id": "scrap"}]
	assert(BackpackUI.OrderSheet.select_goods(needs, loose).is_empty())
	loose.append({"id": "sponge"})
	var parts_to_drag := BackpackUI.OrderSheet.select_goods(needs, loose)
	assert(parts_to_drag.size() == 3)
	assert(parts_to_drag[0].amount == 1 and parts_to_drag[1].amount == 1)
	assert(parts_to_drag[2].item.id == "sponge")
	assert(loose[1].count == 3 and loose.size() == 4)
	assert(needs.water == 2 and needs.sponge == 1)
	var supply := g.npc_manager.get_target("order_vendor_supply") as MerchantNpc
	var repair := g.npc_manager.get_target("order_vendor_repair") as MerchantNpc
	assert(supply != null and repair != null and supply != repair)
	# Cancelling before acceptance must reopen the same offer, without a payout.
	g._open_merchant_trade_now(supply)
	assert(g.hud.merchant_trade.is_open and g.hud.merchant_trade.is_sell_mode())
	assert(g.hud.merchant_trade.get_staged_items().size() == 1)
	assert(g.hud.merchant_trade.get_staged_items()[0].id == supply.order.ticket)
	g._on_merchant_trade_cancelled()
	assert(not g.hud.merchant_trade.is_open and supply.order.pickup_id() == supply.order.ticket)
	assert(not supply.has_traded)
	for vendor in [supply, repair]:
		var m := vendor as MerchantNpc
		assert(m.mode == MerchantNpc.TradeMode.SELL and m.stock_items.size() == 1)
		var ticket := m.order.ticket
		var issue := [{"id": ticket, "count": 1}]
		assert(not m.order.confirm(m.id, [], []))
		assert(m.order.evaluate(m.id, [], issue).rule_met)
		assert(m.order.pickup_id() == ticket)
		assert(m.order.confirm(m.id, [], issue))
		m.sync_order_stock()
		assert(m.mode == MerchantNpc.TradeMode.BUY and m.stock_items.is_empty())
		assert(not m.order.confirm(m.id, [], issue))
	var test_vendor := MerchantNpc.make_order_vendor("order_supply", Vector2.ZERO, 1)
	assert(test_vendor.order.confirm(test_vendor.id, [], [{"id": test_vendor.order.ticket}]))
	test_vendor.sync_order_stock()
	test_order_drag(g, test_vendor)
	var basket := [{"id": "water", "count": 2}, {"id": "sponge"}]
	assert(not supply.order.confirm(supply.id, basket, []))
	basket.append({"id": repair.order.ticket})
	assert(not supply.order.confirm(supply.id, basket, []))
	basket[2].id = supply.order.ticket
	assert(not supply.order.confirm(repair.id, basket, []))
	for qty in [0, 1, 3]:
		basket[0].count = qty
		assert(not supply.order.confirm(supply.id, basket, []))
	basket[0].count = 2
	assert(not supply.order.confirm(supply.id, basket + [{"id": "scrap"}], []))
	assert(not supply.order.confirm(supply.id, basket + [basket[2]], []))
	assert(supply.order.evaluate(supply.id, basket, []).payout == 18)
	assert(supply.order.confirm(supply.id, basket, []))
	assert(not supply.order.confirm(supply.id, basket, []))
	assert(supply.order.evaluate(supply.id, basket, []).payout == 0)
	var parts := [{"id": repair.order.ticket}, {"id": "scrap"}, {"id": "water"}, {"id": "scrap"}]
	assert(repair.order.confirm(repair.id, parts, []))
	repair.sync_order_stock()
	assert(repair.stock_items.size() == 1 and repair.stock_items[0] == "pcb")
	assert(not repair.order.confirm(repair.id, [], []))
	assert(not repair.order.confirm(repair.id, [], [{"id": "water"}]))
	assert(repair.order.confirm(repair.id, [], [{"id": "pcb"}]))
	assert(not repair.order.confirm(repair.id, [], [{"id": "pcb"}]))
	repair.sync_order_stock()
	assert(repair.has_traded and repair.stock_items.is_empty())
	print("PASS order issuer, exact basket, deferred reward and single payment")


func test_order_drag(g, supply: MerchantNpc) -> void:
	var bp: BackpackUI = g.hud.backpack
	var ui: MerchantTradeUI = g.hud.merchant_trade
	g._open_merchant_trade_now(supply)
	assert(ui.is_open and not ui.is_sell_mode())
	var original := bp.pouch_items.duplicate(true)
	var slip := {"id": supply.order.ticket, "uid": 81000, "pos": Vector2.ZERO}
	var water := {"id": "water", "radius": 20, "vel": Vector2.ZERO, "vrot": 0.0, "vsx": 0.0, "vsy": 0.0, "uid": 81001, "pos": Vector2.ZERO, "count": 3}
	var sponge := {"id": "sponge", "uid": 81002, "pos": Vector2.ZERO}
	bp.pouch_items.clear()
	bp.pouch_items.append(water)
	bp.pouch_items.append(sponge)
	bp._dragging = {"source": "pouch", "item": slip}
	bp._update_order_follow(0.016)
	assert(bp.pouch_items.size() == 1 and water.count == 1)
	assert(bp._order_follow.size() == 2 and is_same(bp._order_follow[1].held, sponge))
	assert(bp._dragging.is_empty() and is_same(bp._order_hand.drag.item, slip))
	assert(bp._order_hand.pieces.size() == 4)
	var mouse := Vector2(660, 310)
	var screen := Vector2(1280, 720)
	bp._order_hand.tick(1.0 / 60.0, mouse, screen)
	assert(Vector2(bp._order_hand.pieces[0].vel).length() > 0.0)
	for frame in 90:
		bp._order_hand.tick(1.0 / 60.0, mouse, screen)
	for piece in bp._order_hand.pieces:
		assert(Vector2(piece.pos).distance_to(mouse + Vector2(piece.offset)) < 0.5)
		assert(absf(float(piece.lift) - 1.08) < 0.01)
	bp._clear_order_follow()
	assert(bp.pouch_items.size() == 2 and water.count == 3 and bp.pouch_items[1].uid == 81002)
	# Drop within one tick, without waiting for the follow animation to finish.
	assert(ui._release_delivery(ui._anchor_rect().get_center()))
	assert(bp._dragging.is_empty() and bp._order_follow.is_empty())
	assert(bp.pouch_items.size() == 1 and water.count == 1)
	assert(ui.get_staged_items().is_empty() and supply.order.is_complete())
	assert(ui.is_celebrating() and ui._fly_items.size() == 3)
	assert(bp._order_hand.drag.is_empty() and bp._order_hand.pieces.is_empty())
	assert(not ui._release_delivery(ui._anchor_rect().get_center()))
	var wallet: int = g.hud.gold_hud.gold
	assert(ui.settled and ui.collecting and supply.rewards.size() == 4)
	for frame in 15:
		ui._process(0.05)
	assert(ui.is_celebrating() and ui.get_staged_items().is_empty())
	for frame in 20:
		ui._process(0.05)
	assert(ui.is_open and not ui.is_celebrating() and g.hud.gold_hud.gold == wallet)
	assert(is_same(ui.get_staged_items(), supply.rewards))
	hover_reward(bp, supply)
	bp.close_bag()
	assert(not supply.has_traded and supply.rewards.size() == 3)
	g._open_merchant_trade_now(supply)
	assert(ui.collecting and ui.get_staged_items().size() == 3)
	for n in 3:
		hover_reward(bp, supply)
	bp._tick_item_focus(0.016)
	for frame in 60:
		g.hud.gold_hud._process(0.05)
	assert(g.hud.gold_hud.gold == wallet + 18)
	bp.close_bag()
	assert(supply.has_traded)
	g._open_merchant_trade_now(supply)
	assert(not ui.is_open)
	test_item_reward(g)
	test_buyer_reward(g)
	bp.pouch_items.clear()
	bp.pouch_items.assign(original)


func test_buyer_reward(g) -> void:
	var m := MerchantNpc.new()
	var ui: MerchantTradeUI = g.hud.merchant_trade
	var bp: BackpackUI = g.hud.backpack
	var wallet: int = g.hud.gold_hud.gold
	g._open_merchant_trade_now(m)
	ui.get_staged_items().append({"id": "scrap", "pos": Vector2.ZERO})
	ui._process(0.016)
	var payout := int(ui._evaluate_active_offer().payout)
	assert(payout > 0)
	ui._update_buttons(ui._anchor_rect())
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = ui._deal_rect.get_center()
	ui._input(click)
	assert(ui.settled and ui.get_staged_items().is_empty() and not m.rewards.is_empty())
	for frame in 60:
		ui._process(0.05)
	assert(ui.is_open and g.hud.gold_hud.gold == wallet)
	for n in m.rewards.size():
		hover_reward(bp, m)
	for frame in 60:
		g.hud.gold_hud._process(0.05)
	assert(g.hud.gold_hud.gold == wallet + payout)
	bp.close_bag()
	assert(m.has_traded)


func hover_reward(bp: BackpackUI, vendor: MerchantNpc) -> void:
	var count := vendor.rewards.size()
	bp._container_zone_rects.assign([Rect2(800, 200, 240, 150)])
	bp._container_rect = bp._container_zone_rects[0]
	bp._mouse_pos = bp._container_zone_rects[0].get_center() + Vector2(vendor.rewards[0].pos)
	bp._tick_item_focus(0.016)
	assert(vendor.rewards.size() == count - 1)


func test_item_reward(g) -> void:
	var bp: BackpackUI = g.hud.backpack
	var ui: MerchantTradeUI = g.hud.merchant_trade
	var m := MerchantNpc.make_order_vendor("order_repair", Vector2.ZERO, 1)
	assert(m.order.confirm(m.id, [], [{"id": m.order.ticket}]))
	g._open_merchant_trade_now(m)
	bp.pouch_items.clear()
	var ticket := {"id": m.order.ticket, "uid": 91000, "pos": Vector2.ZERO}
	bp.pouch_items.append(ticket)
	assert(ui._submit_delivery(ticket, false) != "" and not ui.settled)
	bp.pouch_items.append({"id":"scrap", "uid":91001, "count":2, "pos":Vector2.ZERO})
	bp.pouch_items.append({"id":"water", "uid":91002, "pos":Vector2.ZERO})
	assert(ui._submit_delivery(ticket, false) == "")
	assert(m.rewards.size() == 1 and m.rewards[0].id == "pcb")
	for attempt in 2:
		for frame in 40:
			ui._process(0.05)
		bp._container_zone_rects.assign([Rect2(800, 200, 240, 150)])
		bp._container_rect = bp._container_zone_rects[0]
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = bp._container_rect.get_center()
		bp._gui_input(click)
		assert(bp.is_dragging() and m.rewards.is_empty())
		if attempt == 0:
			bp.close_bag()
			assert(m.rewards.size() == 1 and not m.has_traded)
			g._open_merchant_trade_now(m)
		else:
			click.pressed = false
			click.position = bp._pouch_rect.get_center()
			bp._gui_input(click)
			assert(bp.pouch_items.size() == 1 and bp.pouch_items[0].id == "pcb")
			bp.close_bag()
			assert(m.has_traded and m.order.is_complete() and m.rewards.is_empty())


func test_locomotion() -> void:
	for fps in [30, 60, 120]:
		var gait := preload("res://scripts/locomotion_pose.gd").new()
		var dt := 1.0 / float(fps)
		var previous_lift := -1.0
		for mode in 3:
			var peak := 0.0
			var rows := {}
			var contacts := 0
			for i in fps * 2:
				var speed := float([74.0, 102.0, 142.8][mode])
				var phase := gait.phase
				gait.advance(dt, Vector2.RIGHT * speed * dt, mode > 0, mode == 2, false)
				assert(fposmod(gait.phase - phase, 1.0) <= 2.66 * dt)
				rows[gait.row] = true
				if gait.landed:
					contacts += 1
				peak = maxf(peak, gait.lift)
			assert(rows.size() == 8 and not rows.has(0))
			assert(contacts >= 6 and contacts <= 10)
			assert(peak > previous_lift)
			previous_lift = peak
		for i in fps:
			gait.advance(dt, Vector2.ZERO, true, true, false)
			assert(gait.row == 0 and not gait.landed)
		assert(gait.lean == Vector2.ZERO and gait.lift == 0.0 and gait.stride_scale == 1.0)
	print("PASS locomotion at 30, 60 and 120 FPS")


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
			if sc.get("swept", false):
				# Independent polygon reference for a full-height tower shadow.
				var corners := PackedVector2Array()
				for delta: Vector2 in [Vector2.ZERO, shift]:
					var rect: Rect2 = sc.rect
					for s: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
						corners.append(rect.position + rect.size * s + delta)
				if Geometry2D.is_point_in_polygon(p, Geometry2D.convex_hull(corners)):
					shaded = true
					break
				continue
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
