extends RefCounted
## Optional per-home edits. Resolve the fixed drawing once, before the
## residence creates doors, search targets, cached colliders and art.
const Rules:=preload("res://scripts/hand/interaction_rules.gd")
const Fit:=preload("res://scripts/home_furnishing.gd")
const P:=preload("res://scripts/slab_plan.gd")
const Stock:=preload("res://scripts/hand/stock.gd")


static func room(layout:Dictionary,name_:String) -> Rect2i:
	if name_=="balcony": return layout.balcony.grow(-3)
	if layout.extensions.has(name_): return layout.extensions[name_]
	return layout.interiors[name_]


static func _turned(size:Vector2i,q:int) -> Vector2i:
	return Vector2i(size.y,size.x) if q%2 else size


static func _at(p:Dictionary) -> Vector2i:
	return Vector2i(p.at[0],p.at[1])


static func prepare(h:Dictionary,brief:Dictionary) -> void:
	var l:Dictionary=h.layout
	h.interior=brief
	h.fits={}
	for id:String in brief.get("furniture",{}):
		var p:Dictionary=brief.furniture[id]
		var fixed:=P.CONTAINERS.has(id)
		if p.get("remove",false):
			assert(not fixed and l.furniture.has(id),id)
			l.furniture.erase(id)
			l.turns.erase(id)
			continue
		var area:=room(l,p.room)
		var at:=area.position+_at(p)
		var degrees:=float(p.get("angle",0))
		var q:=roundi(degrees/90.)
		var spin:=deg_to_rad(degrees-90.*q)
		if id=="table":
			# Table deltas are saved relative to this initial placement.
			assert(is_zero_approx(spin) and p.room in ["living","dining"])
			assert(area.encloses(Rect2i(at,Vector2i(17,17))))
			h.table=Vector2(at)+Vector2(8.5,8.5)
			l.table=h.table
			h.table_angle=q*PI*.5
			continue
		var asset:String=p.get("asset","home/"+id)
		var kind:=asset.trim_prefix("home/")
		assert(Fit.ITEMS.has(kind) and asset=="home/"+kind,asset)
		# Searchable storage keeps its identity and existing save slots.
		if fixed:
			assert(kind==id and (p.room==P.CONTAINERS[id][0] or (id=="cabinet" and p.room=="foyer")),id)
		assert(not p.has("row") or int(p.row) in [0,1,2])
		l.furniture[id]=Rect2i(at,_turned(Fit.ITEMS[kind],q))
		var span:=Stock.span(Vector2(Fit.ITEMS[kind]),deg_to_rad(degrees))
		var center:=Rect2(l.furniture[id]).get_center()
		assert(Rect2(area).grow(.001).encloses(Rect2(center-span*.5,span)),id+" outside "+p.room)
		l.turns[id]=posmod(q,4)
		h.fits[id]={"kind":kind,"row":int(p.get("row",-1)),"spin":spin}
	if brief.has("rug"):
		var rug:Dictionary=brief.rug
		l.rugs.lounge=Rect2i(Vector2i(l.interiors.living.position)+_at(rug),Fit.RUGS[int(rug.style)])
		assert(l.interiors.living.encloses(l.rugs.lounge))
		h.story.rug=true


# Allocate once when the flat is built. Apply saved "collected" flags later,
# so picking an object can never cause another candidate to take its place.
# Largest remainders keep the exact household total when rooms have odd sizes.
static func select_decor(candidates:Array,config:Dictionary,address:String) -> Dictionary:
	var density:=float(config.get("density",1.))
	assert(density>=0. and density<=1.)
	var variant:=int(config.get("variant",0))
	var rooms:={}
	var count:=0
	for d:Dictionary in candidates:
		if d.interaction.kind!="ambient": continue
		if not rooms.has(d.room): rooms[d.room]=[]
		var rank:=("%s/%s/%d"%[address,d.id,variant]).sha256_text()
		rooms[d.room].append([rank,d.id])
		count+=1
	var left:=roundi(count*density)
	# Limit the household before allocating fractional room quotas.
	var cap:=int(config.get("max_count",count))
	assert(cap>=0)
	if cap<left:
		left=cap
		density=float(cap)/count
	var quotas:=[]
	for key:String in rooms:
		var n:int=rooms[key].size()
		var exact:=density*n
		var whole:=floori(exact)
		quotas.append({"room":key,"n":n,"take":whole,"rem":exact-whole})
		left-=whole
	quotas.sort_custom(func(a,b):
		if not is_equal_approx(a.rem,b.rem): return a.rem>b.rem
		return a.n<b.n if a.n!=b.n else a.room<b.room)
	var selected:={}
	for q:Dictionary in quotas:
		var choices:Array=rooms[q.room]
		choices.sort_custom(func(a,b):return a[0]<b[0])
		var take:int=q.take+int(left>0)
		if left>0: left-=1
		for i in take: selected[choices[i][1]]=true
	return selected


# Substitute only supports that actually declare a detachable layer. Old
# apartments still use their original combined strips, including the rug.
static func _detach(u:Dictionary,d:Dictionary,kind:String) -> void:
	match kind:
		"machine":
			if d.get("on")=="desk": u.bare_desk=true
		"parcel","suitcase":
			for part:Dictionary in u.parts:
				if part.id!=d.get("on"): continue
				if kind=="parcel" and part.kind=="tea":
					part.bare=load("res://assets/sprites/lane_tea_bare.png")
				elif kind=="suitcase" and part.kind=="bed" and part.special:
					part.special=false
					part.row=u.story.state*Fit.ITEMS.size()+Fit.ITEMS.keys().find("bed")
		"table_set":
			if d.get("on")=="table":
				u.dining_table.tex=load("res://assets/sprites/lane_dining_bare.png")
				u.detached_seats=true
		"lounge_rug": u.story.rug=false


# Build a local frame for each item. 'on' uses the native, unrotated top
# left of the supporting piece. 'room' uses the room's inside top left.
# Z counts slices from its floor. No world coordinate is stored in a brief.
static func install(block:LaneResidence,plan:Dictionary,world:WorldData) -> void:
	for uid:int in plan.homes:
		var h:Dictionary=plan.homes[uid]
		if not h.has("interior"): continue
		var u:Dictionary=block.units[uid]
		var anchors:={"table":[Transform2D(u.dining_table.get("angle",0.),u.dining_table.pos),Vector2(17,17)]}
		u.details=[]
		u.loose=[]
		u.locations={}
		for part:Dictionary in u.parts:
			var size:=Vector2(Fit.ITEMS[part.kind])
			var center:=block._world_rect(u.is_east,part.box).get_center()
			var frame:=Transform2D(part.turn*PI*.5+part.spin,center)
			anchors[part.id]=[frame,size]
			var key:String=h.get("furniture_source","home/")+part.kind
			u.locations[part.id]={"asset":key,"frame":frame,"row":int(part.row)/Fit.ITEMS.size() if not part.special else 0}
		for id:String in h.interior.get("details",{}):
			var d:Dictionary=h.interior.details[id]
			var key:String=d.asset
			var loose:=key.begins_with("world/")
			var kind:=key.get_slice("/",1)
			var model:Dictionary
			var size:Vector2i
			if loose:
				assert(ItemCatalog.SPECS.has(kind) and not d.has("on") and not d.has("angle"))
				var visual:=RvSystem.pickup_visual(kind)
				size=Vector2i(visual.tex.get_width()/visual.slices,visual.tex.get_height())
			else:
				assert(key.begins_with("room/") and Stock.rooms().has(kind),key)
				model=Stock.rooms()[kind]
				size=Vector2i(model.size[0],model.size[1])
			var frame:=_frame(block,u,d,size,anchors)
			var height:=int(d.get("z",0))
			assert(not u.locations.has(id) and height>=0,id)
			u.locations[id]={"asset":key,"frame":frame,"row":0}
			if loose:
				assert(height==0)
				var step:=block.slice_step(.85)
				var mp:={"placement":"flat/"+block.building_id+"/"+str(uid)+"/"+id,"kind":kind,
					"name":ItemCatalog.spec(kind).name,"pos":frame.origin,"count":1,"collected":false,
					"apt_building":block.building_id,"apt_unit":uid,"apt_floor":u.floor,"apt_roof":false,
					"apt_room":P.room_at(u.layout,block._world_to_wing_local(u.is_east,frame.origin)),
					"z_offset":block.floor_z_height(u.floor,.85)+2.*step}
				world.misc_pickups.append(mp)
				u.loose.append(mp)
				continue
			assert(height+int(model.size[2])<=30,id)
			var rule:=Rules.detail(kind)
			assert(rule.kind!="missing",key)
			_detach(u,d,kind)
			var layer:Array=Stock.pieces(key,0).layers[0]
			var moving:bool=d.get("on","")=="table"
			var owner:=P.room_at(u.layout,block._world_to_wing_local(u.is_east,frame.origin))
			var normal:=frame.y if model.mount=="wall" or kind in ["mirror","open_rail"] else Vector2.ZERO
			var offset:=frame.origin-(Vector2(u.dining_table.pos) if moving else block.origin)
			u.details.append({"id":id,"tex":load(layer[0]),"count":layer[1],"rows":layer[2],"row":layer[3],
				"cut":layer[7],"offset":offset,"angle":frame.get_rotation(),"z":height+2,"moving":moving,
				"room":owner,"front":normal,"asset":kind,"on_floor":model.mount=="floor","height":int(model.size[2]),"interaction":rule})
			if kind=="lounge_rug": u.details.back().z=1.5
			if rule.kind=="ambient":
				# Only non-blocking, individually authored pieces can be swept.
				assert(model.mount!="ground" and rule.salvage==1,key)
				u.details.back().collected=false
			if model.mount=="ground":
				assert(height==0 and d.has("room"))
				block.register_fixture(u,frame,Vector2(size))
		if h.interior.has("decor"):
			var selected:=select_decor(u.details,h.interior.decor,"%s/%d"%[block.building_id,uid])
			for i in range(u.details.size()-1,-1,-1):
				var d:Dictionary=u.details[i]
				if d.interaction.kind!="ambient" or selected.has(d.id): continue
				u.locations.erase(d.id)
				u.details.remove_at(i)
		block.fit_dining_set(u)


static func _frame(block:LaneResidence,u:Dictionary,d:Dictionary,size:Vector2i,anchors:Dictionary) -> Transform2D:
	assert(d.has("on")!=d.has("room"))
	var degrees:=float(d.get("angle",0))
	var at:=_at(d)
	var ext:=_turned(size,roundi(degrees/90.))
	if d.has("on"):
		var anchor:Array=anchors[d.on]
		# The chair set shares the moving table pivot, including in mirrored homes.
		if d.asset=="room/table_set" and d.on=="table": return anchor[0]
		var local:=Vector2(at)+(Vector2(ext)-Vector2(anchor[1]))*.5
		return Transform2D(anchor[0].get_rotation()+deg_to_rad(degrees),anchor[0]*local)
	var rotated:bool=u.layout.has("frame_basis")
	var area:Rect2i=u.layout.floorplan[d.room] if rotated else room(u.layout,d.room)
	var local_box:=Rect2i(area.position+at,ext)
	var span:=Stock.span(Vector2(size),deg_to_rad(degrees))
	var mid:=Rect2(local_box).get_center()
	assert(Rect2(area).grow(.001).encloses(Rect2(mid-span*.5,span)),d.asset+" outside "+d.room)
	if rotated:
		var frame:Transform2D=u.layout.frame_basis
		return Transform2D(deg_to_rad(degrees)+frame.get_rotation(),block.origin+frame*mid)
	var center:=block._world_rect(u.is_east,local_box).get_center()
	return Transform2D(deg_to_rad(-degrees if u.is_east else degrees),center)
