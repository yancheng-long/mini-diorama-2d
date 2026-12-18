extends RefCounted

## Local +X runs along the gallery, +Y towards the public entrance.
## A quarter turn rotates the entire plan, never individual door guesses.
const Flat:=preload("res://scripts/residence/tenancy.gd")
const Stairs:=preload("res://scripts/residence/stair_course.gd")
const S:=preload("res://scripts/slab_plan.gd")
const GALLERY:=24
const BALCONY:=18


static func basis(turn:int) -> Transform2D:
	var x:Vector2=[Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP][posmod(turn,4)]
	return Transform2D(x,Vector2(-x.y,x.x),Vector2.ZERO)


static func _section(site:Dictionary,s:Dictionary,i:int,pivot:Vector2,q:int) -> Dictionary:
	var frame:=basis(q)
	var tag:=str(s.unit)
	var id:String=site.id if i==0 else site.id+"_"+tag
	var title:String=site.name+" · "+tag+"单元"
	var depth:=int(s.depth)
	var floors:=int(s.floors)
	var width:=0
	for bay in s.bays: width+=int(bay[1])
	var root:=WorldChunkStore.hash_int(int(site.seed)^id.hash())
	var stair:=Stairs.make(s.stair,int(s.core),depth+GALLERY)
	var body:=Rect2(0,0,width,depth+GALLERY)
	var hull:=body.merge(stair.box).expand(Vector2(0,-BALCONY))
	var extent:Rect2=frame*hull
	extent.position+=pivot
	var plan:={"id":id,"name":title,"seed":root,"center":pivot,"frame":frame,"turn":q,
		"width":width,"depth":depth,"floors":floors,"entry":pivot+frame*Vector2(stair.entry),
		"bounds":extent,"footprint":Rect2i(extent),"stair":stair,"homes":{},"body":body,
		"front":depth+GALLERY,"bays":[],"floor_units":{},"grade":int(site.get("finish",0)),
		"unit":tag,"form":"arcade","modular":true}
	assert(s.bays.size()>=1 and s.bays.size()<=3)
	assert(floors>=1 and floors<=7 and depth>=110 and depth<=136)
	assert(stair.box.position.x>=0 and stair.box.end.x<=width)
	var x:=0
	for j in s.bays.size():
		var bay:Array=s.bays[j]
		var beds:=int(bay[0])
		var w:=int(bay[1])
		# Shafts, envelope and openings follow the vertical stack.
		var shell:=Flat.stack(x,w,depth,beds,WorldChunkStore.hash_int(root^((j+1)*1783)))
		shell.mirrored=bool(bay[2]) if bay.size()>2 else bool(WorldChunkStore.hash_int(root^((j+1)*3457))%2)
		plan.bays.append(shell)
		for f in range(1,floors+1):
			var uid:int=100*f+j+1
			var seed_:int=WorldChunkStore.hash_int(root^uid)
			var settings:Dictionary=s.get("flats",{}).get(str(uid),{})
			var family:=int(settings.get("resident",seed_%S.FAMILIES.size()))
			var style:=int(settings.get("style",(seed_>>5)%3))
			assert(family>=0 and family<S.FAMILIES.size() and style>=0 and style<3)
			var story:=S.household_story(seed_,family,style)
			story.state=int(settings.get("state",story.state))
			story.rug=false
			var unit:=Flat.make(shell,frame,q,seed_,family,story,style,settings)
			unit.interior.decor=settings.get("decor",site.get("decor",{"density":1.,"max_count":1})).duplicate()
			unit.interior.decor.variant=int(unit.interior.decor.get("variant",0))^seed_
			unit.powered=bool(settings.get("power",family!=5 and story.state==S.Departure.SHELTERED and seed_%2==0))
			unit.bay=j
			plan.homes[uid]=unit
			if not plan.floor_units.has(f): plan.floor_units[f]=[]
			plan.floor_units[f].append(uid)
		Flat.finish_shell(shell)
		x+=w
	for id_ in s.get("flats",{}): assert(plan.homes.has(int(id_)),str(id_))
	return plan


static func make(site:Dictionary) -> Array[Dictionary]:
	var plans:Array[Dictionary]=[]
	var origin:=Vector2(site.pos[0],site.pos[1])
	assert(site.sections.size()>0 and site.sections.size()<=8)
	var facing:=int(site.get("turn",0))
	for i in site.sections.size():
		var s:Dictionary=site.sections[i]
		var offset:Vector2
		if s.has("at"):
			offset=Vector2(s.at[0],s.at[1])
		elif i>0:
			var last:=plans.back() as Dictionary
			offset=basis(facing).basis_xform_inv(Vector2(last.center)-origin+last.frame*Vector2(last.width,0))
		var plan:=_section(site,s,i,origin+basis(facing)*offset,posmod(facing+int(s.get("turn",0)),4))
		plan.pieces=[]
		var hulls:=[plan.body,plan.stair.box]
		for bay:Dictionary in plan.bays:
			hulls.append(Rect2(bay.balcony.position,Vector2(bay.balcony.size.x,BALCONY)))
		for hull:Rect2 in hulls:
			var shape:Rect2=plan.frame*hull
			shape.position+=plan.center
			plan.pieces.append(shape)
			for previous in plans:
				assert(previous.id!=plan.id)
				for other:Rect2 in previous.pieces:
					assert(not other.intersects(shape),"Overlapping sections "+previous.id+" / "+plan.id)
		plan.body_world=plan.pieces[0]
		plans.append(plan)
	return plans


# Optional lot generator. Existing saved worlds retain their exact drawings.
# Width adds bays only when there is enough frontage for a complete dwelling.
static func from_lot(lot:Rect2i,id:String,root:int,turn:int=0,levels:=4) -> Dictionary:
	if id.is_empty() or levels<1 or levels>7: return {}
	var available:=Vector2i((basis(-turn)*Rect2(lot)).size)-Vector2i(24,24)
	var depth:=mini(124,available.y-GALLERY-70-BALCONY)
	if depth<110 or available.x<208: return {}
	var rng:=WorldChunkStore.make_rng(root)
	var sections:=[]
	var remaining:=available.x
	var length:=0
	while remaining>=208 and sections.size()<8:
		var count:=3 if remaining>=312 and (remaining<416 or rng.randi()%2) else 2
		var bays:=[]
		var width:=mini(remaining,count*144)
		if remaining-width<208: width=mini(remaining,count*174)
		for j in count:
			var left:=count-j-1
			var low:=maxi(104,width-190*left)
			var high:=mini(190,width-104*left)
			var w:=rng.randi_range(low,high)
			bays.append([3 if w>=172 else (2 if w>=132 else 1),w])
			width-=w
			length+=w
		sections.append({"unit":str(sections.size()+1),"floors":levels,"bays":bays,"depth":depth,
			"stair":"return" if rng.randi()%2 else "corner","core":int((length-available.x+remaining)*.5)})
		remaining=available.x-length
	var shape:=basis(turn)*Rect2(0,-BALCONY,length,depth+GALLERY+70+BALCONY)
	var first:=Vector2(lot.get_center())-shape.get_center().floor()
	return {"form":"arcade","id":id,"name":"连廊住宅","seed":root,"turn":turn,
		"pos":[int(first.x),int(first.y)],"sections":sections}
