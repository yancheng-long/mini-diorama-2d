extends RefCounted
## Build both views from the runtime kit. Nothing in this file gets mounted
## into a live district. Each cell is [source, count, rows, row, offset, z,
## angle, crop and vertical step] in original world units.
const Kit:=preload("res://scripts/hand/buildings.gd")

static func _layers(items:Array[Dictionary],center:Vector2) -> Array:
	var out:=[]
	for it in items:
		var tex:Texture2D=it.tex
		var source:Variant=tex if tex.resource_path.is_empty() else tex.resource_path
		out.append([source,it.slices,it.rows,it.row,Vector2(it.pos)-center,it.get("z_offset",0.),
			float(it.rot),it.get("sub_rect",Rect2()),float(it.spacing_mul)*.85])
		if it.has("display_front"): out.back().append(it.display_front)
	return out


static func homes(c) -> void:
	for key:String in Kit.drawings():
		var options:={"floors":4,"west":3 if key=="step" else 4,"state":0}
		var plan:=Kit.residence(key,"preview",Kit.NAMES[key],Vector2.ZERO,options)
		var h:=LaneResidence.new()
		h.build(plan)
		var choices:=home_views(h)
		var entry:Dictionary=c._add("house/"+key,Kit.NAMES[key],"建筑","housing",choices,h.bounds.size,"建筑方案","单元","楼梯 门窗 露台 室内 户型 可调楼层 住宅")
		home_contacts(entry,h)

	var demo:=Kit.Arcade.from_lot(Rect2i(0,0,340,256),"gallery_4",4719,0,3)
	var block:=Kit.Section.new()
	block.build(Kit.Arcade.make(demo)[0])
	block.install(WorldData.new())
	var model:Dictionary=c._add("house/arcade","转角连廊住宅","建筑","housing",home_views(block),block.bounds.size,
		"建筑方案","单元","楼梯 门窗 露台 室内 住宅 一梯三户 开间 转角 阳台 错层 住宅 可调楼层")
	home_contacts(model,block)


static func shops(c) -> void:
	for i in Kit.TRADES.size():
		var name_:String=Kit.TRADES[i]
		var form:String=["full","bay","bevel","elbow","full","full","bevel","full"][i]
		var width:int=[92,60,112,88,104,84,108,136][i]
		var p:=Kit.shop({"id":"gallery","corner":[0,0],"size":[width,110],"trade":name_,"shape":form})
		var shop:=EnterableShop.new()
		var collision:Array[Rect2]=[]
		shop.setup_market(p,collision)
		var sets:=shop_views(shop)
		var entry:Dictionary=c._add("shop/"+name_,Kit.M.TRADES[i].name,"商铺","shop",sets,Vector2(shop.size),"商铺方案","沿街",
			"室内 可调面积 "+{"full":"方形","bay":"窄面","elbow":"L形 转角","bevel":"斜角 转角"}[form],2)
		shop_contacts(entry,shop,p)


# The footprint enclosing a building is a selection target, not a solid
# wall. Use the initial gameplay geometry for the exterior and each floor.
static func home_contacts(entry:Dictionary,h:LaneResidence) -> void:
	var center:=h.bounds.get_center()
	var exterior:Array[Rect2]=[]
	for rect:Rect2 in h._exterior_colliders:
		exterior.append(Rect2(rect.position-center,rect.size))
	entry.contacts=exterior
	entry.floor_contacts=[exterior]
	entry.floor_angles=[{}]
	for floor_no in range(1,entry.sets.size()):
		var indoor:Array[Rect2]=[]
		var angles:={}
		for uid:int in h.units_on_floor(floor_no):
			if not h.units.has(uid): continue
			flat_contacts(h,uid,center,indoor,angles)
		entry.floor_contacts.append(indoor)
		entry.floor_angles.append(angles)


static func flat_contacts(h:LaneResidence,uid:int,center:Vector2,shapes:Array,angles:Dictionary) -> void:
	var u:Dictionary=h.units[uid]
	for rect:Rect2 in h._unit_colliders_cache[uid]:
		shapes.append(Rect2(rect.position-center,rect.size))
	for obj:Dictionary in u.room_doors+[u.dining_table,u]:
		if not obj.broken and not obj.get("door_open",false):
			shapes.append(Rect2(obj.pos-obj.half-center,obj.half*2.))
	for ob:Dictionary in u.tilted:
		angles[shapes.size()]=ob.frame.get_rotation()
		shapes.append(Rect2(ob.frame.origin-center+ob.shape.position,ob.shape.size))


static func shop_contacts(entry:Dictionary,shop:EnterableShop,plan:Dictionary) -> void:
	var shapes:Array[Rect2]=[]
	for r in plan.local_colliders:
		shapes.append(Rect2(shop.corner+Vector2(r.position)-shop.center,Vector2(r.size)))
	if not shop.door_open:
		shapes.append(Rect2(shop.door_rect.position-shop.center,shop.door_rect.size))
	entry.contacts=shapes


static func home_views(h:LaneResidence,all_floors:=false,flats:Dictionary={}) -> Array:
	var exterior:Array[Dictionary]=[]
	h.append_draw_items(exterior,.85,{},{})
	var step:=h.slice_step(.85)
	var center:=h.bounds.get_center()
	var choices:=[_layers(exterior,center)]
	for room in h.room_cap_alpha: h.room_cap_alpha[room]=0.
	for floor_no in range(1,(h.floor_count if all_floors else 1)+1):
		var inside:Array[Dictionary]=[]
		for uid:int in h.units_on_floor(floor_no):
			if not h.units.has(uid): continue
			var u:Dictionary=h.units[uid]
			var first:=inside.size()
			h.active_unit_id=uid
			var frame:=h._world_rect(u.is_east,u.layout.frame)
			if h.facade_textures.has(uid%100):
				h._part(inside,h.facade_textures[uid%100],32,4,u.row,frame.get_center()-h.origin,0.,1.)
			h._interior(inside,u,0.,step,1.)
			h._append_furnishings(inside,{},{},u,0.,step)
			# The runtime adds entry doors in a separate pass across both wings.
			# Include this leaf in its own flat, once, in the closed rest pose.
			h._part(inside,WorldData.TEX_APT_DOOR,24,1,0,u.door_pos-h.origin,step,1.)
			inside.back().rot=u.get("angle0",0.)
			for mp:Dictionary in u.get("loose",[]):
				var vis:=RvSystem.pickup_visual(mp.kind)
				var item:=WorldData._make_item(vis.tex,vis.slices,1,0,mp.pos,.2,0)
				item.z_offset=mp.z_offset-h.floor_z_height(floor_no,.85)
				inside.append(item)
			if all_floors:
				var rooms:={}
				var areas:Dictionary=u.layout.interiors.duplicate()
				areas.merge(u.layout.extensions)
				areas.balcony=u.layout.balcony.grow(-3)
				for room:String in areas:
					var rect:=h._world_rect(u.is_east,areas[room])
					rooms[room]=Rect2(rect.position-frame.get_center(),rect.size)
				flats[uid]={"frame":frame,"rooms":rooms,"layers":_layers(inside.slice(first),frame.get_center())}
		if h is Kit.Section:
			var artist:=Kit.Section.FacadeKit.new(h,inside,.85,true)
			artist.alpha=1.
			artist.gallery(floor_no,true)
			artist.stair_pads(1)
		else:
			h._part(inside,h.RUNS[h.core],28,4,0,Vector2.ZERO,0.,1.)
		choices.append(_layers(inside,center))
	return choices


static func shop_views(shop:EnterableShop) -> Array:
	var a:Array[Dictionary]=[]
	var b:Array[Dictionary]=[]
	shop.roof_alpha=1.
	shop.append_draw_items(a,.85,false)
	shop.roof_alpha=0.
	b.append(WorldData._make_item(shop.floor_tex,1,1,0,shop.center,0.,0))
	shop.append_draw_items(b,.85,false)
	var sets:=[_layers(a,shop.center),_layers(b,shop.center)]
	return sets


# Crop the actual structural strips in source-pixel coordinates. No texture is
# generated. In a room view only the near sides are cut down to sill height.
static func _panel(out:Array,layer:Array,part:Rect2,center:Vector2,normal:Vector2) -> void:
	var xf:=Transform2D(layer[6],layer[4])
	xf.x=xf.x.round()
	xf.y=xf.y.round()
	var src:Rect2=layer[7]
	if not src.has_area():
		var texture:Texture2D=load(layer[0])
		src=Rect2(Vector2.ZERO,texture.get_size()/Vector2(layer[1],layer[2]))
	var rect:=Rect2(-src.size*.5,src.size)
	var visible:=rect.intersection(xf.inverse()*part)
	if not visible.has_area(): return
	var cropped:=layer.duplicate()
	cropped[7]=Rect2(src.position+visible.position-rect.position,visible.size)
	cropped[4]=xf*visible.get_center()-center
	cropped.append(normal)
	out.append(cropped)


static func section(unit:Dictionary,key:String) -> Dictionary:
	var r:Rect2=unit.rooms[key]
	var center:=r.get_center()
	var area:=r.grow(2.)
	var layers:=[]
	for i in unit.sets[0].size():
		var data:Array=unit.sets[0][i]
		var path:String=data[0]
		if i==0 or path.get_file() in ["arc_wall.png","arc_surface.png","arc_casement.png","arc_rail.png","arc_glass.png","arc_curtain.png"] or path==LaneResidence.STRIP.resource_path or path==LaneResidence.TILES.resource_path:
			_panel(layers,data,r,center,Vector2.ZERO)
			_panel(layers,data,Rect2(area.position,Vector2(area.size.x,2)),center,Vector2.DOWN)
			_panel(layers,data,Rect2(area.end-Vector2(area.size.x,2),Vector2(area.size.x,2)),center,Vector2.UP)
			_panel(layers,data,Rect2(area.position+Vector2(0,2),Vector2(2,r.size.y)),center,Vector2.RIGHT)
			_panel(layers,data,Rect2(r.end-Vector2(0,r.size.y),Vector2(2,r.size.y)),center,Vector2.LEFT)
		elif path in [WorldData.TEX_APT_ROOM_DOOR.resource_path,WorldData.TEX_APT_DOOR.resource_path]:
			var at:Vector2=data[4]
			var normal:=at.clamp(r.position,r.end)-at
			if normal.length()>4.1: continue
			var door:=data.duplicate()
			door[4]-=center
			door.append(normal.normalized())
			layers.append(door)
		elif r.has_point(data[4]):
			var layer:=data.duplicate()
			layer[4]-=center
			layers.append(layer)
	var sample:=unit.duplicate(false)
	sample.sets=[layers]
	sample.body=r.size
	sample.size=Vector3(area.size.x,area.size.y,32.)
	sample.contacts=[]
	sample.angles={}
	for i in unit.contacts.size():
		var rect:Rect2=unit.contacts[i]
		if not rect.intersects(area): continue
		if unit.angles.has(i):
			sample.angles[sample.contacts.size()]=unit.angles[i]
		else: rect=rect.intersection(area)
		sample.contacts.append(Rect2(rect.position-center,rect.size))
	return sample
