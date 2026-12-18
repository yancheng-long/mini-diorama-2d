extends RefCounted

## Authored world deltas never depend on insertion order, region coordinates or packed textures.
## Object baselines stay with the live region; disk carries only changed gameplay fields.
const Carry:=preload("res://scripts/hand/loadout.gd")
const FIELDS := ["door_open","door_angle","locked","broken","hp","crack_stage","collected","searched_world","zones","next_z"]
var path := ""
var writable := false
var store: WorldChunkStore


func open(level_id: String, registry: WorldChunkStore, persist: bool) -> void:
	store = registry
	path = "user://hand_%s_v1.json" % level_id
	writable = persist
	if persist and FileAccess.file_exists(path) and not store.load_from_file(path):
		writable = false
		push_warning("无法读取手工关卡进度，保留原存档并以只读模式进入。")


func _fields(obj, table: bool) -> Dictionary:
	if obj is EnterableShop:
		return {"door_open":obj.door_open,"door_angle":obj.door_angle}
	var values := {}
	for field in FIELDS:
		if obj.has(field):
			values[field] = obj[field]
	if table:
		values.pos = obj.pos
	return values


func _bind(index:Dictionary, key:String, obj, table:=false) -> void:
	assert(not index.has(key), "重复关卡存档 ID "+key)
	var first := _fields(obj,table).duplicate(true)
	index[key] = [obj,first,table]
	var packed:String = store.get_delta(key).get("v1","")
	if packed.is_empty():
		return
	var change = Carry.decode(packed)
	if change is Dictionary:
		for k in change:
			if first.has(k) and typeof(first[k]) == typeof(change[k]):
				if k=="pos":
					obj.pos = first.pos + change.pos
				else:
					obj[k] = change[k]


func bind(d: Dictionary) -> void:
	var idx := {}
	var part: WorldData = d.part
	for item in part.misc_pickups:
		_bind(idx,"pickup/"+item.placement,item)
	for sh in part.enterable_shops:
		_bind(idx,"shop/"+sh.id,sh)
	for c in part.searchable_containers:
		_bind(idx,"container/"+c.id,c)
	for h:LaneResidence in part.apartments:
		var prefix := "house/"+h.building_id+"/"
		_bind(idx,prefix+"roof",h.terrace)
		for unit in h.units.values():
			var key:String = prefix + str(unit.id)
			_bind(idx,key,unit)
			for detail in unit.get("details",[]):
				if detail.has("collected"):
					_bind(idx,key+"/detail/"+detail.id,detail)
			for door in unit.room_doors:
				_bind(idx,key+"/door/"+door.room,door)
			for item in unit.containers:
				_bind(idx,"container/"+item.id,item)
			if unit.get("dining_table") is Dictionary:
				h.fit_dining_set(unit)
				var table:Dictionary=unit.dining_table
				var initial:Vector2=table.pos
				_bind(idx,key+"/table",table,true)
				# A delta from an earlier drawing can land inside a new cabinet.
				# Preserve all the other fields and only reject an impossible move.
				if unit.has("locations") and table.pos!=initial and h.collides_dining_table(table.pos,unit.id):
					table.pos=initial
	d.bindings = idx


func capture(d:Dictionary) -> void:
	for key in d.bindings:
		var binding:Array = d.bindings[key]
		var first:Dictionary = binding[1]
		var now := _fields(binding[0],binding[2])
		var diff := {}
		for k in now:
			if now[k] != first[k]:
				diff[k] = (now.pos-first.pos) if k=="pos" else now[k]
		if diff.is_empty():
			store.clear_delta(key)
		else:
			store.record_delta(key,"v1",Carry.encode(diff))


func restore_drops(world:WorldData) -> void:
	var data:String = store.get_delta("ground").get("v1","")
	if data.is_empty(): return
	var drops = Carry.decode(data)
	if drops is Array:
		for item in drops:
			if item is Dictionary and item.get("pos") is Vector2 and item.has("kind"):
				world.misc_pickups.append(item)


func save(world:WorldData, active:Dictionary) -> bool:
	if not writable: return false
	for d in active.values(): capture(d)
	var drops := world.misc_pickups.filter(func(item): return not item.has("placement") and not item.get("collected",false))
	if drops.is_empty():
		store.clear_delta("ground")
	else:
		store.record_delta("ground","v1",Carry.encode(drops))
	var ok := store.save_to_file(path)
	if not ok: push_warning("手工地图进度写入失败，原存档已保留。")
	return ok
