extends RefCounted

const R := preload("res://scripts/city_rules.gd")
const Plan := preload("res://scripts/city_plan.gd")
const Yard := preload("res://scripts/town_yard.gd")
const Market := preload("res://scripts/market_plan.gd")
const Surface := preload("res://scripts/town_surface.gd")
const TABLES := ["apartments","enterable_shops","static_props","lamps","shadow_casters","searchable_containers"]
const FIELDS := ["door_open","door_angle","open","angle","locked","broken","hp","crack_stage","pos","searched_world","zones"]
const HOME := Rect2(-720,-480,1440,960)
const RANGE := 440.0
var active := {}
var _base := {}
var _pending := {}
var _last := Vector2.INF
var _wanted := {}
var _nearby := {}

func tick(game,point:Vector2,flush:=false) -> void:
	var world:WorldData = game.world
	if _base.is_empty():
		for field in TABLES:
			_base[field] = world.get(field).size()
		world.world_half_w = 32768
		world.world_half_h = 32768
		world.ready_districts.append(HOME)
	var changed := false
	if flush or point.distance_squared_to(_last)>=256:
		_last = point
		_wanted.clear()
		var nearby := {}
		var grid := point.sign()*(point.abs()-Vector2(R.GRID_OFFSET)).max(Vector2.ZERO)
		var center := Vector2i((grid/R.BLOCK_STEP).floor())
		for x in range(center.x-2,center.x+3):
			for y in range(center.y-2,center.y+3):
				if x in [-1,0] and y in [-1,0]:
					continue
				var coord := Vector2i(x,y)
				if active.has(coord):
					continue
				var plan:Dictionary = _nearby.get(coord,{})
				if plan.is_empty():
					plan = Plan.cell(game.chunk_store,coord,true)
					var area := Rect2(plan.roads[0].a,plan.roads[2].b-plan.roads[0].a)
					# Assign the ring corners to the east/west strips exactly once.
					if x==1: area = area.grow_side(SIDE_LEFT,R.COLLECTOR_HALF)
					if x==-2: area = area.grow_side(SIDE_RIGHT,R.COLLECTOR_HALF)
					if x in [-1,0]:
						area = area.grow_side(SIDE_RIGHT if x==0 else SIDE_LEFT,-R.COLLECTOR_HALF)
						if y==1: area = area.grow_side(SIDE_TOP,R.COLLECTOR_HALF)
						if y==-2: area = area.grow_side(SIDE_BOTTOM,R.COLLECTOR_HALF)
					plan.area = area
				nearby[coord] = plan
				if plan.area.grow(RANGE).has_point(point):
					_wanted[coord] = plan
		_nearby = nearby
		for key in active.keys():
			if not active[key].area.grow(RANGE+128).has_point(point):
				_retire(game,active[key])
				active.erase(key)
				changed = true
		if _pending and not _wanted.has(_pending.coord):
			_pending = {}
	while _wanted:
		if not _pending:
			var best := INF
			for plan in _wanted.values():
				var distance:float = plan.area.get_center().distance_squared_to(point)
				if distance<best:
					best = distance
					_pending = plan.duplicate(true)
			_pending.part = WorldData.new()
			_pending.jobs = []
			_pending.streets = []
			_pending.key = "stream/%d/%d" % [_pending.coord.x,_pending.coord.y]
			for block in _pending.blocks:
				block.doors = []
				for site in block.lots:
					_pending.jobs.append([block,site])
				_pending.jobs.append([block,{}])
		if _step(game.chunk_store,_pending):
			_activate(game,_pending)
			active[_pending.coord] = _pending
			_wanted.erase(_pending.coord)
			_pending = {}
			changed = true
		if not flush:
			break
	if changed:
		_rebind(game)

func _step(store:WorldChunkStore,d:Dictionary) -> bool:
	var part:WorldData = d.part
	if d.jobs.is_empty():
		if not d.has("ground"):
			d.ground=Surface.paint(d)
			return false
		for rect in part.colliders:
			part.chunks.register_wall(rect,false)
		for caster in part.shadow_casters:
			part.chunks.register_shade(caster,float(caster.height)*.85*WorldData.MAX_SHADOW_PROJECTION)
		return true
	var job:Array = d.jobs.pop_front()
	var block:Dictionary = job[0]
	var site:Dictionary = job[1]
	if job.size()==3:
		part._add_market(site,job[2])
		block.doors.append(part.enterable_shops.back().door_center)
	elif site.is_empty():
		Yard.furnish(d,store,block)
	else:
		var footprint:=Rect2i()
		for plan in Plan.populate(store,site):
			var house:LaneResidence
			if site.use!="retail":
				var layout:Dictionary=plan.upper if site.use=="mixed" else plan
				house = preload("res://scripts/residence/section.gd").new() if layout.get("form","")=="arcade" else LaneResidence.new()
				house.build(layout)
				# Side strips belong to the whole lot, not to each stairwell separately.
				footprint=footprint.merge(layout.footprint) if footprint.has_area() else layout.footprint
				part._add_apartment(house,house.roof_deck_z()/.85)
				block.doors.append(house.street_entry)
			if site.use!="residential":
				for tenant in plan.get("tenants",[plan]):
					d.jobs.push_front([block,tenant,house])
		if footprint.has_area(): Yard.sides(block,site.rect,footprint)
	return false

func _sprite(game,d:Dictionary,tex:Texture2D,pos:Vector2,z:int) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = tex
	sprite.position = pos
	sprite.z_index = z
	sprite.material = game._ground_mat
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	d.root.add_child(sprite)
	return sprite

func _activate(game,d:Dictionary) -> void:
	d.root = Node2D.new()
	game.add_child(d.root)
	_sprite(game,d,d.ground,d.area.get_center(),-98)
	for shop in d.part.enterable_shops:
		_sprite(game,d,shop.floor_tex,shop.center,-90)
	d.objects = []
	for shop in d.part.enterable_shops:
		d.objects.append(shop)
	d.objects.append_array(d.part.searchable_containers)
	for house in d.part.apartments:
		d.objects.append(house.terrace)
		for u in house.units.values():
			d.objects.append(u)
			d.objects.append_array(u.room_doors)
			d.objects.append_array(u.containers)
			if u.get("dining_table") is Dictionary:
				d.objects.append(u.dining_table)
	d.initial = []
	for obj in d.objects:
		d.initial.append(hash(_state(obj)))
	var delta:Dictionary = game.chunk_store.get_delta(d.key)
	if delta.has("state"):
		var saved:Dictionary = Marshalls.base64_to_variant(delta.state)
		for i in saved.changes:
			for field in saved.changes[i]:
				d.objects[i][field] = saved.changes[i][field]
		game.world.misc_pickups.append_array(saved.drops)
		game.chunk_store.clear_delta(d.key)

func _state(obj) -> Dictionary:
	if obj is EnterableShop:
		return {"door_open":obj.door_open,"door_angle":obj.door_angle}
	var state := {}
	for field in FIELDS:
		if obj.has(field):
			state[field] = obj[field]
	return state

func _retire(game,d:Dictionary) -> void:
	var changes := {}
	for i in d.objects.size():
		var state := _state(d.objects[i])
		if hash(state)!=d.initial[i]:
			changes[i] = state
	var drops := []
	var items:Array = game.world.misc_pickups
	for i in range(items.size()-1,-1,-1):
		if d.area.has_point(items[i].pos) and not HOME.has_point(items[i].pos):
			var item:Dictionary = items.pop_at(i)
			if not item.get("collected",false):
				drops.append(item)
	if changes or drops:
		game.chunk_store.record_delta(d.key,"state",Marshalls.variant_to_base64({"changes":changes,"drops":drops}))
	d.root.queue_free()

func _rebind(game) -> void:
	var world:WorldData = game.world
	for i in range(_base.lamps,world.lamps.size()):
		world.lamp_angles.erase(world.lamps[i])
		world.lamp_heads.erase(world.lamps[i])
	for field in TABLES:
		world.get(field).resize(_base[field])
	world.ready_districts.resize(1)
	world.chunks.reset_stream()
	for d in active.values():
		world.ready_districts.append(d.area)
		world.chunks.attach_stream(d.part,world.searchable_containers.size())
		for field in TABLES:
			world.get(field).append_array(d.part.get(field))
		world.lamp_angles.merge(d.part.lamp_angles)
		world.lamp_heads.merge(d.part.lamp_heads)
	if not world.apartments.has(game.apt):
		game.apt = world.apartments[0]
		game.crowd._apt = game.apt
	game._renderer.bind_district(world)

# Keep nearby windows and street lamps in the fixed light budget, independent
# of the order in which neighbouring cells finished. The cut fades between
# the last two candidates rather than popping an entire pool at the boundary.
func _front_light(lights:Array[Dictionary],glows:Array[Dictionary],front:Vector2,tint:Color,gain:float,z:=18.0) -> void:
	glows.append({"pos":front,"z":z,"radius":27.0,"rot":0.0,"scale":Vector2(1.45,.78),
		"color":Color(tint,.32*gain)})
	lights.append({"pos":front,"z":z,"radius":72.0,"color":tint*(1.32*gain),
		"cone_cos":-1.0,"dir":Vector2.RIGHT})


func night_lights(lights:Array[Dictionary],glows:Array[Dictionary],world:WorldData,
		center:Vector2,priority:int,gain:float) -> void:
	for door in world.locked_doors:
		if door.pos.distance_squared_to(center)>650*650: continue
		for lamp:Vector3 in door.lights:
			var position:Vector2 = door.pos+Vector2(lamp.x,lamp.y).rotated(door.rot)
			_front_light(lights,glows,position,Color(1.0,.61,.28),gain*.88,lamp.z*.85)
	for shop in world.enterable_shops:
		if shop.trade < 0 or shop.door_center.distance_squared_to(center)>650*650: continue
		if not Market.has_power(shop.id): continue
		var tint:=Color(.55,.92,1.0) if shop.trade in [3,5,7] else Color(1.0,.63,.30)
		_front_light(lights,glows,shop.door_center+Vector2(0,8),tint,gain)
	var ranked:Array[Vector2]=[]
	for i in range(priority,lights.size()):
		var l:=lights[i]
		var distance:=center.distance_to(l.pos)-float(l.radius)*.5
		ranked.append(Vector2(distance,i))
	ranked.sort()
	var keep:=mini(ranked.size(),StackRenderer2D.MAX_LIGHTS-priority)
	var selected:Array[Dictionary]=[]
	for i in keep:
		var l:=lights[int(ranked[i].y)]
		if keep<ranked.size():
			l.color *= smoothstep(0.,52.,ranked[keep].x-ranked[i].x)
		selected.append(l)
	lights.resize(priority)
	lights.append_array(selected)
