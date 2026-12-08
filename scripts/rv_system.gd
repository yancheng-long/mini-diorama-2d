class_name RvSystem
extends RefCounted

# Drivable & Livable Class-C Post-Apocalyptic Motorhome (RV) System:
# - Parked centrally in the main intersection; realistic proportions (56x24 x 28 slices)
# - Separate interactive Driver Door (enter driving mode) & Side Cabin Door (enter 3x HD interior)
# - Heavy, tactile driving physics + visceral zombie roadkill (high-speed launch OR crimson tire-track crush!)
# - Zero-stutter 3x HD wasteland interior exploration with searchable crates/mini-fridge & direct cab access!

const HALF_LEN := 27.0
const HALF_WID := 11.5
const MAX_FWD := 142.0
const MAX_REV := -58.0
const ACCEL := 148.0
const BRAKE := 260.0

var pos := Vector2(10.0, -14.0)
var angle := 0.0
var speed := 0.0
var steer := 0.0
var headlights_on := true
var suspension_lean := Vector2.ZERO
var squash := Vector2.ONE

var driving := false
var in_interior := false
var interior_t := 0.0
var interior_vel := 0.0

# Player local coordinates inside the 3x HD RV interior (116x72 world units -> 348x216 at 3x precision!)
var inner_player_pos := Vector2(14.0, 14.0)
var inner_player_vel := Vector2.ZERO
var inner_player_angle := -PI * 0.5
var inner_lower_angle := -PI * 0.5
var inner_anim_t := 0.0
var inner_row := 0

# Interior props (local coords relative to 148x54 elongated RV interior, 1/3 scale = true 3x pixel density!)
var inner_props: Array[Dictionary] = []
var inner_colliders: Array[Rect2] = []
var inner_containers: Array[Dictionary] = []
var inner_pickups: Array[Dictionary] = []
var _blood_tread_t := 0.0


func setup() -> void:
	inner_props = [
		{"name": "lounge", "tex": WorldData.TEX_RV_BED, "slices": 16, "pos": Vector2(-58.0, 0.0), "depth_y": -10.0},
		{"name": "kitchen", "tex": WorldData.TEX_RV_KITCHEN, "slices": 16, "pos": Vector2(-4.0, -18.5), "depth_y": -18.5},
		{"name": "crates", "tex": WorldData.TEX_RV_CRATES, "slices": 16, "pos": Vector2(-37.0, 19.5), "depth_y": 19.5},
		{"name": "sofa", "tex": WorldData.TEX_RV_BENCH, "slices": 15, "pos": Vector2(4.0, 19.0), "depth_y": 19.0},
	]
	inner_colliders = [
		Rect2(-72.0, -24.0, 26.5, 48.0),  # Rear U-shaped orange lounge bed
		Rect2(-44.0, -26.0, 80.0, 14.5),  # Long upper galley kitchen + mini-fridge
		Rect2(-44.0, 13.5, 14.5, 12.5),   # Side storage cabinet
		Rect2(-29.0, 12.5, 66.0, 13.5),   # Long lower tufted orange leather sofa
	]
	inner_containers = [
		SearchableContainer.create_instance(
			"rv_crates", "fridge", Vector2(-37.0, 19.5), Vector2(8.0, 6.5),
			WorldData.TEX_RV_CRATES, WorldData.TEX_RV_CRATES, WorldData.TEX_UI_FRIDGE_HD
		),
		SearchableContainer.create_instance(
			"rv_fridge", "fridge", Vector2(26.0, -18.5), Vector2(10.0, 7.5),
			WorldData.TEX_RV_KITCHEN, WorldData.TEX_RV_KITCHEN, WorldData.TEX_UI_FRIDGE_HD
		),
		SearchableContainer.create_instance(
			"rv_storage", "fridge", Vector2(-14.0, -18.5), Vector2(14.0, 7.5),
			WorldData.TEX_RV_KITCHEN, WorldData.TEX_RV_KITCHEN, WorldData.TEX_UI_FRIDGE_HD
		),
	]
	inner_containers[0].name = "车内储物柜"
	inner_containers[1].name = "车载小冰箱"
	inner_containers[2].name = "房车储物橱柜"
	for c in inner_containers:
		c["is_rv"] = true
	# Make the main RV storage cupboard pre-unlocked so player can immediately store & organize supplies!
	inner_containers[2].searched_world = true
	for z in inner_containers[2].zones:
		z.state = "revealed"
		z.items.clear()
	inner_pickups = [
		{"kind": "bottle", "name": "矿泉水", "pos": Vector2(-18.0, -16.0), "z_offset": 7.0, "collected": false},
		{"kind": "battery", "name": "干电池", "pos": Vector2(4.0, -16.0), "z_offset": 7.0, "collected": false},
	]


func driver_door_pos() -> Vector2:
	return pos + Vector2(14.0, -14.5).rotated(angle)


func cabin_door_pos() -> Vector2:
	return pos + Vector2(-4.0, 14.5).rotated(angle)


func inner_exit_pos() -> Vector2:
	return Vector2(42.0, 22.0)


func inner_cab_pos() -> Vector2:
	return Vector2(56.0, -9.5)


func exit_driving_to_interior() -> void:
	driving = false
	speed = 0.0
	in_interior = true
	inner_player_pos = Vector2(46.0, -4.0)
	inner_player_vel = Vector2.ZERO
	inner_player_angle = PI
	inner_lower_angle = PI


func collides_exterior(p: Vector2, rad: float) -> bool:
	if driving or in_interior:
		return false
	var local := (p - pos).rotated(-angle)
	return absf(local.x) < (HALF_LEN + rad) and absf(local.y) < (HALF_WID + rad)


func collides_interior(lp: Vector2, rad: float) -> bool:
	if lp.x < -70.0 + rad or lp.x > 66.0 - rad or lp.y < -24.0 + rad or lp.y > 24.0 - rad:
		return true
	if lp.x > 50.0 and (lp.y < -19.0 + rad or lp.y > 19.0 - rad):
		return true
	for r in inner_colliders:
		if r.grow(rad).has_point(lp):
			return true
	return false


func enter_driving() -> void:
	in_interior = false
	driving = true
	squash = Vector2(1.06, 0.94)


func exit_driving(world: WorldData) -> Vector2:
	driving = false
	speed *= 0.35
	var exit_p := driver_door_pos() + Vector2(0.0, -6.0).rotated(angle)
	if world.collides(exit_p, 4.5):
		exit_p = cabin_door_pos() + Vector2(0.0, 6.0).rotated(angle)
	return exit_p


func enter_interior() -> void:
	driving = false
	speed = 0.0
	in_interior = true
	inner_player_pos = Vector2(36.0, 4.0)
	inner_player_vel = Vector2.ZERO
	inner_player_angle = PI
	inner_lower_angle = PI


func exit_interior(world: WorldData) -> Vector2:
	in_interior = false
	var exit_p := cabin_door_pos() + Vector2(0.0, 6.0).rotated(angle)
	if world.collides(exit_p, 4.5):
		exit_p = driver_door_pos() + Vector2(0.0, -6.0).rotated(angle)
	return exit_p


func tick_transition(delta: float) -> void:
	var dt := minf(delta, 0.05)
	var goal := 1.0 if in_interior else 0.0
	var f := (goal - interior_t) * 145.0 - interior_vel * 19.0
	interior_vel += f * dt
	interior_t = clampf(interior_t + interior_vel * dt, 0.0, 1.06)
	if not in_interior and interior_t < 0.008 and absf(interior_vel) < 0.03:
		interior_t = 0.0
		interior_vel = 0.0
	squash = squash.lerp(Vector2.ONE, minf(1.0, dt * 11.0))
	suspension_lean = suspension_lean.lerp(Vector2.ZERO, minf(1.0, dt * 8.0))


func tick_driving(delta: float, world: WorldData, crowd: CrowdSystem, combat: CombatSystem, renderer: StackRenderer2D) -> Dictionary:
	var hitstop := 0.0
	var shake := 0.0
	var shake_dir := Vector2.ZERO

	var throttle := Input.get_axis("walk_down", "walk_up")
	var steer_in := Input.get_axis("walk_left", "walk_right")
	var handbrake := Input.is_physical_key_pressed(KEY_SPACE)

	if handbrake:
		speed = move_toward(speed, 0.0, BRAKE * 1.35 * delta)
	elif throttle > 0.05:
		if speed < 0.0:
			speed = move_toward(speed, 0.0, BRAKE * delta)
		else:
			speed = move_toward(speed, MAX_FWD, ACCEL * throttle * delta)
	elif throttle < -0.05:
		if speed > 0.0:
			speed = move_toward(speed, 0.0, BRAKE * delta)
		else:
			speed = move_toward(speed, MAX_REV, ACCEL * 0.72 * absf(throttle) * delta)
	else:
		speed *= exp(-delta * 2.5)
		if absf(speed) < 2.0:
			speed = 0.0

	steer = lerpf(steer, steer_in, minf(1.0, delta * 9.5))
	var spd_abs := absf(speed)
	if spd_abs > 3.0:
		var turn_fac := clampf(spd_abs / 46.0, 0.25, 1.0) * (1.0 if speed >= 0.0 else -1.0)
		var turn_rate := 2.35 if handbrake else 1.85
		angle = wrapf(angle + steer * turn_rate * turn_fac * delta, -PI, PI)

	var fwd := Vector2.RIGHT.rotated(angle)
	var side := Vector2(-fwd.y, fwd.x)
	# Tactile heavy-RV suspension pitch & body roll!
	var pitch_lean := -fwd * clampf(throttle * 0.85, -0.8, 0.8)
	var roll_lean := side * (steer * clampf(spd_abs / 85.0, 0.0, 1.0) * 1.45)
	suspension_lean = suspension_lean.lerp(pitch_lean + roll_lean, minf(1.0, delta * 10.0))

	# Move with smooth sliding against city buildings & convenience store walls
	var step := fwd * speed * delta
	var nx := pos + Vector2(step.x, 0.0)
	if not _hits_world(nx, world):
		pos.x = nx.x
	else:
		speed *= -0.22
		shake = maxf(shake, 2.4)
	var ny := pos + Vector2(0.0, step.y)
	if not _hits_world(ny, world):
		pos.y = ny.y
	else:
		speed *= -0.22
		shake = maxf(shake, 2.4)

	# Exhaust & rear tire dust puffs when accelerating or drifting
	if spd_abs > 28.0 and randf() < delta * (26.0 if handbrake else 12.0):
		var rear_l := pos + Vector2(-14.0, -9.0).rotated(angle)
		var rear_r := pos + Vector2(-14.0, 9.0).rotated(angle)
		for rp in [rear_l, rear_r]:
			renderer.particles.append({
				"pos": rp, "vel": -fwd * randf_range(12.0, 28.0) + Vector2(randf_range(-8, 8), randf_range(-8, 8)),
				"z": 2.0, "vz": randf_range(6.0, 14.0), "drag": 4.0, "grav": 18.0,
				"life": 0.36, "max_life": 0.36, "size": 2.4,
				"col": Color(0.58, 0.56, 0.52, 0.45), "base_a": 0.45,
			})

	# Crimson tire-track blood trail right after crushing a zombie!
	if _blood_tread_t > 0.0 and spd_abs > 16.0:
		_blood_tread_t -= delta
		if randf() < delta * 28.0:
			for wy in [-8.0, 8.0]:
				if renderer.blood_pools.size() >= 84:
					renderer.blood_pools.pop_front()
				renderer.blood_pools.append({
					"pos": pos + Vector2(-13.0, wy).rotated(angle),
					"radius": 1.6, "target_r": randf_range(2.2, 3.0),
				})

	# Visceral Zombie Roadkill: High-speed LAUNCH vs Medium-speed CRUSH into crimson tire streaks!
	if spd_abs >= 20.0:
		for actor in crowd.residents:
			var ap: Vector2 = actor.pos
			var local: Vector2 = (ap - pos).rotated(-angle)
			if absf(local.x) < (HALF_LEN + 3.5) and absf(local.y) < (HALF_WID + 3.0):
				if actor.fallen and float(actor.get("crushed_cd", 0.0)) > 0.0:
					continue
				var side_sign := 1.0 if local.y >= 0.0 else -1.0
				if not actor.fallen and spd_abs >= 60.0:
					# HIGH-SPEED LAUNCH: sends zombie flying with brutal hitstop, blood burst & gibs!
					var launch_dir := (fwd * 0.78 + side * side_sign * 0.62).normalized()
					actor.hp = 0
					actor.fallen = true
					actor.fall_t = 0.0
					actor.knock_vel = launch_dir * clampf(spd_abs * 2.2, 130.0, 260.0)
					actor.squash = Vector2(1.42, 0.62)
					actor.lean = launch_dir * 3.0
					actor.crushed_cd = 0.45
					if randf() < 0.65:
						crowd.spawn_gib(WorldData.TEX_GIB_ARM if randf() < 0.5 else WorldData.TEX_GIB_LEG, ap, launch_dir * 95.0, 9.0)
					_spawn_roadkill_blood(ap, launch_dir, renderer, 14)
					squash = Vector2(0.94, 1.08)
					hitstop = maxf(hitstop, 0.026)
					shake = maxf(shake, 4.8)
					shake_dir = launch_dir
					combat.play_sfx(CombatSystem.SFX_SHOTS[2], -7.0, 0.25)
					crowd.alert(pos, 180.0, false)
				else:
					# CRUSH INTO CRIMSON BLOOD STREAK: flattens zombie & smears blood along rear tires!
					actor.hp = 0
					actor.fallen = true
					actor.fall_t = 0.25
					actor.spacing = 0.14
					actor.knock_vel = fwd * speed * 0.35
					actor.crushed_cd = 0.65
					_blood_tread_t = 0.65
					_spawn_roadkill_blood(ap, fwd * signf(speed), renderer, 10)
					for k in 3:
						if renderer.blood_pools.size() >= 84:
							renderer.blood_pools.pop_front()
						renderer.blood_pools.append({
							"pos": ap + fwd * float(k - 1) * 4.5 + Vector2(randf_range(-2, 2), randf_range(-2, 2)),
							"radius": 2.4, "target_r": randf_range(4.2, 6.2),
						})
					squash = Vector2(1.07, 0.92)
					shake = maxf(shake, 3.2)
					shake_dir = fwd
					combat.play_sfx(CombatSystem.SFX_SHOTS[2], -10.5, 0.30)

	# Decay crush cooldowns
	for actor in crowd.residents:
		if float(actor.get("crushed_cd", 0.0)) > 0.0:
			actor.crushed_cd = maxf(0.0, float(actor.crushed_cd) - delta)

	return {"hitstop": hitstop, "shake": shake, "shake_dir": shake_dir}


func tick_interior_player(delta: float, cam_angle: float, mouse_local: Vector2, has_pointer: bool) -> void:
	var raw := Vector2(Input.get_axis("walk_left", "walk_right"), Input.get_axis("walk_up", "walk_down"))
	var world_move := raw.normalized().rotated(cam_angle) if raw.length_squared() > 0.01 else Vector2.ZERO
	var target_vel := world_move * 54.0
	inner_player_vel = inner_player_vel.lerp(target_vel, minf(1.0, delta * 14.0))
	var step := inner_player_vel * delta
	if not collides_interior(inner_player_pos + Vector2(step.x, 0.0), 4.0):
		inner_player_pos.x += step.x
	if not collides_interior(inner_player_pos + Vector2(0.0, step.y), 4.0):
		inner_player_pos.y += step.y

	if has_pointer:
		var off := mouse_local - inner_player_pos
		if off.length_squared() > 9.0:
			inner_player_angle = lerp_angle(inner_player_angle, off.angle(), minf(1.0, delta * 20.0))
	var spd := inner_player_vel.length()
	if spd > 6.0:
		inner_lower_angle = lerp_angle(inner_lower_angle, inner_player_vel.angle(), minf(1.0, delta * 16.0))
		inner_anim_t += delta * (6.0 + spd * 0.08)
		inner_row = 1 + (int(floor(inner_anim_t)) % 8)
	else:
		inner_lower_angle = lerp_angle(inner_lower_angle, inner_player_angle, minf(1.0, delta * 12.0))
		inner_row = 0


func _hits_world(test_pos: Vector2, world: WorldData) -> bool:
	var fwd := Vector2.RIGHT.rotated(angle)
	var side := Vector2(-fwd.y, fwd.x)
	for off in [fwd * 22.0 + side * 8.0, fwd * 22.0 - side * 8.0, -fwd * 22.0 + side * 8.0, -fwd * 22.0 - side * 8.0]:
		if world.collides(test_pos + off, 3.0):
			return true
	return false


func _spawn_roadkill_blood(p: Vector2, dir: Vector2, renderer: StackRenderer2D, count: int) -> void:
	for _i in count:
		renderer.particles.append({
			"pos": p + Vector2(randf_range(-3, 3), randf_range(-3, 3)),
			"vel": dir.rotated(randf_range(-0.9, 0.9)) * randf_range(30.0, 95.0),
			"z": randf_range(4.0, 12.0), "vz": randf_range(24.0, 68.0),
			"drag": 4.2, "grav": 165.0, "life": randf_range(0.28, 0.52), "max_life": 0.52,
			"size": randf_range(1.6, 2.8),
			"col": Color(0.56, 0.04, 0.05, 0.95) if randf() < 0.6 else Color(0.36, 0.02, 0.03, 0.95),
			"base_a": 0.95,
		})
