class_name CrowdSystem
extends RefCounted

# Manages 6 traffic vehicles, 54 peaceful citizens, 18+ zombies, horde waves & stress mode.

var cars: Array[Dictionary] = []
var residents: Array[Dictionary] = []
var gibs: Array[Dictionary] = []
var pending_spawn: int = 0
var stress_wave: bool = false

var _world: WorldData
var _next_uid: int = 0
var _grid: Dictionary = {}  # Vector2i -> Array[int] (indices into residents)


func setup(world_data: WorldData) -> void:
	_world = world_data
	cars.clear()
	residents.clear()
	gibs.clear()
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
	_next_uid += 1
	var actor := {
		"uid": _next_uid,
		"pos": pos, "vel": Vector2.ZERO, "angle": randf_range(-PI, PI),
		"infected": infected, "hp": 4 if infected else 2, "fallen": false,
		"missing_arm": false, "crawling": false, "head_blown": false,
		"fall_dir": Vector2.ZERO, "fall_t": 0.0, "bleed_t": 0.0,
		"hit_t": 0.0, "hit_dir": Vector2.ZERO, "hit_twist": 0.0, "squash": Vector2.ONE,
		"spacing": 1.0, "flash": 0.0, "alert_t": 0.0, "panic_t": 0.0,
		"wander_t": randf_range(0.5, 3.0), "wander_dir": Vector2.RIGHT.rotated(randf_range(-PI, PI)),
		"anim_t": randf_range(0.0, 8.0), "row": 0, "tex": tex, "atk_cd": 0.0,
		"climb_z": 0.0, "climb_vz": 0.0, "lean": Vector2.ZERO,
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


func spawn_gib(tex: Texture2D, pos: Vector2, vel: Vector2, start_z: float) -> void:
	if gibs.size() >= 32:
		gibs.pop_front()
	gibs.append({
		"tex": tex, "pos": pos, "vel": vel, "z": start_z, "vz": randf_range(28.0, 56.0),
		"rot": randf_range(-PI, PI), "vrot": randf_range(-14.0, 14.0),
	})


func tick(delta: float, player_pos: Vector2, player_dead: bool, player_immune: bool, on_player_hit: Callable, on_blood_drip: Callable = Callable()) -> void:
	# Budgeted horde spawning (zero frame spikes)
	var budget := 4
	while pending_spawn > 0 and budget > 0:
		var z := spawn_resident(true, true, player_pos)
		if stress_wave:
			z.alert_t = 30.0
		pending_spawn -= 1
		budget -= 1

	_tick_traffic(delta, player_pos)
	_tick_residents(delta, player_pos, player_dead, player_immune, on_player_hit, on_blood_drip)
	_tick_gibs(delta)


func _tick_gibs(delta: float) -> void:
	for g in gibs:
		if g.z > 0.0 or g.vel.length_squared() > 2.0:
			var step: Vector2 = g.vel * delta
			if not _world.collides(g.pos + step, 2.0):
				g.pos += step
			else:
				g.vel *= -0.4
			g.vel *= exp(-delta * 3.8)
			g.vz -= 140.0 * delta
			g.z = maxf(0.0, g.z + g.vz * delta)
			g.rot = wrapf(g.rot + g.vrot * delta, -PI, PI)
			if g.z <= 0.0:
				g.vz = -g.vz * 0.35
				g.vel *= 0.55
				g.vrot *= 0.45
				if absf(g.vz) < 6.0:
					g.vz = 0.0
					g.vrot = 0.0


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


func _tick_residents(delta: float, player_pos: Vector2, player_dead: bool, player_immune: bool, on_player_hit: Callable, on_blood_drip: Callable) -> void:
	# 1. Build O(N) spatial hash grid (cell = 16 px) for fast zombie-to-zombie separation & WWZ pile density!
	_grid.clear()
	const CELL := 16.0
	for idx in residents.size():
		var a := residents[idx]
		if a.fallen:
			continue
		var p: Vector2 = a.pos
		var cell := Vector2i(int(floor(p.x / CELL)), int(floor(p.y / CELL)))
		if not _grid.has(cell):
			_grid[cell] = []
		_grid[cell].append(idx)

	for idx in residents.size():
		var actor := residents[idx]
		actor.flash = 0.0
		actor.hit_t = maxf(0.0, float(actor.hit_t) - delta)
		actor.squash = actor.squash.lerp(Vector2.ONE, minf(1.0, delta * 14.0))
		if actor.fallen:
			# Phase 1 (0..0.16s): brief stumble/topple; Phase 2 (>=0.16s): true flat 3D corpse lying flush on ground!
			actor.fall_t = float(actor.fall_t) + delta
			actor.vel = actor.vel.lerp(Vector2.ZERO, minf(1.0, delta * 8.5))
			if actor.climb_z > 0.0:
				actor.climb_vz -= 180.0 * delta
				actor.climb_z = maxf(0.0, actor.climb_z + actor.climb_vz * delta)
			var fstep: Vector2 = actor.vel * delta
			if not _world.collides(actor.pos + Vector2(fstep.x, 0.0), 5.5):
				actor.pos.x += fstep.x
			if not _world.collides(actor.pos + Vector2(0.0, fstep.y), 5.5):
				actor.pos.y += fstep.y
			if actor.infected:
				if float(actor.fall_t) < 0.16:
					var fk := clampf(float(actor.fall_t) / 0.16, 0.0, 1.0)
					actor.row = 21
					actor.spacing = lerpf(1.0, 0.45, fk)
					actor.lean = actor.fall_dir * (fk * 1.45)
				else:
					actor.row = 22
					actor.spacing = 1.0
					actor.lean = Vector2.ZERO
					actor.climb_z = 0.0
					actor.angle = actor.fall_dir.angle()
			else:
				actor.spacing = lerpf(actor.spacing, 0.12, minf(1.0, delta * 10.0))
				actor.lean = Vector2.ZERO
				actor.row = 0
			continue

		actor.alert_t = maxf(0.0, actor.alert_t - delta)
		actor.panic_t = maxf(0.0, actor.panic_t - delta)
		actor.atk_cd = maxf(0.0, actor.atk_cd - delta)

		var p_pos: Vector2 = actor.pos
		var to_player: Vector2 = player_pos - p_pos
		var dist_p := to_player.length()
		var desired_vel := Vector2.ZERO

		if actor.infected:
			var chase_spd := 20.0 if actor.crawling else 48.0
			if not player_dead and (dist_p < 130.0 or actor.alert_t > 0.0):
				desired_vel = to_player.normalized() * chase_spd
				if dist_p < 11.5 and actor.atk_cd <= 0.0 and not player_immune:
					actor.atk_cd = 1.1
					on_player_hit.call(12)
			else:
				actor.wander_t -= delta
				if actor.wander_t <= 0.0:
					actor.wander_t = randf_range(1.4, 3.8)
					actor.wander_dir = Vector2.RIGHT.rotated(randf_range(-PI, PI))
				desired_vel = actor.wander_dir * (10.0 if actor.crawling else 16.0)
			# Crawling or dismembered zombies leave a continuous bloody trail!
			if actor.crawling or actor.missing_arm:
				actor.bleed_t -= delta
				if actor.bleed_t <= 0.0 and on_blood_drip.is_valid():
					actor.bleed_t = 0.22 if actor.crawling else 0.45
					on_blood_drip.call(actor.pos)
		else:
			if actor.panic_t > 0.0:
				desired_vel = (-to_player.normalized()) * 62.0
			else:
				actor.wander_t -= delta
				if actor.wander_t <= 0.0:
					actor.wander_t = randf_range(1.6, 4.2)
					actor.wander_dir = Vector2.RIGHT.rotated(randf_range(-PI, PI))
				desired_vel = actor.wander_dir * 22.0

		# 2. Neighbor collision separation + World War Z local horde density count!
		var sep := Vector2.ZERO
		var local_zombies := 0
		var cell := Vector2i(int(floor(p_pos.x / CELL)), int(floor(p_pos.y / CELL)))
		for oy in range(-1, 2):
			for ox in range(-1, 2):
				var nc := Vector2i(cell.x + ox, cell.y + oy)
				if not _grid.has(nc):
					continue
				var bucket: Array = _grid[nc]
				for other_idx in bucket:
					if other_idx == idx:
						continue
					var other := residents[other_idx]
					var diff: Vector2 = p_pos - other.pos
					var d2 := diff.length_squared()
					if actor.infected and other.infected and not actor.crawling and d2 < 484.0:
						local_zombies += 1
					if d2 < 72.25:
						if d2 < 0.04:
							diff = Vector2(cos(float(actor.uid) * 1.7), sin(float(actor.uid) * 1.7))
							d2 = 1.0
						var d := sqrt(d2)
						var push := (8.5 - d) / 8.5
						var climb_slack := 0.55 if (actor.infected and local_zombies >= 3 and actor.climb_z > 4.0) else 1.0
						sep += (diff / d) * (push * 125.0 * climb_slack)

		# 3. World War Z Vertical Zombie-Pile / Climbing (upright zombies only!)
		var scrambling := false
		if actor.infected and not actor.crawling and local_zombies >= 3:
			scrambling = true
			var tier := float(actor.uid % 3)
			var pile_intensity := clampf(float(local_zombies - 2) / 5.0, 0.25, 1.0)
			var wave := 0.5 + 0.5 * sin(actor.anim_t * 0.9 + float(actor.uid))
			var target_z := (tier * 6.5 + wave * 2.4) * pile_intensity
			actor.climb_z = lerpf(actor.climb_z, target_z, minf(1.0, delta * 5.5))
			var surge_dir := to_player.normalized() if dist_p > 1.0 else Vector2.RIGHT.rotated(actor.angle)
			actor.lean = actor.lean.lerp(surge_dir * (0.30 + tier * 0.22), minf(1.0, delta * 8.0))
		else:
			actor.climb_z = lerpf(actor.climb_z, 0.0, minf(1.0, delta * 7.5))
			actor.lean = actor.lean.lerp(Vector2.ZERO, minf(1.0, delta * 8.0))

		# Bullet-impact recoil / whiplash stagger (no white flash — physical kinetic feedback!)
		if float(actor.hit_t) > 0.0:
			var hk := clampf(float(actor.hit_t) / 0.24, 0.0, 1.0)
			actor.lean = actor.hit_dir * (1.85 * hk * hk)
			if float(actor.hit_t) > 0.10:
				desired_vel *= 0.12

		actor.vel = actor.vel.lerp(desired_vel + sep, minf(1.0, delta * 7.5))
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
		if actor.infected and actor.crawling:
			# Smooth 4-frame frantic ground crawling animation (rows 17..20)!
			if spd > 2.0:
				actor.angle = lerp_angle(actor.angle, actor.vel.angle(), minf(1.0, delta * 9.0))
				actor.anim_t += delta * (4.2 + spd * 0.16)
			actor.row = 17 + (int(floor(actor.anim_t)) % 4)
		elif spd > 5.0 or scrambling:
			var face_dir: Vector2 = to_player if (scrambling and dist_p > 1.0) else actor.vel
			actor.angle = lerp_angle(actor.angle, face_dir.angle(), minf(1.0, delta * 10.0))
			var anim_mult := 1.65 if scrambling else 1.0
			actor.anim_t += delta * (4.8 + spd * 0.11) * anim_mult
			var base_row := 9 if (actor.infected and actor.missing_arm) else 1
			actor.row = base_row + (int(floor(actor.anim_t)) % 8)
		else:
			actor.row = 9 if (actor.infected and actor.missing_arm) else 0
