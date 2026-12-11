class_name TerrainSystem
extends RefCounted

# Pure-Math Multi-Elevation Terrain & Dual-Layer Overpass Engine:
# - Layer 0: Ground network (sunken lowlands/paddies -12 Z, plains 0 Z, elevated hills/terraces +24 Z, linear ramps)
# - Layer 1: Elevated highway overpass decks (+44 Z) entered/exited ONLY via dedicated ramp mouths (zero side-teleporting!)
# - Zero-flicker overhead bridge cutaway: smoothly fades ONLY the overpass deck tiles directly above the player when driving underneath!

const OVERPASS_Z := 43.5

var elevation_zones: Array[Dictionary] = []  # {rect: Rect2, z: float, kind: String}
var ramps: Array[Dictionary] = []            # {rect: Rect2, axis: String ("x"|"y"), z0: float, z1: float, connects_overpass: bool}
var overpass_decks: Array[Dictionary] = []   # {rect: Rect2, z: float, id: String, deck_alpha: float}
var layer0_colliders: Array[Rect2] = []      # Bridge pillars, cliff edges, water canals (blocks layer 0 only)
var layer1_colliders: Array[Rect2] = []      # Overpass side guardrails (blocks layer 1 only)


func clear() -> void:
	elevation_zones.clear()
	ramps.clear()
	overpass_decks.clear()
	layer0_colliders.clear()
	layer1_colliders.clear()


func add_zone(rect: Rect2, z: float, kind: String = "terrace") -> void:
	elevation_zones.append({"rect": rect, "z": z, "kind": kind})


func add_ramp(rect: Rect2, axis: String, z0: float, z1: float, connects_overpass: bool = false) -> void:
	ramps.append({
		"rect": rect, "axis": axis, "z0": z0, "z1": z1,
		"connects_overpass": connects_overpass,
	})


func add_overpass_deck(rect: Rect2, z: float = OVERPASS_Z, id: String = "") -> void:
	overpass_decks.append({"rect": rect, "z": z, "id": id, "deck_alpha": 1.0})


func get_elevation(pos: Vector2, road_layer: int = 0) -> float:
	if road_layer == 1:
		for r in ramps:
			if bool(r.connects_overpass) and (r.rect as Rect2).has_point(pos):
				return sample_ramp_z(r, pos)
		for od in overpass_decks:
			if (od.rect as Rect2).has_point(pos):
				return float(od.z)
		return OVERPASS_Z

	for r in ramps:
		if (r.rect as Rect2).has_point(pos):
			return sample_ramp_z(r, pos)
	for ez in elevation_zones:
		if (ez.rect as Rect2).has_point(pos):
			return float(ez.z)
	return 0.0


func sample_ramp_z(r: Dictionary, pos: Vector2) -> float:
	var rc: Rect2 = r.rect
	var t := 0.0
	if String(r.axis) == "x":
		t = clampf((pos.x - rc.position.x) / maxf(1.0, rc.size.x), 0.0, 1.0)
	else:
		t = clampf((pos.y - rc.position.y) / maxf(1.0, rc.size.y), 0.0, 1.0)
	if bool(r.connects_overpass):
		var transition := 0.1
		if t < transition:
			t = t * t / (2.0 * transition)
		elif t > 1.0 - transition:
			t = 1.0 - transition - (1.0 - t) * (1.0 - t) / (2.0 * transition)
		else:
			t -= transition * 0.5
		t /= 1.0 - transition
	return lerpf(float(r.z0), float(r.z1), t)


func get_slope_vec(pos: Vector2, road_layer: int = 0) -> Vector2:
	# Returns exact world-space gradient (dz/dx, dz/dy) on ramps so vehicles visibly pitch nose-up/down with the slope!
	for r in ramps:
		if road_layer == 1 and not bool(r.connects_overpass):
			continue
		var rc: Rect2 = r.rect
		if rc.has_point(pos):
			var axis := Vector2.RIGHT if String(r.axis) == "x" else Vector2.DOWN
			var span := rc.size.dot(axis)
			var t := clampf((pos - rc.position).dot(axis) / maxf(1.0, span), 0.0, 1.0)
			var grade := (float(r.z1) - float(r.z0)) / maxf(1.0, span)
			if bool(r.connects_overpass):
				grade *= minf(minf(t, 1.0 - t) / 0.1, 1.0) / 0.9
			return axis * grade
	return Vector2.ZERO


func update_road_layer(pos: Vector2, cur_layer: int) -> int:
	for r in ramps:
		if not bool(r.connects_overpass):
			continue
		if (r.rect as Rect2).has_point(pos):
			var z := sample_ramp_z(r, pos)
			if cur_layer == 0 and z >= OVERPASS_Z * 0.56:
				return 1
			elif cur_layer == 1 and z <= OVERPASS_Z * 0.44:
				return 0
			return cur_layer
	if cur_layer == 1:
		for od in overpass_decks:
			if (od.rect as Rect2).grow(12.0).has_point(pos):
				return 1
		return 0
	return 0


func collides_layer(pos: Vector2, rad: float, road_layer: int = 0) -> bool:
	var pool := layer1_colliders if road_layer == 1 else layer0_colliders
	for rc in pool:
		var near := Vector2(
			clampf(pos.x, rc.position.x, rc.end.x),
			clampf(pos.y, rc.position.y, rc.end.y)
		)
		if pos.distance_squared_to(near) < rad * rad:
			return true
	return false


func tick_cutaways(delta: float, player_pos: Vector2, player_layer: int) -> void:
	for od in overpass_decks:
		var rc: Rect2 = od.rect
		var under := (player_layer == 0) and rc.grow(10.0).has_point(player_pos)
		var goal := 0.0 if under else 1.0
		od.deck_alpha = move_toward(float(od.deck_alpha), goal, delta * 6.0)
