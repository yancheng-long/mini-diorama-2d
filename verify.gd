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

	key(KEY_N)
	await scene_changed
	assert(current_scene.bag == 0 and current_scene.crowd.residents.size() == 0, "Peaceful reset failed")
	print("PASS modular_mini_diorama_2d all systems verified")
	quit()
