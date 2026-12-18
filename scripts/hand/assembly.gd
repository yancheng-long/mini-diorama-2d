extends RefCounted

# Authored placements have immutable keys. A child follows the local frame
# of an earlier object, even when the whole group is moved or turned.
static func point(v:Array) -> Vector2:
	return Vector2(v[0],v[1])


static func bounds(a:Array) -> Rect2:
	return Rect2(a[0],a[1],a[2],a[3])


const Stock := preload("res://scripts/hand/stock.gd")


static func objects(d: Dictionary) -> void:
	var part: WorldData = d.part
	var anchors := {}
	d.turns={}
	preload("res://scripts/hand/buildings.gd").place(d,anchors)
	d.effects=[]
	d.emitters=[]
	var heights := {}
	for p in d.spec.get("objects",[]):
		var parent:Transform2D = anchors[p.parent] if p.has("parent") else Transform2D.IDENTITY
		var frame := parent * Transform2D(deg_to_rad(p.get("angle",0)),point(p.pos))
		assert(not anchors.has(p.id), "重复摆放编号 "+p.id)
		anchors[p.id] = frame
		var z := float(heights.get(p.get("parent",""),0.)) + float(p.get("z",0.))
		heights[p.id] = z
		if p.has("glow"):
			var light:Array=p.glow
			var tint:=Color.html(light[2])
			d.emitters.append({"pos":frame.origin,"z":z+light[0],"radius":float(light[1]),
				"rgb":tint*float(light[3]),"flicker":p.get("flicker",false),"sun":float(p.get("sun",0.))})
		if not p.has("asset"): continue
		if p.asset.begins_with("world/"):
			var kind:String=p.asset.trim_prefix("world/")
			assert(ItemCatalog.SPECS.has(kind) and ItemCatalog.spec(kind).has("world_tex"))
			var vis:=RvSystem.pickup_visual(kind)
			part.misc_pickups.append({"placement":p.id,"kind":kind,"name":vis.name,
				"pos":frame.origin,"z_offset":z,"count":1,"collected":false})
			continue
		if "/" in p.asset:
			Stock.place(d,p,frame,z)
			continue
		var spec:Dictionary = WorldPropCatalog.get_catalog()[p.asset]
		var bundle := WorldPropCatalog.make_prop_bundle(p.asset,frame.origin,frame.get_rotation())
		assert(not bundle.is_empty(), "未登记素材 "+str(p.asset))
		var item:Dictionary = bundle.item
		item.instance_id = p.id
		if p.asset=="tree_real":
			item.tex = WorldData.TEX_TREE_REAL[int(p.get("row",0))]
		elif p.has("row"):
			item.row = int(p.row)
		item.z_offset = z
		if p.get("powered",true) and (p.asset in ["street_lamp","yj_lamp"] or spec.get("role","")=="lamp" or spec.has("bulb")):
			part._register_lamp(p.asset,frame.origin,frame.get_rotation())
		var first := part.static_props.size()
		var solid:bool=p.get("solid",true)
		if solid:
			bundle.collider=Stock.fit(d,frame,Stock.prop_contact(spec))
			if bundle.shadow_caster.has("rect") and not spec.has("crown"):
				bundle.shadow_caster.rect=bundle.collider
		part._append_bundle(bundle)
		for i in range(first+1,part.static_props.size()):
			part.static_props[i].z_offset += z
		if not solid: part.colliders.pop_back()
		if not p.get("shadow",true) and not bundle.shadow_caster.is_empty():
			part.shadow_casters.pop_back()
	d.frames = anchors
	for area in d.spec.get("barriers",[]):
		part.colliders.append(bounds(area))
	for i in part.colliders.size():
		if d.turns.has(i):
			var turn:Array=d.turns[i]
			part.chunks.register_turned_wall(part.colliders[i],turn[0],turn[1])
		else:
			part.chunks.register_wall(part.colliders[i],false)
	d.erase("turns")
	for caster in part.shadow_casters:
		part.chunks.register_shade(caster,float(caster.height)*.85*WorldData.MAX_SHADOW_PROJECTION)
