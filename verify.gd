extends SceneTree

func _initialize():
	run.call_deferred()

func key(code: int) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = true
	current_scene._unhandled_input(ev)

func run() -> void:
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var game = current_scene
	var origin: Vector2 = game.player_pos
	var car_starts: Array = game.crowd.cars.map(func(c): return c.pos)

	Input.action_press("walk_right")
	for _i in 20:
		await process_frame
	Input.action_release("walk_right")

	assert(origin.distance_to(game.player_pos) > 5.0, "Player did not move")
	assert(game.crowd.cars.size() == 6, "Expected 6 cars")
	assert(car_starts != game.crowd.cars.map(func(c): return c.pos), "Cars did not move")
	assert(game.crowd.residents.size() == 18, "Expected 18 zombies (0 citizens)")

	key(KEY_M)
	assert(game.model_index == 1, "Outfit did not switch")

	var hr_before: float = game._hour
	key(KEY_SPACE)
	assert(absf(game._hour - hr_before) < 0.05, "Space must NOT skip time")

	# Verify RV rain-collector blueprint installation & automatic rain harvesting
	assert(not game.rv.has_rain_collector, "RV should not have rain collector before blueprint")
	assert(game.rv.install_rain_collector(), "Blueprint installation failed")
	assert(game.rv.has_rain_collector, "RV rain collector flag not set")
	var w0: float = game.rv.rain_water
	game.rv.tick_rain_and_water(2.0, 1.0)
	assert(game.rv.rain_water > w0 + 4.0, "Rainwater did not accumulate while raining")

	game.do_interact({"kind": "door"})
	assert(game.world.door_open, "Door did not open")
	for b in game.world.bottles:
		game.do_interact({"kind": "bottle", "ref": b})
	assert(game.bag == 3, "Expected 3 water bottles")

	# Must NOT shoot before picking up revolver!
	game.try_fire()
	assert(not game.has_revolver and game.combat.ammo[0] == 6, "Should not shoot before picking up revolver")

	# Pick up revolver from convenience store checkout counter, wait for flight into hotbar, then shoot & shatter glass!
	game.do_interact({"kind": "revolver"})
	assert(game.has_revolver, "Revolver pickup failed")
	while game.hud.hotbar._flying.size() > 0:
		await process_frame
	# Select slot 1 (water was picked up first into slot 0, revolver landed in slot 1)
	var rev_slot := -1
	for si in game.hud.hotbar.slots.size():
		if game.hud.hotbar.slots[si].id == "revolver":
			rev_slot = si
	assert(rev_slot >= 0, "Revolver did not land in hotbar")
	game.hud.hotbar.select_slot(rev_slot)
	game.player_pos = Vector2(106, -86)
	game._player_angle = -PI * 0.5
	# Must NOT fire with LMB alone when not holding RMB to aim!
	game._aiming = false
	game.try_fire()
	assert(game.combat.ammo[0] == 6, "Should not fire without holding RMB to aim")
	# Holding RMB to aim allows firing and shatters glass
	game._aiming = true
	game.try_fire()
	game._aiming = false
	assert(game.combat.ammo[0] == 5, "Revolver did not consume ammo while aiming")
	var broken_count: int = game.world.glass_panels.filter(func(p): return p.broken).size()
	assert(broken_count >= 1, "Expected convenience store glass to shatter on shot")

	# Verify extensible hotbar expansion
	game.hud.hotbar.expand_slots(6)
	assert(game.hud.hotbar.max_slots == 6, "Hotbar expansion failed")

	key(KEY_U)
	while game.crowd.pending_spawn > 0:
		await process_frame
	assert(game.crowd.residents.size() == 34, "Horde did not spawn +16 zombies")

	key(KEY_G)
	assert(not game._blur_enabled, "Tilt-shift toggle failed")

	# Permanent anti-depth-tie & unbaked-interior-container gate (Rule 27):
	# 1) Never emit two separate multi-slice stacks (>= 10 slices) sharing the exact same pos & z_offset.
	# 2) Any searchable container inside an enclosed building shell (e.g. BarberShop.INTERIOR) must be
	#    baked into the shell sprite-stack and flagged `baked_in_shell = true` (rendered only as outline_only hover overlay).
	var barber_items: Array[Dictionary] = []
	game.world.barber.append_draw_items(barber_items, game._renderer.layer_spacing, false)
	for i in barber_items.size():
		var a: Dictionary = barber_items[i]
		if int(a.get("slices", 1)) < 10 or bool(a.get("outline_only", false)):
			continue
		for j in range(i + 1, barber_items.size()):
			var b: Dictionary = barber_items[j]
			if int(b.get("slices", 1)) < 10 or bool(b.get("outline_only", false)):
				continue
			var same_pos := Vector2(a.get("pos", Vector2.ZERO)).distance_to(Vector2(b.get("pos", Vector2.ZERO))) < 0.1
			var same_z := absf(float(a.get("z_offset", 0.0)) - float(b.get("z_offset", 0.0))) < 0.1
			assert(not (same_pos and same_z), "Depth-tie bug! Two multi-slice stacks share exact pos=%s z=%s (bake static interior into shell!)" % [a.get("pos"), a.get("z_offset")])
	for cont in game.world.searchable_containers:
		if BarberShop.INTERIOR.has_point(Vector2(cont.pos)):
			assert(bool(cont.get("baked_in_shell", false)), "Unbaked interior container %s inside BarberShop! Bake into barber_shell.png and set baked_in_shell=true" % String(cont.id))

	# Permanent overhead world-scale gate (relative to 12x12x24 player):
	# Every carryable item in ItemCatalog.SPECS must keep slice footprint <= 8x8 and slices <= 6.
	for item_id: String in ItemCatalog.SPECS.keys():
		var spec: Dictionary = ItemCatalog.SPECS[item_id]
		var wtex: Texture2D = spec.get("world_tex", null)
		var wslices: int = int(spec.get("world_slices", 1))
		assert(wtex != null, "Missing world_tex for item: %s" % item_id)
		assert(wslices >= 1 and wslices <= 6, "Item %s world_slices=%d exceeds max 6" % [item_id, wslices])
		var sw: float = float(wtex.get_width()) / float(wslices)
		var sh: float = float(wtex.get_height())
		assert(sw <= 8.0 and sh <= 8.0, "Item %s overhead scale too big! slice=%.1fx%.1f (max 8x8 vs 12x12x24 player)" % [item_id, sw, sh])

	# Verify direct unequip-and-drop from body to world ground
	var ep = game.hud.backpack.equip_panel
	assert(ep.equipment.has_item("top"), "Expected starter shirt equipped")
	var pickups_before: int = game.world.misc_pickups.size()
	ep._drag_slot = "top"
	ep._drag_item = ep.equipment.get_item("top")
	var safe_r: Array[Rect2] = [game.hud.backpack._left_rect, game.hud.backpack._bag_rect]
	var dropped_ok: bool = ep.finish_drag(Vector2(1000.0, 200.0), game.hud.backpack._pouch_rect, safe_r, game.hud.backpack)
	assert(dropped_ok and not ep.equipment.has_item("top"), "Failed to unequip shirt on direct world drop")
	assert(game.world.misc_pickups.size() == pickups_before + 1, "Dropped shirt did not spawn in world.misc_pickups")

	# Verify backpack replaces ring slot, cannot fit equal bag, preserves contents on drop & auto-equips on pickup
	assert("backpack" in EquipmentSystem.SLOTS and not ("ring" in EquipmentSystem.SLOTS), "Expected backpack slot replacing ring")
	assert(ep.equipment.has_item("backpack"), "Expected starter backpack equipped")
	assert(not game.hud.backpack.can_add_item(game.hud.backpack.current_bag_id()), "Equal-capacity backpack must NOT fit inside itself")
	assert(game.hud.backpack.add_pouch_item("water", "矿泉水", WorldData.TEX_BOTTLE, 5), "Failed to put water in pouch")
	var water_before: int = game.hud.backpack.pouch_items.size()
	var mp_before_bag: int = game.world.misc_pickups.size()
	ep._drag_slot = "backpack"
	ep._drag_item = ep.equipment.get_item("backpack")
	var bag_dropped: bool = ep.finish_drag(Vector2(1000.0, 200.0), game.hud.backpack._pouch_rect, safe_r, game.hud.backpack)
	assert(bag_dropped and not game.hud.backpack.has_backpack_equipped(), "Backpack failed to unequip/drop")
	assert(game.hud.backpack.pouch_items.is_empty(), "Pouch should be empty after dropping backpack")
	assert(game.world.misc_pickups.size() == mp_before_bag + 1, "Dropped backpack missing from world.misc_pickups")
	var dropped_bag_mp: Dictionary = game.world.misc_pickups[game.world.misc_pickups.size() - 1]
	assert(dropped_bag_mp.get("bag_contents", []).size() == water_before, "Dropped backpack lost its contents")
	# Pick it back up with no backpack equipped -> must auto-equip and restore contents!
	game.do_interact({"kind": "misc_pickup", "ref": dropped_bag_mp})
	assert(game.hud.backpack.has_backpack_equipped(), "Picking up backpack with no bag should auto-equip")
	assert(game.hud.backpack.pouch_items.size() == water_before, "Restored backpack contents count mismatch")

	# Verify NPC base + LittleGirlNpc in BarberShop (all 8 capability flags, player-immune, zombie-killable)
	var girl: NpcBase = game.npc_manager.get_target("barber_little_girl")
	assert(girl != null, "Expected LittleGirlNpc spawned in BarberShop")
	assert(BarberShop.INTERIOR.has_point(girl.pos), "LittleGirlNpc must spawn inside BarberShop.INTERIOR")
	assert(girl.height_scale < 1.0, "LittleGirlNpc should be shorter than player")
	assert(girl.can_move and girl.can_run and girl.can_startle and girl.can_hide and girl.can_interact and girl.can_search and girl.can_shoot and girl.can_die, "LittleGirlNpc must enable all 8 capability flags")
	assert(not girl.take_player_damage(999) and girl.alive and girl.hp == girl.max_hp, "NPC must be immune to player damage")
	girl.notify_noise(girl.pos + Vector2(20, 0), 100.0, girl.climb_z)
	assert(girl.state == NpcBase.State.STARTLE, "Nearby threat noise must trigger Korean-cinema STARTLE state")
	assert(not game.npc_manager.apply_zombie_hit("barber_little_girl", 1, Vector2.RIGHT), "1 zombie hit should not kill 5-HP girl")
	assert(game.npc_manager.apply_zombie_hit("barber_little_girl", 99, Vector2.RIGHT) and not girl.alive and girl.state == NpcBase.State.DEAD, "Fatal zombie hit must kill NPC and latch DEAD state")

	# Verify MerchantNpc inside Convenience Store, 1/20 rebased prices, single rule (+20% for 5 items), and hard max_budget cap!
	var merch: MerchantNpc = game.npc_manager.get_target("shop_merchant") as MerchantNpc
	assert(merch != null, "Expected MerchantNpc spawned in Convenience Store")
	assert(WorldData.SHOP_INTERIOR_RECT.has_point(merch.pos), "MerchantNpc must spawn inside SHOP_INTERIOR_RECT")
	assert(int(ItemCatalog.spec("water").base_value) == 2, "Expected rebased water price=2 nuggets")
	assert(int(ItemCatalog.spec("gold_bar").base_value) == 225, "Expected rebased gold_bar price=225 nuggets")
	var offer4 := merch.evaluate_offer([{"id": "water"}, {"id": "water"}, {"id": "water"}, {"id": "water"}])
	assert(not bool(offer4.rule_met) and int(offer4.missed_bonus) > 0, "4 items should miss 5-item +20% bonus")
	assert(merch.want_tag == "材料" and merch.max_budget == 7, "MerchantNpc must want 材料 with max_budget=7")
	var offer5 := merch.evaluate_offer([{"id": "water"}, {"id": "water"}, {"id": "water"}, {"id": "water"}, {"id": "water"}])
	assert(bool(offer5.rule_met) and int(offer5.uncapped_total) == 12 and int(offer5.payout) == 7 and bool(offer5.capped), "5 waters (10 raw + 20% = 12) must cap at merchant max_budget=7")
	var offer_cap := merch.evaluate_offer([{"id": "gold_bar"}, {"id": "gold_bar"}])
	assert(bool(offer_cap.capped) and int(offer_cap.payout) == merch.max_budget, "Offer exceeding max_budget must cap at max_budget")

	# Verify SELL MerchantNpc (same-tag 材料 stock, buy-all -20% discount!)
	var seller: MerchantNpc = game.npc_manager.get_target("shop_seller") as MerchantNpc
	assert(seller != null and seller.mode == MerchantNpc.TradeMode.SELL, "Expected SELL MerchantNpc spawned")
	assert(WorldData.SHOP_INTERIOR_RECT.has_point(seller.pos), "Seller must spawn inside SHOP_INTERIOR_RECT")
	assert(seller.want_tag == "材料" and seller.stock_items.size() == 3, "Seller must stock 3 材料 items")
	for sid in seller.stock_items:
		assert(ItemCatalog.spec(sid).get("tags", []).has(seller.want_tag), "Every seller stock item must share want_tag")
	var cart_part := seller.evaluate_cart([{"id": "scrap"}, {"id": "sponge"}], 1)
	assert(not bool(cart_part.rule_met) and int(cart_part.cost) == 8, "Partial cart should pay full 1+7=8")
	var cart_all := seller.evaluate_cart([{"id": "scrap"}, {"id": "sponge"}, {"id": "pcb"}], 0)
	assert(bool(cart_all.rule_met) and int(cart_all.cost) == 32 and int(cart_all.discount) == 8, "Buy-all cart (1+7+32=40) must discount 20% -> 32")

	# Rule 29 Gate: Every item in ItemCatalog.SPECS must strictly use the 25-tag whitelist (ItemCatalog.STANDARD_TAGS)
	assert(ItemCatalog.STANDARD_TAGS.size() == 25, "Expected 25 standard item tags")
	for iid in ItemCatalog.SPECS.keys():
		var tgs: Array = ItemCatalog.SPECS[iid].get("tags", [])
		assert(not tgs.is_empty(), "Item %s must declare at least 1 standard tag" % iid)
		var seen := {}
		var cond_cnt := 0
		for raw_t in tgs:
			var tg := String(raw_t)
			assert(ItemCatalog.is_valid_tag(tg), "Item %s has non-standard tag '%s' (Rule 29 whitelist violation)" % [iid, tg])
			assert(not seen.has(tg), "Item %s has duplicate tag '%s'" % [iid, tg])
			seen[tg] = true
			if tg in ["全新", "二手", "破旧"]:
				cond_cnt += 1
		assert(cond_cnt <= 1, "Item %s has multiple condition tags (全新/二手/破旧)" % iid)

	key(KEY_N)
	await scene_changed
	assert(current_scene.bag == 0 and current_scene.crowd.residents.size() == 0, "Peaceful reset failed")
	print("PASS modular_mini_diorama_2d all systems verified")
	# Drain deferred audio frees in real time even when --fixed-fps is used.
	unload_current_scene()
	for frame in 20:
		await process_frame
		OS.delay_msec(10)
	quit()
