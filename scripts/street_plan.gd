extends RefCounted

# Local u runs along the centreline. Positive v points toward the selected frontage.
const WALK := 22
const DEPTH := 32
const LAMP := "street_lamp"
const TREE := "tree_real"
const RAIL := "yj_guardrail"
const HYDRANT := "yj_hydrant"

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
	var registry := WorldPropCatalog.get_catalog()
	var rng := WorldChunkStore.make_rng(key)
	var positions := existing.duplicate(true)
	# Fill a bounded number of slots. A conflict drops a prop, never a doorway.
	var lights := maxi(1,length/140)
	for i in lights:
		_fit(street,LAMP,roundi((i+.5)*length/lights)+rng.randi_range(-9,9),registry,positions,obstacles)
	_fit(street,TREE,length/2+rng.randi_range(-18,18),registry,positions,obstacles)
	for i in length/100:
		_fit(street,RAIL,roundi((i+.5)*length/(length/100)),registry,positions,obstacles)
	_fit(street,HYDRANT,rng.randi_range(18,length-18),registry,positions,obstacles)
	for u in range(42,length,84):
		_fit(street,TREE,u+rng.randi_range(-6,6),registry,positions,obstacles)
	return street


static func _box(s:Dictionary,u:float,v:float,rx:float,ry:float) -> Rect2:
	var radius:Vector2 = s.axis.abs()*rx+s.normal.abs()*ry
	return Rect2(s.edge+s.axis*u+s.normal*v-radius,radius*2)


static func _fit(s:Dictionary,id:String,target:int,registry:Dictionary,positions:Dictionary,obstacles:Array) -> void:
	var spec:Dictionary = registry[id]
	var width:float = spec.col_size.x*.5
	var depth := 3 if id==RAIL else 8
	var keep := 28 if id==TREE else 24 if id==RAIL else 14
	var limit:int = s.length
	if not positions.has(id):
		positions[id]=[]
	for i in range(limit*2):
		var u := target+(i/2 if i%2==0 else -(i+1)/2)
		if u<width+6 or u>limit-width-6:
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
		var bounds := _box(s,u,depth,width,spec.col_size.y*.5)
		var pos := bounds.get_center()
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
		var margin := 22.0 if id==TREE else 6.0
		for obstacle:Rect2 in obstacles:
			if obstacle.grow(margin).intersects(bounds):
				valid=false
				break
		if valid:
			positions[id].append(pos)
			s.props.append({"id":id,"pos":pos,"bounds":bounds,"u":u,"depth":depth})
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
