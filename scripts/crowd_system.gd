class_name CrowdSystem
extends RefCounted

# Manages 6 traffic vehicles, 54 peaceful citizens, 18+ zombies, horde waves & stress mode.

var cars: Array[Dictionary] = []
var residents: Array[Dictionary] = []
var pending_spawn: int = 0
var stress_wave: bool = false

var _world: WorldData


func setup(world_data: WorldData) -> void:
	_world = world_data
	cars.clear()
	residents.clear()
	pending_spawn = 0
	stress_wave = false
	_build_traffic()


func _build_traffic() -> void:
	var defs := [
		{"pos": Vector2(-34, -220), "dir": Vector2(0, 1), "speed": 58.0, "tex": WorldData.TEX_CARS[0]},
		{"pos": Vector2(34, 210), "dir": Vector2(0, -1), "speed": 54.0, "tex": WorldData.TEX_CARS[1]},
		{"pos": Vector2(220, -34), "dir": Vector2(-1, 0), "speed": 52.0, "tex": WorldData.TEX_CARS[2]},
		{"pos": Vector2(-230, 34), "dir": Vector2(1, 0), "speed": 62.0, "tex": WorldData.TEX_CARS[3]},
		{"pos": Vector2(-380, 34), "dir": Vector2(1, 0), "speed": 56.0, "tex": WorldData.TEX_CARS[4]},
		{"pos": Vector2(-34, 110), "dir": Vector2(0, 1), "speed": 60.0, "tex": WorldData.TEX_CARS[5]},
	]
	for d in defs:
		cars.append({
			"pos": d.pos, "dir": d.dir, "speed": d.speed, "cur_speed": d.speed,
			"tex": d.tex, "rot": d.dir.angle(),
		})


func populate_initial(player_pos: Vector2, peaceful: bool) -> void:
	for _i in 54:
		spawn_resident(false, false, player_pos)
	if not peaceful:
		for _i in 18:
			spawn_resident(true, false, player_pos)


func spawn_resident(infected: bool, near_edge: bool, player_pos: Vector2) -> Dictionary:
	var pos := Vector2.ZERO
	if near_edge:
		match randi() % 4:
			0: pos = Vector2(randf_range(-340, -140), randf_range(-60, 60))
			1: pos = Vector2(randf_range(140, 340), randf_range(-60, 60))
			2: pos = Vector2(randf_range(-60, 60), randf_range(-340, -140))
			_: pos = Vector2(randf_range(-60, 60), randf_range(140, 340))
	else:
		for _try in 20:
			pos = Vector2(randf_range(-320, 320), randf_range(-320, 320))
			if pos.distance_to(player_pos) > 42.0 and not _world.collides(pos, 6.5):
				break

	var tex: Texture2D = WorldData.TEX_ZOMBIES[randi() % WorldData.TEX_ZOMBIES.size()] if infected else WorldData.TEX_OUTFITS[randi() % WorldData.TEX_OUTFITS.size()]
	var actor := {
		"pos": pos, "vel": Vector2.ZERO, "angle": randf_range(-PI, PI),
		"infected": infected, "hp": 3 if infected else 2, "fallen": false,
		"spacing": 1.0, "flash": 0.0, "alert_t": 0.0, "panic_t": 0.0,
		"wander_t": randf_range(0.5, 3.0), "wander_dir": Vector2.RIGHT.rotated(randf_range(-PI, PI)),
		"anim_t": randf_range(0.0, 8.0), "row": 0, "tex": tex, "atk_cd": 0.0,
	}
	residents.append(actor)
	return actor


func queue_horde(count: int, max_alive: int = 500) -> void:
	var alive_z := count_alive_zombies()
	pending_spawn = mini(pending_spawn + count, maxi(0, max_alive - alive_z))


func count_alive_zombies() -> int:
	var total := 0
	for a in residents:
		if a.infected and not a.fallen:
			total += 1
	return total


func alert(center: Vector2, radius: float, hostile_noise: bool) -> void:
	var r2 := radius * radius
	for actor in residents:
		if actor.fallen:
			continue
		if actor.pos.distance_squared_to(center) <= r2:
			if actor.infected:
				actor.alert_t = 14.0
			elif hostile_noise:
				actor.panic_t = 6.5


func tick(delta: float, player_pos: Vector2, player_dead: bool, player_immune: bool, on_player_hit: Callable) -> void:
	# Budgeted horde spawning (zero frame spikes)
	var budget := 4
	while pending_spawn > 0 and budget > 0:
		var z := spawn_resident(true, true, player_pos)
		if stress_wave:
			z.alert_t = 30.0
		pending_spawn -= 1
		budget -= 1

	_tick_traffic(delta, player_pos)
	_tick_residents(delta, player_pos, player_dead, player_immune, on_player_hit)


func _tick_traffic(delta: float, player_pos: Vector2) -> void:
	for car in cars:
		var ahead: Vector2 = car.pos + car.dir * 26.0
		var blocked := ahead.distance_squared_to(player_pos) < 324.0
		if not blocked:
			for other in cars:
				if other != car and ahead.distance_squared_to(other.pos) < 784.0:
					blocked = true
					break
		car.cur_speed = lerpf(car.cur_speed, 0.0 if blocked else float(car.speed), minf(1.0, delta * 5.0))
		car.pos += car.dir * car.cur_speed * delta
		if car.pos.x > 460.0: car.pos.x = -460.0
		elif car.pos.x < -460.0: car.pos.x = 460.0
		if car.pos.y > 460.0: car.pos.y = -460.0
		elif car.pos.y < -460.0: car.pos.y = 460.0


func _tick_residents(delta: float, player_pos: Vector2, player_dead: bool, player_immune: bool, on_player_hit: Callable) -> void:
	for actor in residents:
		actor.flash = maxf(0.0, actor.flash - delta * 5.0)
		if actor.fallen:
			actor.spacing = lerpf(actor.spacing, 0.16, minf(1.0, delta * 6.5))
			actor.vel = actor.vel.lerp(Vector2.ZERO, minf(1.0, delta * 8.0))
			var fstep: Vector2 = actor.vel * delta
			if not _world.collides(actor.pos + Vector2(fstep.x, 0.0), 5.5):
				actor.pos.x += fstep.x
			if not _world.collides(actor.pos + Vector2(0.0, fstep.y), 5.5):
				actor.pos.y += fstep.y
			actor.row = 0
			continue

		actor.alert_t = maxf(0.0, actor.alert_t - delta)
		actor.panic_t = maxf(0.0, actor.panic_t - delta)
		actor.atk_cd = maxf(0.0, actor.atk_cd - delta)

		var to_player: Vector2 = player_pos - actor.pos
		var dist_p := to_player.length()
		var desired_vel := Vector2.ZERO

		if actor.infected:
			if not player_dead and (dist_p < 115.0 or actor.alert_t > 0.0):
				desired_vel = to_player.normalized() * 44.0
				if dist_p < 11.0 and actor.atk_cd <= 0.0 and not player_immune:
					actor.atk_cd = 1.1
					on_player_hit.call(12)
			else:
				actor.wander_t -= delta
				if actor.wander_t <= 0.0:
					actor.wander_t = randf_range(1.4, 3.8)
					actor.wander_dir = Vector2.RIGHT.rotated(randf_range(-PI, PI))
				desired_vel = actor.wander_dir * 16.0
		else:
			if actor.panic_t > 0.0:
				desired_vel = (-to_player.normalized()) * 62.0
			else:
				actor.wander_t -= delta
				if actor.wander_t <= 0.0:
					actor.wander_t = randf_range(1.6, 4.2)
					actor.wander_dir = Vector2.RIGHT.rotated(randf_range(-PI, PI))
				desired_vel = actor.wander_dir * 22.0

		actor.vel = actor.vel.lerp(desired_vel, minf(1.0, delta * 6.0))
		var step: Vector2 = actor.vel * delta
		var blocked := false
		if not _world.collides(actor.pos + Vector2(step.x, 0.0), 5.5):
			actor.pos.x += step.x
		else:
			blocked = true
		if not _world.collides(actor.pos + Vector2(0.0, step.y), 5.5):
			actor.pos.y += step.y
		else:
			blocked = true
		if blocked:
			actor.wander_dir = -actor.wander_dir

		var spd: float = actor.vel.length()
		if spd > 5.0:
			actor.angle = lerp_angle(actor.angle, actor.vel.angle(), minf(1.0, delta * 10.0))
			actor.anim_t += delta * (4.5 + spd * 0.11)
			actor.row = 1 + (int(floor(actor.anim_t)) % 8)
		else:
			actor.row = 0
