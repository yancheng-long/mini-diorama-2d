extends RefCounted

const R := preload("res://scripts/city_rules.gd")
const Market := preload("res://scripts/market_plan.gd")

# All cells in a catchment measure distance to the same town centres.
# Nearby centres connect by trunk streets through a lower density fringe.
static func district(store:WorldChunkStore,coord:Vector2i) -> Dictionary:
	var p := Vector2(coord)+Vector2(.5,.5)
	var sector := Vector2i((p/R.TOWN_STEP).round())
	var nearest := INF
	var second := INF
	var hub := Vector2i.ZERO
	for x in range(sector.x-1,sector.x+2):
		for y in range(sector.y-1,sector.y+2):
			var tile := Vector2i(x,y)
			var seed_value := store.building_seed(tile,"town/centre")
			var center := tile*R.TOWN_STEP
			if tile!=Vector2i.ZERO:
				center += Vector2i((seed_value%3-1)*3,((seed_value/3)%3-1)*3)
			var v := (p-Vector2(center)).abs()
			# Different growth axes and a mix of satellite towns and centres.
			if tile!=Vector2i.ZERO:
				var shape:=[Vector2(.82,1.36),Vector2(1.3,.84),Vector2(1.55,1.4),
					Vector2(.95,1.06),Vector2(1.25,1.55)][(seed_value/9)%5] as Vector2
				v*=shape
			var distance := maxf(v.x,v.y)*.72+(v.x+v.y)*.28
			# Extend the built edge along a radial street, recess it elsewhere.
			if distance>3.0:
				var angle:float=(p-Vector2(center)).angle()
				var phase:float=seed_value%314*.02
				distance+=minf(1.0,(distance-3.)*.4)*(.62*sin(angle*3+phase)+.39*cos(angle*5-phase))
				if minf(v.x,v.y)<1.25: distance-=.65
			if distance<nearest:
				second=nearest
				nearest=distance
				hub=center
			else:
				second=minf(second,distance)
	var group := Vector2i((Vector2(coord)/3.0).floor())
	var key := store.building_seed(group,"town/estate")
	var centre_distance := (p-Vector2(hub)).abs()
	var corridor := minf(centre_distance.x,centre_distance.y)<1.0
	var zone := "central" if nearest<2.8 else "residential"
	if nearest>3.5 and second-nearest<1.6:
		zone="greenbelt"
	elif nearest>=6.2:
		zone="fringe" if (corridor and nearest<8.2) or nearest<7.4 else "greenbelt"
	elif corridor:
		zone="high_street"
	elif nearest>=4.5:
		zone="garden"
	var tier := key%3
	if zone in ["garden","fringe"]: tier=0
	var height := clampi(3+tier+int(nearest<3.5),2,6)
	if zone=="fringe": height=2
	return {"hub":hub,"zone":zone,"estate":group,"year":[1985,1995,2010][tier],
		"levels":Vector2i(height,mini(height+1,7)),"key":key}

static func road_kind(index:int,vertical:bool,half:int) -> Dictionary:
	var direction := 0
	var kind := "collector"
	var lanes := 2
	if half==R.AVENUE_HALF:
		kind="avenue"
		lanes=4
	elif half==R.MAIN_HALF:
		kind="boulevard"
	elif half==R.ONE_WAY_HALF:
		kind="one_way"
		lanes=1
		direction=1 if posmod(index,3)==1 else -1
		if vertical: direction = -direction
	var centers: Array[int]=[]
	for i in lanes:
		centers.append(-half+(2*i+1)*half/lanes)
	return {"kind":kind,"lanes":lanes,"direction":direction,"centers":centers}

# A local link is selected for the entire run between two arterials.
# Decide it from the line and the span, never from the side being painted.
static func link(store:WorldChunkStore,index:int,span:int,vertical:bool,half:int) -> Dictionary:
	var result:=road_kind(index,vertical,half)
	if index%9==0 or absi(index)==1 or (index%3==0 and vertical):
		return result
	if index%3==0:
		# Retain the regional grid. Inside each nine-cell sector the minor
		# arterials serve towns, not empty countryside.
		var along:=floori(span/3.0)*3+1
		var north:=Vector2i(along,index-2)
		var south:=Vector2i(along,index+1)
		if district(store,north).zone=="greenbelt" and district(store,south).zone=="greenbelt":
			return {"kind":"greenway","lanes":0,"direction":0,"centers":[]}
		return result
	var estate:=Vector2i(floori(index/3.0),floori(span/3.0))
	if not vertical: estate=Vector2i(estate.y,estate.x)
	var key:=store.building_seed(estate,"town/links")
	var centre:=estate*3+Vector2i.ONE
	var zone:String=district(store,centre).zone
	var paired:=posmod(index,3)
	var path:=false
	if zone=="greenbelt":
		path=true
	elif zone in ["fringe","garden"]:
		path=vertical==(key%2==0) or paired==1
	elif zone=="residential":
		path=vertical==(key%2==0) and (paired==1 or key%5==0)
	else:
		path=vertical==(key%2==0) and paired==2
	if path:
		result={"kind":"greenway" if zone in ["fringe","greenbelt","garden"] else "promenade","lanes":0,"direction":0,"centers":[]}
	return result

static func arrange(store:WorldChunkStore,coord:Vector2i,frame:Dictionary) -> Dictionary:
	var profile := district(store,coord)
	var roads:Array=frame.roads
	for i in 4:
		var index:int = [coord.y,coord.x+1,coord.y+1,coord.x][i]
		var vertical:=i%2==1
		roads[i].merge(link(store,index,coord.y if vertical else coord.x,vertical,roads[i].half))
	var commercial:bool=profile.zone in ["central","high_street"]
	frame.front_walk=R.SHOP_WALK_DEPTH if commercial else R.WALK_DEPTH
	var land:Rect2i=frame.bounds.grow(-R.WALK_DEPTH)
	land.size.y-=frame.front_walk-R.WALK_DEPTH
	frame.land=land
	frame.zone=profile.zone
	frame.spaces=[]
	var rng := WorldChunkStore.make_rng(store.building_seed(coord,"town/parcels"))
	var core:=commercial
	var retail:bool=core and (roads[2].kind=="boulevard" or rng.randf()<.56)
	var park:bool=profile.zone=="greenbelt"
	var rear := land.size.y
	var front := land.end.y
	if not park:
		var h := R.HOUSE_MIN.y
		if retail:
			h=clampi(land.size.y-152-40,103,140)
		_row(frame,profile,Rect2i(land.position.x,front-h,land.size.x,h),retail,rng)
		rear-=h
		# A second row opens onto an internal pedestrian street, never onto
		# the back wall of the frontage. Sparse estates keep a shared garden.
		if rear>=(192 if retail else 248) and profile.zone not in ["fringe","garden"]:
			var lane := mini(rear-152,64 if retail else 116)
			var service := Rect2i(land.position.x,front-h-lane,land.size.x,lane)
			frame.spaces.append({"use":"mews","rect":service})
			_row(frame,profile,Rect2i(land.position.x,service.position.y-152,land.size.x,152),false,rng)
			rear-=lane+152
	if rear>0:
		var use := "garden" if rear>=54 else "service"
		if rear>=120 and not park and roads[1].lanes>0 and roads[3].lanes>0 and (core or rng.randf()<.42):
			use="parking"
		elif rear>=128 and not park and rng.randf()<.45:
			use="sport"
		var yard:=Rect2i(land.position,Vector2i(land.size.x,rear))
		if use=="parking":
			# Keep a manoeuvring aisle and a through driveway at both ends.
			# Reassign surplus depth to a separate landscaped strip.
			var depth:=208 if rear>=208 else 136
			if rear<depth:
				use="garden"
			elif rear-depth>=36:
				var strip:=Rect2i(land.position,Vector2i(land.size.x,rear-depth))
				frame.spaces.append({"use":"garden","rect":strip})
				yard.position.y+=strip.size.y
				yard.size.y=depth
		frame.spaces.append({"use":use,"rect":yard})
	return {"coord":coord,"roads":roads,"blocks":[frame],"profile":profile}

static func _row(frame:Dictionary,profile:Dictionary,strip:Rect2i,shops:bool,rng:RandomNumberGenerator) -> void:
	var split := not shops and strip.size.x>=408
	var gap := 72 if split else 0
	var width := (strip.size.x-gap)/2 if split else strip.size.x
	for i in (2 if split else 1):
		var x := strip.position.x+i*(width+gap)
		var w := width if split and i==0 else strip.end.x-x
		var use := "retail" if shops else "residential"
		if not shops and profile.zone in ["central","high_street"] and strip.end.y==frame.land.end.y and rng.randf()<.68:
			use="mixed"
		if split and i==1:
			frame.spaces.append({"use":"passage","rect":Rect2i(x-gap,strip.position.y,gap,strip.size.y)})
		if use=="mixed" and w>=168+Market.MIN_WIDTH:
			# Keep the stair hall and fill the balance with attached shops.
			var extra:=Rect2i(x+168,strip.end.y-110,w-168,110)
			frame.lots.append({"id":frame.id+"/lot"+str(frame.lots.size()),"use":"retail",
				"rect":extra,"continuous":true})
			frame.spaces.append({"use":"service","rect":Rect2i(x+168,strip.position.y,w-168,42)})
			w=168
		var rect := Rect2i(x,strip.position.y,w,strip.size.y)
		frame.lots.append({"id":frame.id+"/lot"+str(frame.lots.size()),"use":use,"rect":rect,
			"continuous":true,"options":{"levels":profile.levels,"year":profile.year,"fit_frontage":true}})
