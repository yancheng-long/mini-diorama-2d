class_name CrowdSystem
extends RefCounted

# Manages 6 traffic vehicles, 54 peaceful citizens, 18+ zombies, horde waves & stress mode.

var cars: Array[Dictionary] = []
var residents: Array[Dictionary] = []
var gibs: Array[Dictionary] = []
var pending_spawn: int = 0
var stress_wave: bool = false

var _world: WorldData
var _rv: RvSystem = null
var _apt: ApartmentBuildingSystem = null
var _npc_mgr: NpcManager = null
var climb_reserve_time := 0.0
var _next_uid: int = 0
var _grid: Dictionary = {}  # Vector2i -> Array[int] (indices into residents)


func set_npc_manager(mgr: NpcManager) -> void:
	_npc_mgr = mgr


func is_blocked_for_actor(p: Vector2, rad: float, apt_stage: int = -1, apt_unit: int = 0) -> bool:
	return _blocked_for_npc(p, rad, apt_stage, apt_unit)


func has_actor_los(from_pos: Vector2, to_pos: Vector2, apt_stage: int = -1, apt_unit: int = 0) -> bool:
	return _can_melee_hit_player(from_pos, to_pos, apt_stage, apt_unit)


func setup(world_data: WorldData, rv_ref: RvSystem = null, apt_ref: ApartmentBuildingSystem = null) -> void:
	_world = world_data
	_rv = rv_ref
	_apt = apt_ref
	cars.clear()
	residents.clear()
	gibs.clear()
	pending_spawn = 0
	stress_wave = false
	if not _world.authored:
		_build_traffic()


func _blocked_for_npc(p: Vector2, rad: float, apt_stage: int = -1, apt_unit: int = 0) -> bool:
	if _world.collides(p, rad):
		return true
	if _rv != null and _rv.blocks_npc(p, rad):
		return true
	var block := _world.chunks.apartment_at(p, rad + 2.0)
	if block != null and block.collides_for_actor(p, rad, apt_stage, apt_unit):
		return true
	return false


func _can_melee_hit_player(z_pos: Vector2, p_pos: Vector2, apt_stage: int, apt_unit: int) -> bool:
	# Global Anti-Wall-Attack Rule: mathematical 3-point segment check against ALL walls, closed doors & vehicles!
	# Guarantees zombies NEVER bite or hit the player through any wall or closed door anywhere in the world!
	for t in [0.25, 0.50, 0.75]:
		var mid := z_pos.lerp(p_pos, float(t))
		if _world.collides(mid, 0.5):
			return false
		if _rv != null and _rv.blocks_npc(mid, 0.5):
			return false
		var block := _world.chunks.apartment_at(mid, 2.5)
		if block != null and block.collides_for_actor(mid, 0.5, apt_stage, apt_unit):
			return false
	return true


func _is_in_building_shelter(p: Vector2) -> bool:
	if not _world.authored and WorldData.SHOP_INTERIOR_RECT.grow(-3.0).has_point(p):
		return true
	var block := _world.chunks.apartment_at(p)
	if block != null and block.is_point_in_ground_shelter(p):
		return true
	return false


func _find_nearest_building_shelter(p: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var best_d := 290.0
	# 1. 5-story Apartment Building Ground Lobby (always enterable through open south vestibule!)
	for block in _world.apartments:
		var wp := block.get_ground_shelter_waypoints()
		var d := p.distance_to(Vector2(wp.approach))
		if d < best_d:
			best_d = d
			best = wp
			best["dist"] = d
	# 2. Convenience Store Interior (darkest back-wall corner away from bright front windows!)
	if _world != null and (_world.door_open or _world.door_broken):
		var shop_app := WorldData.DOOR_POS + Vector2(0.0, 14.0)
		var d_s := p.distance_to(shop_app)
		if d_s < best_d:
			best_d = d_s
			best = {
				"approach": shop_app,
				"door": WorldData.DOOR_POS,
				"inside": WorldData.SHOP_POS + Vector2(-24.0, -20.0),
				"dist": d_s,
			}
	return best


func _steer_around_obstacles(p: Vector2, desired_dir: Vector2, rad: float = 5.5, apt_stage: int = -1, apt_unit: int = 0, actor: Dictionary = {}) -> Vector2:
	if desired_dir.length_squared() < 0.0001:
		return desired_dir
	var base := desired_dir.normalized()
	# Respect active unstick escape direction so zombie slides cleanly around walls/corners!
	if not actor.is_empty() and float(actor.get("unstick_t", 0.0)) > 0.0:
		var esc: Vector2 = actor.get("unstick_dir", base)
		if esc.length_squared() > 0.01 and not _blocked_for_npc(p + esc * 8.5, rad, apt_stage, apt_unit):
			return esc.normalized()
	# Clear straight ahead? Go straight!
	if not _blocked_for_npc(p + base * 8.5, rad, apt_stage, apt_unit) and not _blocked_for_npc(p + base * 15.5, rad, apt_stage, apt_unit) and not _blocked_for_npc(p + base * 22.0, rad, apt_stage, apt_unit):
		return base
	# Committed detour side eliminates left/right wall-hugging ping-pong!
	var pref_side := 1.0
	if not actor.is_empty():
		pref_side = float(actor.get("steer_side", 1.0 if (int(actor.get("uid", 0)) % 2 == 0) else -1.0))
	var mags := [0.42, 0.85, 1.28, 1.65, 2.05, 2.45]
	var best_dir := Vector2.ZERO
	var best_clear := -1.0
	for s_mul in [pref_side, -pref_side]:
		for m in mags:
			var cand := base.rotated(float(m) * float(s_mul))
			var c1 := not _blocked_for_npc(p + cand * 8.5, rad, apt_stage, apt_unit)
			var c2 := c1 and not _blocked_for_npc(p + cand * 15.5, rad, apt_stage, apt_unit)
			var c3 := c2 and not _blocked_for_npc(p + cand * 22.0, rad, apt_stage, apt_unit)
			var score := (3.0 if c3 else (2.0 if c2 else (1.0 if c1 else 0.0)))
			if c2:
				if not actor.is_empty():
					actor["steer_side"] = float(s_mul)
				return cand
			if score > best_clear:
				best_clear = score
				best_dir = cand
	# Never blindly return `base` straight into a wall — pick the most open direction!
	if best_clear > 0.0 and best_dir.length_squared() > 0.01:
		return best_dir.normalized()
	return base.rotated(pref_side * 1.57)


func _apply_zombie_gait(
	actor: Dictionary,
	move_dir: Vector2,
	base_spd: float,
	p_pos: Vector2,
	dist_to_tgt: float,
	apt_st: int,
	apt_u: int,
	is_frenzy: bool
) -> Vector2:
	# Authentic irregular Korean-zombie locomotion:
	# 1. Erratic surging speed (fast predatory lunges alternating with brief stumbling lulls, never robotic constant speed!)
	# 2. Subtle organic lateral weave (suppressed in narrow doorways/stairs, close range, or beside walls so it never snags!)
	var gt := float(actor.get("gait_t", 0.0))
	var uid_f := float(actor.uid) * 1.37
	var surge_wave := 0.5 + 0.5 * sin(gt * 2.5 + sin(gt * 1.15 + uid_f) * 1.35)
	var spd_mul := lerpf(0.60, 1.24, surge_wave) if is_frenzy else lerpf(0.66, 1.18, surge_wave)
	var final_dir := move_dir
	var allow_weave: bool = (not bool(actor.crawling)) and dist_to_tgt > 18.0 and not (apt_st >= 0 and apt_u == 0)
	if allow_weave and apt_u > 0:
		# Keep straight when crossing apartment doorway seam
		var block := _world.chunks.apartment_at(p_pos)
		allow_weave = block == null or absf(p_pos.x - block.origin.x) > 30.0
	if allow_weave:
		var weave := sin(gt * 2.15 + uid_f) * 0.22 + sin(gt * 4.6 + uid_f * 0.5) * 0.09
		var side := Vector2(-move_dir.y, move_dir.x)
		if not _blocked_for_npc(p_pos + side * (signf(weave) * 9.0), 5.5, apt_st, apt_u):
			final_dir = (move_dir + side * weave).normalized()
	return final_dir * (base_spd * spd_mul)


func _build_traffic() -> void:
	var defs := [
		{"pos": Vector2(-34, -220), "dir": Vector2(0, 1), "speed": 58.0, "model": 0},
		{"pos": Vector2(34, 210), "dir": Vector2(0, -1), "speed": 54.0, "model": 1},
		{"pos": Vector2(220, -34), "dir": Vector2(-1, 0), "speed": 52.0, "model": 2},
		{"pos": Vector2(-230, 34), "dir": Vector2(1, 0), "speed": 62.0, "model": 0},
		{"pos": Vector2(-380, 34), "dir": Vector2(1, 0), "speed": 56.0, "model": 1},
		{"pos": Vector2(-34, 110), "dir": Vector2(0, 1), "speed": 60.0, "model": 2},
	]
	for d in defs:
		cars.append({
			"pos": d.pos, "dir": d.dir, "speed": d.speed, "cur_speed": d.speed,
			"model": d.model, "paint": randi_range(0, VehicleVisuals.PAINT_ROWS - 1),
			"rot": d.dir.angle(), "turn_travel": -1.0,
			"steer_angle": 0.0, "wheel_phase": 0.0,
		})


func populate_initial(player_pos: Vector2, peaceful: bool) -> void:
	# Citizens removed from district per request: only zombies roam the post-apocalyptic streets!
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
			if pos.distance_to(player_pos) > 42.0 and not _blocked_for_npc(pos, 6.5):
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
		"anim_t": randf_range(0.0, 8.0), "row": 0, "tex": tex, "atk_cd": 0.0, "bash_cd": 0.0,
		"climb_z": 0.0, "climb_vz": 0.0, "lean": Vector2.ZERO, "upper_angle": 0.0,
		"sun_burn_t": 0.0, "burn_stage": 0, "burn_fx_t": 0.0, "burn_dmg_t": 0.0,
		"shade_target": Vector2.ZERO, "shade_recalc_t": 0.0, "shade_pace_t": randf_range(0.8, 2.2),
		"shade_pace_dir": Vector2.RIGHT.rotated(randf_range(-PI, PI)), "shade_pause": false,
		"apt_stage": -1, "apt_target_stage": 0, "apt_unit": 0,
		"ai_state": "lurk", "state_t": 0.0, "last_known_pos": Vector2.ZERO,
		"chase_mem_t": 0.0, "chain_delay": 0.0, "chain_target": Vector2.ZERO,
		"twitch_t": randf_range(0.8, 2.6), "dark_snd_t": randf_range(0.6, 1.8),
		"gait_t": randf_range(0.0, 20.0), "slam_cd": 0.0,
		"breach_phase": 0, "breach_t": 0.0, "breach_dir": Vector2.RIGHT, "breach_entry": Vector2.ZERO,
		"breach_feint_t": 0.0, "breach_pause_t": 0.0, "breach_feint_done": false, "breach_feint_dir": Vector2.RIGHT,
		"skeleton": false,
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


func emit_noise(center: Vector2, radius: float, source_z: float = 0.0, loud: bool = false) -> void:
	if _npc_mgr != null:
		_npc_mgr.notify_noise(center, radius, source_z)
	# Unified Cinematic Sensory Noise Event:
	# Alerts nearby zombies to investigate the exact last-heard position (NEVER omnisciently locks onto hidden player!).
	var r2 := radius * radius
	var max_dz := 180.0 if loud else 48.0
	for actor in residents:
		if actor.fallen or not actor.infected:
			continue
		if absf(float(actor.climb_z) - source_z) > max_dz:
			continue
		var d2: float = Vector2(actor.pos).distance_squared_to(center)
		if d2 <= r2:
			# Do not overwrite a breaching zombie's forward push-through target with its own door-break noise!
			if int(actor.get("breach_phase", 0)) > 0 and center.distance_squared_to(Vector2(actor.get("breach_entry", Vector2.ZERO))) < 144.0:
				continue
			actor.breach_phase = 0
			actor.alert_t = maxf(float(actor.alert_t), 12.0 if loud else 6.0)
			actor.last_known_pos = center
			actor.chase_mem_t = maxf(float(actor.chase_mem_t), 6.0 if loud else 4.2)
			var st := String(actor.get("ai_state", "lurk"))
			if st == "lurk":
				# Staggered organic reaction delay based on distance (domino wave!)
				var dist_k := clampf(sqrt(d2) / maxf(1.0, radius), 0.0, 1.0)
				actor.chain_delay = randf_range(0.05, 0.24) + dist_k * 0.22
				actor.chain_target = center
			elif st == "investigate":
				actor.state_t = 3.2


func alert(center: Vector2, radius: float, hostile_noise: bool) -> void:
	emit_noise(center, radius, _apt.player_z if (_apt != null and _apt.in_building) else 0.0, hostile_noise)
	var r2 := radius * radius
	for actor in residents:
		if actor.fallen:
			continue
		if actor.pos.distance_squared_to(center) <= r2 and not actor.infected and hostile_noise:
			actor.panic_t = 6.5


func _can_zombie_see_player(actor: Dictionary, player_pos: Vector2, player_lit: bool, apt_st: int, apt_u: int) -> bool:
	var p_pos := Vector2(actor.pos)
	var to_p := player_pos - p_pos
	var d := to_p.length()
	var max_sight := 120.0 if player_lit else 26.0
	if d > max_sight:
		return false
	if d > 20.0:
		var fwd := Vector2.RIGHT.rotated(float(actor.angle))
		if (to_p / d).dot(fwd) < 0.12:
			return false
	return _can_melee_hit_player(p_pos, player_pos, apt_st, apt_u)


func _trigger_startle(actor: Dictionary, target_pos: Vector2, is_sight: bool, on_zombie_startle: Callable) -> void:
	actor.ai_state = "startle"
	actor.breach_phase = 0
	var dur := randf_range(0.44, 0.50)
	actor.state_t = dur
	actor.state_dur = dur
	actor.startle_side = 1.0 if ((int(actor.uid) + randi()) % 2 == 0) else -1.0
	actor.last_known_pos = target_pos
	actor.chase_mem_t = 5.8 if is_sight else 4.2
	actor.chain_delay = 0.0
	actor.squash = Vector2(0.92, 1.12)
	if on_zombie_startle.is_valid():
		on_zombie_startle.call(actor.pos, float(actor.climb_z), is_sight)
	# Domino-effect horde chain awakening: shriek wakes nearby lurking zombies with staggered 0.15..0.42s delays!
	if is_sight:
		var z_h := float(actor.climb_z)
		for other in residents:
			if other == actor or other.fallen or not other.infected:
				continue
			if String(other.get("ai_state", "lurk")) != "lurk" or float(other.get("chain_delay", 0.0)) > 0.0:
				continue
			if absf(float(other.climb_z) - z_h) > 22.0:
				continue
			if other.pos.distance_squared_to(actor.pos) <= 4624.0:  # 68u chain shriek radius
				other.chain_delay = randf_range(0.15, 0.42)
				other.chain_target = target_pos


func spawn_gib(tex: Texture2D, pos: Vector2, vel: Vector2, start_z: float) -> void:
	if gibs.size() >= 32:
		gibs.pop_front()
	gibs.append({
		"tex": tex, "pos": pos, "vel": vel, "z": start_z, "vz": randf_range(28.0, 56.0),
		"rot": randf_range(-PI, PI), "vrot": randf_range(-14.0, 14.0),
	})


func _path_has_no_sun(a: Vector2, b: Vector2, sun_active: bool, sun_dir: Vector3) -> bool:
	if not sun_active:
		return true
	for t in [0.25, 0.50, 0.75]:
		var p := a.lerp(b, float(t))
		if not _is_in_building_shelter(p) and not _world.is_in_shadow(p, sun_dir, _rv):
			return false
	return true


func _tick_breach_sweep(actor: Dictionary, delta: float, p_pos: Vector2, invest_spd: float, apt_st: int, apt_u: int) -> Vector2:
	# Global Post-Breach Room-Sweep Rule:
	# Phase 1: Stride straight FORWARD through the broken doorway into the room, scanning head left & right;
	# Phase 2: Prowl a loop inside the room + trigger ONE terrifying false-alarm phantom lunge into an empty shadow/corner
	#          (pretends to pounce at a noise/shadow without actually seeing the silent player!), then pause & scan;
	# Phase 3: Walk back out of the doorway and return to calm lurk!
	var bp := int(actor.get("breach_phase", 0))
	var feint_t := float(actor.get("breach_feint_t", 0.0))
	var pause_t := float(actor.get("breach_pause_t", 0.0))
	if feint_t > 0.0:
		actor.breach_feint_t = maxf(0.0, feint_t - delta)
		var fdir := _steer_around_obstacles(p_pos, Vector2(actor.get("breach_feint_dir", Vector2.RIGHT)), 5.5, apt_st, apt_u)
		if float(actor.breach_feint_t) <= 0.0:
			actor.breach_pause_t = 0.60
			actor.vel = Vector2(actor.vel) * 0.25
		return fdir * 74.0
	if pause_t > 0.0:
		actor.breach_pause_t = maxf(0.0, pause_t - delta)
		return Vector2.ZERO

	actor.breach_t = float(actor.get("breach_t", 0.0)) - delta
	# Mid-room false-alarm phantom lunge: once per room sweep, lunge briefly toward a clear off-angle spot in the room!
	if bp == 2 and not bool(actor.get("breach_feint_done", false)) and float(actor.breach_t) < 2.0 and not bool(actor.crawling):
		actor.breach_feint_done = true
		var bd0 := Vector2(actor.get("breach_dir", Vector2.RIGHT))
		var ang_off := randf_range(0.45, 1.15) * (1.0 if ((int(actor.uid) + randi()) % 2 == 0) else -1.0)
		var fdir0 := bd0.rotated(ang_off).normalized()
		if _blocked_for_npc(p_pos + fdir0 * 18.0, 5.5, apt_st, apt_u):
			fdir0 = bd0.rotated(-ang_off).normalized()
		if not _blocked_for_npc(p_pos + fdir0 * 14.0, 5.5, apt_st, apt_u):
			actor.breach_feint_dir = fdir0
			actor.breach_feint_t = 0.48
			actor.squash = Vector2(0.86, 1.18)
			actor.chase_mem_t = maxf(float(actor.chase_mem_t), 6.5)
			return fdir0 * 74.0

	var b_tgt := Vector2(actor.last_known_pos)
	var to_b := b_tgt - p_pos
	var b_d := to_b.length()
	if b_d > 7.5 and float(actor.breach_t) > 0.0:
		var bdir := _steer_around_obstacles(p_pos, to_b, 5.5, apt_st, apt_u)
		return _apply_zombie_gait(actor, bdir, invest_spd * 0.78, p_pos, b_d, apt_st, apt_u, false)
	var bd := Vector2(actor.get("breach_dir", Vector2.RIGHT))
	var be := Vector2(actor.get("breach_entry", p_pos))
	if bp == 1:
		var side := Vector2(-bd.y, bd.x) * (1.0 if (int(actor.uid) % 2 == 0) else -1.0)
		var cand := p_pos + side * 26.0 + bd * 8.0
		if _blocked_for_npc(cand, 5.5, apt_st, apt_u):
			cand = p_pos - side * 26.0 + bd * 8.0
		actor.breach_phase = 2
		actor.breach_t = 3.1
		actor.last_known_pos = cand
		actor.chase_mem_t = maxf(float(actor.chase_mem_t), 7.5)
	elif bp == 2:
		actor.breach_phase = 3
		actor.breach_t = 2.8
		actor.last_known_pos = be - bd * 20.0
		actor.chase_mem_t = maxf(float(actor.chase_mem_t), 4.0)
	else:
		actor.breach_phase = 0
		actor.ai_state = "lurk"
		actor.chase_mem_t = 0.0
	return Vector2.ZERO


func _try_bash_blocking_destructible(actor: Dictionary, move_dir: Vector2, apt_st: int, on_destructible_hit: Callable) -> bool:
	if move_dir.length_squared() < 0.01:
		return false
	var dir := move_dir.normalized()
	var p_pos := Vector2(actor.pos)
	var pool: Array = []
	if apt_st >= 1:
		var block := _world.chunks.apartment_at(p_pos)
		if block == null:
			return false
		var f := clampi((apt_st + 1) / 2, 1, block.floor_count)
		pool = block.get_destructibles_on_floor(f)
	elif not _world.shop_door.is_empty() and not bool(_world.shop_door.broken) and not _world.door_open:
		if p_pos.distance_to(WorldData.DOOR_POS) <= 22.0:
			pool = [_world.shop_door]
	if pool.is_empty():
		return false

	var best_obj: Dictionary = {}
	var best_d := 17.5
	for obj in pool:
		if bool(obj.get("broken", false)):
			continue
		if obj.has("door_open") and bool(obj.door_open):
			continue
		var opos := Vector2(obj.get("pos", obj.get("door_pos", Vector2.ZERO)))
		var ohalf := Vector2(obj.get("half", Vector2(4.0, 7.5)))
		var to_o := opos - p_pos
		var d := to_o.length()
		var reach := maxf(ohalf.x, ohalf.y) + 9.0
		if d <= reach and d < best_d and to_o.normalized().dot(dir) > 0.25:
			best_d = d
			best_obj = obj
	if best_obj.is_empty():
		return false

	actor.angle = lerp_angle(float(actor.angle), (Vector2(best_obj.get("pos", best_obj.get("door_pos", p_pos))) - p_pos).angle(), 0.25)
	if float(actor.get("bash_cd", 0.0)) <= 0.0:
		actor.bash_cd = 1.15
		actor.squash = Vector2(1.22, 0.82)
		actor.lean = dir * 1.85
		var bpos := Vector2(best_obj.get("pos", best_obj.get("door_pos", p_pos)))
		var res := WorldData.apply_destructible_hit(best_obj, 14.0, dir, pool)
		if bool(best_obj.get("is_shop_door", false)) and bool(res.broken_now):
			_world.door_broken = true
		if on_destructible_hit.is_valid():
			on_destructible_hit.call(bpos, float(actor.climb_z), bool(res.broken_now), bool(res.braced), dir)
		if bool(res.broken_now):
			# Global Post-Breach Room-Sweep Rule:
			# After smashing a door open, stride FORWARD through the doorway, sweep/patrol the room once,
			# and leave peacefully if the player stays silent & unseen! (Never spin 180° back out immediately!)
			var push_v := bpos - p_pos
			var push_dir := push_v.normalized() if push_v.length_squared() > 4.0 else dir
			actor.ai_state = "investigate"
			actor.breach_phase = 1
			actor.breach_t = 2.6
			actor.breach_dir = push_dir
			actor.breach_entry = bpos
			actor.breach_feint_t = 0.0
			actor.breach_pause_t = 0.0
			actor.breach_feint_done = false
			actor.last_known_pos = bpos + push_dir * 34.0
			actor.chase_mem_t = 10.5
			actor.vel = push_dir * 26.0
		else:
			# Keep memory alive while actively bashing a door so it finishes breaching instead of giving up mid-bash!
			actor.chase_mem_t = maxf(float(actor.get("chase_mem_t", 0.0)), 3.2)
	return true


func tick(
	delta: float,
	player_pos: Vector2,
	player_dead: bool,
	player_immune: bool,
	on_player_hit: Callable,
	on_blood_drip: Callable = Callable(),
	sun_active: bool = false,
	sun_dir: Vector3 = Vector3(0.55, 0.35, 0.75),
	on_sun_burn_fx: Callable = Callable(),
	on_destructible_hit: Callable = Callable(),
	player_lit: bool = true,
	on_zombie_startle: Callable = Callable(),
	on_zombie_dark_sound: Callable = Callable(),
	on_wall_slam: Callable = Callable(),
	player_z: float = 0.0
) -> void:
	climb_reserve_time = maxf(0.0,climb_reserve_time-delta)
	# Budgeted horde spawning (zero frame spikes)
	var budget := 4
	while pending_spawn > 0 and budget > 0:
		var z := spawn_resident(true, true, player_pos)
		if stress_wave:
			z.alert_t = 30.0
		pending_spawn -= 1
		budget -= 1

	_tick_traffic(delta, player_pos)
	_tick_residents(delta, player_pos, player_dead, player_immune, on_player_hit, on_blood_drip, sun_active, sun_dir, on_sun_burn_fx, on_destructible_hit, player_lit, on_zombie_startle, on_zombie_dark_sound, on_wall_slam, player_z)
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
		var model: Dictionary = VehicleVisuals.MODELS[int(car.model)]
		var nose: float = float(model.length) * 0.5
		var ahead: Vector2 = car.pos + car.dir * (nose + 12.0)
		var blocked := ahead.distance_squared_to(player_pos) < 324.0
		if not blocked:
			for other in cars:
				if other != car and ahead.distance_squared_to(other.pos) < 784.0:
					blocked = true
					break
		var previous_speed: float = car.cur_speed
		car.cur_speed = lerpf(car.cur_speed, 0.0 if blocked else float(car.speed), minf(1.0, delta * 5.0))
		var travel: float = car.cur_speed * delta
		car.wheel_phase = VehicleVisuals.advance_wheel_phase(car.wheel_phase, travel, model.tire_radius)
		_advance_traffic(car, travel, float(model.axles.x - model.axles.y))
		if delta > 0.0:
			VehicleVisuals.tick_traffic_suspension(car, (float(car.cur_speed) - previous_speed) / delta, delta)
		if car.pos.x > 460.0: car.pos.x = -460.0
		elif car.pos.x < -460.0: car.pos.x = 460.0
		if car.pos.y > 460.0: car.pos.y = -460.0
		elif car.pos.y < -460.0: car.pos.y = 460.0


func _advance_traffic(car: Dictionary, travel: float, wheelbase: float) -> void:
	const TURN_RADIUS := 36.0
	const TURN_LENGTH := TURN_RADIUS * PI * 0.5
	if float(car.turn_travel) < 0.0:
		var start_distance: float = -(34.0 + TURN_RADIUS) - Vector2(car.pos).dot(Vector2(car.dir))
		if start_distance < 0.0 or travel < start_distance:
			car.pos += car.dir * travel
			return
		car.pos += car.dir * start_distance
		travel -= start_distance
		car.turn_origin = car.pos
		car.turn_dir = car.dir
		car.turn_travel = 0.0

	car.turn_travel += travel
	var turn_dir: Vector2 = car.turn_dir
	var right := turn_dir.orthogonal() * -1.0
	var bend := minf(float(car.turn_travel), TURN_LENGTH) / TURN_RADIUS
	car.dir = turn_dir.rotated(bend)
	car.rot = car.dir.angle()
	car.pos = Vector2(car.turn_origin) + TURN_RADIUS * (turn_dir * sin(bend) + right * (1.0 - cos(bend)))
	car.steer_angle = atan(wheelbase / TURN_RADIUS)
	if float(car.turn_travel) >= TURN_LENGTH:
		car.pos += car.dir * (float(car.turn_travel) - TURN_LENGTH)
		car.turn_travel = -1.0
		car.steer_angle = 0.0



func _tick_residents(
	delta: float,
	player_pos: Vector2,
	player_dead: bool,
	player_immune: bool,
	on_player_hit: Callable,
	on_blood_drip: Callable,
	sun_active: bool,
	sun_dir: Vector3,
	on_sun_burn_fx: Callable,
	on_destructible_hit: Callable,
	player_lit: bool,
	on_zombie_startle: Callable,
	on_zombie_dark_sound: Callable,
	on_wall_slam: Callable,
	player_z_in: float
) -> void:
	# 1. Build O(N) spatial hash grid (cell = 16 px) for fast zombie-to-zombie separation & WWZ pile density!
	_grid.clear()
	const CELL := 16.0
	var player_shaded := sun_active and (_is_in_building_shelter(player_pos) or _world.is_in_shadow(player_pos, sun_dir, _rv))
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
			var f_apt_st := int(actor.get("apt_stage", -1))
			var f_apt_u := int(actor.get("apt_unit", 0))
			if f_apt_st < 0 and actor.climb_z > 0.0:
				actor.climb_vz -= 180.0 * delta
				actor.climb_z = maxf(0.0, actor.climb_z + actor.climb_vz * delta)
			var fstep: Vector2 = actor.vel * delta
			if not _blocked_for_npc(actor.pos + Vector2(fstep.x, 0.0), 5.5, f_apt_st, f_apt_u):
				actor.pos.x += fstep.x
			if not _blocked_for_npc(actor.pos + Vector2(0.0, fstep.y), 5.5, f_apt_st, f_apt_u):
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
					if f_apt_st < 0:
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
		actor.bash_cd = maxf(0.0, float(actor.get("bash_cd", 0.0)) - delta)
		actor.slam_cd = maxf(0.0, float(actor.get("slam_cd", 0.0)) - delta)
		actor.gait_t = float(actor.get("gait_t", 0.0)) + delta

		var p_pos: Vector2 = actor.pos
		var to_player: Vector2 = player_pos - p_pos
		var dist_p := to_player.length()
		var desired_vel := Vector2.ZERO

		var keep_in_shade := false
		var burning_in_sun := false
		var apt_st := int(actor.get("apt_stage", -1))
		var apt_u := int(actor.get("apt_unit", 0))
		# Global Unified Elevation Isolation Rule: compares actor Z against true player Z (apartments, overpass, hills, lowlands)!
		var player_z_cur := player_z_in
		var same_floor := absf(float(actor.climb_z) - player_z_cur) < 16.0
		if actor.infected:
			# Resolve the actor's own building even when the player is in another one.
			var block := _world.chunks.apartment_at(p_pos)
			if block != null:
				var al := p_pos - block.origin
				if apt_st < 0 and block.is_point_in_ground_shelter(p_pos):
					apt_st = 0
					apt_u = 0
					actor.apt_stage = 0
					actor.apt_unit = 0
					actor.apt_target_stage = 1 + (int(actor.uid) % 5)  # Spread across dark 1F..3F stairwell corners!
				elif apt_st == 0 and apt_u == 0 and al.y > 60.0:
					apt_st = -1
					actor.apt_stage = -1
				elif apt_st >= 1 and apt_st % 2 == 1:
					var f_cur := clampi((apt_st + 1) / 2, 1, block.floor_count)
					# Hysteresis band [DOOR_EXIT_X=21 .. DOOR_ENTER_X=25] prevents doorway seam bouncing!
					if apt_u == 0:
						if al.x < -ApartmentBuildingSystem.DOOR_ENTER_X and block.units.has(f_cur * 100 + 1) and (bool(block.units[f_cur * 100 + 1].door_open) or bool(block.units[f_cur * 100 + 1].broken)):
							apt_u = f_cur * 100 + 1
							actor.apt_unit = apt_u
						elif al.x > ApartmentBuildingSystem.DOOR_ENTER_X and block.units.has(f_cur * 100 + 2) and (bool(block.units[f_cur * 100 + 2].door_open) or bool(block.units[f_cur * 100 + 2].broken)):
							apt_u = f_cur * 100 + 2
							actor.apt_unit = apt_u
					elif absf(al.x) < ApartmentBuildingSystem.DOOR_EXIT_X:
						apt_u = 0
						actor.apt_unit = 0

			var chase_spd := 22.0 if actor.crawling else 62.0  # Feral Korean-cinema sprint burst!
			var invest_spd := 16.0 if actor.crawling else 40.0
			var player_safe_in_rv := (_rv != null and _rv.is_point_inside(player_pos))
			# Update sensory FSM timers (domino chain awakening, startle/stumble/investigate timers, memory decay!)
			actor.chase_mem_t = maxf(0.0, float(actor.get("chase_mem_t", 0.0)) - delta)
			var ai_st := String(actor.get("ai_state", "lurk"))
			if float(actor.get("chain_delay", 0.0)) > 0.0:
				actor.chain_delay = float(actor.chain_delay) - delta
				if float(actor.chain_delay) <= 0.0 and ai_st == "lurk":
					_trigger_startle(actor, Vector2(actor.chain_target), false, on_zombie_startle)
					ai_st = "startle"
			var sees_player := (not player_dead and not player_safe_in_rv and same_floor and _can_zombie_see_player(actor, player_pos, player_lit, apt_st, apt_u))
			# Also allow zombies to target & kill alive NPCs on the same floor (with 0.75s lock hysteresis!)
			if _npc_mgr != null and not sees_player:
				var locked_id := String(actor.get("npc_target_id", ""))
				var lock_t := maxf(0.0, float(actor.get("npc_lock_t", 0.0)) - delta)
				actor["npc_lock_t"] = lock_t
				var cur_npc: NpcBase = _npc_mgr.get_target(locked_id) if not locked_id.is_empty() else null
				if cur_npc == null or not cur_npc.alive or absf(cur_npc.climb_z - float(actor.climb_z)) >= 16.0:
					cur_npc = null
					actor["npc_target_id"] = ""
					actor["npc_lock_t"] = 0.0
				var chal := _npc_mgr.find_nearest_alive_for_zombie(p_pos, float(actor.climb_z), 120.0)
				if not chal.is_empty():
					var chal_d := float(chal.dist)
					var cur_d := p_pos.distance_to(cur_npc.pos) if cur_npc != null else 9999.0
					if cur_npc == null or (lock_t <= 0.0 and chal_d < cur_d * 0.75):
						cur_npc = chal.npc
						actor["npc_target_id"] = String(chal.id)
						actor["npc_lock_t"] = 0.75
				if cur_npc != null and _can_melee_hit_player(p_pos, cur_npc.pos, apt_st, apt_u):
					actor.last_known_pos = cur_npc.pos
					actor.chase_mem_t = 3.2
					var nd := p_pos.distance_to(cur_npc.pos)
					if ai_st == "lurk" or ai_st == "investigate":
						_trigger_startle(actor, cur_npc.pos, false, on_zombie_startle)
						ai_st = "startle"
					if nd <= 13.5 and float(actor.get("atk_cd", 0.0)) <= 0.0:
						actor.atk_cd = 0.92
						_npc_mgr.apply_zombie_hit(cur_npc.id, 1, (cur_npc.pos - p_pos).normalized())
			if sees_player:
				actor.last_known_pos = player_pos
				actor.chase_mem_t = 5.8
				if ai_st == "lurk" or ai_st == "investigate":
					_trigger_startle(actor, player_pos, true, on_zombie_startle)
					ai_st = "startle"
			elif ai_st == "frenzy" and float(actor.chase_mem_t) <= 0.0:
				# Lost sight & heard no noise after memory expired -> transition to anxious investigation then calm down!
				ai_st = "investigate"
				actor.ai_state = "investigate"
				actor.state_t = 3.0

			# Close-range predatory pounce-sprint surge (< 68u with clear sight): accelerates furiously to tackle & bite!
			var is_lunging: bool = (ai_st == "frenzy" and sees_player and dist_p < 68.0 and not bool(actor.crawling))
			actor.lunging = is_lunging
			if is_lunging:
				chase_spd = 86.0

			if ai_st == "startle" or ai_st == "stumble":
				actor.state_t = maxf(0.0, float(actor.state_t) - delta)
				if float(actor.state_t) <= 0.0:
					var was_startle := (ai_st == "startle")
					ai_st = "frenzy" if (sees_player or float(actor.chase_mem_t) > 1.2) else "investigate"
					actor.ai_state = ai_st
					if was_startle and ai_st == "frenzy" and not actor.crawling:
						# Explosive Korean-cinema launch burst right out of the crouched shriek!
						var launch_v := (Vector2(actor.last_known_pos) - p_pos)
						var launch_dir := launch_v.normalized() if launch_v.length_squared() > 1.0 else Vector2.RIGHT.rotated(float(actor.angle))
						actor.vel = launch_dir * 48.0
						actor.squash = Vector2(0.84, 1.20)
						actor.lean = launch_dir * 2.2
					if ai_st == "investigate":
						actor.state_t = 3.2

			var bp := int(actor.get("breach_phase", 0))
			if ai_st == "startle" or ai_st == "stumble":
				# Frozen in 0.48s convulsive scream windup OR wall-slam recoil stumble!
				desired_vel = Vector2.ZERO
			elif apt_st >= 0 and block != null:
				# Inside Apartment Building (Stairwell OR Open Apartment): exact player-identical stage transitions & elevation!
				keep_in_shade = sun_active
				actor.sun_burn_t = maxf(0.0, float(actor.sun_burn_t) - delta * 2.5)
				var al := p_pos - block.origin
				var z_step := block.slice_step(0.85)
				var flight_x := al.x * block.flight_sign
				var y_f := block.flight_fraction(al.y)
				# UNCONDITIONAL stairwell stage transition (runs BEFORE chasing/bashing/climbing so zombies NEVER arrive at a landing with stale apt_stage and sink into the floor!)
				if apt_u == 0:
					if al.y <= block.flight_north and apt_st % 2 == 0:
						if flight_x < 0.0:
							apt_st = mini(block.top_stage, apt_st + 1)
						else:
							apt_st = maxi(1, apt_st - 1)
						actor.apt_stage = apt_st
					elif al.y >= block.flight_south and apt_st % 2 == 1:
						if flight_x >= 0.0:
							apt_st = mini(block.top_stage, apt_st + 1)
						else:
							apt_st = maxi(0, apt_st - 1)
						actor.apt_stage = apt_st
				var tgt_st := int(actor.apt_target_stage)
				var active_pursuit := (ai_st == "frenzy" or ai_st == "investigate") and float(actor.chase_mem_t) > 0.0
				var pursue_pos := player_pos if sees_player else Vector2(actor.last_known_pos)
				var pursue_spd := chase_spd if ai_st == "frenzy" else invest_spd
				if bp > 0 and ai_st == "investigate":
					desired_vel = _tick_breach_sweep(actor, delta, p_pos, invest_spd, apt_st, apt_u)
					if apt_u > 0 and block.units.has(apt_u):
						var f_ub := int(block.units[apt_u].floor)
						actor.climb_z = lerpf(float(actor.climb_z), block.floor_z_height(f_ub, 0.85), minf(1.0, delta * 14.0))
				elif apt_u > 0:
					if active_pursuit and same_floor and p_pos.distance_to(pursue_pos) < 130.0:
						var nav_tgt := pursue_pos
						if block.active_unit_id != apt_u and absf(al.x) > 26.0:
							nav_tgt = Vector2(block.units[apt_u].door_pos)
						var to_nav := nav_tgt - p_pos
						var nav_d := to_nav.length()
						if nav_d > 7.0:
							var pdir := _steer_around_obstacles(p_pos, to_nav, 5.5, apt_st, apt_u, actor)
							if _try_bash_blocking_destructible(actor, pdir, apt_st, on_destructible_hit):
								desired_vel = Vector2.ZERO
							else:
								desired_vel = _apply_zombie_gait(actor, pdir, pursue_spd, p_pos, nav_d, apt_st, apt_u, ai_st == "frenzy")
						else:
							desired_vel = Vector2.ZERO
							if ai_st == "investigate":
								actor.state_t = maxf(0.0, float(actor.state_t) - delta)
								if float(actor.state_t) <= 0.0:
									actor.ai_state = "lurk"
						if sees_player and dist_p < 11.5 and actor.atk_cd <= 0.0 and not player_immune and _can_melee_hit_player(p_pos, player_pos, apt_st, apt_u):
							actor.atk_cd = 1.1
							on_player_hit.call(12)
					else:
						desired_vel = Vector2.ZERO
					var f_u := int(block.units[apt_u].floor)
					actor.climb_z = lerpf(float(actor.climb_z), block.floor_z_height(f_u, 0.85), minf(1.0, delta * 14.0))
				elif active_pursuit and same_floor and p_pos.distance_to(pursue_pos) < 130.0:
					var nav_tgt2 := pursue_pos
					if block.active_unit_id > 0 and block.units.has(block.active_unit_id) and absf(al.x) < 24.0:
						var dp_target := Vector2(block.units[block.active_unit_id].door_pos)
						if p_pos.distance_to(dp_target) > 7.0:
							nav_tgt2 = dp_target
					var to_nav2 := nav_tgt2 - p_pos
					var nav_d2 := to_nav2.length()
					if nav_d2 > 7.0:
						var pdir2 := _steer_around_obstacles(p_pos, to_nav2, 5.5, apt_st, apt_u, actor)
						if _try_bash_blocking_destructible(actor, pdir2, apt_st, on_destructible_hit):
							desired_vel = Vector2.ZERO
						else:
							desired_vel = _apply_zombie_gait(actor, pdir2, pursue_spd, p_pos, nav_d2, apt_st, apt_u, ai_st == "frenzy")
					else:
						desired_vel = Vector2.ZERO
						if ai_st == "investigate":
							actor.state_t = maxf(0.0, float(actor.state_t) - delta)
							if float(actor.state_t) <= 0.0:
								actor.ai_state = "lurk"
					if sees_player and dist_p < 11.5 and actor.atk_cd <= 0.0 and not player_immune and _can_melee_hit_player(p_pos, player_pos, apt_st, apt_u):
						actor.atk_cd = 1.1
						on_player_hit.call(12)
				elif apt_st < tgt_st:
					# Global Orthogonal Landing U-Turn Rule (ZERO corner snagging on central railing y=-13..+33!):
					# Phase A: Cross landing horizontally to align with target flight lane (x=-12 or +12) at safe y (-24 or +44);
					# Phase B: Once aligned (|x - target_x| <= 5), walk straight along the flight!
					var wp_climb: Vector2
					if apt_st % 2 == 0:
						# South landing -> align to Left Flight (x = -12) at y = +44, then climb North to y = -24
						if absf(flight_x + 12.0) > 5.0 and al.y >= block.flight_south - 2.0:
							wp_climb = block.origin + Vector2(-12.0 * block.flight_sign, 44.0)
						else:
							wp_climb = block.origin + Vector2(-12.0 * block.flight_sign, -24.0)
					else:
						# North landing -> align to Right Flight (x = +12) at y = -24, then climb South to y = +44
						if absf(flight_x - 12.0) > 5.0 and al.y <= block.flight_north + 2.0:
							wp_climb = block.origin + Vector2(12.0 * block.flight_sign, -24.0)
						else:
							wp_climb = block.origin + Vector2(12.0 * block.flight_sign, 44.0)
					desired_vel = (wp_climb - p_pos).normalized() * (18.0 if actor.crawling else 36.0)
				else:
					var dark_spot := block.get_darkest_stairwell_spot(apt_st, int(actor.uid))
					var to_dark := dark_spot - p_pos
					desired_vel = to_dark.normalized() * 18.0 if to_dark.length() > 6.0 else Vector2.ZERO

				if apt_u == 0:
					# Exact player-identical staircase Z elevation — LOCK flat at landing Z inside doorway band (|x| >= 18) so zombies NEVER drop at doorway seams!
					var z_goal := float(apt_st * ApartmentBuildingSystem.HALF_SLICES) * z_step
					if absf(al.x) < 18.0 and al.y > block.flight_north and al.y < block.flight_south:
						var on_l := flight_x < 0.0
						if block._has_valid_flight(apt_st, on_l):
							if on_l:
								var bs := apt_st if (apt_st % 2 == 0) else (apt_st - 1)
								z_goal = lerpf(float(bs * 16) * z_step, float((bs + 1) * 16) * z_step, y_f)
							else:
								var bs := apt_st if (apt_st % 2 == 1) else (apt_st - 1)
								z_goal = lerpf(float(bs * 16) * z_step, float((bs + 1) * 16) * z_step, 1.0 - y_f)
					actor.climb_z = lerpf(float(actor.climb_z), z_goal, minf(1.0, delta * 14.0))
			elif sun_active:
				var in_bldg := _is_in_building_shelter(p_pos)
				var in_shade := in_bldg or _world.is_in_shadow(p_pos, sun_dir, _rv)
				if in_shade:
					# Safely hiding inside building or shadow: cool down, REFUSE to step into sunlight, STARE at player & prowl restlessly!
					keep_in_shade = true
					actor.sun_burn_t = maxf(0.0, float(actor.sun_burn_t) - delta * 2.2)
					actor.shade_target = Vector2.ZERO
					var p_in_shade := player_shaded
					if bp > 0 and ai_st == "investigate":
						desired_vel = _tick_breach_sweep(actor, delta, p_pos, invest_spd, apt_st, apt_u)
					elif not player_dead and not player_safe_in_rv and same_floor and dist_p < 110.0 and p_in_shade and _path_has_no_sun(p_pos, player_pos, sun_active, sun_dir) and (sees_player or float(actor.chase_mem_t) > 0.0):
						var sdir := _steer_around_obstacles(p_pos, to_player, 5.5, apt_st, apt_u, actor)
						if _try_bash_blocking_destructible(actor, sdir, apt_st, on_destructible_hit):
							desired_vel = Vector2.ZERO
						else:
							desired_vel = _apply_zombie_gait(actor, sdir, chase_spd, p_pos, dist_p, apt_st, apt_u, true)
						if same_floor and dist_p < 11.5 and actor.atk_cd <= 0.0 and not player_immune and _can_melee_hit_player(p_pos, player_pos, apt_st, apt_u):
							actor.atk_cd = 1.1
							on_player_hit.call(12)
					else:
						# Creepy shadow-stalking behavior: alternates between slow restless pacing inside the shadow/building
						# and ominous twitchy swaying pauses while staring dead at the player!
						actor.shade_pace_t = float(actor.shade_pace_t) - delta
						if float(actor.shade_pace_t) <= 0.0:
							actor.shade_pause = not bool(actor.shade_pause)
							if bool(actor.shade_pause):
								actor.shade_pace_t = randf_range(0.9, 1.8)
							else:
								actor.shade_pace_t = randf_range(1.2, 2.5)
								actor.shade_pace_dir = Vector2.RIGHT.rotated(randf_range(-PI, PI))
						if bool(actor.shade_pause):
							desired_vel = Vector2.ZERO
						else:
							desired_vel = Vector2(actor.shade_pace_dir) * (8.0 if actor.crawling else 14.0)
				else:
					# Exposed to daytime sunlight: PRIORITY 1 -> route into nearest enterable building shelter;
					# PRIORITY 2 (fallback) -> sprint to nearest outdoor shadow!
					burning_in_sun = true
					actor.shade_recalc_t = float(actor.shade_recalc_t) - delta
					if float(actor.shade_recalc_t) <= 0.0 or Vector2(actor.shade_target) == Vector2.ZERO:
						actor.shade_recalc_t = 0.45
						var sh := _find_nearest_building_shelter(p_pos)
						if not sh.is_empty():
							var app_p := Vector2(sh.approach)
							var door_p := Vector2(sh.door)
							var in_p := Vector2(sh.inside) + Vector2(float((int(actor.uid) % 5) - 2) * 3.0, float(((int(actor.uid) / 5) % 3) - 1) * 3.5)
							if p_pos.distance_to(door_p) <= 22.0 or (absf(p_pos.x - door_p.x) <= 16.0 and p_pos.y <= app_p.y + 4.0 and p_pos.y >= in_p.y):
								actor.shade_target = in_p
							elif p_pos.distance_to(app_p) <= 20.0:
								actor.shade_target = door_p
							else:
								actor.shade_target = app_p
						else:
							actor.shade_target = _world.find_nearest_shadow_spot(p_pos, sun_dir, _rv)
					var to_shade := Vector2(actor.shade_target) - p_pos
					var raw_dir := to_shade.normalized() if to_shade.length_squared() > 16.0 else Vector2(actor.wander_dir)
					var run_dir := _steer_around_obstacles(p_pos, raw_dir, 5.5)
					# Erratic agonized stumble zig-zag while running & burning!
					var perp := Vector2(-run_dir.y, run_dir.x)
					var agony_sway := sin(float(actor.anim_t) * 2.4 + float(actor.uid)) * 16.0
					desired_vel = run_dir * (28.0 if actor.crawling else 66.0) + perp * agony_sway

					# 10-second progressive sulfuric-acid solar corrosion (Stage 0 -> 1 -> 2 -> White Skeleton)!
					actor.sun_burn_t = float(actor.sun_burn_t) + delta
					actor.burn_fx_t = float(actor.burn_fx_t) - delta
					actor.burn_dmg_t = float(actor.burn_dmg_t) - delta
					var burn_k := clampf(float(actor.sun_burn_t) / 10.0, 0.0, 1.0)
					if float(actor.burn_fx_t) <= 0.0:
						actor.burn_fx_t = lerpf(0.20, 0.06, burn_k)
						if on_sun_burn_fx.is_valid():
							on_sun_burn_fx.call(p_pos, false)
					if float(actor.burn_dmg_t) <= 0.0:
						actor.burn_dmg_t = 1.6
						actor.flash = 0.48
						actor.squash = Vector2(1.22, 0.80)

					# Stage 1 (~3.3s): skin blistering & first ribs/jawbone corroding through
					if int(actor.burn_stage) < 1 and float(actor.sun_burn_t) >= 3.3:
						actor.burn_stage = 1
						actor.tex = WorldData.TEX_ZOMBIE_BURN_1
						actor.flash = 0.72
						actor.squash = Vector2(1.26, 0.78)
						if on_sun_burn_fx.is_valid():
							on_sun_burn_fx.call(p_pos, false)
					# Stage 2 (~6.6s): heavy acid dissolution, skull & ribcage mostly exposed
					elif int(actor.burn_stage) < 2 and float(actor.sun_burn_t) >= 6.6:
						actor.burn_stage = 2
						actor.tex = WorldData.TEX_ZOMBIE_BURN_2
						actor.flash = 0.82
						actor.squash = Vector2(1.28, 0.75)
						if on_sun_burn_fx.is_valid():
							on_sun_burn_fx.call(p_pos, false)
					# Stage 3 (10.0s): flesh completely melted away -> collapses as bleached WHITE SKELETON!
					elif float(actor.sun_burn_t) >= 10.0:
						actor.burn_stage = 3
						actor.skeleton = true
						actor.tex = WorldData.TEX_ZOMBIE_SKELETON
						actor.hp = 0
						actor.fallen = true
						actor.fall_t = 0.0
						actor.fall_dir = Vector2.RIGHT.rotated(actor.angle)
						actor.flash = 1.0
						actor.squash = Vector2(1.30, 0.72)
						if on_sun_burn_fx.is_valid():
							on_sun_burn_fx.call(p_pos, true)
						continue
			else:
				actor.sun_burn_t = maxf(0.0, float(actor.sun_burn_t) - delta * 3.0)
				var night_pursuit := (ai_st == "frenzy" or ai_st == "investigate") and float(actor.chase_mem_t) > 0.0
				if bp > 0 and ai_st == "investigate":
					desired_vel = _tick_breach_sweep(actor, delta, p_pos, invest_spd, apt_st, apt_u)
				elif night_pursuit and not player_dead and not player_safe_in_rv:
					var n_tgt := player_pos if sees_player else Vector2(actor.last_known_pos)
					var to_n := n_tgt - p_pos
					var nd_len := to_n.length()
					if nd_len > 8.0:
						var ndir := _steer_around_obstacles(p_pos, to_n, 5.5, apt_st, apt_u, actor)
						if _try_bash_blocking_destructible(actor, ndir, apt_st, on_destructible_hit):
							desired_vel = Vector2.ZERO
						else:
							desired_vel = _apply_zombie_gait(actor, ndir, chase_spd if ai_st == "frenzy" else invest_spd, p_pos, nd_len, apt_st, apt_u, ai_st == "frenzy")
					else:
						desired_vel = Vector2.ZERO
						if ai_st == "investigate":
							actor.state_t = maxf(0.0, float(actor.state_t) - delta)
							if float(actor.state_t) <= 0.0:
								actor.ai_state = "lurk"
					if sees_player and dist_p < 11.5 and actor.atk_cd <= 0.0 and not player_immune and _can_melee_hit_player(p_pos, player_pos, apt_st, apt_u):
						actor.atk_cd = 1.1
						on_player_hit.call(12)
				else:
					actor.wander_t -= delta
					if actor.wander_t <= 0.0:
						actor.wander_t = randf_range(1.4, 3.8)
						actor.wander_dir = Vector2.RIGHT.rotated(randf_range(-PI, PI))
					desired_vel = actor.wander_dir * (10.0 if actor.crawling else 14.0)
			# Crawling or dismembered zombies leave a continuous bloody trail!
			if actor.crawling or actor.missing_arm:
				actor.bleed_t -= delta
				if actor.bleed_t <= 0.0 and on_blood_drip.is_valid():
					actor.bleed_t = 0.22 if actor.crawling else 0.45
					on_blood_drip.call(actor.pos)
			# Periodic dark-room auditory cue (footsteps/raspy breathing when zombie is near player on same floor!)
			if on_zombie_dark_sound.is_valid() and same_floor and dist_p < 165.0:
				actor.dark_snd_t = float(actor.get("dark_snd_t", 1.2)) - delta
				if float(actor.dark_snd_t) <= 0.0:
					var frantic := (ai_st == "frenzy")
					var moving := desired_vel.length_squared() > 64.0
					actor.dark_snd_t = randf_range(0.42, 0.62) if frantic else (randf_range(0.75, 1.10) if moving else randf_range(1.60, 2.50))
					if moving or ai_st == "lurk":
						on_zombie_dark_sound.call(actor.pos, float(actor.climb_z), frantic)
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

		# 3. World War Z Vertical Zombie-Pile / Climbing (outdoor upright zombies only; apartment zombies use staircase Z!)
		# Reserve headroom one neighbour before piling starts. Keep it through
		# brief gaps in the crowd, without changing movement or climb rules.
		if apt_st<0 and local_zombies>=2:
			climb_reserve_time=2.0
		var scrambling := false
		if apt_st >= 0:
			actor.lean = actor.lean.lerp(Vector2.ZERO, minf(1.0, delta * 8.0))
		elif actor.infected and not actor.crawling and local_zombies >= 3:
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

		# Predatory momentum drift: during close-range lunge sprint or high-speed frenzy, turning inertia is heavy (vel_rate = 2.3)
		# so when the player sidesteps/turns, the zombie overshoots to one side, skids/decelerates, and whips back!
		var cur_ai := String(actor.get("ai_state", "lurk"))
		var cur_spd := Vector2(actor.vel).length()
		var is_lunging_now := bool(actor.get("lunging", false))
		var skidding := false
		var vel_rate := 7.5
		if actor.infected and cur_ai == "startle":
			vel_rate = 16.0
		elif actor.infected and cur_ai == "stumble":
			vel_rate = 4.5
		elif actor.infected and cur_ai == "frenzy":
			if is_lunging_now or cur_spd > 52.0:
				vel_rate = 2.35
				if cur_spd > 44.0 and desired_vel.length_squared() > 16.0:
					if Vector2(actor.vel).normalized().dot(desired_vel.normalized()) < 0.35:
						# Player sidestepped! Zombie skids/overshoots past on inertia and decelerates before turning back!
						skidding = true
						vel_rate = 2.15
						desired_vel *= 0.45
			else:
				vel_rate = 4.6
		var unstick_t := maxf(0.0, float(actor.get("unstick_t", 0.0)) - delta)
		actor["unstick_t"] = unstick_t
		if unstick_t > 0.0 and actor.infected and cur_ai != "startle" and cur_ai != "stumble":
			var ed: Vector2 = actor.get("unstick_dir", Vector2.ZERO)
			if ed.length_squared() > 0.01:
				desired_vel = ed.normalized() * maxf(desired_vel.length(), 38.0)
		actor.vel = actor.vel.lerp(desired_vel + sep, minf(1.0, delta * vel_rate))
		var step: Vector2 = actor.vel * delta
		var blocked_x := false
		var blocked_y := false
		var nx: Vector2 = p_pos + Vector2(step.x, 0.0)
		if not _blocked_for_npc(nx, 5.5, apt_st, apt_u) and ((not keep_in_shade) or apt_st >= 0 or _is_in_building_shelter(nx) or _world.is_in_shadow(nx, sun_dir, _rv)):
			actor.pos.x += step.x
		else:
			blocked_x = true
		var ny: Vector2 = Vector2(actor.pos) + Vector2(0.0, step.y)
		if not _blocked_for_npc(ny, 5.5, apt_st, apt_u) and ((not keep_in_shade) or apt_st >= 0 or _is_in_building_shelter(ny) or _world.is_in_shadow(ny, sun_dir, _rv)):
			actor.pos.y += step.y
		else:
			blocked_y = true
		if blocked_x or blocked_y:
			actor.wander_dir = -actor.wander_dir
			actor.shade_pace_dir = -Vector2(actor.shade_pace_dir)
			# Progress-based stuck recovery: if zombie presses against a wall/corner for 0.45s,
			# flip detour side and commit to the clearest open escape direction for 0.85s!
			if actor.infected and desired_vel.length() > 10.0 and cur_ai != "stumble":
				var moved := Vector2(actor.pos).distance_to(p_pos)
				if moved < 14.0 * delta:
					actor["stuck_t"] = float(actor.get("stuck_t", 0.0)) + delta
					if float(actor["stuck_t"]) >= 0.45:
						actor["stuck_t"] = 0.0
						var cur_side := float(actor.get("steer_side", 1.0))
						actor["steer_side"] = -cur_side
						var base_d := desired_vel.normalized()
						var esc_best := base_d.rotated(-cur_side * 1.57)
						var esc_score := -1.0
						for k in 8:
							var cand := Vector2.RIGHT.rotated(float(k) * (TAU / 8.0))
							if _blocked_for_npc(Vector2(actor.pos) + cand * 9.0, 5.5, apt_st, apt_u):
								continue
							var open_len := 1.0
							if not _blocked_for_npc(Vector2(actor.pos) + cand * 18.0, 5.5, apt_st, apt_u):
								open_len = 2.0
							if not _blocked_for_npc(Vector2(actor.pos) + cand * 28.0, 5.5, apt_st, apt_u):
								open_len = 3.0
							var sc_v := open_len + maxf(0.0, cand.dot(base_d)) * 0.45
							if sc_v > esc_score:
								esc_score = sc_v
								esc_best = cand
						actor["unstick_dir"] = esc_best
						actor["unstick_t"] = 0.85
				else:
					actor["stuck_t"] = maxf(0.0, float(actor.get("stuck_t", 0.0)) - delta * 2.0)
			var impact_spd := 0.0
			if blocked_x:
				impact_spd = maxf(impact_spd, absf(float(actor.vel.x)))
			if blocked_y:
				impact_spd = maxf(impact_spd, absf(float(actor.vel.y)))
			# High-Speed Wall-Slam Concussion Stun (1.0s dazed delay whenever slamming into a wall at > 42u/s perpendicular speed!)
			if actor.infected and impact_spd > 42.0 and float(actor.get("slam_cd", 0.0)) <= 0.0 and not actor.crawling:
				var slam_dir: Vector2 = Vector2(actor.vel).normalized()
				actor.bash_cd = 0.0
				if not _try_bash_blocking_destructible(actor, slam_dir, apt_st, on_destructible_hit):
					actor.ai_state = "stumble"
					actor.lunging = false
					actor.state_t = 1.0
					actor.slam_cd = 1.6
					actor.vel = -slam_dir * 28.0
					actor.squash = Vector2(1.32, 0.70)
					actor.lean = -slam_dir * 2.2
					if on_wall_slam.is_valid():
						on_wall_slam.call(p_pos, float(actor.climb_z), slam_dir)
			else:
				# Smoothly slide along walls on low-angle grazing contact!
				if blocked_x:
					actor.vel.x = 0.0
				if blocked_y:
					actor.vel.y = 0.0

		var spd: float = actor.vel.length()
		cur_ai = String(actor.get("ai_state", "lurk"))
		if actor.infected and cur_ai == "startle":
			# Authentic 3-Phase Korean-Cinema Spotting Reaction (Train to Busan / Kingdom):
			# NO cartoonish sinusoidal wobble — discrete horror beat -> bone-snap arch-back shriek -> coiled lunge!
			var tgt_vec := Vector2(actor.last_known_pos) - p_pos
			var tgt_ang := tgt_vec.angle() if tgt_vec.length_squared() > 1.0 else float(actor.angle)
			var tgt_dir := Vector2.RIGHT.rotated(tgt_ang)
			var side_dir := Vector2(-tgt_dir.y, tgt_dir.x)
			var sd := float(actor.get("startle_side", 1.0))
			var dur := maxf(0.1, float(actor.get("state_dur", 0.48)))
			var p := clampf(1.0 - float(actor.state_t) / dur, 0.0, 1.0)
			if p < 0.24:
				# Phase 1 (0.00..0.24): Dead-stop freeze! Feet stay planted at old angle while upper torso/head SNAPS to lock onto player!
				var k1 := clampf(p / 0.14, 0.0, 1.0)
				var snap_over := sin(k1 * PI) * 0.22 * sd
				actor.upper_angle = tgt_ang + snap_over
				actor.spacing = lerpf(float(actor.spacing), 1.05, minf(1.0, delta * 26.0))
				actor.lean = side_dir * (0.48 * sd * k1)
				actor.row = 9 if actor.missing_arm else 0
			elif p < 0.72:
				# Phase 2 (0.24..0.72): Bone-cracking stepped contortion + arched-back feral shriek!
				var k2 := (p - 0.24) / 0.48
				actor.angle = lerp_angle(float(actor.angle), tgt_ang, minf(1.0, delta * 9.0))
				# Discrete 3-step jagged neck/shoulder crack (NOT smooth sine!)
				var step_idx := int(floor(k2 * 3.0))
				var crack_ang := (0.28 * sd) if (step_idx == 0) else ((-0.24 * sd) if (step_idx == 1) else (0.14 * sd))
				actor.upper_angle = tgt_ang + crack_ang
				# Arch backward while screaming, then compress height into predator coil
				var arch_back := sin(k2 * PI) * 1.75
				actor.lean = -tgt_dir * arch_back + side_dir * (crack_ang * 2.2)
				actor.spacing = lerpf(float(actor.spacing), lerpf(1.04, 0.78, k2), minf(1.0, delta * 22.0))
				actor.row = 9 if actor.missing_arm else 0
			else:
				# Phase 3 (0.72..1.00): Violent forward crouch-coil leaning into the explosive sprint lunge!
				var k3 := (p - 0.72) / 0.28
				actor.angle = lerp_angle(float(actor.angle), tgt_ang, minf(1.0, delta * 22.0))
				actor.upper_angle = tgt_ang
				actor.lean = tgt_dir * lerpf(-0.3, 2.25, k3 * k3)
				actor.spacing = lerpf(float(actor.spacing), 0.79, minf(1.0, delta * 24.0))
				actor.row = (10 if actor.missing_arm else 1) if k3 > 0.45 else (9 if actor.missing_arm else 0)
		elif actor.infected and cur_ai == "stumble":
			# 1.0s Wall-Slam Concussion Stun: dazed stagger, wobbling head, hunched recovery!
			actor.anim_t += delta * 7.5
			actor.row = 21
			actor.spacing = lerpf(float(actor.spacing), 0.78, minf(1.0, delta * 14.0))
			actor.upper_angle = float(actor.angle) + sin(float(actor.anim_t) * 2.2 + float(actor.uid)) * 0.34
		elif actor.infected and cur_ai == "frenzy" and (is_lunging_now or skidding) and not actor.crawling and spd > 12.0:
			# Ferocious Close-Range Pounce-Bite Sprint OR High-Speed Drift-Braking Skid!
			var vdir: Vector2 = actor.vel.normalized()
			actor.angle = lerp_angle(float(actor.angle), vdir.angle(), minf(1.0, delta * 11.0))
			var bite_ang := to_player.angle() if dist_p > 1.0 else vdir.angle()
			actor.upper_angle = lerp_angle(float(actor.upper_angle), bite_ang, minf(1.0, delta * 16.0))
			if skidding:
				# Braking/skidding lean backward against momentum as zombie fights inertia to turn back!
				actor.lean = actor.lean.lerp(-vdir * 1.65, minf(1.0, delta * 12.0))
				actor.spacing = lerpf(float(actor.spacing), 0.84, minf(1.0, delta * 12.0))
			else:
				# Deep forward predatory pounce-bite lean (feels like it's throwing its whole body to tackle & bite!)
				actor.lean = actor.lean.lerp(vdir * 2.35, minf(1.0, delta * 14.0))
				actor.spacing = lerpf(float(actor.spacing), 0.79, minf(1.0, delta * 14.0))
			actor.anim_t += delta * (6.2 + spd * 0.14)
			var base_row := 9 if actor.missing_arm else 1
			actor.row = base_row + (int(floor(actor.anim_t)) % 8)
		elif actor.infected and cur_ai == "investigate" and not actor.crawling:
			# Cautious Room-Sweep & Head-Scanning (sweeps head & directional green glow left/right!)
			# + Terrifying False-Alarm Phantom Lunge posture when lunging at an empty shadow!
			var feint_active := float(actor.get("breach_feint_t", 0.0)) > 0.0
			var pause_active := float(actor.get("breach_pause_t", 0.0)) > 0.0
			var gt := float(actor.get("gait_t", 0.0)) + float(actor.uid) * 1.7
			if feint_active and spd > 10.0:
				var fdir: Vector2 = actor.vel.normalized()
				actor.angle = lerp_angle(float(actor.angle), fdir.angle(), minf(1.0, delta * 14.0))
				actor.upper_angle = lerp_angle(float(actor.upper_angle), fdir.angle(), minf(1.0, delta * 18.0))
				actor.lean = actor.lean.lerp(fdir * 2.15, minf(1.0, delta * 15.0))
				actor.spacing = lerpf(float(actor.spacing), 0.80, minf(1.0, delta * 15.0))
				actor.anim_t += delta * (6.8 + spd * 0.14)
				var base_row := 9 if actor.missing_arm else 1
				actor.row = base_row + (int(floor(actor.anim_t)) % 8)
			else:
				if spd > 4.0:
					actor.angle = lerp_angle(float(actor.angle), actor.vel.angle(), minf(1.0, delta * 9.0))
					actor.anim_t += delta * (4.2 + spd * 0.11)
					var base_row := 9 if actor.missing_arm else 1
					actor.row = base_row + (int(floor(actor.anim_t)) % 8)
				else:
					actor.row = 9 if actor.missing_arm else 0
				# Active left-right head-scanning (sharper & wider right after a false-alarm lunge!)
				var scan_spd := 4.4 if pause_active else 2.2
				var scan_amp := 1.15 if pause_active else 0.92
				var head_scan := sin(gt * scan_spd) * scan_amp + sin(gt * (scan_spd * 2.1)) * 0.18
				actor.upper_angle = lerp_angle(float(actor.upper_angle), float(actor.angle) + head_scan, minf(1.0, delta * 10.0))
				actor.spacing = lerpf(float(actor.spacing), 0.94, minf(1.0, delta * 8.0))
				actor.lean = actor.lean.lerp(Vector2.RIGHT.rotated(float(actor.upper_angle)) * 0.45, minf(1.0, delta * 8.0))
		elif actor.infected and actor.crawling:
			# Smooth 4-frame frantic ground crawling animation (rows 17..20)!
			if spd > 2.0:
				actor.angle = lerp_angle(actor.angle, actor.vel.angle(), minf(1.0, delta * 9.0))
				actor.anim_t += delta * (4.2 + spd * 0.16)
			actor.upper_angle = actor.angle
			actor.row = 17 + (int(floor(actor.anim_t)) % 4)
		elif burning_in_sun:
			# Agonized, convulsive running & writhing while acid-burning in sunlight!
			var face_dir: Vector2 = actor.vel if spd > 2.0 else Vector2.RIGHT.rotated(actor.angle)
			actor.angle = lerp_angle(actor.angle, face_dir.angle(), minf(1.0, delta * 12.0))
			actor.anim_t += delta * (7.5 + spd * 0.14)
			var agony_t: float = float(actor.anim_t) + float(actor.uid) * 1.3
			actor.upper_angle = float(actor.angle) + sin(agony_t * 3.2) * 0.52
			actor.spacing = lerpf(float(actor.spacing), 0.87 + 0.06 * sin(agony_t * 4.5), minf(1.0, delta * 12.0))
			var writhing_lean := Vector2(-face_dir.y, face_dir.x).normalized() * (sin(agony_t * 2.8) * 1.45)
			actor.lean = actor.lean.lerp(writhing_lean + face_dir.normalized() * 0.85, minf(1.0, delta * 12.0))
			var base_row := 9 if actor.missing_arm else 1
			actor.row = base_row + (int(floor(actor.anim_t)) % 8)
		elif keep_in_shade:
			# Creepy shadow-stalking idle & pacing: locks gaze dead onto the player with eerie head-twitching!
			var gaze_ang := to_player.angle() if dist_p > 1.0 else float(actor.angle)
			actor.anim_t += delta * (3.2 + spd * 0.14)
			var tt := float(actor.anim_t) + float(actor.uid) * 2.1
			# Periodic sudden spasmodic horror head-twitch while staring at the player!
			var twitch_burst := pow(maxf(0.0, sin(tt * 0.7)), 6.0)
			var head_jitter := sin(tt * 24.0) * 0.24 * twitch_burst + sin(tt * 1.6) * 0.09
			actor.upper_angle = lerp_angle(float(actor.upper_angle), gaze_ang + head_jitter, minf(1.0, delta * 14.0))
			actor.spacing = lerpf(float(actor.spacing), 0.94 + 0.03 * sin(tt * 2.0), minf(1.0, delta * 8.0))
			var stalk_dir := to_player.normalized() if dist_p > 1.0 else Vector2.RIGHT.rotated(actor.angle)
			actor.lean = actor.lean.lerp(stalk_dir * (0.65 + 0.35 * sin(tt * 1.8)), minf(1.0, delta * 8.0))
			if spd > 4.0:
				actor.angle = lerp_angle(actor.angle, actor.vel.angle(), minf(1.0, delta * 8.0))
				var base_row := 9 if actor.missing_arm else 1
				actor.row = base_row + (int(floor(actor.anim_t)) % 8)
			else:
				actor.angle = lerp_angle(actor.angle, gaze_ang, minf(1.0, delta * 6.0))
				# Subtle restless horror sway between idle and step frames instead of frozen statue!
				actor.row = (9 if actor.missing_arm else 0) if (int(floor(tt * 1.2)) % 3 != 0) else (10 if actor.missing_arm else 1)
		elif spd > 5.0 or scrambling:
			var face_dir: Vector2 = to_player if (scrambling and dist_p > 1.0) else actor.vel
			actor.angle = lerp_angle(actor.angle, face_dir.angle(), minf(1.0, delta * 10.0))
			actor.upper_angle = actor.angle
			actor.spacing = lerpf(float(actor.spacing), 1.0, minf(1.0, delta * 8.0))
			var anim_mult := 1.65 if scrambling else 1.0
			actor.anim_t += delta * (4.8 + spd * 0.11) * anim_mult
			var base_row := 9 if (actor.infected and actor.missing_arm) else 1
			actor.row = base_row + (int(floor(actor.anim_t)) % 8)
		else:
			actor.upper_angle = actor.angle
			actor.spacing = lerpf(float(actor.spacing), 1.0, minf(1.0, delta * 8.0))
			actor.row = 9 if (actor.infected and actor.missing_arm) else 0
