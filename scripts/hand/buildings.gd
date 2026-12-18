extends RefCounted
## Site briefs supply the exact shape, openings and inventory. The same
## LaneResidence and EnterableShop systems handle play in both kinds of world.
const P:=preload("res://scripts/slab_plan.gd")
const Flat:=preload("res://scripts/hand/flat.gd")
const M:=preload("res://scripts/market_plan.gd")
const B:=preload("res://scripts/building_catalog.gd")
const FORMS:=["full","elbow","bevel","bay"]
const NAMES:={"walk":"通廊板楼","court":"庭院双翼楼","gallery":"单侧大户型","gate":"小户型单元","step":"错台住宅"}
const TRADES:=["books","flowers","hardware","corner","diner","chemist","fashion","grocery"]
const Arcade:=preload("res://scripts/residence/blueprint.gd")
const Section:=preload("res://scripts/residence/section.gd")
const BASE:="res://assets/plans/residential.tres"
static var _drawings:Dictionary


static func drawings() -> Dictionary:
	if _drawings.is_empty(): _drawings=load(BASE).plans
	return _drawings


static func residence(k:String,id:String,name_:String,axis:Vector2,site:Dictionary) -> Dictionary:
	var plan:Dictionary=drawings()[k].duplicate(true)
	var count:=int(site.get("floors",4))
	assert(count>=1 and count<=7)
	var left:=int(site.get("west",count))
	assert(left>=1 and left<=count)
	plan.id=id
	plan.name=name_
	plan.center=axis
	plan.entry=axis+P.ENTRY
	plan.floors=count
	plan.bounds.position+=axis
	plan.footprint.position+=Vector2i(axis)
	plan.lot=plan.footprint.grow(9)
	for side in plan.wings:
		plan.wings[side].levels=left if side==1 else count
	var flats:Dictionary=site.get("flats",{})
	var sills:Array=site.get("sills",[[]])
	for uid:int in plan.homes.keys():
		if uid/100>plan.wings[uid%100].levels:
			plan.homes.erase(uid)
			continue
		var h:Dictionary=plan.homes[uid]
		var options:Dictionary=flats.get(str(uid),{})
		h.sills=options.get("sills",sills[(uid/100-1)%sills.size()])
		h.supply=options.get("supply",{})
		h.story.state=int(options.get("state",site.get("state",h.story.state)))
		h.family=int(options.get("resident",h.family))
		h.story.rug=h.story.state!=P.Departure.STRIPPED and h.family!=5
		if h.story.state==P.Departure.STRIPPED or h.family==5:
			for item in ["plant","chair","books"]:
				if item=="plant" and h.family==0: continue
				h.layout.furniture.erase(item)
				h.layout.turns.erase(item)
		if options.has("interior"): Flat.prepare(h,options.interior)
		for item in h.supply:
			assert(P.CONTAINERS.has(item), "没有指定的柜体 "+item)
	for uid in flats:
		assert(plan.homes.has(int(uid)), "楼层或户号不存在 "+uid)
	return plan


static func shop(site:Dictionary) -> Dictionary:
	var trade:=TRADES.find(site.trade)
	var sz:=Vector2i(site.size[0],site.size[1])
	assert(trade>=0)
	assert(sz.x>=M.REQUIRED_WIDTH[trade] and sz.x<=M.MAX_WIDTH and sz.y>=M.REQUIRED_DEPTH[trade] and sz.y<=M.MAX_DEPTH)
	var shape:=FORMS.find(site.get("shape","bay" if sz.x<68 else "full"))
	assert(shape>=0)
	if shape in [M.Form.ELBOW,M.Form.BEVEL]:
		assert(sz.x>=76 and trade not in [M.Shop.DINER,M.Shop.GROCERY])
	var brief:=site.duplicate(true)
	brief.form=shape
	# The existing art baker accepts a palette key for marks on tiny goods.
	# That key is constant for a merchandise type, independent of the site.
	var finish:={"finish":0,"trim":1,"canopy":0,"glazing":0,"sign":1,"roof":1,"stock_seed":(trade+1)*0x2753}
	for field in ["finish","trim","canopy","glazing","sign","roof"]:
		if site.has(field): finish[field]=int(site[field])
	brief.appearance=finish
	var plan:=M._space(sz,trade,0,false,brief)
	plan.id=site.id
	plan.mixed=false
	plan.corner=Vector2i(site.corner[0],site.corner[1])
	plan.lot=Rect2i(plan.corner,sz)
	plan.supply=brief.get("supply",[])
	return plan


static func place(d:Dictionary,frames:Dictionary) -> void:
	var w:WorldData=d.part
	d.drawings={}
	for site in d.spec.get("homes",[]):
		if site.form=="arcade":
			for section:Dictionary in Arcade.make(site):
				var home:=Section.new()
				home.build(section)
				home.install(w)
				d.drawings[section.id]=section
				frames[section.id]=Transform2D(section.frame.x,section.frame.y,section.center)
				frames[section.id+".entry"]=Transform2D(section.frame.x,section.frame.y,section.entry)
			continue
		var first:=Vector2(site.pos[0],site.pos[1])
		var next_x:=first.x
		var extensions:Array=site.get("sections",[{}])
		for i in extensions.size():
			var options:Dictionary=site.duplicate(false)
			options.merge(extensions[i],true)
			var model:String=options.form
			var id:String=site.id if i==0 else site.id+"_"+str(extensions[i].unit)
			assert(not frames.has(id))
			var title:String=options.name
			if extensions.size()>1: title+=" · "+str(extensions[i].unit)+"单元"
			var base:Rect2i=drawings()[model].footprint
			var axis:=first if i==0 else Vector2(next_x-base.position.x,first.y)
			var plan:=residence(model,id,title,axis,options)
			next_x=plan.footprint.end.x
			var block:=LaneResidence.new()
			block.build(plan)
			Flat.install(block,plan,w)
			_mount_panels(block,options.get("overlays",[]))
			w._add_apartment(block,block.roof_deck_z()/.85)
			d.drawings[id]=plan
			frames[id]=Transform2D(0.,axis)
			frames[id+".entry"]=Transform2D(0.,plan.entry)
	for site in d.spec.get("shops",[]):
		var plan:=shop(site)
		w._add_market(plan)
		d.drawings[site.id]=plan
		var sh:EnterableShop=w.enterable_shops.back()
		frames[site.id]=Transform2D(0.,sh.center)
		frames[site.id+".entry"]=Transform2D(0.,sh.door_center)
	for site in d.spec.get("fronts",[]):
		var form:String=site.style
		var kind:=form
		for family in B.Finishes.FRONTS:
			for f in B.Finishes.FRONTS[family]:
				if f.style==form: kind=family
		var pos:=Vector2(site.pos[0],site.pos[1])
		var rot:=deg_to_rad(site.get("angle",0))
		var floors:=int(site.get("floors",3))
		assert(floors>=2 and floors<=7 and B.FRONTAGES.has(kind))
		var spec:Dictionary=B.FRONTAGES[kind]
		var frame:=Transform2D(rot,pos)
		var local:=Rect2(spec.offset-spec.size*.5,spec.size)
		var envelope:=preload("res://scripts/hand/stock.gd").fit(d,frame,local)
		w._add_yj_modular_building(null,0,kind,pos,rot,floors-1,form)
		w.colliders[-1]=envelope
		w.shadow_casters[-1].rect=envelope
		frames[site.id]=frame


# Attach decoration to an actual opening. The room, wall, sill dressing and
# any boards over that opening all share one cutaway and one layer pitch.
static func _mount_panels(block:LaneResidence,decor:Array) -> void:
	var catalog:=preload("res://scripts/hand/stock.gd")
	for p in decor:
		var uid:=int(p.unit)
		var unit:Dictionary=block.units[uid]
		var windows:=[]
		for r:Rect2i in unit.layout.windows:
			if r.size.x>=17 and r.position.y>70:
				windows.append(block._world_rect(unit.is_east,r))
		assert(not windows.is_empty())
		var win:Rect2=windows[int(p.get("opening",0))]
		var element:=catalog.pieces(p.asset,0)
		assert(element.layers.size()==1)
		var layer:Array=element.layers[0]
		var tex:Texture2D=load(layer[0])
		var dims:=Vector3(tex.get_width()/layer[1],tex.get_height(),layer[1])
		var center:=Vector2(win.get_center().x+float(p.get("x",0)),win.end.y+dims.y*.5)
		var anchor:=center-block.origin
		if not block._sill_details.has(uid): block._sill_details[uid]=[]
		block._sill_details[uid].append({"tex":tex,"size":dims,"offset":anchor,"z":p.get("z",7)})
