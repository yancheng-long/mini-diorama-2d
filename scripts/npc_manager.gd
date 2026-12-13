class_name NpcManager
extends RefCounted

## Single manager owning all scene NPCs (subclass instances of NpcBase).
## Clean minimal contract with CrowdSystem & CombatSystem:
## - get_target(id) / list_target_ids() / apply_zombie_hit(id, dmg, imp_dir)
## - notify_noise(pos, radius, source_z)
## - append_draw_items(draw_items)

var npcs: Array[NpcBase] = []
var _by_id: Dictionary = {}


func clear() -> void:
	npcs.clear()
	_by_id.clear()


func spawn(npc: NpcBase) -> NpcBase:
	npcs.append(npc)
	_by_id[npc.id] = npc
	return npc


func get_target(id: String) -> NpcBase:
	return _by_id.get(id, null)


func list_target_ids() -> Array[String]:
	var ids: Array[String] = []
	for n in npcs:
		if n.alive:
			ids.append(n.id)
	return ids


func apply_zombie_hit(id: String, dmg: int, imp_dir: Vector2) -> bool:
	var n: NpcBase = _by_id.get(id, null)
	if n == null or not n.alive:
		return false
	var died := n.take_zombie_damage(dmg, imp_dir)
	if died:
		# Contagious Korean-cinema panic when another NPC dies nearby!
		notify_noise(n.pos, 150.0, n.climb_z)
	return died


func notify_noise(noise_pos: Vector2, noise_rad: float, source_z: float) -> void:
	for n in npcs:
		n.notify_noise(noise_pos, noise_rad, source_z, false)


func find_nearest_alive_for_zombie(z_pos: Vector2, z_floor: float, max_dist: float) -> Dictionary:
	var best: NpcBase = null
	var best_d := max_dist
	for n in npcs:
		if not n.alive:
			continue
		if absf(n.climb_z - z_floor) >= 16.0:
			continue
		var d := z_pos.distance_to(n.pos)
		if d < best_d:
			best_d = d
			best = n
	if best == null:
		return {}
	return {"id": best.id, "pos": best.pos, "dist": best_d, "npc": best}


func tick(delta: float, crowd: CrowdSystem, combat: CombatSystem, world: WorldData) -> void:
	for n in npcs:
		var nearest_z := _find_nearest_zombie(n, crowd)
		var door_open := (n.door_kind == "barber" and world != null and world.barber.door_open)
		var ctx := {
			"nearest_zombie": nearest_z,
			"door_open": door_open,
			"is_blocked": func(p: Vector2, rad: float) -> bool:
				return crowd.is_blocked_for_actor(p, rad, -1, 0),
			"emit_noise": func(p: Vector2, rad: float, sz: float, loud: bool) -> void:
				crowd.emit_noise(p, rad, sz, loud),
			"try_close_door": func() -> bool:
				if n.door_kind == "barber" and world != null and world.barber.door_open:
					if not BarberShop.DOOR_RECT.grow(5.0).has_point(n.pos):
						world.barber.door_open = false
						return true
				return false,
			"fire_shot": func(origin: Vector2, dir: Vector2, bz: float, spread: float) -> void:
				if combat != null:
					combat.try_fire_npc(origin, dir, bz, spread, crowd),
		}
		n.tick(delta, ctx)


func _find_nearest_zombie(npc: NpcBase, crowd: CrowdSystem) -> Dictionary:
	if crowd == null:
		return {}
	var best_pos := Vector2.ZERO
	var best_d := 165.0
	var best_los := false
	for actor in crowd.residents:
		if not bool(actor.get("infected", false)) or bool(actor.get("fallen", false)):
			continue
		if absf(float(actor.get("climb_z", 0.0)) - npc.climb_z) >= 16.0:
			continue
		var ap := Vector2(actor.pos)
		var d := npc.pos.distance_to(ap)
		if d < best_d:
			var has_los := crowd.has_actor_los(npc.pos, ap, -1, 0)
			if has_los or not best_los:
				best_d = d
				best_pos = ap
				best_los = has_los
	if best_d >= 165.0:
		return {}
	return {"pos": best_pos, "dist": best_d, "has_los": best_los}


func append_draw_items(draw_items: Array[Dictionary]) -> void:
	for n in npcs:
		draw_items.append(n.to_draw_item())
