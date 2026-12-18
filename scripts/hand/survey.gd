extends Control

## Read-only plan drawn once from the same authored parts as gameplay.
## No live game tree, weather tick, save slot or parallel placement file.
const A:=preload("res://scripts/hand/assembly.gd")
const Models:=preload("res://scripts/hand/gallery_plans.gd")
const Stock:=preload("res://scripts/hand/stock.gd")
const FONT:=preload("res://assets/fonts/lxgw_wenkai_screen.ttf")
const PIXEL:=preload("res://assets/fonts/fusion_pixel_12.ttf")
const INK:=Color("193737")
const GOLD:=Color("ffc45f")
const WHITE:=Color("fff4d5")
var center:=Vector2(-70,-65)
var magnify:=.52
var limits:=Rect2()
var anchors:=[]
var places:={}
var chosen:={}
var plan:SubViewport
var stock
var tiles:=[]
var stamps:=[]
var labels:=[]
var spawn:=Vector2.ZERO
var parked:=Vector2.ZERO


func _init() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	clip_contents=true
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	hide()


func _put(area:String,id:String,key:String,point:Vector2,yaw:float,row:=0,override:={},stamp:=true) -> void:
	var entry:Dictionary=stock.entries[key] if override.is_empty() else override
	var extent:Vector2=entry.body if not override.is_empty() else Vector2(entry.size.x,entry.size.y)
	var mark:={"token":area+"/"+id,"id":key,"entry":entry,"row":row,
		"pos":point,"yaw":yaw,"extent":extent}
	anchors.append(mark)
	if not places.has(key): places[key]=[]
	places[key].append(mark)
	if not stamp: return
	var cached:String=str(key)+"#"+str(row) if override.is_empty() else mark.token
	if not _cells.has(cached):
		var thumb:=preload("res://scripts/hand/plate.gd").new()
		thumb.bind(entry,row)
		_cells[cached]=thumb.cells
		thumb.free()
	stamps.append([point,yaw,_cells[cached],point.y+extent.y*.5])


var _cells:={}


func _model(key:String,title:String,size_:Vector2,sets:Array) -> Dictionary:
	var proto:Dictionary=stock.entries[key]
	return stock._add(key,title,proto.group,proto.role,sets,size_,proto.mode,proto.mount,"实景 "+proto.label,proto.code,true)


func _mount(region:Dictionary) -> void:
	var d:={"part":WorldData.new(),"spec":region}
	d.part.authored=true
	A.objects(d)
	var area:String=region.id
	var home:={}
	for h in region.get("homes",[]):
		var units:Array=h.get("sections",[{}])
		for i in units.size():
			var desc:Dictionary=h.duplicate(false)
			desc.merge(units[i],true)
			home[h.id if i==0 else h.id+"_"+str(units[i].unit)]=desc
	for block:LaneResidence in d.part.apartments:
		var placement:String=block.building_id
		var spec:Dictionary=home[placement]
		var key:String="house/"+spec.form
		var model:=_model(key,spec.name+"   "+str(block.floor_count)+"F",block.bounds.size,Models.home_views(block,true))
		_put(area,placement,key,block.bounds.get_center(),0.,0,model)
		labels.append([block.bounds.get_center(),spec.name.get_slice(" · ",1) if " · " in spec.name else spec.name])
		# A fitted board or hanging vine is part of its house drawing.
		# Resolve its actual window anchor, including mirrored wings.
		var next:={}
		for extra in spec.get("overlays",[]):
			var uid:=int(extra.unit)
			var count:=int(next.get(uid,0))
			var added:Array=block._sill_details[uid]
			var how_many:int=spec.overlays.filter(func(x):return int(x.unit)==uid).size()
			var world:Vector2=block.origin+added[added.size()-how_many+count].offset
			_put(area,placement+"/窗"+str(uid)+"-"+str(count+1),extra.asset,world,0.,0,{},false)
			next[uid]=count+1
	for sh:EnterableShop in d.part.enterable_shops:
		var key:String="shop/"+Models.Kit.TRADES[sh.trade]
		var model:=_model(key,stock.entries[key].label+"   "+str(int(sh.size.x))+" × "+str(int(sh.size.y)),Vector2(sh.size),Models.shop_views(sh))
		_put(area,sh.id,key,sh.center,0.,0,model)
		labels.append([sh.center,stock.entries[key].label])
	for f in region.get("fronts",[]):
		_put(area,f.id,"front/"+f.style,A.point(f.pos),deg_to_rad(f.get("angle",0.)))
	for p in region.get("objects",[]):
		if not p.has("asset"): continue
		var frame:Transform2D=d.frames[p.id]
		_put(area,p.id,p.asset,frame.origin,frame.get_rotation(),int(p.get("row",0)))


func build(catalog,path:String) -> void:
	stock=catalog
	var src:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
	spawn=A.point(src.spawn)
	parked=A.point(src.rv)
	for slot in src.regions:
		var rect:=A.bounds(slot.rect)
		limits=rect if not limits.has_area() else limits.merge(rect)
		if slot.has("art"): tiles.append([rect,load(path.get_base_dir().path_join(slot.art))])
		if slot.has("file"):
			_mount(JSON.parse_string(FileAccess.get_file_as_string(path.get_base_dir().path_join(slot.file))))
	stamps.sort_custom(func(a,b):return a[3]<b[3])
	# Cache just one orthographic ink layer. Paper, pins, search and zoom
	# are drawn separately and never rerun the building or prop assembly.
	plan=SubViewport.new()
	plan.size=Vector2i(limits.size)
	plan.disable_3d=true
	plan.render_target_update_mode=SubViewport.UPDATE_ONCE
	plan.canvas_item_default_texture_filter=Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	var sheet:=Node2D.new()
	sheet.draw.connect(_print_plan.bind(sheet))
	sheet.material=ShaderMaterial.new()
	sheet.material.shader=preload("res://shaders/hand_chart.gdshader")
	plan.add_child(sheet)
	add_child(plan)
	RenderingServer.frame_post_draw.connect(_printed,CONNECT_ONE_SHOT)


func _print_plan(sheet:Node2D) -> void:
	for section in tiles:
		var r:Rect2=section[0]
		sheet.draw_texture_rect_region(section[1],Rect2(r.position-limits.position,r.size),Rect2(Vector2(2,2),r.size),Color.BLACK)
	for stamp in stamps:
		for cell in stamp[2]:
			var at:Vector2=stamp[0]-limits.position+Vector2(cell[2]).rotated(stamp[1])
			sheet.draw_set_transform(at.round()+Vector2.UP*roundf(cell[0]*.10),stamp[1]+cell[3])
			sheet.draw_texture_rect_region(cell[1],cell[4],cell[5],Color.WHITE)
	sheet.draw_set_transform(Vector2.ZERO)


func _printed() -> void:
	stamps.clear()
	_cells.clear()
	tiles.clear()
	plan.get_child(0).queue_free()
	queue_redraw()


func local(world:Vector2) -> Vector2:
	return size*.5+(world-center)*magnify


func world_pos(cursor:Vector2) -> Vector2:
	return (cursor-size*.5)/magnify+center


func zoom_at(cursor:Vector2,delta:float) -> void:
	var old:=world_pos(cursor)
	magnify=clampf(magnify*pow(1.22,delta),.17,4.)
	center=(center+old-world_pos(cursor)).clamp(limits.position,limits.end)
	queue_redraw()


func pick(cursor:Vector2) -> Dictionary:
	var where:=world_pos(cursor)
	var best:={}
	var nearest:=INF
	for mark in anchors:
		var gap:Vector2=(where-mark.pos).rotated(-mark.yaw).abs()
		var reach:Vector2=mark.extent*.5
		var excess:float=(gap-reach).max(Vector2.ZERO).length()*magnify
		if excess>5.: continue
		var score:float=gap.length()*magnify+excess*5.
		if score<nearest:
			best=mark
			nearest=score
	return best


func focus(key:String,move:=true,delta:=0) -> Dictionary:
	var list:Array=places.get(key,[])
	var previous:=chosen
	chosen={}
	if not list.is_empty():
		chosen=list[0]
		if move:
			var nearest:=INF
			for p in list:
				var dist:=center.distance_to(p.pos)
				if dist<nearest:
					chosen=p
					nearest=dist
			if delta:
				var start:=list.find(previous) if previous.get("id")==key else list.find(chosen)
				chosen=list[posmod(start+delta,list.size())]
			center=chosen.pos
			magnify=clampf(300./maxf(chosen.extent.x,chosen.extent.y),.5,2.)
	queue_redraw()
	return chosen

func _caption(pos:Vector2,s:String,fill:Color,ink:Color) -> void:
	var width:=ceilf(FONT.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)+14.
	var rect:=Rect2((pos-Vector2(width*.5,11)).round(),Vector2(width,22))
	draw_rect(rect,fill)
	draw_string(FONT,rect.position+Vector2(7,16),s,HORIZONTAL_ALIGNMENT_LEFT,-1,14,ink)


func _pin(pos:Vector2,tone:Color) -> void:
	draw_circle(pos,6.,INK)
	draw_circle(pos,4.,tone)
	draw_circle(pos,1.5,INK)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),INK)
	if not limits.has_area(): return
	var r:=Rect2(local(limits.position),limits.size*magnify)
	draw_texture_rect(plan.get_texture(),r,false)
	for x in range(0,int(size.x),24):
		draw_line(Vector2(x,0),Vector2(x,6),WHITE)
	for y in range(0,int(size.y),24):
		draw_line(Vector2(0,y),Vector2(6,y),WHITE)
	if magnify>=.35:
		for mark in labels:
			_caption(local(mark[0]),mark[1],Color("18322cdd"),WHITE)
	for pair in [[spawn,"出生点"],[parked,"房车"]]:
		var at:=local(pair[0])
		_pin(at,WHITE)
		if magnify>=.38: _caption(at+Vector2(0,-19),pair[1],Color("f5edd3e8"),INK)
	if not chosen.is_empty():
		for same in places[chosen.id]:
			if same.token!=chosen.token: _pin(local(same.pos),GOLD)
		var pos:=local(chosen.pos)
		draw_set_transform(pos,chosen.yaw)
		var extent:Vector2=(chosen.extent*magnify).max(Vector2(16,16))
		var box:=Rect2(-extent*.5,extent)
		draw_rect(box.grow(1.),Color("4c291d"),false,3.)
		draw_rect(box,GOLD,false,2.)
		draw_set_transform(Vector2.ZERO)
		if chosen.entry.mode not in ["建筑方案","商铺方案"]: _pin(pos,GOLD)
	var units:=120 if magnify<.9 else (48 if magnify<2. else 24)
	var strip:=Vector2(14,size.y-14)
	var span:=magnify*units
	draw_rect(Rect2(strip-Vector2(6,21),Vector2(span+56,28)),Color("1a2828e8"))
	draw_line(strip,strip+Vector2.RIGHT*span,WHITE,2.)
	for x in [0.,span]: draw_line(strip+Vector2(x,-6),strip+Vector2(x,1),WHITE,2.)
	draw_string(PIXEL,strip+Vector2(span+6,0.),str(int(units/12))+" m",HORIZONTAL_ALIGNMENT_LEFT,-1,12,WHITE)
	_caption(Vector2(size.x-28,22),"↑ 北",INK,WHITE)
