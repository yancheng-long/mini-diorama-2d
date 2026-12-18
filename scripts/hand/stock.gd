extends RefCounted
## Archived art uses one stable, unrotated local frame for all cropped strips.
## Texture bytes are loaded only for models in a mounted region / visible page.
const ROOT := "res://assets/sprites/field/"
const Fixtures := preload("res://scripts/street_finishes.gd")
const Home := preload("res://scripts/home_furnishing.gd")
static var _archive := {}


static func archive() -> Dictionary:
	if _archive.is_empty():
		_archive = JSON.parse_string(FileAccess.get_file_as_string("res://assets/field_stock.json"))
		var extra:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/refuge_stock.json"))
		for key in extra:
			assert(not _archive.has(key))
			extra[key].root="res://assets/sprites/refuge/"
			_archive[key]=extra[key]
	return _archive


static func span(size: Vector2, angle: float) -> Vector2:
	var x := Vector2.RIGHT.rotated(angle).abs()
	return x * size.x + Vector2(x.y, x.x) * size.y


static func pieces(key: String, row: int) -> Dictionary:
	var kind := key.get_slice("/",0)
	var model := key.get_slice("/",1)
	match kind:
		"field":
			var desc: Dictionary = archive()[model]
			var layers := []
			for p in desc.parts:
				layers.append([desc.get("root",ROOT)+p[0], int(p[1]), int(desc.get("rows",1)), row, Vector2(p[2],p[3]), float(p[4])])
			return {"layers":layers,"body":Vector2(desc.body[0],desc.body[1]),
				"height":float(desc.size[2]),"coated":true,"feet":desc.get("feet",[]),"cover":desc.get("cover",[]), "sway":desc.get("sway",0.),"fps":desc.get("fps",0.)}
		"trim":
			var f: Dictionary = Fixtures.FITTINGS[model]
			return {"layers":[[f.tex.resource_path, int(f.size.z), 1, 0, Vector2.ZERO, 0.]],
				"body":Vector2.ZERO,"height":float(f.size.z),"coated":true}
		"home":
			var i := Home.ITEMS.keys().find(model)
			assert(i >= 0 and row in [0,1,2])
			return {"layers":[[LaneResidence.FURNITURE.resource_path,32,Home.ITEMS.size()*3,
				row*Home.ITEMS.size()+i,Vector2.ZERO,0.]],"body":Vector2(Home.ITEMS[model]),"height":0.,"coated":false}
	assert(false, "没有可摆放的资源 "+key)
	return {}


static func supports(pack:Dictionary,frame:Transform2D) -> Array[Rect2]:
	var rects:Array[Rect2]=[]
	for foot in pack.get("feet",[]):
		var size:=span(Vector2(foot[2],foot[3]),frame.get_rotation())
		rects.append(Rect2(frame*Vector2(foot[0],foot[1])-size*.5,size))
	return rects


static func place(d: Dictionary, p: Dictionary, frame: Transform2D, z: float) -> void:
	var world:WorldData=d.part
	var pack := pieces(p.asset, int(p.get("row",0)))
	for layer in pack.layers:
		var item := WorldData._make_item(load(layer[0]),layer[1],layer[2],layer[3],frame * layer[4],frame.get_rotation(),0)
		item.instance_id = p.id
		item.z_offset = layer[5] + z
		if pack.coated: item.field_stock = true
		if pack.get("sway",0.)>0.:
			item.wind_sway=pack.sway
			item.wind_trunk_frac=.09
		if pack.get("fps",0.)>0.:
			d.effects.append({"item":item,"fps":pack.fps})
		else:
			world.static_props.append(item)
		if p.has("supply"):
			assert(is_zero_approx(z) and is_zero_approx(frame.get_rotation()) and pack.layers.size()==1)
			var c:=SearchableContainer.create_instance(p.id,"rv_cabinet",frame.origin,pack.body*.5,
				item.tex,item.tex,WorldData.TEX_UI_RV_CABINET_HD,null,p.supply)
			c.merge({"world_slices":item.slices,"name":p.get("label","补给箱"),"baked_in_shell":true},true)
			world.searchable_containers.append(c)
	var dims:Vector2 = pack.body
	if p.get("solid",true): world.colliders.append_array(supports(pack,frame))
	var awning:Array=pack.get("cover",[])
	if not awning.is_empty(): dims=Vector2(awning[0],awning[1])
	if dims.x <= 0 or dims.y <= 0: return
	var size := span(dims,frame.get_rotation())
	var bounds := Rect2(frame.origin - size*.5,size)
	if awning.is_empty() and p.get("solid",true): world.colliders.append(bounds)
	if p.get("shadow",true) and pack.height > 1:
		world.shadow_casters.append({"rect":bounds, "height":pack.height + z/.85, "view_height":pack.height*.85+z})
