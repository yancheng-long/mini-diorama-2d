extends RefCounted
## Archived art uses one stable, unrotated local frame for all cropped strips.
## Texture bytes are loaded only for models in a mounted region / visible page.
const ROOT := "res://assets/sprites/field/"
const Fixtures := preload("res://scripts/street_finishes.gd")
const Home := preload("res://scripts/home_furnishing.gd")
static var _archive := {}
static var _home_proxies := {}
static var _rooms:={}
const ARCADE:=preload("res://assets/sprites/arc_home.png")
const ROOM_ATLAS:="res://assets/sprites/lane_keepsakes.png"


static func rooms() -> Dictionary:
	if _rooms.is_empty():
		_rooms=JSON.parse_string(FileAccess.get_file_as_string("res://assets/flat_stock.json"))
	return _rooms.pieces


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


# Half-open slice range. Rows share the floor offset but not the top.
static func home_range(image:Image,row:int) -> Vector2i:
	var width:=image.get_width()/32
	var height:=image.get_height()/(Home.ITEMS.size()*3)
	var pixels:=image.get_region(Rect2i(0,row*height,image.get_width(),height)).get_used_rect()
	assert(pixels.has_area() and pixels.position.x/width==Home.FLOOR_SLICES)
	return Vector2i(Home.FLOOR_SLICES,ceili(float(pixels.end.x)/width))


# The existing searchable-container hit test consumes one complete strip.
# Only make this compact proxy when a separate furniture instance has supplies.
# It is shared by row, never recreated on hover or when its region reloads.
static func _home_proxy(item:Dictionary) -> Dictionary:
	var key:=Vector2i(int(item.tex==ARCADE),item.row)
	if _home_proxies.has(key): return _home_proxies[key]
	var sheet:Image=item.tex.get_image()
	var run:=home_range(sheet,item.row)
	var size:=Vector2i(item.sub_rect.size)
	var step:=sheet.get_size()/Vector2i(item.slices,item.rows)
	var count:=run.y-run.x
	var proxy:=Image.create(size.x*count,size.y,false,sheet.get_format())
	for i in count:
		var start:=Vector2i(i+run.x,item.row)*step+Vector2i(item.sub_rect.position)
		proxy.blit_rect(sheet,Rect2i(start,size),Vector2i(i*size.x,0))
	var result:={"tex":ImageTexture.create_from_image(proxy),"slices":count}
	_home_proxies[key]=result
	return result


static func pieces(key: String, row: int) -> Dictionary:
	var kind := key.get_slice("/",0)
	var model := key.get_slice("/",1)
	match kind:
		"room":
			var index:=rooms()
			var piece:Dictionary=index[model]
			var size:=Vector2(piece.size[0],piece.size[1])
			assert(row==0)
			var strip:=[ROOM_ATLAS,int(_rooms.slices),index.size(),int(piece.row),Vector2.ZERO,0.,0.,Rect2(Vector2.ZERO,size),.85]
			return {"layers":[strip],"body":size if piece.mount=="ground" else Vector2.ZERO,
				"height":float(piece.size[2]),"coated":false}
		"field":
			var desc: Dictionary = archive()[model]
			var layers := []
			var pivot:Array=desc.get("pivot",[0,0])
			var origin:=Vector2(pivot[0],pivot[1])
			for p in desc.parts:
				layers.append([desc.get("root",ROOT)+p[0], int(p[1]), int(desc.get("rows",1)), row, origin+Vector2(p[2],p[3]), float(p[4])])
			return {"layers":layers,"body":Vector2(desc.body[0],desc.body[1]),
				"height":float(desc.size[2]),"coated":true,"feet":desc.get("feet",[]),"cover":desc.get("cover",[]), "sway":desc.get("sway",0.),"fps":desc.get("fps",0.)}
		"trim":
			var f: Dictionary = Fixtures.FITTINGS[model]
			return {"layers":[[f.tex.resource_path, int(f.size.z), 1, 0, Vector2.ZERO, 0.]],
				"body":Vector2.ZERO,"height":float(f.size.z),"coated":true}
		"home","arc":
			var i := Home.ITEMS.keys().find(model)
			assert(i >= 0 and row in [0,1,2])
			# Same cut as LaneResidence._piece. Standalone props sit directly on
			# the ground, so their first occupied slice is at the requested Z.
			var body:=Vector2(Home.ITEMS[model])
			var cut:=Rect2(Vector2.ONE*Home.SPRITE_MARGIN,body)
			var atlas:=ARCADE if kind=="arc" else LaneResidence.FURNITURE
			return {"layers":[[atlas.resource_path,32,Home.ITEMS.size()*3,
				row*Home.ITEMS.size()+i,Vector2.ZERO,-Home.FLOOR_SLICES*.85,0.,cut,.85]],
				"body":body,"height":0.,"coated":false}
	assert(false, "没有可摆放的资源 "+key)
	return {}


# Local rectangles are shared by assembly, the turntable and placement checks.
# A cover casts a shadow, but only its individual posts block movement.
static func contacts(pack:Dictionary) -> Array[Rect2]:
	var rects:Array[Rect2]=[]
	for foot in pack.get("feet",[]):
		var size:=Vector2(foot[2],foot[3])
		rects.append(Rect2(Vector2(foot[0],foot[1])-size*.5,size))
	var body:Vector2=pack.body
	if pack.get("cover",[]).is_empty() and body.x>0 and body.y>0:
		rects.append(Rect2(-body*.5,body))
	return rects


static func prop_contact(spec:Dictionary) -> Rect2:
	return Rect2(Vector2(spec.get("col_offset",Vector2.ZERO))-spec.col_size*.5,spec.col_size)


# Keep the ordinary Rect2 fast path for cardinal placements. An oblique
# box uses its enclosing rectangle only for spatial indexing.
static func fit(d:Dictionary,frame:Transform2D,local:Rect2) -> Rect2:
	var center:=frame*local.get_center()
	var size:=local.size
	if is_zero_approx(frame.x.x):
		size=Vector2(size.y,size.x)
	elif not is_zero_approx(frame.x.y):
		size=span(size,frame.get_rotation())
		d.turns[d.part.colliders.size()]=[frame.inverse(),local]
	return Rect2(center-size*.5,size)


static func place(d: Dictionary, p: Dictionary, frame: Transform2D, z: float) -> void:
	var world:WorldData=d.part
	var pack := pieces(p.asset, int(p.get("row",0)))
	for layer in pack.layers:
		var item := WorldData._make_item(load(layer[0]),layer[1],layer[2],layer[3],frame * layer[4],frame.get_rotation(),0)
		item.instance_id = p.id
		item.z_offset = layer[5] + z
		if layer.size()>6:
			item.rot+=layer[6]
			if layer[7].has_area(): item.sub_rect=layer[7]
			item.spacing_mul=layer[8]/.85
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
			var source:=_home_proxy(item) if item.tex in [LaneResidence.FURNITURE,ARCADE] else item
			var c:=SearchableContainer.create_instance(p.id,"rv_cabinet",frame.origin,pack.body*.5,
				source.tex,source.tex,WorldData.TEX_UI_RV_CABINET_HD,null,p.supply)
			c.merge({"world_slices":source.slices,"name":p.get("label","补给箱"),"baked_in_shell":true},true)
			world.searchable_containers.append(c)
	var dims:Vector2 = pack.body
	if p.get("solid",true):
		for local in contacts(pack):
			world.colliders.append(fit(d,frame,local))
	var awning:Array=pack.get("cover",[])
	if not awning.is_empty(): dims=Vector2(awning[0],awning[1])
	if dims.x <= 0 or dims.y <= 0: return
	var size := span(dims,frame.get_rotation())
	var bounds := Rect2(frame.origin - size*.5,size)
	if p.get("shadow",true) and pack.height > 1:
		world.shadow_casters.append({"rect":bounds, "height":pack.height + z/.85, "view_height":pack.height*.85+z})
