class_name CombatSystem
extends Node

signal enemy_defeated
signal gold_dropped(item_id: String, pos: Vector2, elevation: float)

# Handles 3 weapons (revolver/carbine/shotgun), reload, pooled audio,
# raycasts, melee punch/kick, tracers, shell casings, hitstop & camera shake.

const SFX_SHOTS := [
	preload("res://assets/audio/mix/magnum.wav"),
	preload("res://assets/audio/mix/sks.wav"),
	preload("res://assets/audio/mix/shotty.wav"),
]
const SFX_RELOADS := [
	preload("res://assets/audio/mix/reload.wav"),
	preload("res://assets/audio/mix/rifle-reload.wav"),
	preload("res://assets/audio/mix/shotgun-reload.wav"),
]
const SFX_RUSH := preload("res://assets/audio/mix/rush.wav")
const SFX_CLICK := preload("res://assets/audio/mix/switch.wav")
const SFX_GLASS := preload("res://assets/audio/mix/glass_shatter.wav")

const WEAPON_NAMES := ["左轮", "卡宾", "霰弹"]
const AMMO_LIMITS := [6, 18, 5]
const FIRE_DELAYS := [0.34, 0.13, 0.56]
const RELOAD_TIMES := [1.55, 1.35, 1.75]
const DAMAGES := [2, 1, 2]
const RECOILS := [0.52, 0.26, 0.90]
const SHAKES := [1.8, 0.85, 3.0]
const IMPULSES := [70.0, 42.0, 88.0]
const VOLUMES := [-2.5, -4.5, -1.8]

const RELOAD_PER_ROUND := 0.42

var selected: int = 0
var ammo: Array[int] = [6, 18, 5]
var fire_delay: float = 0.0
var reload_t: float = 0.0
var reloading_one: bool = false
var reload_round_t: float = 0.0
var muzzle_flash_t: float = 0.0
var muzzle_pos: Vector2 = Vector2.ZERO

# Charged melee Fire Axe transient state (CombatSystem owns charge/swing timing; Hotbar owns item durability)
var axe_charging: bool = false
var axe_auto_release: bool = false
var axe_charge_t: float = 0.0
var axe_item_id: String = ""
var axe_recovery_t: float = 0.0
var axe_swing_t: float = 0.0
const AXE_SWING_DUR := 0.16
var axe_swing_dir: Vector2 = Vector2.RIGHT
const AXE_REACH := 30.0
const AXE_HALF_RAD := deg_to_rad(60.0) # Exact 120-degree front arc
const AXE_COS_HALF := 0.5              # cos(60°)
const AXE_MAX_NOISE := 290.0           # Highest noise tier (matches gunshot full alert)

var _effects := preload("res://scripts/voice_pool.gd").new()
const TRIM_DB := {
	"glass_shatter.wav": -2.5, "take.wav": -5.0,
	"paper.wav": -4.0, "coin.wav": -3.0,
	"magnum.wav": -2.0, "sks.wav": -1.0, "shotty.wav": -2.0
}
var _world: WorldData
var _crowd: CrowdSystem
var _renderer: StackRenderer2D


func setup(world_data: WorldData, crowd: CrowdSystem, renderer: StackRenderer2D) -> void:
	_world = world_data
	_crowd = crowd
	_renderer = renderer
	_effects.setup(self, 16, 4)


func play_sfx(stream: AudioStream, vol_db: float = -4.0, jitter: float = 0.04, pitch: float = 1.0) -> void:
	if stream != null:
		var action := stream in SFX_SHOTS or stream in SFX_RELOADS
		var trim := float(TRIM_DB.get(stream.resource_path.get_file(), 0.0))
		_effects.play(stream, vol_db + trim, jitter, action, pitch)


func switch_weapon() -> void:
	selected = (selected + 1) % 3
	reload_t = 0.0
	reloading_one = false
	reload_round_t = 0.0


func start_reload(has_hotbar_ammo: bool = false) -> bool:
	if reloading_one:
		return false
	if ammo[selected] >= AMMO_LIMITS[selected]:
		return false
	if not has_hotbar_ammo:
		return false
	reloading_one = true
	reload_round_t = 0.0
	return true


func load_single_round() -> bool:
	if ammo[0] >= AMMO_LIMITS[0]:
		return false
	ammo[0] += 1
	play_sfx(SFX_RELOADS[0], -5.0, 0.05)
	return true


func get_reload_progress() -> float:
	if not reloading_one:
		return 0.0
	return clampf(reload_round_t / RELOAD_PER_ROUND, 0.0, 1.0)


func tick(delta: float, has_hotbar_ammo: Callable = Callable(), consume_hotbar_ammo: Callable = Callable()) -> void:
	fire_delay = maxf(0.0, fire_delay - delta)
	muzzle_flash_t = maxf(0.0, muzzle_flash_t - delta)
	axe_recovery_t = maxf(0.0, axe_recovery_t - delta)
	axe_swing_t = maxf(0.0, axe_swing_t - delta)
	if axe_charging:
		axe_charge_t += delta
	if reloading_one:
		if ammo[selected] >= AMMO_LIMITS[selected] or (has_hotbar_ammo.is_valid() and not bool(has_hotbar_ammo.call())):
			reloading_one = false
			reload_round_t = 0.0
		else:
			reload_round_t += delta
			if reload_round_t >= RELOAD_PER_ROUND:
				reload_round_t = 0.0
				if not consume_hotbar_ammo.is_valid() or bool(consume_hotbar_ammo.call()):
					ammo[selected] += 1
					play_sfx(SFX_RELOADS[selected], -5.5, 0.06)
				if ammo[selected] >= AMMO_LIMITS[selected] or (has_hotbar_ammo.is_valid() and not bool(has_hotbar_ammo.call())):
					reloading_one = false


func fire(player_pos: Vector2, player_angle: float, aiming: bool, cone_half_rad: float = -1.0) -> Dictionary:
	if fire_delay > 0.0:
		return {}
	# NO automatic reload! Dry-fire when empty — player must manually press bullets in bag or press R with hotbar ammo!
	if ammo[selected] <= 0:
		fire_delay = 0.22
		play_sfx(SFX_CLICK, -8.0, 0.055)
		return {}

	# Interrupt one-by-one reload immediately if player pulls the trigger in an emergency!
	reloading_one = false
	reload_round_t = 0.0

	ammo[selected] -= 1
	fire_delay = FIRE_DELAYS[selected]
	play_sfx(SFX_SHOTS[selected], VOLUMES[selected], 0.03)
	_crowd.alert(player_pos, 260.0, true)

	var aim_dir := Vector2.RIGHT.rotated(player_angle)
	var origin := player_pos + aim_dir * 7.5
	muzzle_pos = origin
	muzzle_flash_t = 0.055

	var base_z := _crowd._apt.player_z if (_crowd._apt != null and _crowd._apt.in_building) else 0.0
	# 1. Realistic directional pixel-art muzzle blast!
	var flash_len := 8.8 if selected == 0 else (7.4 if selected == 1 else 12.6)
	var flash_w := 3.6 if selected == 0 else (3.0 if selected == 1 else 5.4)
	_renderer.muzzle_flashes.append({
		"pos": origin, "dir": aim_dir, "z": base_z + 16.2,
		"length": flash_len, "width": flash_w,
		"jitter": randf_range(-1.0, 1.0),
		"life": 0.044, "max_life": 0.044,
	})

	# 2. Hot gunpowder ember sparks bursting forward from the muzzle cone
	var spark_cnt := 7 if selected == 2 else 4
	for _sk in spark_cnt:
		_renderer.particles.append({
			"pos": origin,
			"vel": aim_dir.rotated(randf_range(-0.45, 0.45)) * randf_range(45.0, 115.0),
			"z": base_z + 16.0, "vz": randf_range(-6.0, 18.0),
			"drag": 9.5, "grav": 45.0,
			"life": randf_range(0.09, 0.18), "max_life": 0.18,
			"size": randf_range(1.0, 1.5), "col": Color(1.0, 0.72, 0.28, 0.95), "base_a": 0.95,
		})

	# 3. Lingering drifting gunsmoke puffs rising softly from the barrel
	var smoke_cnt := 7 if selected == 2 else 5
	for _sm in smoke_cnt:
		_renderer.particles.append({
			"pos": origin + aim_dir * randf_range(0.0, 4.5),
			"vel": aim_dir.rotated(randf_range(-0.7, 0.7)) * randf_range(10.0, 30.0),
			"z": base_z + 16.2 + randf_range(-0.6, 1.0), "vz": randf_range(4.0, 11.0),
			"drag": 3.2, "grav": -10.0,
			"life": randf_range(0.42, 0.82), "max_life": 0.82,
			"size": randf_range(2.2, 3.8), "col": Color(0.76, 0.75, 0.73, 0.34), "base_a": 0.34,
		})

	# 4. Ejected physical brass shell casing dropping & bouncing onto the pavement!
	var side := Vector2(-aim_dir.y, aim_dir.x)
	_renderer.particles.append({
		"pos": player_pos + aim_dir * 3.5,
		"vel": side * randf_range(24.0, 46.0) + Vector2(randf_range(-10, 10), randf_range(-10, 10)),
		"z": base_z + 16.0, "vz": randf_range(28.0, 46.0), "drag": 3.2, "grav": 135.0,
		"life": 2.4, "max_life": 2.4, "base_a": 1.0,
		"size": 1.7, "col": Color("e2be5c"),
	})

	var pellets := 5 if selected == 2 else 1
	# Random spread strictly inside the live aiming cone (120 deg hip-fire -> smoothly narrowing to 45 deg when aiming!)
	var spread := cone_half_rad if cone_half_rad >= 0.0 else (deg_to_rad(22.5) if aiming else deg_to_rad(60.0))
	var max_dist := 180.0 if selected == 2 else 280.0
	var hit_any := false
	var killed := false

	for _p in pellets:
		var dir := aim_dir.rotated(randf_range(-spread, spread))
		var hit_dist := max_dist
		var hit_actor: Dictionary = {}

		for s in range(1, 29):
			var d := max_dist * (float(s) / 28.0)
			var probe := origin + dir * d
			var glass_hit := _world.hit_glass_at(probe, 3.0)
			if not glass_hit.is_empty():
				_spawn_glass_shatter(probe, dir)
				continue
			if _world.collides(probe, 1.5) or (_crowd._apt != null and _crowd._apt.collides(probe, 1.0)):
				hit_dist = d
				break

		for actor in _crowd.residents:
			if actor.fallen or absf(float(actor.climb_z) - base_z) > 16.0:
				continue
			var to_a: Vector2 = actor.pos - origin
			var along := to_a.dot(dir)
			if along < 0.0 or along > hit_dist:
				continue
			if (to_a - dir * along).length() <= 6.5:
				hit_dist = along
				hit_actor = actor

		var end_pt := origin + dir * hit_dist
		# Supersonic traveling bullet streak (NOT an instant full-length laser!)
		_renderer.tracers.append({
			"origin": origin, "dir": dir, "dist": hit_dist,
			"travel": 8.0, "speed": 980.0 if selected != 2 else 820.0,
			"tail": 11.0 if selected != 2 else 8.0,
			"z": base_z + 16.2, "width": 0.90 if selected != 2 else 0.75,
			"smoke_life": 0.14, "smoke_max": 0.14,
		})

		if not hit_actor.is_empty():
			hit_any = true
			if _damage_actor(hit_actor, DAMAGES[selected], dir * IMPULSES[selected]):
				killed = true
		elif hit_dist < max_dist:
			# Realistic wall impact: blazing ricochet sparks + rising grey concrete dust!
			for _k in 4:
				_renderer.particles.append({
					"pos": end_pt,
					"vel": (-dir).rotated(randf_range(-0.95, 0.95)) * randf_range(30, 82),
					"z": base_z + 13.0, "vz": randf_range(12, 36), "drag": 6.5,
					"life": randf_range(0.14, 0.28), "max_life": 0.28,
					"size": 1.4, "col": Color(1.0, 0.80, 0.38, 0.96), "base_a": 0.96,
				})
			for _d in 3:
				_renderer.particles.append({
					"pos": end_pt,
					"vel": (-dir).rotated(randf_range(-1.1, 1.1)) * randf_range(8, 26),
					"z": base_z + 12.5, "vz": randf_range(5, 14), "drag": 3.5, "grav": -6.0,
					"life": randf_range(0.35, 0.65), "max_life": 0.65,
					"size": randf_range(2.0, 3.4), "col": Color(0.68, 0.66, 0.62, 0.45), "base_a": 0.45,
				})

	var hitstop := 0.0
	if killed:
		hitstop = 0.028
	if hit_any and selected != 1:
		hitstop = maxf(hitstop, 0.032 if selected == 2 else 0.022)

	return {
		"recoil_vec": -aim_dir * RECOILS[selected],
		"shake": SHAKES[selected],
		"shake_dir": -aim_dir,
		"hitstop": hitstop,
	}


func melee(player_pos: Vector2, player_angle: float, is_kick: bool) -> Dictionary:
	var dir := Vector2.RIGHT.rotated(player_angle)
	var reach := 24.0 if is_kick else 19.0
	var base_z := _crowd._apt.player_z if (_crowd._apt != null and _crowd._apt.in_building) else 0.0
	_renderer.slashes.append({
		"pos": player_pos + dir * 4.0, "z": base_z + (12.0 if is_kick else 15.0),
		"radius": reach * 0.72, "a0": player_angle - 0.85, "a1": player_angle + 0.85,
		"col": Color(0.96, 0.90, 0.76, 0.85), "width": 2.4 if is_kick else 1.8,
		"life": 0.11, "max_life": 0.11,
	})
	var hit := false
	var glass_hit := _world.hit_glass_at(player_pos + dir * (reach * 0.72), 6.0)
	if not glass_hit.is_empty():
		_spawn_glass_shatter(glass_hit.pos, dir)
		hit = true
	for actor in _crowd.residents:
		if actor.fallen or absf(float(actor.climb_z) - base_z) > 16.0:
			continue
		var off: Vector2 = actor.pos - player_pos
		if off.length() <= reach and off.normalized().dot(dir) > 0.25:
			hit = true
			_damage_actor(actor, 2 if is_kick else 1, dir * (115.0 if is_kick else 75.0))
	if not hit:
		return {}
	return {
		"hitstop": 0.044 if is_kick else 0.034,
		"shake": 4.6 if is_kick else 3.0,
		"shake_dir": dir,
	}


func begin_axe_charge(item_id: String) -> bool:
	if axe_recovery_t > 0.0:
		return false
	var spec := ItemCatalog.spec(item_id)
	if not bool(spec.get("is_axe", false)) or int(spec.get("max_durability", 0)) <= 0:
		return false
	axe_charging = true
	axe_auto_release = false
	axe_charge_t = 0.0
	axe_item_id = item_id
	return true


func cancel_axe_charge() -> void:
	axe_charging = false
	axe_auto_release = false
	axe_charge_t = 0.0
	axe_item_id = ""


func get_axe_charge_progress() -> float:
	if not axe_charging:
		return 0.0
	var min_c := maxf(0.05, float(ItemCatalog.spec(axe_item_id).get("min_charge", 0.35)))
	return clampf(axe_charge_t / min_c, 0.0, 1.0)


func is_axe_ready() -> bool:
	if not axe_charging:
		return false
	var min_c := maxf(0.05, float(ItemCatalog.spec(axe_item_id).get("min_charge", 0.35)))
	return axe_charge_t >= min_c


func _sector_hits_rect(origin: Vector2, dir: Vector2, r: Rect2, reach: float, cos_half: float) -> bool:
	var closest := Vector2(clampf(origin.x, r.position.x, r.end.x), clampf(origin.y, r.position.y, r.end.y))
	var off := closest - origin
	if off.length_squared() <= 16.0:
		return true
	if off.length_squared() > reach * reach:
		return false
	return off.normalized().dot(dir) >= cos_half


func release_axe(player_pos: Vector2, player_angle: float, base_z: float, has_los: Callable = Callable()) -> Dictionary:
	if not axe_charging:
		return {}
	var spec := ItemCatalog.spec(axe_item_id)
	var min_c := maxf(0.05, float(spec.get("min_charge", 0.35)))
	var ready := axe_charge_t >= min_c
	var dmg := int(spec.get("melee_damage", 0))
	var struct_dmg := float(spec.get("structure_damage", 0.0))
	var worn := (axe_item_id == "fire_axe_worn")
	cancel_axe_charge()
	if not ready or dmg <= 0:
		return {}

	var dir := Vector2.RIGHT.rotated(player_angle)
	axe_recovery_t = 0.34 if not worn else 0.42
	axe_swing_t = AXE_SWING_DUR
	axe_swing_dir = dir
	play_sfx(SFX_RUSH, -4.0, 0.075)

	# Subtle crisp metallic spark flecks along the strike motion (NO explicit 120° range wedge/arc!)
	var a0 := player_angle - AXE_HALF_RAD * 0.72
	var a1 := player_angle + AXE_HALF_RAD * 0.72
	for _sk in 7:
		var sa := lerpf(a0, a1, float(_sk) / 6.0)
		var sdir := Vector2.RIGHT.rotated(sa)
		_renderer.particles.append({
			"pos": player_pos + sdir * (AXE_REACH * 0.52),
			"vel": sdir.rotated(0.45) * randf_range(26.0, 58.0),
			"z": base_z + 13.5, "vz": randf_range(4.0, 16.0),
			"life": randf_range(0.08, 0.18), "max_life": 0.18,
			"size": randf_range(1.1, 1.8), "col": Color(0.96, 0.88, 0.66, 0.82),
		})

	# Snapshot LOS-valid living infected targets BEFORE breaking any door/table
	var actor_targets: Array[Dictionary] = []
	for actor in _crowd.residents:
		if not bool(actor.get("infected", false)) or bool(actor.get("fallen", false)):
			continue
		if absf(float(actor.get("climb_z", 0.0)) - base_z) > 16.0:
			continue
		var off: Vector2 = Vector2(actor.pos) - player_pos
		if off.length_squared() <= AXE_REACH * AXE_REACH and (off.length_squared() < 4.0 or off.normalized().dot(dir) >= AXE_COS_HALF):
			if not has_los.is_valid() or bool(has_los.call(player_pos, Vector2(actor.pos))):
				actor_targets.append(actor)

	var did_damage := false
	var broke_obj := false

	# 1. Hit zombies inside the 120° arc
	for actor in actor_targets:
		var prev_hp := int(actor.hp)
		_damage_actor(actor, dmg, dir * (135.0 if not worn else 95.0))
		if int(actor.hp) < prev_hp:
			did_damage = true

	# 2. Hit destructibles (anything zombies can break: shop_door, locked apartment doors, room doors, tables!)
	var pool: Array = []
	if _crowd._apt != null and _crowd._apt.in_building:
		pool = _crowd._apt.get_destructibles_on_floor(_crowd._apt.current_floor)
	elif _world != null and not _world.shop_door.is_empty() and not bool(_world.shop_door.broken) and not _world.door_open:
		pool = [_world.shop_door]
	for obj in pool:
		if bool(obj.get("broken", false)):
			continue
		if obj.has("open") and bool(obj.get("open", false)):
			continue
		var opos := Vector2(obj.get("pos", obj.get("door_pos", Vector2.ZERO)))
		var ohalf := Vector2(obj.get("half", Vector2(10.0, 5.0)))
		var orect := Rect2(opos - ohalf, ohalf * 2.0)
		if _sector_hits_rect(player_pos, dir, orect, AXE_REACH + 2.0, AXE_COS_HALF):
			var res := WorldData.apply_destructible_hit(obj, struct_dmg, dir, pool)
			if bool(res.get("damaged", false)):
				did_damage = true
				# Wood/iron splinter burst
				for _wp in 10:
					_renderer.particles.append({
						"pos": opos + Vector2(randf_range(-4, 4), randf_range(-4, 4)),
						"vel": dir.rotated(randf_range(-0.9, 0.9)) * randf_range(26.0, 74.0),
						"z": base_z + randf_range(6.0, 18.0), "vz": randf_range(12.0, 36.0),
						"life": randf_range(0.28, 0.56), "max_life": 0.56,
						"size": randf_range(1.4, 2.4), "col": Color(0.58, 0.42, 0.26, 0.95),
					})
			if bool(res.get("broken_now", false)):
				broke_obj = true
				if bool(obj.get("is_shop_door", false)) and _world != null:
					_world.door_broken = true
				# MAX noise tier on destruction!
				_crowd.emit_noise(opos, AXE_MAX_NOISE, base_z, true)
				play_sfx(SFX_GLASS, -1.5, 0.14)

	# 3. Independent glass panels (skip closed shop door if already processed above)
	if _world != null:
		var g_hit := _world.hit_glass_at(player_pos + dir * (AXE_REACH * 0.65), 10.0)
		if not g_hit.is_empty():
			did_damage = true
			broke_obj = true
			_spawn_glass_shatter(g_hit.pos, dir)
			_crowd.emit_noise(g_hit.pos, AXE_MAX_NOISE, base_z, true)

	return {
		"did_damage": did_damage,
		"broke_obj": broke_obj,
		"hitstop": (0.065 if not worn else 0.050) if did_damage else 0.0,
		"shake": (7.0 if not worn else 5.2) if did_damage else 2.2,
		"shake_dir": dir,
	}


func _damage_actor(actor: Dictionary, dmg: int, impulse: Vector2) -> bool:
	const BLOOD_DARK := Color(0.36, 0.03, 0.04, 0.95)
	actor.hp -= dmg
	actor.flash = 0.0
	actor.vel += impulse
	actor.alert_t = 12.0
	var imp_dir := impulse.normalized()
	actor.hit_t = 0.24
	actor.hit_dir = imp_dir
	actor.hit_twist = randf_range(-0.62, 0.62)
	actor.squash = Vector2(1.14, 0.86)

	# Unified dark crimson blood impact spray (at actor's exact floor height!)
	for _i in 8:
		_renderer.particles.append({
			"pos": actor.pos,
			"vel": imp_dir.rotated(randf_range(-0.75, 0.75)) * randf_range(24, 72),
			"z": float(actor.climb_z) + randf_range(8.0, 17.0), "vz": randf_range(10.0, 34.0),
			"life": randf_range(0.35, 0.78), "max_life": 0.78,
			"size": randf_range(1.6, 2.5), "col": BLOOD_DARK,
		})

	if actor.hp <= 0:
		# Final killing blow: HEADSHOT BLOOD EXPLOSION + flat ground corpse + expanding dark crimson blood pool!
		actor.fallen = true
		actor.head_blown = true
		actor.fall_dir = imp_dir
		actor.fall_t = 0.0
		if actor.infected:
			enemy_defeated.emit()
			actor.row = 21
		# Unified dark crimson headshot blood fountain!
		for _j in 22:
			_renderer.particles.append({
				"pos": actor.pos + Vector2(randf_range(-2, 2), randf_range(-2, 2)),
				"vel": imp_dir.rotated(randf_range(-1.4, 1.4)) * randf_range(18.0, 78.0),
				"z": 18.0 + float(actor.climb_z), "vz": randf_range(30.0, 68.0),
				"life": randf_range(0.45, 0.95), "max_life": 0.95,
				"size": randf_range(1.5, 2.6), "col": BLOOD_DARK,
			})
		_spawn_blood_pool(actor.pos, randf_range(6.5, 10.5))
		if actor.infected and _world != null and randf() < 0.08:
			var roll := randf()
			var gid := "gold_nugget_1" if roll < 0.60 else ("gold_nugget_3" if roll < 0.88 else "gold_nugget_5")
			var drop_off := imp_dir.rotated(randf_range(-0.6, 0.6)) * randf_range(4.0, 9.0)
			gold_dropped.emit(gid, actor.pos + drop_off, float(actor.climb_z) + 0.5)
		return true

	# Non-lethal zombie dismemberment: sever arm (missing_arm) or sever leg (crawling!) with flying gib + white bone!
	if actor.infected:
		if not actor.crawling and not actor.missing_arm:
			if randf() < 0.5:
				actor.missing_arm = true
				_crowd.spawn_gib(WorldData.TEX_GIB_ARM, actor.pos, imp_dir.rotated(randf_range(-0.8, 0.8)) * randf_range(38, 68), 14.0)
			else:
				actor.crawling = true
				_crowd.spawn_gib(WorldData.TEX_GIB_LEG, actor.pos, imp_dir.rotated(randf_range(-0.8, 0.8)) * randf_range(34, 62), 6.0)
			_spawn_blood_pool(actor.pos, 4.5)
		elif actor.missing_arm and not actor.crawling:
			actor.crawling = true
			_crowd.spawn_gib(WorldData.TEX_GIB_LEG, actor.pos, imp_dir.rotated(randf_range(-0.8, 0.8)) * randf_range(34, 62), 6.0)
			_spawn_blood_pool(actor.pos, 4.5)
	return false


func try_fire_npc(origin: Vector2, aim_dir: Vector2, base_z: float, spread_rad: float, crowd: CrowdSystem) -> void:
	# Ammo-free NPC gunshot: reuses real raycast, tracer, muzzle SFX, and emits full 290u gunshot noise!
	var dir := aim_dir.normalized().rotated(randf_range(-spread_rad, spread_rad))
	play_sfx(SFX_SHOTS[0], -5.5, 0.08)
	if crowd != null:
		crowd.emit_noise(origin, 290.0, base_z, true)
	var max_dist := 165.0
	var hit_dist := max_dist
	var hit_actor: Dictionary = {}
	if _world != null:
		var steps := 18
		for s in range(1, steps + 1):
			var tp := origin + dir * (max_dist * float(s) / float(steps))
			if _world.collides(tp, 0.8):
				hit_dist = origin.distance_to(tp)
				break
	if crowd != null:
		for actor in crowd.residents:
			if not bool(actor.get("infected", false)) or bool(actor.get("fallen", false)):
				continue
			if absf(float(actor.get("climb_z", 0.0)) - base_z) >= 16.0:
				continue
			var to_a := Vector2(actor.pos) - origin
			var proj := to_a.dot(dir)
			if proj <= 2.0 or proj >= hit_dist:
				continue
			var perp := absf(to_a.cross(dir))
			if perp <= 7.0:
				hit_dist = proj
				hit_actor = actor
	_renderer.tracers.append({
		"origin": origin, "dir": dir,
		"travel": 4.0, "dist": hit_dist, "speed": 680.0,
		"tail": 10.0, "z": base_z + 13.5, "width": 0.82,
		"smoke_life": 0.12, "smoke_max": 0.12,
	})
	if not hit_actor.is_empty():
		_damage_actor(hit_actor, 1, dir * 48.0)


func _spawn_blood_pool(pos: Vector2, target_radius: float) -> void:
	if _renderer.blood_pools.size() >= 64:
		_renderer.blood_pools.pop_front()
	_renderer.blood_pools.append({
		"pos": pos + Vector2(randf_range(-2, 2), randf_range(-2, 2)),
		"radius": 1.2, "target_r": target_radius,
	})


func _spawn_glass_shatter(pos: Vector2, impact_dir: Vector2) -> void:
	play_sfx(SFX_GLASS, -2.0, 0.08)
	_crowd.alert(pos, 180.0, true)
	for _i in 22:
		var vdir := impact_dir.rotated(randf_range(-1.15, 1.15))
		var col := Color(0.84, 0.94, 1.0, 0.92) if (_i % 3 == 0) else Color(0.58, 0.80, 0.90, 0.85)
		_renderer.particles.append({
			"pos": pos + Vector2(randf_range(-4, 4), randf_range(-4, 4)),
			"vel": vdir * randf_range(26.0, 82.0),
			"z": randf_range(6.0, 22.0),
			"vz": randf_range(14.0, 44.0),
			"life": randf_range(0.55, 1.15),
			"max_life": 1.15,
			"size": randf_range(1.4, 2.4),
			"col": col,
		})


func format_status(_blur_enabled: bool, has_weapon: bool) -> String:
	if not has_weapon:
		return ""
	var ammo_txt := "装填中…" if reload_t > 0.0 else "%d / %d" % [ammo[selected], AMMO_LIMITS[selected]]
	return "%s   %s" % [WEAPON_NAMES[selected], ammo_txt]
