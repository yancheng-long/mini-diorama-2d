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
		var style:=WorldChunkStore.hash_int(key ^ hash(r.position))
		match space.use:
			"bikes":
				var bundle:=WorldPropCatalog.make_prop_bundle("lane_bikes",Vector2(r.position+Vector2i(15,40)),0,rng)
				if style%3==0:
					part._append_bundle(bundle)
				else:
					for j in 3:
						var bike:=S.choose(S.CYCLES,style+j)
						_offer(part,block,r,bike,Vector2(r.position+Vector2i(16,21+j*16)))
				if r.size.x>52:
					Life.place(part,"parcels",Vector2(r.position+Vector2i(14,99)),block.doors,true)
			"planting":
				if r.size.x>=14:
					for u in range(27,r.size.y-16,34):
						var plant:=S.choose(["city_planter","city_hedge","city_azalea"],style+u)
						_offer(part,block,r,plant,Vector2(c.x,r.position.y+u),PI*.5)
			"parking":
				var two:=r.size.y>=208
				var aisle:=c.y if two else (r.position.y+65+r.end.y)/2
				_parking(part,block,space,style,rng)
				for x in [r.position.x-R.WALK_DEPTH,r.end.x]:
					access.append(Rect2i(x,aisle-R.DRIVE_WIDTH/2,R.WALK_DEPTH,R.DRIVE_WIDTH))
			"sport":
				Life.place(part,"net",Vector2(c),block.doors)
				Life.place(part,"seat",Vector2(c+Vector2i(-49,-52)),block.doors)
				Life.place(part,"seat",Vector2(c+Vector2i(49,-52)),block.doors)
				if r.size.x>=268:
					for dx in [-129,129]:
						Life.place(part,"board",Vector2(c+Vector2i(dx,-34)),block.doors,true)
			"garden":
				_garden(part,block,space,style)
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
				# Reserve the first 16u for delivery or maintenance. Even the
				# narrow service strips must retain a 24u walkway behind it.
				if space.use=="service" and r.size.y>=40 and r.size.x>=146:
					_offer(part,block,r,"packet",Vector2(r.position+Vector2i(75,9)))
					_offer(part,block,r,"city_box",Vector2(r.position+Vector2i(117,9)))
					if r.size.x>=210 and style%3==0:
						_maintenance(part,block,r,Vector2(r.position+Vector2i(158,9)))
				if space.use=="mews" and r.size.y>=64 and r.size.x>=200 and style%5==0:
					_maintenance(part,block,r,Vector2(r.position.x+46,r.end.y-9))
				if r.size.y>=44 and space.use=="service":
					var bins:=Rect2i(r.position+Vector2i(6,2),Vector2i(48,24))
					part._court_part(WorldData.REFUSE,22,bins,2,rng.randi_range(0,1))
					part.colliders.append(Rect2(bins))
	d.access=access
	for i in 4:
		var road:Dictionary=d.roads[i]
		var commercial:bool=block.zone in ["central","high_street"]
		var edge:Rect2i=block.bounds
		var axis:=Vector2.RIGHT if i%2==0 else Vector2.DOWN
		var normal:Vector2=[Vector2.DOWN,Vector2.LEFT,Vector2.UP,Vector2.RIGHT][i]
		var start:=Vector2(edge.position)
		if i==1: start.x=edge.end.x
		if i==2: start.y=edge.end.y
		var length:=edge.size.x if i%2==0 else edge.size.y
		var zone:="avenue" if road.lanes==4 else "old"
		if road.lanes==0: zone="garden"
		elif commercial and zone=="old": zone="shopping"
		var street:={"seed":key+i,"props":[],"axis":axis,"normal":normal,"edge":start,
			"entries":[],"drives":[],"length":length,"crossing":-1,"end_gap":37,"zone":zone}
		for door:Vector2 in block.doors:
			if absf((door-start).dot(normal))<76:
				street.entries.append(roundi((door-start).dot(axis)))
		for apron:Rect2i in access:
			var rect:=Rect2(apron)
			if not rect.intersects(S._box(street,length*.5,8.,length*.5,8.)): continue
			var u:float=(rect.get_center()-start).dot(axis)
			var span:float=absf(rect.size.dot(axis))*.5
			street.drives.append(Vector2(u-span,u+span))
		_curb(part,street,road,block,commercial)
		part._add_street(street)
		d.streets.append(street)


static func _curb(part:WorldData,s:Dictionary,road:Dictionary,block:Dictionary,commercial:bool) -> void:
	var length:int=s.length
	var key:int=s.seed
	var specs:=WorldPropCatalog.get_catalog()
	var occupied:={}
	var rural:bool=block.zone=="greenbelt"
	if not rural:
		if road.lanes==1:
			var pos:Vector2=s.edge+s.axis*50+s.normal*8
			var clear:=true
			for span:Vector2 in s.drives:
				if 50>=span.x-16 and 50<=span.y+16: clear=false
			if clear: Life.place(part,"arrow",pos,block.doors,s.axis.y!=0,road.direction<0)
		elif road.lanes>0:
			S._fit(s,"yj_vehicle_signal" if road.lanes==4 else "yj_street_sign",50,specs,occupied,part.colliders,14)
		var lights:=maxi(1,length/185)
		for j in lights:
			S._fit(s,S.LAMP,(2*j+1)*length/(2*lights),specs,occupied,part.colliders,36)
		var transit:bool=road.lanes>=2 and length>=258 and (commercial or block.zone=="residential") and key%3==0
		S.dress(s,part.colliders,commercial,transit)
		if commercial:
			S.display(s,part.enterable_shops,part.colliders)
		occupied=S._existing(s,{})
		if road.lanes>0:
			var end_id:String=S.HYDRANT if s.axis.x!=0 else "yj_utility_pole"
			S._fit(s,end_id,length-46,specs,occupied,part.colliders,27)
	for u in range(70,length-40,94 if rural else 108):
		S._fit(s,S.TREE,u,specs,occupied,part.colliders,39)
	if not rural and road.lanes>=2:
		for u in range(88,length-45,149):
			var kind:=S.choose([S.RAIL,"city_railing","bollard","city_bollard"],key+u)
			S._fit(s,kind,u,specs,occupied,part.colliders,26)

# Fixed decorations use the same bundle and chunk registrations as streets.
# The pad belongs to the previous parcel split. Never expand it to fit art.
static func _offer(part:WorldData, block:Dictionary, pad:Rect2i, id:String,
		center:Vector2, angle:=0.) -> bool:
	var item:=WorldPropCatalog.make_prop_bundle(id,center,angle)
	var bounds:Rect2=item.collider
	if not Rect2(pad).encloses(bounds) or not _clear(part,bounds): return false
	for door:Vector2 in block.doors:
		if bounds.grow(24.).has_point(door): return false
	part._append_bundle(item)
	return true


static func _maintenance(part:WorldData,block:Dictionary,r:Rect2i,center:Vector2) -> void:
	if _offer(part,block,r,"barrier",center):
		_offer(part,block,r,"city_cone",center+Vector2(27,-1))


static func _garden(part:WorldData,block:Dictionary,space:Dictionary,key:int) -> void:
	var r:Rect2i=space.rect
	var c:=r.get_center()
	# Keep both axes of the existing pedestrian cross open, including the
	# space a player occupies when turning the corner.
	var open:bool=block.zone!="greenbelt"
	var plot:=Rect2i(r.position+Vector2i(9,9),c-r.position-Vector2i(27,27))
	if r.size.y>=130 and r.size.x>=258 and (not open or key%3==0):
		var marker:="sign_wharf" if open else "sign_port"
		_offer(part,block,r,marker,Vector2(c.x+77,c.y-19))
	if open and plot.size.y>=46 and plot.size.x>=72:
		var stall:=S.choose(["city_coffee","market","kiosk"],key)
		if block.zone in ["central","high_street"] and plot.size.y>=60:
			stall="clock"
		elif plot.size.y>=104 and plot.size.x>=104 and key%2==0:
			stall=S.choose(["city_fountain","city_jets"],key)
		var feature:=Vector2(plot.get_center())
		if _offer(part,block,plot,stall,feature):
			var footprint:Rect2=part.colliders.back()
			space.feature=Rect2i(footprint.grow(4.0))
			if stall in ["city_coffee","market","kiosk"]:
				_offer(part,block,plot,"menu",feature+Vector2(42,10))
	for i in 4:
		var p:=Vector2(r.position.x+24 if i%2==0 else r.end.x-24,r.position.y+21 if i<2 else r.end.y-21)
		if absf(p.y-c.y)<26. and r.size.y>=84: continue
		var id:=S.choose(["bush0","bush1","bush2","bush3","herb0","herb1"],key+i)
		_offer(part,block,r,id,p)


static func _parking(part:WorldData, block:Dictionary, space:Dictionary, key:int, rng:RandomNumberGenerator) -> void:
	var r:Rect2i=space.rect
	var count:=(r.size.x-56)/31
	var bus:bool=count>=7 and block.zone in ["central","high_street","residential"] and key%4==0
	if bus:
		# Five contiguous 31u bays, all behind the parking aisle.
		var pad:=Rect2i(r.position+Vector2i(24,6),Vector2i(155,59))
		bus=_offer(part,block,pad,"city_bus",Vector2(pad.get_center()))
		if bus: space.bus_bays=5
	for row in (2 if r.size.y>=208 else 1):
		for i in count:
			if rng.randf()>.34: continue
			var pos:=Vector2(r.position.x+39+i*31,r.position.y+36 if row==0 else r.end.y-36)
			var car:={"pos":pos,"model":rng.randi_range(0,1),"paint":rng.randi_range(0,5),
				"rot":PI*.5 if rng.randi_range(0,1) else -PI*.5,"steer_angle":0.0,"wheel_phase":0.0}
			# Consume exactly the same parking rolls even for the bus bays.
			if bus and row==0 and i<5: continue
			var style:=WorldChunkStore.hash_int(key ^ hash(Vector2i(pos)))
			if style%4!=0:
				var name:=S.choose(["city_red","city_indigo","city_pearl","city_taxi","city_minivan"],style)
				var spot:=pos+Vector2(0,-1 if row==0 else 1)
				if _offer(part,block,r,name,spot,car.rot): continue
			VehicleVisuals.append_traffic_car(part.static_props,car,.85)
			var body:=Rect2(pos-Vector2(11,27),Vector2(22,54))
			part.colliders.append(body)
			part.shadow_casters.append({"rect":body,"height":23.0})


static func _clear(part:WorldData,r:Rect2) -> bool:
	for other in part.colliders:
		if r.grow(3).intersects(other): return false
	return true
