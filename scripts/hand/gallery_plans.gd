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
	return out


static func homes(c) -> void:
	for key:String in Kit.drawings():
		var options:={"floors":4,"west":3 if key=="step" else 4,"state":0}
		var plan:=Kit.residence(key,"preview",Kit.NAMES[key],Vector2.ZERO,options)
		var h:=LaneResidence.new()
		h.build(plan)
		var choices:=home_views(h)
		c._add("house/"+key,Kit.NAMES[key],"建筑","housing",choices,h.bounds.size,"建筑方案","单元","楼梯 门窗 露台 室内 户型 可调楼层 住宅")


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
		c._add("shop/"+name_,Kit.M.TRADES[i].name,"商铺","shop",sets,Vector2(shop.size),"商铺方案","沿街",
			"室内 可调面积 "+{"full":"方形","bay":"窄面","elbow":"L形 转角","bevel":"斜角 转角"}[form],2)


static func home_views(h:LaneResidence,all_floors:=false) -> Array:
	var exterior:Array[Dictionary]=[]
	h.append_draw_items(exterior,.85,{},{})
	var step:=h.slice_step(.85)
	var center:=h.bounds.get_center()
	var choices:=[_layers(exterior,center)]
	for room in h.room_cap_alpha: h.room_cap_alpha[room]=0.
	for floor_no in range(1,(h.floor_count if all_floors else 1)+1):
		var inside:Array[Dictionary]=[]
		for uid in [floor_no*100+1,floor_no*100+2]:
			if not h.units.has(uid): continue
			var u:Dictionary=h.units[uid]
			h.active_unit_id=uid
			var frame:=h._world_rect(u.is_east,u.layout.frame)
			h._part(inside,h.facade_textures[uid%100],32,4,u.row,frame.get_center()-h.origin,0.,1.)
			h._interior(inside,u,0.,step,1.)
			h._append_furnishings(inside,{},{},u,0.,step)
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
