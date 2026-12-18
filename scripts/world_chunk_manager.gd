class_name WorldChunkManager
extends RefCounted

# Persistence and render chunks share coordinates. Narrow gameplay queries
# use smaller cells; cost depends on local occupancy and query area.
const CHUNK_SIZE := WorldChunkStore.CHUNK_SIZE
const CELL := 64.0
var _walls := {}
var _shop_doors := {}
var _shade := {}
var _flats := {}
var _last_radius := -1
var _prop_window := Rect2i()
var _prop_cache: Array[Dictionary] = []


var _static_colliders_l0: Dictionary = {}  # Vector2i -> Array[Rect2]
var _static_colliders_l1: Dictionary = {}  # Vector2i -> Array[Rect2]
var _buildings_by_chunk: Dictionary = {}   # Vector2i -> Array[Dictionary]
var _props_by_chunk: Dictionary = {}       # Vector2i -> source indices
var _containers := {}
var _sight := {}
var _turned_walls := {}
var all_buildings: Array[Dictionary] = []
var all_props: Array[Dictionary] = []
var _active_chunks_cache: Array[Vector2i] = []
var _last_center_chunk := Vector2i(99999, 99999)


func clear() -> void:
	_suffix.clear()
	_permanent_props = -1
	_flats.clear()
	_containers.clear()
	_sight.clear()
	_walls.clear()
	_turned_walls.clear()
	_shop_doors.clear()
	_shade.clear()
	_prop_window = Rect2i()
	_prop_cache.clear()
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
	_index(_static_colliders_l1 if road_layer == 1 else _static_colliders_l0, rect, rect)


func register_building(b: Dictionary) -> void:
	all_buildings.append(b)
	var key := world_to_chunk(Vector2(b.pos))
	if not _buildings_by_chunk.has(key):
		_buildings_by_chunk[key] = []
	(_buildings_by_chunk[key] as Array).append(b)
	if b.has("collider"):
		register_collider(b.collider as Rect2, int(b.get("road_layer", 0)))


func register_prop(p: Dictionary) -> void:
	_prop_window = Rect2i()
	all_props.append(p)
	var key := world_to_chunk(Vector2(p.pos))
	if not _props_by_chunk.has(key):
		_props_by_chunk[key] = []
	(_props_by_chunk[key] as Array).append(all_props.size() - 1)
	if p.has("collider"):
		register_collider(p.collider as Rect2, int(p.get("road_layer", 0)))


func get_active_chunks(center: Vector2, radius_chunks: int = 1) -> Array[Vector2i]:
	var cc := world_to_chunk(center)
	if radius_chunks == _last_radius and cc == _last_center_chunk and not _active_chunks_cache.is_empty():
		return _active_chunks_cache
	_last_radius = radius_chunks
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
	var c0 := Vector2i(((pos - Vector2.ONE * rad) / CELL).floor())
	var c1 := Vector2i(((pos + Vector2.ONE * rad) / CELL).floor())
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
				out.append(all_props[p])
	return out


# Borrowed array, stable insertion order including equal-depth ties.
func props_in_view(center: Vector2, radius: float) -> Array[Dictionary]:
	var lo := world_to_chunk(center - Vector2.ONE * radius)
	var hi := world_to_chunk(center + Vector2.ONE * radius)
	var window := Rect2i(lo, hi - lo + Vector2i.ONE)
	if window != _prop_window:
		_prop_window = window
		var indices: Array[int] = []
		for y in range(lo.y, hi.y + 1):
			for x in range(lo.x, hi.x + 1):
				var cell := Vector2i(x,y)
				if _props_by_chunk.has(cell):
					indices.append_array(_props_by_chunk[cell])
		indices.sort()
		_prop_cache.clear()
		for i in indices:
			_prop_cache.append(all_props[i])
	return _prop_cache


func _index(grid: Dictionary, bounds: Rect2, value: Variant) -> void:
	var lo := Vector2i((bounds.position / CELL).floor())
	var hi := Vector2i((bounds.end / CELL).floor())
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var key := Vector2i(x, y)
			if not grid.has(key):
				grid[key] = []
			grid[key].append(value)


const DOOR_MARGIN := 24.0

func register_shop(shop:EnterableShop) -> void:
	if not shop.mixed:
		_index(_shop_doors,shop.door_rect.grow(DOOR_MARGIN),shop)

func hits_shop_door(pos:Vector2,radius:float,shops:Array) -> bool:
	var candidates:Array = shops
	if radius <= DOOR_MARGIN:
		var key := Vector2i((pos/CELL).floor())
		if not _shop_doors.has(key):
			return false
		candidates = _shop_doors[key]
	for shop:EnterableShop in candidates:
		if not shop.mixed and not shop.door_open and shop.door_rect.grow(radius).has_point(pos):
			return true
	return false


func register_wall(rect: Rect2, opaque := true) -> void:
	_index(_walls, rect, rect)
	if opaque:
		_index(_sight, rect, rect)


# Register once when an authored region mounts. The same stream suffix
# as ordinary walls removes these buckets on unload and rebuilds them on reentry.
func register_turned_wall(bounds:Rect2,to_local:Transform2D,shape:Rect2) -> void:
	_index(_turned_walls,bounds,[to_local,shape])


# Index the entire footprint, including the two cells across a chunk seam.
# Actors and vehicles probe at most 24 u away from a wall.
func register_apartment(block: ApartmentBuildingSystem) -> void:
	_index(_flats, block.bounds.grow(24.0), block)


func apartment_at(point: Vector2, margin := 0.0) -> ApartmentBuildingSystem:
	var key := Vector2i((point / CELL).floor())
	var near:ApartmentBuildingSystem
	var gap:=margin
	if _flats.has(key):
		for block: ApartmentBuildingSystem in _flats[key]:
			if not block.bounds.grow(margin).has_point(point): continue
			if block.is_point_in_building_footprint(point): return block
			if margin<=0.: continue
			for area:Rect2 in block.footprint_parts():
				var d:=(point-area.get_center()).abs()-area.size*.5
				if maxf(d.x,d.y)<gap:
					gap=maxf(d.x,d.y)
					near=block
	return near


func blocks_sight(a: Vector2, b: Vector2) -> bool:
	var lo := Vector2i((a.min(b) / CELL).floor())
	var hi := Vector2i((a.max(b) / CELL).floor())
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var key := Vector2i(x, y)
			if _sight.has(key):
				for rect: Rect2 in _sight[key]:
					if _segment_hits_rect(a, b, rect):
						return true
	return false


func register_container(index: int, pos: Vector2) -> void:
	_index(_containers, Rect2(pos, Vector2.ZERO), index)


func containers_near(source: Array[Dictionary], center: Vector2, radius: float) -> Array[Dictionary]:
	# Preserve registration order for overlapping hit tests. Small districts
	# are cheaper to scan directly than to gather from mostly empty cells.
	if source.size() <= 16:
		return source
	var lo := Vector2i(((center - Vector2.ONE * radius) / CELL).floor())
	var hi := Vector2i(((center + Vector2.ONE * radius) / CELL).floor())
	var indices: Array[int] = []
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var key := Vector2i(x, y)
			if _containers.has(key):
				indices.append_array(_containers[key])
	indices.sort()
	var result: Array[Dictionary] = []
	for i in indices:
		result.append(source[i])
	return result


# Preserve the rectangular grow test used for district movement.
func hits_wall(pos: Vector2, radius: float) -> bool:
	var lo := Vector2i(((pos - Vector2.ONE * radius) / CELL).floor())
	var hi := Vector2i(((pos + Vector2.ONE * radius) / CELL).floor())
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var key := Vector2i(x, y)
			if _walls.has(key):
				for rect: Rect2 in _walls[key]:
					if rect.grow(radius).has_point(pos):
						return true
	if not _turned_walls.is_empty():
		# A locally grown corner can reach sqrt(2)*radius across a cell edge.
		var pad:=Vector2.ONE*(radius*sqrt(2.))
		lo=Vector2i(((pos-pad)/CELL).floor())
		hi=Vector2i(((pos+pad)/CELL).floor())
		for y in range(lo.y,hi.y+1):
			for x in range(lo.x,hi.x+1):
				var key:=Vector2i(x,y)
				if not _turned_walls.has(key): continue
				for box:Array in _turned_walls[key]:
					var local:Rect2=box[1]
					if local.grow(radius).has_point(box[0]*pos): return true
	return false


func register_shade(caster: Dictionary, max_projection: float) -> void:
	_index(_shade, caster.rect.grow(max_projection + 7.0), caster)


# Read-only broad phase shared with street visibility. Include the edge
# feather around a short pole even if it falls in the adjacent cell.
func shade_near(pos: Vector2) -> Array:
	return _shade.get(Vector2i((pos / CELL).floor()), [])


const SHADOW_SAMPLES := [0.22, 0.48, 0.74, 1.0]

func in_static_shadow(pos: Vector2, projection: Vector2) -> bool:
	var key := Vector2i((pos / CELL).floor())
	if not _shade.has(key):
		return false
	for caster: Dictionary in _shade[key]:
		var rect: Rect2 = caster.rect
		var offset := projection * (float(caster.height) * 0.85)
		if caster.get("swept", false):
			if _segment_hits_rect(pos, pos - offset, rect):
				return true
			continue
		for k: float in SHADOW_SAMPLES:
			if rect.has_point(pos - offset * k):
				return true
	return false


static func _segment_hits_rect(a: Vector2, b: Vector2, r: Rect2) -> bool:
	var d := b - a
	var t0 := 0.0
	var t1 := 1.0
	if absf(d.x) < 0.0001:
		if a.x < r.position.x or a.x > r.end.x:
			return false
	else:
		var inv_x := 1.0 / d.x
		var tx0 := (r.position.x - a.x) * inv_x
		var tx1 := (r.end.x - a.x) * inv_x
		if tx0 > tx1:
			var tmp := tx0
			tx0 = tx1
			tx1 = tmp
		t0 = maxf(t0, tx0)
		t1 = minf(t1, tx1)
		if t0 > t1:
			return false
	if absf(d.y) < 0.0001:
		if a.y < r.position.y or a.y > r.end.y:
			return false
	else:
		var inv_y := 1.0 / d.y
		var ty0 := (r.position.y - a.y) * inv_y
		var ty1 := (r.end.y - a.y) * inv_y
		if ty0 > ty1:
			var tmp2 := ty0
			ty0 = ty1
			ty1 = tmp2
		t0 = maxf(t0, ty0)
		t1 = minf(t1, ty1)
		if t0 > t1:
			return false
	return t1 >= 0.0 and t0 <= 1.0

# Streamed indices occupy a reversible suffix. Buckets crossing the edge
# of the permanent district must keep the original entries in order.
var _suffix := []
var _permanent_props := -1

func reset_stream() -> void:
	if _permanent_props < 0:
		_permanent_props = all_props.size()
	all_props.resize(_permanent_props)
	_prop_window = Rect2i()
	_prop_cache.clear()
	while not _suffix.is_empty():
		var entry:Array = _suffix.pop_back()
		if entry[2]:
			entry[0][entry[1]].resize(entry[2])
		else:
			entry[0].erase(entry[1])

func _extend(grid:Dictionary,key:Vector2i,values:Array) -> void:
	if not grid.has(key):
		grid[key] = []
	_suffix.append([grid,key,grid[key].size()])
	grid[key].append_array(values)

func attach_stream(part:WorldData,offset:int) -> void:
	for field in ["_walls","_turned_walls","_shop_doors","_shade","_flats","_sight","_static_colliders_l0"]:
		var source:Dictionary = part.chunks.get(field)
		for key in source:
			_extend(get(field),key,source[key])
	for prop in part.static_props:
		_extend(_props_by_chunk,world_to_chunk(prop.pos),[all_props.size()])
		all_props.append(prop)
	for i in part.searchable_containers.size():
		var point:Vector2 = part.searchable_containers[i].pos
		_extend(_containers,Vector2i((point/CELL).floor()),[offset+i])
