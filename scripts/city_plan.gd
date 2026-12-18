extends RefCounted

const R := preload("res://scripts/city_rules.gd")
const Town := preload("res://scripts/town_plan.gd")
const Market := preload("res://scripts/market_plan.gd")
const Street := preload("res://scripts/street_plan.gd")
const Arcade := preload("res://scripts/residence/blueprint.gd")
const Homes := preload("res://scripts/slab_plan.gd")

# A road boundary belongs to the grid line, never to the first cell to load.
static func _line(store:WorldChunkStore,index:int,vertical:bool,home:=false) -> Vector2i:
	if home and absi(index)==1:
		return Vector2i(index*(R.RING_OFFSET.x if vertical else R.RING_OFFSET.y),R.COLLECTOR_HALF)
	var axis := "column" if vertical else "row"
	var rng := WorldChunkStore.make_rng(store.building_seed(Vector2i.ZERO,"city/%s/%d" % [axis,index]))
	var offset := rng.randi_range(-R.STREET_JITTER,R.STREET_JITTER) if index else 0
	var half := R.MAIN_HALF if index%R.ARTERIAL_EVERY==0 else rng.randi_range(R.SECONDARY_HALF.x,R.SECONDARY_HALF.y)
	if home and index!=0:
		half = R.AVENUE_HALF if index%3==0 else R.ONE_WAY_HALF
		if index%3!=0 and posmod(index,6) in [4,5]:
			half = R.COLLECTOR_HALF
	var step:=R.BLOCK_STEP if home else int(WorldChunkStore.CHUNK_SIZE)
	return Vector2i(index*step+offset+(signi(index)*(R.GRID_OFFSET.x if vertical else R.GRID_OFFSET.y) if home else 0),half)


static func _road(a:Vector2i,b:Vector2i,half:int) -> Dictionary:
	return {"a":a,"b":b,"half":half,"bounds":Rect2i(a,b-a).grow(half)}


static func _block(id:String,x0:Vector2i,x1:Vector2i,y0:Vector2i,y1:Vector2i) -> Dictionary:
	var start := Vector2i(x0.x+x0.y,y0.x+y0.y)
	var end := Vector2i(x1.x-x1.y,y1.x-y1.y)
	var bounds := Rect2i(start,end-start)
	var inset := Vector2i(R.SIDE_CLEAR,Street.DEPTH)
	var land := Rect2i(start+inset,bounds.size-inset*2)
	var roads := [_road(Vector2i(x0.x,y0.x),Vector2i(x1.x,y0.x),y0.y),
		_road(Vector2i(x1.x,y0.x),Vector2i(x1.x,y1.x),x1.y),
		_road(Vector2i(x0.x,y1.x),Vector2i(x1.x,y1.x),y1.y),
		_road(Vector2i(x0.x,y0.x),Vector2i(x0.x,y1.x),x0.y)]
	return {"id":id,"roads":roads,"bounds":bounds,"land":land,"lots":[]}


static func _lots(store:WorldChunkStore,block:Dictionary,retail_only:=false) -> void:
	var land:Rect2i = block.land
	var rng := WorldChunkStore.make_rng(store.building_seed(WorldChunkStore.chunk_coord_for(Vector2(land.position)),block.id+"/parcels"))
	var left := land.size.x
	var x := land.position.x
	while left>=Market.MIN_WIDTH:
		var width := left
		if not retail_only and left>=2*R.HOUSE_MIN.x+R.LOT_GAP and rng.randf()<R.LOT_SPLIT_CHANCE:
			width = rng.randi_range(R.HOUSE_MIN.x,left-R.HOUSE_MIN.x-R.LOT_GAP)
		var use := "retail"
		if not retail_only and width>=R.HOUSE_MIN.x and land.size.y>=R.HOUSE_MIN.y:
			var chance := rng.randf()
			if chance>=R.RETAIL_CHANCE:
				use = "mixed" if chance<R.RETAIL_CHANCE+R.MIXED_CHANCE else "residential"
		var depth := mini(land.size.y,Market.MAX_DEPTH) if use=="retail" else R.HOUSE_MIN.y
		var lot := Rect2i(x,land.end.y-depth,width,depth)
		block.lots.append({"id":block.id+"/lot"+str(block.lots.size()),"use":use,"rect":lot})
		x += width+R.LOT_GAP
		left -= width+R.LOT_GAP


# Lightweight plans only. Instantiation is a separate step so distant cells
# never allocate interiors, textures or lights during map queries.
static func cell(store:WorldChunkStore,coord:Vector2i,home:=false) -> Dictionary:
	var west := _line(store,coord.x,true,home)
	var east := _line(store,coord.x+1,true,home)
	var north := _line(store,coord.y,false,home)
	var south := _line(store,coord.y+1,false,home)
	var id := "city/%d/%d" % [coord.x,coord.y]
	var frame := _block(id,west,east,north,south)
	if home:
		return Town.arrange(store,coord,frame)
	var rng := WorldChunkStore.make_rng(store.building_seed(coord,"city/alleys"))
	var blocks := []
	var roads:Array = frame.roads.duplicate()
	var half := rng.randi_range(R.LOCAL_HALF.x,R.LOCAL_HALF.y)
	var clearance := half+2*Street.DEPTH+Market.MIN_DEPTH
	var housing := half+2*Street.DEPTH+R.HOUSE_MIN.y
	var north_houses := rng.randf()<.5
	var lo:int = frame.bounds.position.y+(housing if north_houses else clearance)
	var hi:int = frame.bounds.end.y-(clearance if north_houses else housing)
	if lo<=hi and rng.randf()<R.CROSS_STREET_CHANCE:
		var middle := Vector2i(rng.randi_range(lo,hi),half)
		var upper := _block(id+"/n",west,east,north,middle)
		blocks.append(upper)
		blocks.append(_block(id+"/s",west,east,middle,south))
		roads.append(upper.roads[2])
	else:
		blocks.append(frame)
	for block in blocks:
		_lots(store,block)
	return {"coord":coord,"roads":roads,"blocks":blocks}


static func populate(store:WorldChunkStore,site:Dictionary,exclude:=-1) -> Array:
	var lot:Rect2i = site.rect
	match site.use:
		"retail":
			return Market.divide(store,site.id,lot,exclude,false,site.get("continuous",false))
		"residential":
			# Opt-in by lot. Never consume the district RNG or replace a saved block.
			var options:Dictionary=site.get("options",{})
			if options.get("form","")=="arcade":
				var seed_value:=store.building_seed(WorldChunkStore.chunk_coord_for(Vector2(lot.position)),site.id)
				var spec:=Arcade.from_lot(lot,site.id,seed_value,int(options.get("turn",0)),int(options.get("floors",4)))
				return [] if spec.is_empty() else Arcade.make(spec)
			var house := Homes.from_lot(store,site.id,lot,site.get("options",{}))
			return [] if house.is_empty() else [house]
		"mixed":
			var pad := Rect2i(lot.position+Vector2i((lot.size.x-R.HOUSE_MIN.x)/2,0),R.HOUSE_MIN)
			var block := Market.generate(store,site.id,pad,true,exclude)
			if block.is_empty():
				return []
			block.upper.name = "街区住宅 · "+str(site.id)
			block.tenants = Market.divide(store,site.id,Rect2i(block.corner,Market.SIZE),exclude,true)
			return [block]
	return []


# Fit a first generated block between the existing boulevard and raised road.
static func south(store:WorldChunkStore) -> Dictionary:
	var site := R.SOUTH_SITE
	var rng := WorldChunkStore.make_rng(store.building_seed(WorldChunkStore.chunk_coord_for(Vector2(site.position)),"south/roads"))
	var half := rng.randi_range(R.LOCAL_HALF.x,R.LOCAL_HALF.y)
	var west := Vector2i(site.position.x+half+rng.randi_range(3,12),half)
	var east := Vector2i(site.end.x-half-rng.randi_range(5,18),half)
	var south_y := site.end.y-Street.DEPTH-half-rng.randi_range(4,13)
	var block := _block("south",west,east,Vector2i(0,R.MAIN_HALF),Vector2i(south_y,half))
	_lots(store,block,true)
	return block
