extends RefCounted

const P := preload("res://scripts/slab_plan.gd")
const SIZE := Vector2i(112,110)
enum Shop { BOOKS, FLOWERS, HARDWARE, CORNER, DINER, CHEMIST, FASHION, GROCERY }
const TRADES := [
	{"name":"旧书店","stock":["battery","flashlight","scrap"]},
	{"name":"花店","stock":["sponge","water","water"]},
	{"name":"五金店","stock":["scrap","pcb","battery"]},
	{"name":"便利店","stock":["water","battery","sponge"]},
	{"name":"餐厅","stock":["water","sponge","water"]},
	{"name":"药店","stock":["water","sponge","battery"]},
	{"name":"服装店","stock":["shirt_red","cap_black","pants_denim","shoes_sneaker"]},
	{"name":"超市","stock":["water","sponge","battery","flashlight"]},
]
const Rules := preload("res://scripts/city_rules.gd")
const WEST_BLOCK := Rules.WEST_BLOCK
const WEST_RETAIL := Rules.WEST_RETAIL
const MIXED := "west_market_01"
const SINGLE := "west_market_02"
enum Form { FULL, ELBOW, BEVEL, BAY }
const BAY_SIZE := Vector2i(56,110)

# All coordinates are half-open. The frontage is at the south edge.
static func layout(trade:int, flip:bool, form:=Form.FULL) -> Dictionary:
	var bay := form==Form.BAY
	var size := BAY_SIZE if bay else SIZE
	var w := size.x
	var hinge := 19 if bay else (78 if flip else 16)
	var cash := Rect2i((w-30)/2,13,30,10)
	var back := 32 if form==Form.ELBOW else 0
	var end := 80 if form==Form.BEVEL else w
	var walls := [Rect2i(back,1,w-back,4),Rect2i(0,53 if back else 5,4,51 if back else 99),
		Rect2i(w-4,5,4,67 if end<w else 99),Rect2i(4,100,hinge-4,4),Rect2i(hinge+18,100,end-hinge-18,4)]
	var outline := [Rect2i(0,1,w,103)]
	var shelves := []
	var row := trade*2+int(flip)
	if back:
		row = 6+trade
		outline = [Rect2i(back,1,w-back,52),Rect2i(0,53,w,51)]
		walls.append_array([Rect2i(back,5,4,48),Rect2i(0,53,36,4)])
		shelves = [Rect2i(6,60,9,32),Rect2i(97,10,9,66),Rect2i(39,40,10,40)]
		if trade==1:
			shelves.append(Rect2i(18,60,15,9))
		elif trade==2:
			shelves.append(Rect2i(49,40,13,10))
	elif end<w:
		row = 9+trade
		outline = [Rect2i(0,1,w,71)]
		for i in range(0,32,2):
			outline.append(Rect2i(0,72+i,w-i,2))
			walls.append(Rect2i(w-i-6,72+i,6,2))
		shelves = [Rect2i(6,10,9,66),Rect2i(97,10,9,49),Rect2i(43,39,10,39)]
		if trade==1:
			shelves.append(Rect2i(61,39,19,10))
		else:
			shelves.append(Rect2i(70,39,9,23))
	elif bay:
		row = trade
		shelves = [Rect2i(6,40,9,46),Rect2i(41,40,9,32 if trade==1 else 46)]
	else:
		shelves = [Rect2i(6,10,9,66),Rect2i(97,10,9,66)]
		match trade:
			0: shelves.append_array([Rect2i(39,39,9,39),Rect2i(67,39,9,39)])
			1: shelves.append_array([Rect2i(38,39,42,11),Rect2i(38,69,42,11)])
			2: shelves.append_array([Rect2i(40,40,10,40),Rect2i(50,70,31,10)])
		if flip:
			for i in range(2,shelves.size()):
				var r:Rect2i=shelves[i]
				r.position.x=w-r.end.x
				shelves[i]=r
	var area := 0
	for section:Rect2i in outline:
		area += section.get_area()
	return {"trade":trade,"row":row,"form":form,"size":size,"outline":outline,"area":area,
		"hinge":Vector2i(hinge,102),"cash":cash,"front":walls.slice(3,5),
		"walls":walls,"shelves":shelves,"local_colliders":walls+shelves+[cash]}


# The standard shop fits one corner wing. The mixed lot reserves a separate
# staircase and removes the ground household before any unit or loot is built.
static func generate(store: WorldChunkStore, id: String, lot: Rect2i, mixed: bool, exclude := -1, form := Form.FULL) -> Dictionary:
	if id.strip_edges().is_empty() or lot.size.x < (168 if mixed else (56 if form==Form.BAY else 112)) or lot.size.y < (152 if mixed else 110):
		return {}
	if form<0 or form>Form.BAY or (mixed and form!=Form.FULL):
		return {}
	var root := store.building_seed(WorldChunkStore.chunk_coord_for(Vector2(lot.position)),id)
	var rng := WorldChunkStore.make_rng(root ^ 0x6432)
	var choices := range(3) # Legacy baked shell. Actual tenants are allocated in divide().
	choices.erase(exclude)
	var trade: int = choices[rng.randi_range(0,choices.size()-1)]
	var flip := rng.randi_range(0,1)==1 if form==Form.FULL else form==Form.ELBOW
	var plan := layout(trade,flip,form)
	plan.id = id
	plan.seed = root
	plan.lot = lot
	plan.corner = lot.position
	plan.mixed = mixed
	if mixed:
		var center := lot.position+Vector2i(28,70)
		var upper := P.from_lot(store,id,lot,{"axis":center,"name":"永嘉西街 · 6号",
			"levels":Vector2i(3,5),"grade":0,"year":1985})
		if upper.is_empty() or upper.wings.size()!=1 or upper.wings[2].profile!=0:
			return {}
		upper.homes.erase(102)
		upper.identity.use = "mixed"
		plan.upper = upper
		plan.corner = center+Vector2i(24,-66)
	return plan


# South-facing lots. Allocate the complete frontage in whole world pixels.
# A shop needs room for two jambs, an 18u door and a clear central aisle.
const MIN_WIDTH := 48
const MIN_DEPTH := 80
const MAX_WIDTH := 152
const MAX_DEPTH := 176
const TARGET_WIDTH := [78,58,88,62,108,76,86,138]
const REQUIRED_WIDTH := [48,48,48,48,82,54,62,96]
const REQUIRED_DEPTH := [80,80,80,80,103,80,86,103]
const ICONS := ["book-open","flower-2","wrench","store","utensils","pill","shirt","shopping-cart"]

static func divide(store:WorldChunkStore, id:String, parcel:Rect2i, exclude:=-1, mixed:=false, continuous:=false) -> Array:
	if id.strip_edges().is_empty() or parcel.size.x<MIN_WIDTH or parcel.size.y<MIN_DEPTH:
		return []
	var key := store.building_seed(WorldChunkStore.chunk_coord_for(Vector2(parcel.position)),id)
	var rng := WorldChunkStore.make_rng(key ^ 0x429c)
	var w := parcel.size.x
	var h := mini(MAX_DEPTH,parcel.size.y)
	if not mixed and not continuous:
		w -= rng.randi_range(0,mini(w-MIN_WIDTH,w/7))
		h -= rng.randi_range(0,mini(h-MIN_DEPTH,h/4))
	var start := parcel.position.x+rng.randi_range(0,parcel.size.x-w)
	var left := w
	var result := []
	while left>0:
		var choices := []
		for index in TRADES.size():
			if left>=REQUIRED_WIDTH[index] and h>=REQUIRED_DEPTH[index]:
				choices.append(index)
		choices.erase(exclude)
		var trade:int = choices[rng.randi_range(0,choices.size()-1)]
		# Deeper buildings can meet the target sales area on a narrower frontage.
		var target := clampi(roundi(TARGET_WIDTH[trade]*100.0/h)+rng.randi_range(-16,16),MIN_WIDTH,MAX_WIDTH)
		var width := left
		if left>=MIN_WIDTH*2 and (left>MAX_WIDTH or left>=target+rng.randi_range(25,55)):
			if left<MIN_WIDTH*3:
				# Divide the surplus instead of always leaving the final tenant at minimum width.
				var spare := left-2*MIN_WIDTH
				var share := clampf(.5+(target-72)*.009+rng.randf_range(-.33,.33),0.,1.)
				width = MIN_WIDTH+roundi(spare*share)
			else:
				width = mini(target,left-MIN_WIDTH)
		width = maxi(width,REQUIRED_WIDTH[trade])
		if left-width<MIN_WIDTH:
			width = left
		var lot := Rect2i(start,parcel.end.y-h,width,h)
		var uid := id if result.is_empty() else id+"_east" if result.size()==1 else id+"_"+str(result.size())
		var unit_seed := store.building_seed(WorldChunkStore.chunk_coord_for(Vector2(lot.position)),uid)
		var unit := _space(lot.size,trade,unit_seed,not mixed and width==left)
		unit.merge({"id":uid,"lot":lot,"corner":lot.position,"seed":unit_seed,"mixed":mixed})
		result.append(unit)
		start += width
		left -= width
		exclude = trade
	return result


static func _space(size:Vector2i, trade:int, key:int, corner:bool, brief:Dictionary={}) -> Dictionary:
	var rng := WorldChunkStore.make_rng(key ^ 0xb13) if brief.is_empty() else null
	var w := size.x
	var h := size.y
	var south := h-6
	var form := Form.BAY if w<68 else Form.FULL
	var back := 0
	var reach := 0
	var cut := 0
	if not brief.is_empty():
		# The same cabinet, opening and aisle constraints as the seed route.
		# The site specifies the shape and side of entry in native units.
		form = int(brief.form)
		if form==Form.ELBOW:
			back = clampi(brief.get("notch",22),14,mini(w/2-21,40))
			reach = clampi(brief.get("run",32),26,h/2)
		elif form==Form.BEVEL:
			cut = clampi(brief.get("notch",20),12,mini(w-56,40))
			reach = clampi(brief.get("run",24),maxi(10,cut/2),mini(h/2,cut*2))
	elif corner and w>=76 and trade not in [Shop.DINER,Shop.GROCERY]:
		form = rng.randi_range(Form.FULL,Form.BEVEL)
		if form==Form.ELBOW:
			back = rng.randi_range(14,mini(w/2-21,40))
			reach = rng.randi_range(26,h/2)
		elif form==Form.BEVEL:
			cut = rng.randi_range(12,mini(w-56,40))
			reach = rng.randi_range(maxi(10,cut/2),mini(h/2,cut*2))
	var limit := w-cut
	var right:bool = form==Form.ELBOW or (not cut and (rng.randi_range(0,1)==1 if rng else brief.get("right",false)==true))
	var hinge := (w-34 if right else 16) if w>=68 else w/2-9
	var aisle := hinge+9
	var outline := []
	var walls := [Rect2i(back,1,w-back,4)]
	var glass := []
	if back:
		outline = [Rect2i(back,1,w-back,reach-1),Rect2i(0,reach,w,south-reach)]
		walls.append_array([Rect2i(back,5,4,reach-5),Rect2i(0,reach,back+4,4),Rect2i(0,reach+4,4,south-reach-4)])
	else:
		walls.append(Rect2i(0,5,4,south-5))
	var side_end := south-reach if cut else south
	walls.append(Rect2i(w-4,5,4,side_end-5))
	if cut:
		outline.append(Rect2i(0,1,w,side_end-1))
		for i in range(0,reach,2):
			var dy := mini(2,reach-i)
			var x := w-roundi(float(cut)*i/reach)
			var next := w-roundi(float(cut)*(i+dy)/reach)
			outline.append(Rect2i(0,side_end+i,x,dy))
			glass.append(Rect2i(next-4,side_end+i,x-next+4,dy))
		walls.append_array(glass)
	elif not back:
		outline.append(Rect2i(0,1,w,south-1))
	var front := [Rect2i(4,south-4,hinge-4,4),Rect2i(hinge+18,south-4,limit-hinge-18,4)]
	walls.append_array(front)
	var area := 0
	for piece:Rect2i in outline:
		area += piece.get_area()
	# Large deep stores get a stock room with a walkable internal opening.
	var stock := h>=103 and w>=74 and not back and trade not in [Shop.FLOWERS,Shop.FASHION]
	var fit := _furnish(size,trade,key,aisle,back,reach,limit,side_end,stock,brief)
	fit.merge({"trade":trade,"form":form,"size":size,"outline":outline,"area":area,
		"hinge":Vector2i(hinge,south-2),"front":front,"glass":glass,"back":back,
		"limit":limit,"walls":walls,"appearance":_facade(key,trade) if brief.is_empty() else brief.appearance,
		"local_colliders":walls+fit.partitions+fit.shelves+[fit.cash]})
	return fit


# Signs and their existing street light share a single power state.
static func has_power(id:String) -> bool:
	return id.hash()%3 != 0


# Independent streams keep appearance edits from moving interactable furniture.
static func _facade(key:int, trade:int) -> Dictionary:
	var rng := WorldChunkStore.make_rng(key ^ 0x3e51)
	return {"finish":rng.randi_range(0,2),"canopy":rng.randi_range(0,3),
		"glazing":rng.randi_range(0,2),"sign":rng.randi_range(0,2),
		"roof":rng.randi_range(0,2),"trim":rng.randi_range(0,2),
		"stock_seed":key ^ (trade+1)*0x2753}


# The door-to-desk route and rear service passage take priority over capacity.
static func _furnish(size:Vector2i, trade:int, key:int, aisle:int, back:int, reach:int,
		limit:int, side_end:int, stock:bool, brief:Dictionary={}) -> Dictionary:
	var rng := WorldChunkStore.make_rng(key ^ 0x5f29) if brief.is_empty() else null
	var w := size.x
	var south := size.y-6
	var shelves := []
	var partitions := []
	var zones := {}
	var min_x := back+5
	var max_x := w-35
	if stock:
		var gap := 7 if aisle>w/2 else w-23
		partitions = [Rect2i(4,26,gap-4,3),Rect2i(gap+16,26,w-gap-20,3)]
		zones.stock = Rect2i(4,5,w-8,21)
		zones.stock_entry = Rect2i(gap,26,16,3)
		if gap==7:
			min_x = gap+17
		else:
			max_x = gap-31
		var run := rng.randi_range(24,w-37) if rng else w-37
		if trade==Shop.DINER:
			run = w-37
			zones.kitchen = zones.stock
		elif trade==Shop.CHEMIST:
			zones.dispensary = zones.stock
		shelves.append(Rect2i(w-4-run if gap==7 else 4,5,run,9))
	var desk_x := rng.randi_range(min_x,max_x) if rng else clampi(brief.get("desk", (min_x+max_x)/2),min_x,max_x)
	var desk_y := (rng.randi_range(34,37) if stock else rng.randi_range(11,16)) if rng else (35 if stock else 12)
	var cash := Rect2i(desk_x,desk_y,30,10)
	zones.checkout = cash
	zones.entrance = Rect2i(aisle-9,south-19,18,15)
	zones.aisle = Rect2i(aisle-6,cash.end.y+2,12,south-cash.end.y-6)
	var top := cash.end.y+16
	var bottom := south-(11 if trade in [Shop.DINER,Shop.GROCERY] else 19)
	# Wall bays end before the recessed wall or the first diagonal pane.
	for x in [4,w-13]:
		var lo := maxi(top,reach+4) if x==4 and back else top
		var hi := mini(bottom,side_end-4) if x>4 and limit<w else bottom
		if trade==Shop.DINER and ((x==4 and aisle<w/2) or (x>4 and aisle>w/2)):
			hi = south-19
		if hi-lo<9:
			continue
		var length := rng.randi_range(maxi(9,(hi-lo)*2/3),hi-lo) if rng else hi-lo
		if trade in [Shop.DINER,Shop.GROCERY]:
			length = hi-lo
		var start := rng.randi_range(lo,hi-length) if rng else lo
		if trade==Shop.DINER:
			shelves.append(Rect2i(4 if x==4 else w-17,start,13,length))
		else:
			shelves.append(Rect2i(x,start,9,length))
	# Select display runs by merchandise. A 12-unit gap fits the actor with margin.
	var left := maxi(29 if trade==Shop.DINER else 25,back+6)
	var right := mini(w-(29 if trade==Shop.DINER else 25),limit-7)
	var horizontal:bool = rng.randi_range(0,3)<[1,3,2,2,4,1,2,0][trade] if rng else brief.get("across",trade==Shop.DINER)
	for span in [Vector2i(left,mini(right,aisle-10)),Vector2i(maxi(left,aisle+10),right)]:
		var width:int = span.y-span.x
		if width<9 or bottom-top<9:
			continue
		var across := horizontal and width>=14
		var minor:int = bottom-top if across else width
		var major:int = width if across else bottom-top
		var count := 1+(minor-9)/23
		var offset := rng.randi_range(0,minor-9-(count-1)*23) if rng else (minor-9-(count-1)*23)/2
		for i in count:
			var length := rng.randi_range(maxi(9,major*2/3),major) if rng else major
			if trade==Shop.GROCERY:
				length = major
			elif trade==Shop.DINER:
				length = mini(18,length)
			var slide := rng.randi_range(0,major-length) if rng else (major-length)/2
			var pos := offset+i*23
			if across:
				shelves.append(Rect2i(span.x+slide,top+pos,length,9))
			else:
				shelves.append(Rect2i(span.x+pos,top+slide,9,length))
	zones.display = shelves.slice(1 if stock else 0)
	var roles := {}
	for r:Rect2i in shelves:
		var wall := r.position.x==4 or r.end.x==w-4
		var kind := "shelf"
		if stock and zones.stock.encloses(r):
			kind = "kitchen" if trade==Shop.DINER else "dispensary" if trade==Shop.CHEMIST else "storage"
		else:
			match trade:
				Shop.CORNER: kind = "cooler" if r.position.x==4 else "snacks"
				Shop.DINER: kind = "booth" if wall else "table"
				Shop.CHEMIST: kind = "medicine" if wall else "care"
				Shop.FASHION: kind = "rail" if wall else "folded"
				Shop.GROCERY: kind = "cooler" if wall else "produce"
		roles[r]=kind
	return {"roles":roles,"shelves":shelves,"partitions":partitions,"cash":cash,"zones":zones}


static func district(store:WorldChunkStore) -> Array:
	var first := generate(store,MIXED,WEST_BLOCK,true)
	first.tenants = divide(store,MIXED,Rect2i(first.corner,SIZE),-1,true)
	var adjacent:int = first.tenants.back().trade
	return [first]+divide(store,SINGLE,WEST_RETAIL,adjacent)
