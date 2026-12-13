class_name WorldChunkStore
extends RefCounted

## Deterministic open-world chunk & building seed registry + delta persistence store.
## Guarantees:
## 1. Destroyed & regenerated chunks always produce the EXACT same exterior, props,
##    and original interior layout (via isolated per-chunk / per-building RNG seeds).
## 2. Player mutations (broken doors, looted containers, moved tables, dropped items)
##    are stored in a compact delta dictionary and re-applied on top of the baseline.
## 3. Untouched chunks / buildings consume 0 bytes of delta storage.
## Zero coupling to rendering/UI so it can be unit-tested headlessly.

const CHUNK_SIZE := 512.0
const TARGET_FRAME_MS_120HZ := 8.333
const WORLD_SEED_DEFAULT := 20261212
const DEFAULT_SAVE_PATH := "user://world_delta.json"

var world_seed: int = WORLD_SEED_DEFAULT
var _center := Vector2i.ZERO
var _radius := -1
var _active_chunks: Dictionary = {}   # Vector2i -> true
var _deltas: Dictionary = {}          # String (building_key) -> Dictionary of changed fields
var _chunk_summaries: Dictionary = {} # Vector2i -> Dictionary (lightweight metadata)


func _init(seed_value: int = WORLD_SEED_DEFAULT) -> void:
	world_seed = seed_value


func set_world_seed(new_seed: int, clear_existing_deltas: bool = false) -> void:
	world_seed = new_seed
	if clear_existing_deltas:
		_deltas.clear()
		_chunk_summaries.clear()
		_active_chunks.clear()
		_radius = -1


## Human-shareable deterministic seed code (same code -> identical world on every PC).
func export_seed_code() -> String:
	return String.num_int64(absi(world_seed), 36).to_upper()


static func parse_seed_code(code: String) -> int:
	var clean := code.strip_edges().to_upper().replace("-", "")
	if clean.is_empty():
		return WORLD_SEED_DEFAULT
	var val := 0
	var alphabet := "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"
	for i in clean.length():
		var idx := alphabet.find(clean[i])
		if idx < 0:
			return WORLD_SEED_DEFAULT
		val = (val * 36 + idx) & 0x7FFFFFFFFFFFFFFF
	return val


func set_chunk_summary(coord: Vector2i, summary: Dictionary) -> void:
	_chunk_summaries["%d,%d" % [coord.x, coord.y]] = summary.duplicate(true)


func get_chunk_summary(coord: Vector2i) -> Dictionary:
	return _chunk_summaries.get("%d,%d" % [coord.x, coord.y], {})


func save_to_file(path: String = DEFAULT_SAVE_PATH) -> bool:
	var tmp_path := path + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return false
	# JSON numbers lose precision for 63-bit seeds. Accept legacy numeric seeds on read.
	var payload := to_dict()
	payload.world_seed = str(world_seed)
	f.store_string(JSON.stringify(payload))
	f.flush()
	var status := f.get_error()
	f.close()
	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	var abs_dst := ProjectSettings.globalize_path(path)
	if status != OK:
		return false
	return DirAccess.rename_absolute(abs_tmp, abs_dst) == OK


func load_from_file(path: String = DEFAULT_SAVE_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var txt := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return false
	if not parsed.has("world_seed") or not (parsed.get("deltas") is Dictionary) or not (parsed.get("summaries", {}) is Dictionary):
		return false
	var raw_seed: Variant = parsed.world_seed
	if not ((raw_seed is String and raw_seed.is_valid_int()) or raw_seed is float or raw_seed is int):
		return false
	for change in parsed.deltas.values():
		if not change is Dictionary:
			return false
	from_dict(parsed)
	return true


static func chunk_coord_for(world_pos: Vector2) -> Vector2i:
	return Vector2i(
		int(floor(world_pos.x / CHUNK_SIZE)),
		int(floor(world_pos.y / CHUNK_SIZE))
	)


static func chunk_origin(coord: Vector2i) -> Vector2:
	return Vector2(float(coord.x) * CHUNK_SIZE, float(coord.y) * CHUNK_SIZE)


## Deterministic 63-bit-safe SplitMix-style hash (identical across runs, platforms, and call orders).
static func hash_int(x: int) -> int:
	var z := (x + 0x4E3779B97F4A7C15) & 0x7FFFFFFFFFFFFFFF
	z = ((z ^ (z >> 30)) * 0x3F58476D1CE4E5B9) & 0x7FFFFFFFFFFFFFFF
	z = ((z ^ (z >> 27)) * 0x14D049BB133111EB) & 0x7FFFFFFFFFFFFFFF
	return (z ^ (z >> 31)) & 0x7FFFFFFFFFFFFFFF


func chunk_seed(coord: Vector2i) -> int:
	return hash_int(world_seed ^ hash_int(coord.x * 73856093) ^ hash_int(coord.y * 19349663))


func building_seed(coord: Vector2i, building_id: String) -> int:
	var id_hash := 2166136261
	for i in building_id.length():
		id_hash = ((id_hash ^ building_id.unicode_at(i)) * 16777619) & 0x7FFFFFFFFFFFFFFF
	return hash_int(chunk_seed(coord) ^ id_hash)


static func make_rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


static func building_key(coord: Vector2i, building_id: String) -> String:
	return "%d,%d:%s" % [coord.x, coord.y, building_id]


## Record a single player-driven mutation (0 bytes allocated for untouched buildings).
func record_delta(b_key: String, field: String, value: Variant) -> void:
	if not _deltas.has(b_key):
		_deltas[b_key] = {}
	_deltas[b_key][field] = value


func get_delta(b_key: String) -> Dictionary:
	return _deltas.get(b_key, {})


func has_delta(b_key: String) -> bool:
	return _deltas.has(b_key) and not (_deltas[b_key] as Dictionary).is_empty()


func clear_delta(b_key: String) -> void:
	_deltas.erase(b_key)


func delta_count() -> int:
	return _deltas.size()


func active_chunk_count() -> int:
	return _active_chunks.size()


func get_active_chunks() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for k: Vector2i in _active_chunks.keys():
		out.append(k)
	return out


func is_chunk_active(coord: Vector2i) -> bool:
	return _active_chunks.has(coord)


## Updates the active chunk window centered on `focus_pos` with radius `radius_chunks`.
## Returns {entered: Array[Vector2i], exited: Array[Vector2i], active_count: int}.
func update_active_chunks(focus_pos: Vector2, radius_chunks: int = 1) -> Dictionary:
	var center := chunk_coord_for(focus_pos)
	if center == _center and radius_chunks == _radius:
		var empty: Array[Vector2i] = []
		return {"entered": empty, "exited": empty.duplicate(), "active_count": _active_chunks.size()}
	_center = center
	_radius = radius_chunks
	var desired: Dictionary = {}
	for dy in range(-radius_chunks, radius_chunks + 1):
		for dx in range(-radius_chunks, radius_chunks + 1):
			desired[Vector2i(center.x + dx, center.y + dy)] = true

	var entered: Array[Vector2i] = []
	var exited: Array[Vector2i] = []
	for c: Vector2i in desired.keys():
		if not _active_chunks.has(c):
			entered.append(c)
	for c: Vector2i in _active_chunks.keys():
		if not desired.has(c):
			exited.append(c)
	_active_chunks = desired
	return {
		"entered": entered,
		"exited": exited,
		"active_count": _active_chunks.size(),
	}


## Deterministic helper: builds a stable baseline descriptor for a building slot
## and overlays any recorded player delta mutations.
func resolve_building_state(coord: Vector2i, building_id: String, templates: Array) -> Dictionary:
	var b_seed := building_seed(coord, building_id)
	var rng := make_rng(b_seed)
	var tpl_idx := rng.randi_range(0, maxi(0, templates.size() - 1)) if not templates.is_empty() else 0
	var state := {
		"key": building_key(coord, building_id),
		"chunk": coord,
		"seed": b_seed,
		"template_idx": tpl_idx,
		"tint_idx": rng.randi_range(0, 5),
		"rotation_steps": rng.randi_range(0, 3),
		"door_broken": false,
		"looted_containers": {},
		"moved_props": {},
	}
	var delta := get_delta(state.key)
	for field: String in delta.keys():
		state[field] = delta[field]
	return state


func to_dict() -> Dictionary:
	return {
		"world_seed": world_seed,
		"deltas": _deltas.duplicate(true),
		"summaries": _chunk_summaries.duplicate(true),
	}


func from_dict(data: Dictionary) -> void:
	_active_chunks.clear()
	_radius = -1
	world_seed = int(data.get("world_seed", world_seed))
	var d = data.get("deltas", {})
	_deltas = d.duplicate(true) if d is Dictionary else {}
	var s = data.get("summaries", {})
	_chunk_summaries = s.duplicate(true) if s is Dictionary else {}
