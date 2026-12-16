extends RefCounted

# Local u runs along the centreline. Positive v points toward the selected frontage.
const WALK := 22
const DEPTH := 32
const LAMP := "street_lamp"
const TREE := "tree_real"
const RAIL := "yj_guardrail"
const HYDRANT := "yj_hydrant"

# Pick a family along a street and a variant at the actual footprint.
# This never advances the RNG used to subdivide the block or stock a shop.
const SMALL_TREES := ["tree2","tree3","tree5","tree6",TREE]
const AVENUE_TREES := ["tree0","tree1","tree_plane","tree_camphor","tree_ginkgo","tree_elm"]
const GARDEN_TREES := ["tree0","tree4","tree_blossom","tree_laurel","tree_camphor","tree_ginkgo",TREE]
const CYCLES := ["cycle_gold","cycle_blue","cycle"]
const SEATS := ["bench","city_bench"]
const GREEN := ["city_planter","city_azalea","city_hedge","herb0","herb1"]

static func choose(names:Array,key:int) -> String:
	return names[WorldChunkStore.hash_int(key)%names.size()]


static func variant(id:String, pos:Vector2, key:int, zone:String) -> String:
	var pick := WorldChunkStore.hash_int(key ^ hash(Vector2i(pos)))
	match id:
		TREE:
			if zone=="garden": return choose(GARDEN_TREES,pick)
			if zone=="avenue" and pick%4!=0: return choose(AVENUE_TREES,key)
			return choose(SMALL_TREES,pick)
		LAMP:
			if zone=="avenue": return "city_lamp"
			return choose(["lamp","city_walklamp",LAMP] if zone in ["old","shopping"] else ["lamp","city_walklamp"],key)
		RAIL:
			return choose([RAIL,"city_fence"],key)
		"yj_vehicle_signal":
			return choose(["city_signal","junction","yj_vehicle_signal"],pick)
		"yj_utility_pole":
			return choose(["cablepost","yj_utility_pole"],pick)
		"yj_street_sign":
			return choose(["wayfinding","yj_street_sign","sign_pier" if zone=="shopping" else "sign_quay"],pick)
	return id


static func _existing(s:Dictionary,existing:Dictionary) -> Dictionary:
	var positions:=existing.duplicate(true)
	for obj in s.props:
		if not positions.has(obj.id): positions[obj.id]=[]
		positions[obj.id].append(obj.pos)
	return positions


# Only pair little displays with the business directly behind this curb.
# The fixture strip ends at v=16. Keep the entire through walk behind it.
static func display(s:Dictionary,shops:Array,obstacles:Array) -> void:
	var candidates := []
	const Types := preload("res://scripts/market_plan.gd")
	for shop:EnterableShop in shops:
		if shop.trade<0 or s.normal!=Vector2.UP:
			continue
		var local:Vector2 = shop.door_center-s.edge
		var u := roundi(local.dot(s.axis))
		var v := local.dot(s.normal)
		if u<0 or u>s.length or v<DEPTH or v>76:
			continue
		var selection:Array
		match shop.trade:
			Types.Shop.FLOWERS: selection = ["pot","city_azalea","city_planter"]
			Types.Shop.DINER: selection = ["menu","menu","pot"]
			Types.Shop.GROCERY,Types.Shop.CORNER: selection = ["city_bin","cycle_gold","cycle_blue"]
			_: selection = ["cycle","pot","city_bench"]
		var toward := 1 if shop.center.x>=shop.door_center.x else -1
		candidates.append([choose(selection,s.seed+u),u+toward*26])
	if not candidates.is_empty():
		var pick:Array=candidates[WorldChunkStore.hash_int(s.seed)%candidates.size()]
		_fit(s,pick[0],pick[1],WorldPropCatalog.get_catalog(),_existing(s,{}),obstacles,12)


# The two original, locked shop houses have a recessed apron of their own.
# Reserve a full passage in front of each candidate as well as the door.
static func apron(door:Dictionary,key:int,obstacles:Array) -> Dictionary:
	var normal:Vector2=door.front_dir.round()
	var axis:=Vector2(normal.y,-normal.x)
	var s:={"seed":key,"axis":axis,"normal":normal,"edge":door.pos-axis*56+normal*2,
		"entries":[56],"drives":[],"length":112,"crossing":-1,"zone":"apron","props":[]}
	var side:=-1 if key%2 else 1
	var names:Array
	match door.finish:
		"post": names=["letterbox",choose(["packet","cycle","pot"],key)]
		"cafe": names=["menu","pot"]
		"records","studio": names=[choose(CYCLES,key),"pot"]
		"closed": names=["city_box"]
		_: return {}
	var pos:={}
	for name in names:
		_fit(s,name,56+side*35,WorldPropCatalog.get_catalog(),pos,obstacles,6)
		side = -side
	return s


# A short frontage has just one group of street furniture. Reserve bus stop
# posts together with their shelter on longer roads. All extras share the
# existing entrance / crossing / driveway clearance solver.
static func dress(s:Dictionary, obstacles:Array, commercial:bool, transit:bool, existing:Dictionary={}) -> void:
	var registry:=WorldPropCatalog.get_catalog()
	var key:int=s.seed
	var length:int=s.length
	var pos:=_existing(s,existing)
	if transit:
		var stop:=choose(["shelter","eaststop"],key)
		var count:int=s.props.size()
		_fit(s,stop,length/2,registry,pos,obstacles)
		if s.props.size()>count:
			var u:int=s.props.back().u
			_fit(s,"city_buspost",u+53,registry,pos,obstacles,5)
			if s.props.size()==count+1:
				_fit(s,"city_buspost",u-53,registry,pos,obstacles,5)
			s.has_shelter=true
		else:
			_fit(s,"city_buspost",length/2,registry,pos,obstacles)
	var targets: Array
	match WorldChunkStore.hash_int(key ^ 0x3d1)%4:
		0: targets=[choose(SEATS,key),"city_bin",choose(GREEN,key)]
		1: targets=[choose(CYCLES,key),choose(CYCLES,key+7),choose(GREEN,key+9)]
		2: targets=["city_bin" if commercial else "letterbox", "pot" if commercial else "city_box",choose(CYCLES,key)]
		_: targets=[choose(GREEN,key),choose(SEATS,key+3),"city_bin"]
	var first := 48 + int(WorldChunkStore.hash_int(key+99)%maxi(1,length-125))
	for i in targets.size():
		_fit(s,targets[i],mini(length-28,first+32*i),registry,pos,obstacles,50)


static func west_market(store:WorldChunkStore,doors:Array,obstacles:Array,existing:Dictionary) -> Dictionary:
	var lots := preload("res://scripts/market_plan.gd")
	var start := Vector2i(lots.WEST_BLOCK.position.x,0)
	var end := Vector2i(lots.WEST_RETAIL.end.x,0)
	var key := store.building_seed(WorldChunkStore.chunk_coord_for(Vector2(start)),"west_market/curb")
	return plan(start,end,preload("res://scripts/city_rules.gd").MAIN_HALF,-1,doors,[],obstacles,existing,key)


static func plan(a:Vector2i,b:Vector2i,half:int,side:int,doors:Array,drives:Array,
		obstacles:Array,existing:Dictionary,key:int) -> Dictionary:
	var delta := b-a
	if (delta.x!=0 and delta.y!=0) or delta.length()<72 or half<16 or absi(side)!=1:
		return {}
	var axis := Vector2(delta).normalized()
	var normal := Vector2(-axis.y,axis.x)*side
	var length := roundi(delta.length())
	var edge := Vector2(a)+normal*half
	var street := {"edge":edge,"axis":axis,"normal":normal,"half":half,"length":length,
		"entries":[],"drives":[],"props":[],"crossing":-1,"seed":key}
	for point in doors:
		var local := Vector2(point)-edge
		var u := roundi(local.dot(axis))
		if u>=0 and u<=length and local.dot(normal)>=DEPTH:
			street.entries.append(u)
	street.entries.sort()
	for apron:Rect2 in drives:
		var offset := (apron.get_center()-edge).dot(axis)
		var radius := absf(apron.size.dot(axis))*.5
		street.drives.append(Vector2(offset-radius,offset+radius))
	# Align a crossing to a pedestrian desire line only if both landings are clear.
	var best := length
	for u:int in street.entries:
		if u<40 or u>length-40 or absi(u-length/2)>=best:
			continue
		var band := _box(street,u,-half,16,half+DEPTH)
		var free := true
		for area:Rect2 in obstacles+drives:
			if band.intersects(area):
				free=false
				break
		if free:
			best=absi(u-length/2)
			street.crossing=u
	street.zone="old"
	var registry := WorldPropCatalog.get_catalog()
	var rng := WorldChunkStore.make_rng(key)
	var positions := existing.duplicate(true)
	# Fill a bounded number of slots. A conflict drops a prop, never a doorway.
	var lights := maxi(1,length/140)
	for i in lights:
		_fit(street,LAMP,roundi((i+.5)*length/lights)+rng.randi_range(-9,9),registry,positions,obstacles)
	_fit(street,TREE,length/2+rng.randi_range(-18,18),registry,positions,obstacles)
	dress(street,obstacles,true,false,existing)
	positions=_existing(street,existing)
	for i in length/100:
		_fit(street,RAIL,roundi((i+.5)*length/(length/100)),registry,positions,obstacles)
	_fit(street,HYDRANT,rng.randi_range(18,length-18),registry,positions,obstacles)
	for u in range(42,length,84):
		_fit(street,TREE,u+rng.randi_range(-6,6),registry,positions,obstacles)
	return street


static func _box(s:Dictionary,u:float,v:float,rx:float,ry:float) -> Rect2:
	var radius:Vector2 = s.axis.abs()*rx+s.normal.abs()*ry
	return Rect2(s.edge+s.axis*u+s.normal*v-radius,radius*2)


static func _fit(s:Dictionary,id:String,target:int,registry:Dictionary,positions:Dictionary,obstacles:Array,reach:=-1) -> void:
	var spec:Dictionary = registry[id]
	var depth := 3 if id==RAIL else 8
	var zone:String = s.get("zone","old")
	var keep := 28 if id==TREE else 24 if id==RAIL else 14
	var limit:int = s.length
	if not positions.has(id):
		positions[id]=[]
	var attempts:=limit*2 if reach<0 else mini(limit*2,reach*2+1)
	for i in range(attempts):
		var u := target+(i/2 if i%2==0 else -(i+1)/2)
		var pos:Vector2 = s.edge+s.axis*u+s.normal*depth
		var art := variant(id,pos,s.seed,zone)
		var size:Vector2 = registry[art].col_size
		var width := size.x*.5
		if size.y*.5 > mini(depth,16-depth):
			continue
		var end_gap:int=s.get("end_gap",6)
		if u<width+end_gap or u>limit-width-end_gap:
			continue
		if s.crossing>=0 and absi(u-s.crossing)<width+19:
			continue
		var valid := true
		for door:int in s.entries:
			if absi(u-door)<keep+width:
				valid=false
				break
		for span:Vector2 in s.drives:
			if u+width+6>span.x and u-width-6<span.y:
				valid=false
		if not valid:
			continue
		var bounds := _box(s,u,depth,width,size.y*.5)
		for prev:Vector2 in positions[id]:
			if pos.distance_squared_to(prev)<float(spec.min_spacing)*float(spec.min_spacing):
				valid=false
				break
		if not valid:
			continue
		for other in s.props:
			var gap := 18 if id==TREE or other.id==TREE else 6
			if bounds.grow(gap).intersects(other.bounds):
				valid=false
				break
		if not valid:
			continue
		var margin := 22.0 if id==TREE else (2.0 if zone=="apron" else 6.0)
		var walk := _box(s,u,27,width,11) if zone=="apron" else Rect2()
		for obstacle:Rect2 in obstacles:
			if obstacle.grow(margin).intersects(bounds) or (zone=="apron" and walk.intersects(obstacle)):
				valid=false
				break
		if valid:
			positions[id].append(pos)
			s.props.append({"id":id,"art":art,"pos":pos,"bounds":bounds,"u":u,"depth":depth})
			return


# The road markings, tree grates and paving share one ground sprite per segment.
static func surface(s:Dictionary) -> ImageTexture:
	var w:int=s.length
	var curb:int=s.half*2+DEPTH
	var im := Image.create(w,curb+DEPTH,false,Image.FORMAT_RGBA8)
	var rng := WorldChunkStore.make_rng(s.seed ^ 0x714)
	var stone := Color("87847b")
	var dark := Color("4e5351")
	var pale := Color("b9b5a6")
	im.fill_rect(Rect2i(0,curb,w,DEPTH),Color("686863"))
	for x in range(0,w,12):
		var dx := mini(12,w-x)
		for y in [4,16,28]:
			var c := stone.lightened(rng.randf_range(0,.09))
			im.fill_rect(Rect2i(x,curb+y,dx-1,mini(11,DEPTH-y)),c)
		im.fill_rect(Rect2i(x,curb,dx-1,3),pale)
	# A continuous strip behind the furniture line, interrupted by vehicle aprons.
	for x in range(1,w-1,3):
		im.fill_rect(Rect2i(x,curb+WALK-2,2,4),Color("bd9b5d"))
	for span:Vector2 in s.drives:
		var lo := clampi(floori(span.x),0,w)
		var hi := clampi(ceili(span.y),0,w)
		if hi>lo:
			im.fill_rect(Rect2i(lo,curb,hi-lo,DEPTH),Color("757570"))
	for u:int in s.entries:
		if u>=10 and u<=w-10:
			im.fill_rect(Rect2i(u-9,curb+29,18,3),pale)
	if s.crossing>=0:
		var x:int=s.crossing
		# Leave a full gap between paint bands at the road centre marking.
		for offset in range(4,s.half-6,9):
			for y in [DEPTH+s.half+offset,DEPTH+s.half-offset-5]:
				im.fill_rect(Rect2i(x-14,y,28,5),Color("e6e2c9c8"))
		for y in range(curb+7,curb+WALK,3):
			im.fill_rect(Rect2i(x-2,y,4,2),Color("bd9b5d"))
		for y in [DEPTH-7,curb]:
			im.fill_rect(Rect2i(x-15,y,30,7),stone)
			for j in range(-13,14,3):
				im.fill_rect(Rect2i(x+j,y+1,2,5),Color("d7af62"))
	for prop in s.props:
		var x:int=prop.u
		var y:int=curb+prop.depth
		if prop.id==TREE:
			im.fill_rect(Rect2i(x-6,y-6,12,12),dark)
			for j in range(-5,6,2):
				im.fill_rect(Rect2i(x+j,y-5,1,10),stone)
			im.fill_rect(Rect2i(x-3,y-3,6,6),Color("493d30"))
		elif prop.id==LAMP:
			im.fill_rect(Rect2i(x-4,y-4,8,8),dark)
			im.fill_rect(Rect2i(x-3,y-3,6,6),pale)
	return ImageTexture.create_from_image(im)
