class_name NpcBase
extends RefCounted

## Reusable Korean-zombie-cinema NPC base class with modular capability flags
## and an 8-state Priority Selector Behavior Tree hardened with hysteresis & cooldowns.
## - Immune to player damage (`immune_to_player = true`).
## - Killable by zombies (`can_die = true`).
## - 120Hz safe: AI decisions throttled at 0.10s; movement/animation smoothly interpolated per frame.

enum State {
	DEAD,
	STARTLE,
	SHOOT,
	FLEE,
	HIDE,
	INTERACT,
	SEARCH,
	IDLE,
}

# Identity & distinct appearance (same 12x12x24 base silhouette as player)
var id: String = "npc_base"
var display_name: String = "幸存者"
var tex: Texture2D = WorldData.TEX_OUTFITS[1]
var outfit_idx: int = 1
var height_scale: float = 1.0
var body_scale: float = 1.0
var radius: float = 4.5

# Spatial & physics state
var pos: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var angle: float = 0.0
var climb_z: float = 0.0
var apt_floor: int = 0
var apt_unit: int = 0
var apt_room: String = ""
var home_rect: Rect2 = Rect2()
var hide_spot: Vector2 = Vector2.ZERO
var search_points: Array[Vector2] = []
var door_pos: Vector2 = Vector2.ZERO
var door_kind: String = ""  # "barber" | ""

# Vitals & human emotional state
var max_hp: int = 6
var hp: int = 6
var alive: bool = true
var immune_to_player: bool = true
var courage: float = 0.50         # 0.0 timid -> 1.0 bold
var panic: float = 0.0            # 0.0 calm -> 1.0 terror
var stamina: float = 1.0          # 0.0 exhausted -> 1.0 fresh
var walk_speed: float = 30.0
var run_speed: float = 64.0
var anim_t: float = 0.0
var row: int = 0
var fall_t: float = 0.0
var fall_dir: Vector2 = Vector2.RIGHT
var hit_flash: float = 0.0
var lean_vec: Vector2 = Vector2.ZERO
var squash: Vector2 = Vector2.ONE
var startle_bubble_t: float = 0.0  # Brief crisp visual shock cue (no bulky UI)

# Modular capability flags (subclasses enable only what they need!)
var can_move: bool = true
var can_run: bool = true
var can_startle: bool = true
var can_hide: bool = true
var can_interact: bool = true
var can_search: bool = true
var can_shoot: bool = false
var can_die: bool = true

# Behavior Tree internal memory & anti-oscillation timers (Codex-verified constants)
const DETECT_RADIUS := 110.0
const RELEASE_RADIUS := 150.0
const VIS_GRACE_SEC := 0.80
const STARTLE_REARM_SEC := 2.00
const FLEE_COMMIT_SEC := 0.80
const SHOOT_COMMIT_SEC := 0.50
const SHOOT_MIN_DIST := 0.0
const SHOOT_BREAK_DIST := 78.0
const SHOOT_MAX_DIST := 68.0
const SHOOT_CD_SEC := 0.72
const MAX_BURST_SHOTS := 6
const BURST_REST_SEC := 30.0
const DOOR_CLOSE_CLEAR_DIST := 6.0
const DOOR_RETRY_BLOCK_SEC := 0.60
const DOOR_RETRY_COOLDOWN_SEC := 1.50
const SEARCH_CLEAR_SEC := 2.00
const DECISION_INTERVAL := 0.10

var state: State = State.IDLE
var _decision_cd: float = 0.0
var _threat_pos: Vector2 = Vector2.ZERO
var _threat_dist: float = 9999.0
var _threat_visible: bool = false
var _vis_grace_t: float = 0.0
var _clear_t: float = 5.0
var _startle_t: float = 0.0
var _startle_armed: bool = true
var _commit_t: float = 0.0
var _shoot_cd: float = 0.0
var _burst_shots: int = 0
var _shoot_rest_t: float = 0.0
var _door_retry_cd: float = 0.0
var _door_block_t: float = 0.0
var _door_closed_this_cross: bool = false
var _search_idx: int = 0
var _search_dwell_t: float = 0.0
var _wander_target: Vector2 = Vector2.ZERO
var _wander_wait_t: float = 0.0
var _noise_cd: float = 0.0
var _last_heard_threat_t: float = 99.0


func get_state_name() -> String:
	match state:
		State.DEAD: return "dead"
		State.STARTLE: return "startle"
		State.SHOOT: return "shoot"
		State.FLEE: return "flee"
		State.HIDE: return "hide"
		State.INTERACT: return "interact"
		State.SEARCH: return "search"
		_: return "idle"


func take_player_damage(_dmg: int) -> bool:
	# Hard rule: NPCs can NEVER be killed or damaged by the player.
	if immune_to_player:
		return false
	return false


func take_zombie_damage(dmg: int, imp_dir: Vector2) -> bool:
	if not alive or not can_die:
		return false
	hp = maxi(0, hp - maxi(1, dmg))
	hit_flash = 1.0
	squash = Vector2(1.18, 0.84)
	panic = 1.0
	_threat_pos = pos - imp_dir.normalized() * 14.0
	_clear_t = 0.0
	if hp <= 0:
		alive = false
		state = State.DEAD
		vel = Vector2.ZERO
		fall_t = 0.0
		fall_dir = imp_dir.normalized() if imp_dir.length_squared() > 0.01 else Vector2.RIGHT
		row = 14
		return true
	# Brief shove on non-lethal bite
	vel += imp_dir.normalized() * 34.0
	return false


func notify_noise(noise_pos: Vector2, noise_rad: float, source_z: float, from_self: bool = false) -> void:
	if not alive or from_self:
		return
	if absf(source_z - climb_z) > 16.0:
		return
	var d := pos.distance_to(noise_pos)
	if d <= noise_rad:
		_threat_pos = noise_pos
		_last_heard_threat_t = 0.0
		_clear_t = 0.0
		var loudness := clampf(1.0 - d / maxf(1.0, noise_rad), 0.15, 1.0)
		panic = clampf(panic + loudness * lerpf(0.65, 0.35, courage), 0.0, 1.0)
		if can_startle and _startle_armed and state != State.STARTLE and state != State.SHOOT:
			_enter_startle()


func _enter_startle() -> void:
	state = State.STARTLE
	_startle_armed = false
	_startle_t = randf_range(lerpf(0.65, 0.45, courage), lerpf(1.05, 0.72, courage))
	startle_bubble_t = _startle_t + 0.35
	panic = clampf(maxf(panic, 0.78), 0.0, 1.0)
	_commit_t = _startle_t


func _step_behavior_tree(ctx: Dictionary) -> void:
	if not alive:
		state = State.DEAD
		return

	# Sense nearest zombie on the same floor
	var z_info: Dictionary = ctx.nearest_zombie
	var found_z := not z_info.is_empty()
	if found_z:
		var zp: Vector2 = z_info.pos
		var zd := float(z_info.dist)
		var has_los := bool(z_info.has_los)
		var trigger_r := RELEASE_RADIUS if _threat_visible else DETECT_RADIUS
		if has_los and zd <= trigger_r:
			_threat_pos = zp
			_threat_dist = zd
			_threat_visible = true
			_vis_grace_t = VIS_GRACE_SEC
			_clear_t = 0.0
		elif _threat_visible and _vis_grace_t > 0.0:
			_threat_pos = zp
			_threat_dist = zd
		else:
			_threat_visible = false
			_threat_dist = 9999.0
	else:
		if _threat_visible and _vis_grace_t <= 0.0:
			_threat_visible = false
			_threat_dist = 9999.0

	if not _threat_visible and _last_heard_threat_t > 1.2:
		_clear_t += DECISION_INTERVAL
	else:
		_clear_t = 0.0

	# Rearm startle ONLY after 2.0s continuously clear (prevents loop!)
	if not _startle_armed and _clear_t >= STARTLE_REARM_SEC:
		_startle_armed = true

	# Decay panic calmly when safe (faster indoors with door closed)
	var door_is_open: bool = bool(ctx.door_open)
	if not _threat_visible and _clear_t > 1.0:
		var calm_rate := 0.14 if (not door_is_open and home_rect.has_point(pos)) else 0.07
		panic = maxf(0.0, panic - calm_rate * DECISION_INTERVAL)

	# ── Priority 1: DEAD ──
	if can_die and hp <= 0:
		state = State.DEAD
		return

	# ── Priority 2: STARTLE (freeze/flinch on fresh threat entry, never loops!) ──
	if can_startle and state == State.STARTLE and _startle_t > 0.0:
		return
	if can_startle and _threat_visible and _startle_armed:
		_enter_startle()
		if ctx.emit_noise is Callable:
			ctx.emit_noise.call(pos, 62.0, climb_z, false)
		return

	# Respect committed flee/shoot window to prevent frame-by-frame thrashing
	if _commit_t > 0.0 and (state == State.FLEE or state == State.SHOOT):
		if state == State.SHOOT and (_shoot_rest_t <= 0.0 and _threat_visible and _threat_dist <= SHOOT_BREAK_DIST and can_shoot):
			return
		if state == State.FLEE and can_run and stamina > 0.08:
			return

	# ── Priority 3: COMBAT_SHOOT (close range ONLY; 6 shots max then 30s rest!) ──
	if can_shoot and _shoot_rest_t <= 0.0 and _threat_visible and _threat_dist >= SHOOT_MIN_DIST and _threat_dist <= SHOOT_MAX_DIST:
		if state != State.SHOOT:
			state = State.SHOOT
			_commit_t = SHOOT_COMMIT_SEC
		return

	# ── Priority 4: FLEE (panicked sprint away from threat) ──
	if can_run and panic >= 0.55 and _threat_visible and stamina > 0.10:
		if state != State.FLEE:
			state = State.FLEE
			_commit_t = FLEE_COMMIT_SEC
		return

	# ── Priority 5: HIDE (crouch/cower in dark corner away from threat & door) ──
	if can_hide and (panic >= 0.35 or (_clear_t < 4.0 and not _threat_visible)):
		state = State.HIDE
		return

	# ── Priority 6: INTERACT (close open door once safe & clear of doorway) ──
	if can_interact and door_is_open and _door_retry_cd <= 0.0 and not _threat_visible and panic < 0.35:
		if door_pos != Vector2.ZERO and pos.distance_to(door_pos) >= DOOR_CLOSE_CLEAR_DIST and not _door_closed_this_cross:
			state = State.INTERACT
			return
	elif not door_is_open:
		_door_closed_this_cross = false

	# ── Priority 7: SEARCH (safe-only inspection of room points) ──
	if can_search and panic < 0.25 and _clear_t >= SEARCH_CLEAR_SEC and not search_points.is_empty():
		state = State.SEARCH
		return

	# ── Priority 8: IDLE / WANDER ──
	state = State.IDLE


func tick(delta: float, ctx: Dictionary) -> void:
	var dt := minf(delta, 0.05)
	hit_flash = maxf(0.0, hit_flash - dt * 5.0)
	startle_bubble_t = maxf(0.0, startle_bubble_t - dt)
	_vis_grace_t = maxf(0.0, _vis_grace_t - dt)
	_startle_t = maxf(0.0, _startle_t - dt)
	_commit_t = maxf(0.0, _commit_t - dt)
	_shoot_cd = maxf(0.0, _shoot_cd - dt)
	_shoot_rest_t = maxf(0.0, _shoot_rest_t - dt)
	_door_retry_cd = maxf(0.0, _door_retry_cd - dt)
	_noise_cd = maxf(0.0, _noise_cd - dt)
	_last_heard_threat_t += dt
	squash = squash.lerp(Vector2.ONE, minf(1.0, dt * 10.0))

	if not alive:
		fall_t += dt
		vel = vel.lerp(Vector2.ZERO, minf(1.0, dt * 8.0))
		row = 14
		return

	_decision_cd -= dt
	if _decision_cd <= 0.0:
		_decision_cd = DECISION_INTERVAL
		_step_behavior_tree(ctx)

	var desired_vel := Vector2.ZERO
	var target_ang := angle
	var is_running := false

	match state:
		State.STARTLE:
			# Freeze & tremble, stagger 1 step back facing threat
			target_ang = (_threat_pos - pos).angle() if _threat_pos.distance_squared_to(pos) > 1.0 else angle
			var back_dir := (pos - _threat_pos).normalized() if _threat_pos.distance_squared_to(pos) > 1.0 else Vector2.LEFT
			desired_vel = back_dir * (10.0 if _startle_t > 0.35 else 0.0)
			lean_vec = Vector2(sin(anim_t * 36.0) * 0.55, 0.0)

		State.SHOOT:
			# Aim toward close threat with panic-scaled jitter; stop shooting 30s after 6 rounds!
			var to_t := _threat_pos - pos
			if to_t.length_squared() > 1.0:
				target_ang = to_t.angle()
				if _threat_dist < 42.0 and can_run:
					desired_vel = -to_t.normalized() * (walk_speed * 0.72)
			if _shoot_rest_t <= 0.0 and _shoot_cd <= 0.0 and _threat_visible and _threat_dist <= SHOOT_MAX_DIST and ctx.fire_shot is Callable:
				_shoot_cd = SHOOT_CD_SEC + randf_range(0.0, 0.25)
				var panic_spread := lerpf(0.08, 0.30, panic)
				ctx.fire_shot.call(pos, Vector2.RIGHT.rotated(target_ang), climb_z, panic_spread)
				squash = Vector2(0.92, 1.08)
				lean_vec = -Vector2.RIGHT.rotated(target_ang) * 1.4
				_burst_shots += 1
				if _burst_shots >= MAX_BURST_SHOTS:
					_burst_shots = 0
					_shoot_rest_t = BURST_REST_SEC
					state = State.FLEE if can_run else State.HIDE

		State.FLEE:
			is_running = true
			stamina = maxf(0.0, stamina - dt * 0.22)
			var away := (pos - _threat_pos).normalized() if _threat_pos.distance_squared_to(pos) > 1.0 else Vector2.DOWN
			var goal := _clamp_to_home(pos + away * 52.0)
			if pos.distance_to(goal) < 8.0 and hide_spot != Vector2.ZERO:
				goal = hide_spot
			var fdir := (goal - pos).normalized() if goal.distance_squared_to(pos) > 4.0 else Vector2.ZERO
			desired_vel = fdir * run_speed
			if fdir.length_squared() > 0.01:
				target_ang = fdir.angle()
			if _noise_cd <= 0.0 and ctx.emit_noise is Callable:
				_noise_cd = 0.42
				ctx.emit_noise.call(pos, 82.0, climb_z, false)

		State.HIDE:
			if hide_spot != Vector2.ZERO and pos.distance_to(hide_spot) > 7.0 and can_move:
				var hdir := (hide_spot - pos).normalized()
				desired_vel = hdir * walk_speed
				target_ang = hdir.angle()
			else:
				# Nervous glance toward door/threat while huddled in corner
				var look_p := _threat_pos if _threat_visible else (door_pos if door_pos != Vector2.ZERO else pos + Vector2.RIGHT)
				target_ang = (look_p - pos).angle() + sin(anim_t * 3.1) * 0.38
				lean_vec = Vector2(sin(anim_t * 18.0) * 0.25 * panic, 0.0)
			stamina = minf(1.0, stamina + dt * 0.16)

		State.INTERACT:
			if door_pos != Vector2.ZERO and can_move:
				var stand_p := door_pos + Vector2(0.0, 12.0)
				if pos.distance_to(stand_p) > 9.0:
					var ddir := (stand_p - pos).normalized()
					desired_vel = ddir * walk_speed
					target_ang = ddir.angle()
				else:
					target_ang = (door_pos - pos).angle()
					if ctx.try_close_door is Callable:
						if bool(ctx.try_close_door.call()):
							_door_closed_this_cross = true
							_door_block_t = 0.0
							state = State.IDLE
						else:
							_door_block_t += dt
							if _door_block_t >= DOOR_RETRY_BLOCK_SEC:
								_door_retry_cd = DOOR_RETRY_COOLDOWN_SEC
								_door_block_t = 0.0
								state = State.HIDE

		State.SEARCH:
			if not search_points.is_empty():
				var sp: Vector2 = search_points[_search_idx % search_points.size()]
				if pos.distance_to(sp) > 9.0 and can_move:
					var sdir := (sp - pos).normalized()
					desired_vel = sdir * (walk_speed * 0.72)
					target_ang = sdir.angle()
					_search_dwell_t = 0.0
				else:
					_search_dwell_t += dt
					target_ang = angle + sin(anim_t * 2.2) * 0.18
					if _search_dwell_t >= randf_range(2.6, 4.0):
						_search_dwell_t = 0.0
						_search_idx = (_search_idx + 1) % search_points.size()
			stamina = minf(1.0, stamina + dt * 0.18)

		State.IDLE:
			stamina = minf(1.0, stamina + dt * 0.22)
			if can_move and home_rect.size.x > 8.0:
				if _wander_wait_t > 0.0:
					_wander_wait_t -= dt
				elif _wander_target == Vector2.ZERO or pos.distance_to(_wander_target) < 8.0:
					_wander_target = Vector2(
						randf_range(home_rect.position.x + 12.0, home_rect.end.x - 12.0),
						randf_range(home_rect.position.y + 12.0, home_rect.end.y - 12.0)
					)
					_wander_wait_t = randf_range(1.6, 3.6)
				else:
					var wdir := (_wander_target - pos).normalized()
					desired_vel = wdir * (walk_speed * 0.52)
					target_ang = wdir.angle()

	# Smooth movement with collision checking via shared CrowdSystem wrapper
	if not can_move:
		desired_vel = Vector2.ZERO
	vel = vel.lerp(desired_vel, minf(1.0, dt * 11.0))
	lean_vec = lean_vec.lerp(Vector2.ZERO, minf(1.0, dt * 8.0))
	angle = lerp_angle(angle, target_ang, minf(1.0, dt * 10.0))

	var step_v := vel * dt
	var blocked_fn: Callable = ctx.get("is_blocked", Callable())
	if step_v.length_squared() > 0.0001:
		var nx := pos + Vector2(step_v.x, 0.0)
		if not blocked_fn.is_valid() or not bool(blocked_fn.call(nx, radius)):
			pos.x = nx.x
		var ny := pos + Vector2(0.0, step_v.y)
		if not blocked_fn.is_valid() or not bool(blocked_fn.call(ny, radius)):
			pos.y = ny.y

	# Animation row selection (reuses player 15-row sprite sheet)
	var spd := vel.length()
	anim_t += dt * (2.6 if is_running else (1.7 if spd > 6.0 else 0.7))
	if state == State.SHOOT:
		row = 11
	elif spd > 42.0:
		row = 7 + (int(anim_t * 3.0) % 4)
	elif spd > 5.0:
		row = 1 + (int(anim_t * 2.5) % 6)
	else:
		row = 0


func _clamp_to_home(p: Vector2) -> Vector2:
	if home_rect.size.x <= 4.0:
		return p
	return Vector2(
		clampf(p.x, home_rect.position.x + 10.0, home_rect.end.x - 10.0),
		clampf(p.y, home_rect.position.y + 10.0, home_rect.end.y - 10.0)
	)


func to_draw_item() -> Dictionary:
	var flat_corpse := (not alive) and fall_t >= 0.16
	var sc := Vector2(body_scale * squash.x, body_scale * squash.y)
	return {
		"tex": tex,
		"slices": 24,
		"rows": 15,
		"row": 14 if not alive else row,
		"upper_row": 14 if not alive else row,
		"pos": pos,
		"rot": fall_dir.angle() if not alive else angle,
		"scale": sc,
		"spacing_mul": (0.28 if flat_corpse else height_scale),
		"flash": hit_flash,
		"outline": 0.0,
		"lean_vec": lean_vec,
		"z_offset": climb_z,
		"depth_bias": -12.0 if flat_corpse else 0.0,
		"no_shadow": flat_corpse,
		"shadow_slice": 2,
		"lod_step": 1,
		"_depth": 0.0,
	}
