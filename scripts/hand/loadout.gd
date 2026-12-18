extends RefCounted
## Carry inventory, belt, equipment and RV supplies with the level deltas.
## Player/RV positions always come from the authored spawn pads. A revised
## footprint therefore cannot strand a previous visitor inside a wall.
const GAME:=["bag","has_revolver","has_flashlight","flashlight_has_battery","flashlight_battery"]
const RV:=["inner_pickups","rain_mod_state","has_rain_collector","turntable_placed","rain_build_slots",
	"rain_build_clicks","rain_water","sponge_durability","sponge_depleted_alerted"]


static func encode(value:Variant) -> String:
	return Marshalls.variant_to_base64(_map(value,false),false)


static func decode(payload:String) -> Variant:
	# Never permit object instantiation by the Variant decoder.
	return _map(Marshalls.base64_to_variant(payload,false),true)


static func _map(v:Variant,reading:bool) -> Variant:
	if v is Array:
		var array:Array=[]
		for item in v: array.append(_map(item,reading))
		return array
	if v is Dictionary:
		if reading and v.has("@texture"):
			var path:=String(v["@texture"]).simplify_path()
			if path.begins_with("res://assets/sprites/") and ResourceLoader.exists(path,"Texture2D"):
				return load(path)
			return null
		var out:Dictionary={}
		for k in v: out[k]=_map(v[k],reading)
		return out
	if v is Texture2D: return {"@texture":v.resource_path}
	if typeof(v)==TYPE_OBJECT or v is Callable: return null
	return v


static func _read(obj,keys:Array) -> Dictionary:
	var out:={}
	for k in keys: out[k]=obj.get(k)
	return out


static func _put(obj,src:Dictionary,keys:Array) -> void:
	for k in keys:
		if not src.has(k) or typeof(obj.get(k))!=typeof(src[k]): continue
		if src[k] is Array:
			obj.get(k).assign(src[k])
		else:
			obj.set(k,src[k])


static func capture(game) -> bool:
	var bag=game.hud.backpack
	# A drag or unconfirmed deal is not a committed item transfer. Keep the
	# last complete autosave rather than dropping one half of a transaction.
	if not bag._dragging.is_empty() or not bag._scoop_items.is_empty() or not game._trade_phase.is_empty():
		return false
	var data:={"pouch":bag.pouch_items,"belt":game.hud.hotbar.slots,"worn":bag.equip_panel.equipment.worn,
		"gold":game.hud.gold_hud.gold,"next_uid":bag.inventory.next_uid,"tape":bag.cassette_deck.loaded_id,
		"disc":bag.turntable_deck.loaded_id,"ammo":game.combat.ammo,"trunk":{},
		"equipment":_read(game,GAME),"rv":_read(game.rv,RV)}
	for c in game.rv.inner_containers:
		data.trunk[c.id]=_read(c,["searched_world","zones","next_z"])
	game.chunk_store.record_delta("carry","v1",encode(data))
	return true


static func restore(game) -> void:
	var packet:String=game.chunk_store.get_delta("carry").get("v1","")
	if packet.is_empty(): return
	var data=decode(packet)
	if not data is Dictionary or not data.has_all(["pouch","belt","worn","equipment","rv","trunk","next_uid","gold","disc","tape","ammo"]):
		push_warning("随身物品记录异常，保留原存档。")
		game.hand.progress.writable=false
		return
	var bag=game.hud.backpack
	bag.inventory.next_uid=data.next_uid
	bag.pouch_items.assign(data.pouch)
	game.hud.hotbar.slots.assign(data.belt)
	bag.equip_panel.equipment.worn=data.worn
	bag.equip_panel.equipment._dirty=true
	bag.cassette_deck.loaded_id=data.tape
	bag.turntable_deck.loaded_id=data.disc
	game.hud.gold_hud.gold=data.gold
	game.hud.gold_hud._display_gold=float(data.gold)
	game.combat.ammo.assign(data.ammo)
	_put(game,data.equipment,GAME)
	_put(game.rv,data.rv,RV)
	bag.turntable_deck.installed=game.rv.turntable_placed
	for c in game.rv.inner_containers:
		if data.trunk.has(c.id):
			_put(c,data.trunk[c.id],["searched_world","zones","next_z"])
	game.rv.sync_world_positions()
