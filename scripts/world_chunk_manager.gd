class_name WorldChunkManager
extends RefCounted

# Spatial Chunk Grid (480x480u = 40m x 40m per chunk):
# - Guarantees O(1) collision, rendering & AI queries regardless of total building count!
# - Only the active 3x3 chunk neighborhood around the player is evaluated each frame.

const CHUNK_SIZE := 480.0

var _static_colliders_l0: Dictionary = {}  # Vector2i -> Array[Rect2]
var _static_colliders_l1: Dictionary = {}  # Vector2i -> Array[Rect2]
var _buildings_by_chunk: Dictionary = {}   # Vector2i -> Array[Dictionary]
var _props_by_chunk: Dictionary = {}       # Vector2i -> Array[Dictionary]
var all_buildings: Array[Dictionary] = []
var all_props: Array[Dictionary] = []
var _active_chunks_cache: Array[Vector2i] = []
var _last_center_chunk := Vector2i(99999, 99999)


func clear() -> void:
	_static_colliders_l0.clear()
	_static_colliders_l1.clear()
	_buildings_by_chunk.clear()
	_props_by_chunk.clear()
	all_buildings.clear()
	all_props.clear()
	_active_chunks_cache.clear()
	_last_center_chunk = Vector2i(99999, 99999)


func world_to_chunk(pos: Vector2) -> Vector2i:
	return Vector2i(int(floor(pos.x / CHUNK_SIZE)), int(floor(pos.y / CHUNK_SIZE)))


func register_collider(rect: Rect2, road_layer: int = 0) -> void:
	var c0 := world_to_chunk(rect.position)
	var c1 := world_to_chunk(rect.end)
	var target := _static_colliders_l1 if road_layer == 1 else _static_colliders_l0
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var key := Vector2i(cx, cy)
			if not target.has(key):
				target[key] = []
			(target[key] as Array).append(rect)


func register_building(b: Dictionary) -> void:
	all_buildings.append(b)
	var key := world_to_chunk(Vector2(b.pos))
	if not _buildings_by_chunk.has(key):
		_buildings_by_chunk[key] = []
	(_buildings_by_chunk[key] as Array).append(b)
	if b.has("collider"):
		register_collider(b.collider as Rect2, int(b.get("road_layer", 0)))


func register_prop(p: Dictionary) -> void:
	all_props.append(p)
	var key := world_to_chunk(Vector2(p.pos))
	if not _props_by_chunk.has(key):
		_props_by_chunk[key] = []
	(_props_by_chunk[key] as Array).append(p)
	if p.has("collider"):
		register_collider(p.collider as Rect2, int(p.get("road_layer", 0)))


func get_active_chunks(center: Vector2, radius_chunks: int = 1) -> Array[Vector2i]:
	var cc := world_to_chunk(center)
	if cc == _last_center_chunk and not _active_chunks_cache.is_empty():
		return _active_chunks_cache
	_last_center_chunk = cc
	_active_chunks_cache.clear()
	for dy in range(-radius_chunks, radius_chunks + 1):
		for dx in range(-radius_chunks, radius_chunks + 1):
			_active_chunks_cache.append(Vector2i(cc.x + dx, cc.y + dy))
	return _active_chunks_cache


func collides(pos: Vector2, rad: float, road_layer: int = 0) -> bool:
	var target := _static_colliders_l1 if road_layer == 1 else _static_colliders_l0
	if target.is_empty():
		return false
	var c0 := world_to_chunk(pos - Vector2(rad, rad))
	var c1 := world_to_chunk(pos + Vector2(rad, rad))
	var r2 := rad * rad
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var key := Vector2i(cx, cy)
			if not target.has(key):
				continue
			for rc in target[key]:
				var r: Rect2 = rc
				var near := Vector2(
					clampf(pos.x, r.position.x, r.end.x),
					clampf(pos.y, r.position.y, r.end.y)
				)
				if pos.distance_squared_to(near) < r2:
					return true
	return false


func get_buildings_near(center: Vector2, radius_chunks: int = 1) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key in get_active_chunks(center, radius_chunks):
		if _buildings_by_chunk.has(key):
			for b in _buildings_by_chunk[key]:
				out.append(b)
	return out


func get_props_near(center: Vector2, radius_chunks: int = 1) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key in get_active_chunks(center, radius_chunks):
		if _props_by_chunk.has(key):
			for p in _props_by_chunk[key]:
				out.append(p)
	return out
