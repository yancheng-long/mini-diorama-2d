extends RefCounted

const Life := preload("res://scripts/town_life.gd")
const R := preload("res://scripts/city_rules.gd")
const S := preload("res://scripts/street_plan.gd")

# Allocate the remainder against the constructed footprint, not the nominal
# parcel. The 72-unit passage between parcels stays free from furniture.
static func sides(block:Dictionary,parcel:Rect2i,footprint:Rect2i) -> void:
	for right in [false,true]:
		var x:=footprint.end.x if right else parcel.position.x
		var w:=parcel.end.x-x if right else footprint.position.x-x
		if w<=0: continue
		var use:="bikes" if w>=46 else "passage" if w>=18 else "planting"
		block.spaces.append({"use":use,"rect":Rect2i(x,parcel.position.y,w,parcel.size.y)})

static func furnish(d:Dictionary,store:WorldChunkStore,block:Dictionary) -> void:
	var part:WorldData=d.part
	var key:=store.building_seed(d.coord,block.id+"/court")
	var rng:=WorldChunkStore.make_rng(key)
	var access:=[]
	for space in block.spaces:
		var r:Rect2i=space.rect
		var c:=r.get_center()
		match space.use:
			"bikes":
				var bundle:=WorldPropCatalog.make_prop_bundle("lane_bikes",Vector2(r.position+Vector2i(15,40)),0,rng)
				part.static_props.append(bundle.item)
				part.colliders.append(bundle.collider)
				part.shadow_casters.append(bundle.shadow_caster)
				if r.size.x>52:
					Life.place(part,"parcels",Vector2(r.position+Vector2i(14,99)),block.doors,true)
			"parking":
				var two:=r.size.y>=208
				var aisle:=c.y if two else (r.position.y+65+r.end.y)/2
				for row in (2 if two else 1):
					for i in (r.size.x-56)/31:
						if rng.randf()>.34: continue
						var pos:=Vector2(r.position.x+39+i*31,r.position.y+36 if row==0 else r.end.y-36)
						var car:={"pos":pos,"model":rng.randi_range(0,1),"paint":rng.randi_range(0,5),
							"rot":PI*.5 if rng.randi_range(0,1) else -PI*.5,"steer_angle":0.0,"wheel_phase":0.0}
						VehicleVisuals.append_traffic_car(part.static_props,car,.85)
						var body:=Rect2(pos-Vector2(11,27),Vector2(22,54))
						part.colliders.append(body)
						part.shadow_casters.append({"rect":body,"height":23.0})
				for x in [r.position.x-R.WALK_DEPTH,r.end.x]:
					access.append(Rect2i(x,aisle-25,R.WALK_DEPTH,50))
			"sport":
				Life.place(part,"net",Vector2(c),block.doors)
				Life.place(part,"seat",Vector2(c+Vector2i(-49,-52)),block.doors)
				Life.place(part,"seat",Vector2(c+Vector2i(49,-52)),block.doors)
				for dx in [-129,129]:
					Life.place(part,"board",Vector2(c+Vector2i(dx,-34)),block.doors,true)
			"garden":
				if block.zone!="greenbelt" and r.size.y>=90:
					Life.place(part,"seat",Vector2(c+Vector2i(-40,-18)),block.doors)
					Life.place(part,"board",Vector2(c+Vector2i(40,-18)),block.doors)
				var trees:=[]
				for x in range(r.position.x+34,r.end.x-24,89):
					for y in range(r.position.y+27,r.end.y-20,76):
						if absi(x-c.x)<31 or (r.size.y>=84 and absi(y-c.y)<30): continue
						trees.append({"id":S.TREE,"pos":Vector2(x+rng.randi_range(-4,4),y)})
				for j in range(trees.size()-1,-1,-1):
					if not _clear(part,Rect2(trees[j].pos-Vector2(9,9),Vector2(18,18))):
						trees.remove_at(j)
				part._add_street({"seed":key,"props":trees,"axis":Vector2.RIGHT})
				if r.size.y>=112:
					for x in [r.position.x+15,r.end.x-67]:
						var bed:=Rect2i(x,c.y+12,52,16)
						if _clear(part,Rect2(bed)):
							part._court_part(WorldData.HEDGE,19,bed,2,rng.randi_range(0,1))
							part.colliders.append(Rect2(bed))
			"service","mews":
				if space.use=="mews" and r.size.y>=40:
					Life.place(part,"board",Vector2(c.x-53,r.end.y-7),block.doors)
					Life.place(part,"seat",Vector2(c.x+37,r.end.y-8),block.doors)
				if r.size.y>=44 and space.use=="service":
					var bins:=Rect2i(r.position+Vector2i(6,2),Vector2i(48,24))
					part._court_part(WorldData.REFUSE,22,bins,2,rng.randi_range(0,1))
					part.colliders.append(Rect2(bins))
	d.access=access
	var bounds:Rect2i=block.bounds
	for i in 4:
		var axis:=Vector2.RIGHT if i%2==0 else Vector2.DOWN
		var normal:Vector2=[Vector2.DOWN,Vector2.LEFT,Vector2.UP,Vector2.RIGHT][i]
		var start:=Vector2(bounds.position)
		if i==1: start.x=bounds.end.x
		if i==2: start.y=bounds.end.y
		var length:=bounds.size.x if i%2==0 else bounds.size.y
		var props:=[]
		var street:={"seed":key+i,"props":props,"axis":axis,"normal":normal}
		var slots:=maxi(2,(length-80)/64)
		for j in slots:
			var u:=50+(length-100)*j/(slots-1)
			var pos:=start+axis*u+normal*8
			var id:=S.TREE
			if j==0:
				id="yj_vehicle_signal" if d.roads[i].lanes==4 else "yj_street_sign"
				if d.roads[i].lanes==1:
					id="arrow"
			elif j%3==1:
				id=S.LAMP
			elif j==slots-1:
				id=S.HYDRANT if i%2==0 else "yj_utility_pole"
			elif j%3==2 and i==2 and block.zone=="central":
				id="stall" if rng.randf()<.65 else "parcels"
			if d.roads[i].lanes==0:
				id=S.LAMP if j%4==1 else S.TREE
			if block.zone=="greenbelt" and id!=S.TREE: continue
			var free:=true
			for door:Vector2 in block.doors:
				if pos.distance_squared_to(door)<45*45: free=false
			for apron:Rect2i in access:
				if Rect2(apron).grow(18).has_point(pos): free=false
			if free and id=="arrow":
				Life.place(part,id,pos,block.doors,i%2==1,d.roads[i].direction<0)
			elif free and id in ["stall","parcels"]:
				Life.place(part,id,pos,block.doors)
			elif free:
				props.append({"id":id,"pos":pos})
		part._add_street(street)
		d.streets.append(street)

static func _clear(part:WorldData,r:Rect2) -> bool:
	for other in part.colliders:
		if r.grow(3).intersects(other): return false
	return true
