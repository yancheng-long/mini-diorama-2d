extends SceneTree

const P := preload("res://scripts/slab_plan.gd")
const LOT := Rect2i(-200,-80,400,200)


# Check the baked pixels, not just the plan. A stale mirrored sheet can pass
# a collision walk while showing the player climbing through an empty shaft.
func _check_modules(source: WorldChunkStore) -> void:
	for core in P.CORES.size():
		var spec: Dictionary = P.CORES[core]
		var image := Image.load_from_file(LaneResidence.RUNS[core].resource_path)
		assert(image.get_size()==Vector2i(48*28,P.H*4))
		var x: int = 12 if spec.sign==1 else 35
		var north: int = P.H/2 + spec.north
		for dy: int in spec.run:
			var y := north+dy
			var tread: int = ((dy+1)*P.RISERS-1)/int(spec.run)
			var top := (P.RISERS-1-tread)*2+4
			assert(image.get_pixel(48*(top-1)+x,y).a>0.9)
			assert(image.get_pixel(48*top+x,y).a==0)
			assert(image.get_pixel(48*(top-1)+47-x,y).a==0)
		for facade in 2:
			var plan := P.from_lot(source,"core",LOT,{"core":core,"facade":facade})
			var b := LaneResidence.new()
			b.build(plan)
			assert(b.core==core and plan.facade==facade)
			var mid := b.origin + Vector2(x-24,spec.north + spec.run/2)
			assert(not b.collides_for_actor(mid,4.5,0,0))
			assert(b.collides_for_actor(mid+Vector2(47-2*x,0),4.5,0,0))
			for side in plan.wings:
				var wing: Dictionary = plan.wings[side]
				var sheet := Image.load_from_file(b.facade_textures[side].resource_path)
				var size: Vector2i = wing.frame.size
				var row: int = b.units[100+side].row
				var jamb := 1 if side==2 else size.x-2
				for y in range(wing.entry-8,wing.entry+8):
					assert(image.get_pixel(48*8+(46 if side==2 else 1),P.H+y).a==0)
					assert(sheet.get_pixel(size.x*8+jamb,size.y*row+y).a==0)


# An open door must lead to a usable face of every fixture. Expand solids
# by the actor radius on the integer grid, including the diagonal wall steps.
func _check_shop_access(p:Dictionary) -> void:
	var nav := AStarGrid2D.new()
	nav.region = Rect2i(0,0,p.size.x,p.hinge.y+1)
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	nav.update()
	for block:Rect2i in p.local_colliders:
		var obstacle := block.grow(4).grow_individual(0,0,1,1)
		nav.fill_solid_region(obstacle.intersection(nav.region))
	var door:Vector2i = p.hinge+Vector2i(9,0)
	for item:Rect2i in p.shelves+[p.cash]:
		var center := item.get_center()
		var points := [Vector2i(center.x,item.end.y+6),Vector2i(center.x,item.position.y-6),
			Vector2i(item.end.x+6,center.y),Vector2i(item.position.x-6,center.y)]
		if item.size.y>item.size.x:
			points = points.slice(2)+points.slice(0,2)
		var accessible := false
		for point:Vector2i in points:
			if nav.region.has_point(point) and not nav.is_point_solid(point) and not nav.get_id_path(door,point).is_empty():
				accessible = true
				break
		assert(accessible,"Unreachable %s seed %s, %s" % [item,p.seed,p.size])


# Vary only the seed on identical retail shells, including the minimum lot.
func _check_merchandising() -> void:
	var kit := WorldData.MarketPlan
	var art := preload("res://scripts/market_art.gd")
	for size in [Vector2i(48,80),Vector2i(112,110),Vector2i(152,176)]:
		for trade in kit.TRADES.size():
			if size.x<kit.REQUIRED_WIDTH[trade] or size.y<kit.REQUIRED_DEPTH[trade]:
				continue
			var arrangements := {}
			var facades := {}
			for key in range(1,33):
				var p:Dictionary = kit._space(size,trade,key,false)
				p.seed=key
				p.mixed=false
				arrangements[var_to_str([p.cash,p.shelves])] = true
				var look:Dictionary = p.appearance.duplicate()
				look.erase("stock_seed")
				facades[var_to_str(look)] = true
				_check_shop_access(p)
				if key<=4:
					p.appearance.canopy=key-1
					var layers:Array = art.build(p)
					assert(layers[0].get_size()==Vector2(size.x*35,size.y))
					assert(layers[1].get_size()==Vector2(size))
					assert(layers[2].get_size()==Vector2(size.x*6,size.y))
			assert(arrangements.size()>=24 and facades.size()>=24)
			print("PASS fixed shop ",size," trade ",trade," layouts ",arrangements.size()," facades ",facades.size())


func _check_curbs() -> void:
	var kit := WorldData.StreetPlan
	var driveway := Rect2(56,80,32,40)
	var ends := [Vector2(96,100),Vector2(96,188)]
	var sample := kit.plan(Vector2i.ZERO,Vector2i(0,280),56,-1,ends,[driveway],[],{},17)
	assert(sample.crossing==188 and sample.normal==Vector2.RIGHT)
	for item in sample.props:
		assert(not item.bounds.intersects(driveway))
	var blocked := kit.plan(Vector2i.ZERO,Vector2i(0,280),56,-1,ends,[driveway],[Rect2(-80,170,30,40)],{},17)
	assert(blocked.crossing==-1)
	assert(kit.plan(Vector2i.ZERO,Vector2i(180,100),56,-1,[],[],[],{},17).is_empty())
	print("PASS perpendicular road, driveway and blocked crossing")


func _check_west(stream:WorldChunkStore,row:Array) -> void:
	var kit := WorldData.StreetPlan
	var doors := [row[0].upper.entry]
	for unit in row[0].tenants+row.slice(1):
		doors.append(unit.corner+unit.hinge+Vector2i(9,0))
	var s := kit.west_market(stream,doors,[],{})
	assert(s==kit.west_market(stream,doors,[],{}))
	assert(s.entries.size()==doors.size() and s.crossing in s.entries)
	var lamps := 0
	var specs := WorldPropCatalog.get_catalog()
	for item in s.props:
		if item.id==kit.LAMP:
			lamps+=1
		assert(item.bounds.end.y<=s.edge.y)
		assert(item.bounds.position.y>=s.edge.y-kit.WALK+5)
		for door in s.entries:
			var gap := 28 if item.id==kit.TREE else 24 if item.id==kit.RAIL else 14
			assert(absi(item.u-door)>=gap+item.bounds.size.x*.5)
		assert(absi(item.u-s.crossing)>=19+item.bounds.size.x*.5)
		for other in s.props:
			if item==other:
				continue
			assert(not item.bounds.intersects(other.bounds))
			if item.id==other.id:
				assert(item.pos.distance_to(other.pos)>=specs[item.id].min_spacing)
	assert(lamps>=1)


func _check_market() -> void:
	var kit := WorldData.MarketPlan
	var forms := {}
	var areas := {}
	var widths := {}
	var depths := {}
	var angles := {}
	var counts := {}
	var shop_types := {}
	var styles := {}
	var heights := {}
	var stream := WorldChunkStore.new(1)
	assert(kit.divide(stream,"tiny",Rect2i(0,0,47,110)).is_empty())
	assert(kit.divide(stream,"tiny",Rect2i(0,0,110,79)).is_empty())
	assert(kit.generate(stream,"tiny",Rect2i(0,0,167,152),true).is_empty())
	for i in range(230,600):
		stream = WorldChunkStore.new(i)
		var street: Array = kit.district(stream)
		assert(street==kit.district(stream))
		_check_west(stream,street)
		var block:Dictionary = street[0]
		heights[block.upper.floors] = true
		assert(block.lot.encloses(block.upper.footprint))
		assert(not block.upper.homes.has(102) and block.upper.homes.size()==block.upper.floors-1)
		for level in range(2,block.upper.floors+1):
			assert(block.upper.homes.has(level*100+2))
		var wing := Rect2i(block.corner,kit.SIZE)
		assert(block.tenants.front().lot.position==wing.position and block.tenants.back().lot.end==wing.end)
		var wide := Rect2i(-73,0,48+(i*47)%353,80+i%97)
		var extra:Array = kit.divide(stream,"wide",wide)
		counts[extra.size()] = true
		for units in [block.tenants+street.slice(1),extra]:
			var previous:Dictionary = {}
			for p in units:
				if not previous.is_empty():
					assert(previous.trade!=p.trade and not previous.lot.intersects(p.lot))
					if p.mixed==previous.mixed:
						assert(previous.lot.end.x==p.corner.x)
				previous=p
				var site:Rect2i = wide if p.id.begins_with("wide") else wing if p.mixed else Rect2i(-528,-226,112,110)
				assert(site.encloses(p.lot) and site.end.y==p.lot.end.y)
				forms[p.form]=true
				areas[p.area]=true
				widths[p.size.x]=true
				depths[p.size.y]=true
				if not p.glass.is_empty():
					angles[float(p.size.x-p.limit)/(p.size.y-6-p.glass[0].position.y)]=true
				shop_types[p.trade] = true
				assert(p.size.x>=kit.REQUIRED_WIDTH[p.trade] and p.size.y>=kit.REQUIRED_DEPTH[p.trade])
				assert(p.roles.size()==p.shelves.size())
				if p.trade==kit.Shop.DINER:
					assert(p.roles.values().has("kitchen") and p.roles.values().has("booth"))
				if p.trade==kit.Shop.GROCERY:
					assert(p.roles.values().has("produce") and p.roles.values().has("cooler"))
				assert(not p.zones.display.is_empty())
				_check_shop_access(p)
				for field in ["finish","canopy","sign","glazing","roof","trim"]:
					if not styles.has(field):
						styles[field]={}
					styles[field][p.appearance[field]]=true
				for r:Rect2i in p.zones.display:
					assert(not p.zones.entrance.intersects(r))
					for other:Rect2i in p.zones.display:
						if other!=r:
							assert(not r.grow(12).intersects(other))
				var cross := Rect2i(mini(p.hinge.x+9,p.cash.get_center().x)-5,p.cash.end.y+3,absi(p.hinge.x+9-p.cash.get_center().x)+10,10)
				for fixture:Rect2i in p.shelves+[p.cash]:
					var covered := 0
					for piece:Rect2i in p.outline:
						covered += fixture.intersection(piece).get_area()
					assert(covered==fixture.get_area())
					for wall:Rect2i in p.walls+p.partitions:
						assert(not fixture.intersects(wall))
				for r:Rect2i in p.local_colliders:
					assert(not p.zones.aisle.intersects(r) and not cross.intersects(r))
					assert(Rect2i(Vector2i.ZERO,p.size).encloses(r))
				for item_id in kit.TRADES[p.trade].stock:
					assert(ItemCatalog.SPECS.has(item_id))
	assert(shop_types.size()==kit.TRADES.size())
	for field in styles:
		assert(styles[field].size()==(4 if field=="canopy" else 3))
	assert(forms.size()==4 and areas.size()>200 and angles.size()>8 and heights.size()==3 and counts.size()>=4)
	print("PASS 370 market seeds widths ",widths.size()," depths ",depths.size()," areas ",areas.size()," slopes ",angles.size()," shop counts ",counts.keys())


func _initialize() -> void:
	_check_merchandising()
	_check_curbs()
	_check_market()
	var seen := {}
	var yards := {}
	assert(WorldData.Court.plan(Vector2i.ZERO,WorldData.Court.DRIVE,0).is_empty())
	assert(WorldData.Court.plan(Vector2i.ZERO,WorldData.Court.LINK,0).is_empty())
	var styles := {}
	var stories := {}
	var flats := [0,0,0]
	var stock := [0,0,0]
	assert(LaneResidence.HOUSEHOLD.get_size()==Vector2(36*32,36*12))
	var textures := []
	var checks := preload("res://tools/home_layout_checks.gd").new()
	var source := WorldChunkStore.new(230)
	_check_modules(source)
	for options in [{"core":-1},{"facade":2},{"road":Vector2i.UP},{"use":"shop"},{"levels":Vector2i(6,2)},{"axis":Vector2i(-200,0)}]:
		assert(P.from_lot(source,"a",LOT,options).is_empty())
	assert(P.from_lot(source,"a",Rect2i(0,0,167,200)).is_empty())
	assert(P.from_lot(source,"a",Rect2i(0,0,400,151)).is_empty())
	var narrow := P.from_lot(source,"a",Rect2i(0,0,168,152))
	assert(narrow.wings.size()==1 and narrow.wings[2].profile==0)
	for profile in P.PARTS.size():
		var frame: Rect2i = P.Layout.envelope(profile,0).frame
		for variant in P.Catalog.SHELL_NAMES.size():
			var tex := P.Catalog.shell_texture(profile,variant)
			assert(tex.get_size() == Vector2(frame.size*Vector2i(32,4)))
			textures.append(tex)
		assert(P.PARTS[profile].base.get_size() == Vector2(frame.size*Vector2i(16,2)))
	for i in P.Catalog.ROOFS.size():
		var roof: Texture2D = P.Catalog.ROOFS[i].tex
		assert(roof.get_size()==Vector2(P.Catalog.ROOFS[i].box.size*Vector2i(29,1)))
	for grade in 3:
		var p := P.from_lot(source,"a",LOT,{"grade":grade,"levels":Vector2i(4,4)})
		assert(p.floors == 4 and P.PARTS[p.wings[2].profile].grade == grade)
		var historic := P.from_lot(source,"a",LOT,{"year":[1985,1995,2010][grade]})
		assert(P.PARTS[historic.wings[2].profile].grade == grade)
	for i in range(230,600):
		source = WorldChunkStore.new(i)
		var p := P.generate(source,P.LANE_ID,P.LANE_CENTER)
		var b := LaneResidence.new()
		b.build(p)
		assert(p.lot.encloses(p.footprint) and Rect2(p.footprint).encloses(b.bounds))
		assert(p.lot.has_point(Vector2i(b.street_entry)))
		var key := Vector2i(p.wings.get(1,{}).get("profile",-1),p.wings[2].profile)
		seen[key] = true
		var origin := Vector2i(p.center)+WorldData.Court.LANE_OFFSET
		var yard := WorldData.Court.beside_lane(Vector2i(p.center),key.y,i)
		assert(yard==WorldData.Court.beside_lane(Vector2i(p.center),key.y,i))
		assert(not yard.is_empty())
		yards[yard.slots.size()]=true
		assert(yard.slots.size()==yard.parked.size()*2)
		for car in yard.parked:
			var inside := false
			for bay: Rect2i in yard.slots:
				if Rect2i(origin+bay.position,bay.size).encloses(car.bounds):
					inside=true
			assert(inside)
		for j in yard.obstacles.size():
			var box: Rect2i = yard.obstacles[j]
			assert(not box.intersects(Rect2i(p.bounds)))
			for path: Rect2i in [WorldData.Court.LINK,WorldData.Court.DRIVE]:
				assert(not box.intersects(Rect2i(origin+path.position,path.size)))
			for k in j:
				assert(not box.intersects(yard.obstacles[k]),str([i,box,yard.obstacles[k]]))
		styles[Vector2i(p.core,p.facade)] = true
		for uid in b.units:
			checks.check(b,uid,i)
			var u: Dictionary = b.units[uid]
			var state: int = u.story.state
			stories[Vector2i(u.family,state)] = true
			flats[state] += 1
			assert(u.story==P.household_story(p.homes[uid].seed,u.family,u.style))
			assert(u.parts.size()==u.layout.furniture.size())
			if state==P.Departure.STRIPPED or u.family==5:
				assert(not u.story.rug and not u.layout.furniture.has("books"))
			var variants := []
			for part in u.parts:
				if part.special:
					variants.append(part.row)
			assert(variants.size()==3 and variants.has(u.family) and variants.has(6+state) and variants.has(9+state))
			for c in u.containers:
				for zone in c.zones:
					for item in zone.items:
						assert(ItemCatalog.SPECS.has(item.id))
						stock[state] += 1
				if c.room=="second_bed" and state==P.Departure.SHELTERED:
					assert(c.zones[0].items[0].id==P.RESIDENTS[u.family].desk[0])
		if i == 237:
			assert(key==Vector2i(0,2) and p.wings[1].levels==2 and p.floors==6)
		for side in p.wings:
			var wing: Dictionary = p.wings[side]
			assert(Rect2(p.footprint).encloses(b._world_rect(side==2,wing.frame)))
			for level in range(1,wing.levels+1):
				b.in_building = true
				b.current_floor = level
				b.active_unit_id = level*100+side
				assert(b.units.has(b.active_unit_id))
				b.get_occ_lighting_params()
				var items: Array[Dictionary] = []
				b.append_draw_items(items,.85,{}, {})
				assert(not items.is_empty())
		var lot := Rect2i(-210,30,174+i%220,152+i%50)
		var a := P.from_lot(source,"new",lot)
		var repeat := P.from_lot(source,"new",lot)
		assert(a.wings == repeat.wings and a.homes == repeat.homes and a.center == repeat.center)
		assert(lot.encloses(a.footprint) and Rect2(a.footprint).encloses(a.bounds))
	assert(yards.has(2) and yards.has(4))
	assert(stories.size()==17 and not stories.has(Vector2i(5,P.Departure.SHELTERED)))
	assert(stock[0]*flats[1]>stock[1]*flats[0] and stock[1]*flats[2]>stock[2]*flats[1])
	print("PASS households ",flats," items ",stock)
	print("styles ",styles," errors ",checks.errors," homes ",checks.count)
	assert(seen.size()==9 and styles.size()==6 and checks.errors.is_empty())
	print("PASS residential lots ",seen.size()," combinations")
	quit()
