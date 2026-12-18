extends SceneTree

# Headless, against the actual district, collision tests and door candidates.
const Plan := preload("res://scripts/slab_plan.gd")
var game
var block: ApartmentBuildingSystem
var moved := 0
var seen := {}
var broken_route := false
var hit_checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _walk(target: Vector2) -> void:
	if broken_route:
		return
	var p: Vector2 = game.player_pos
	for j in ceili(p.distance_to(target) / 1.5):
		p = p.move_toward(target, 1.5)
		if game.world.collides(p, 4.5) or game.rv.collides_world(p, 4.5) or game.apt.collides(p, 4.5):
			broken_route = true
			push_error("Blocked at %s local %s on stage %d unit %d, heading to %s" %
				[p, p - block.origin, block.stair_stage, block.active_unit_id, target])
			return
		game.player_pos = p
		var prev_z: float = game._current_actor_z()
		game._update_apartment(1.0 / 60.0)
		assert(absf(game._current_actor_z() - prev_z) < 1.1, "Unexpected vertical jump at " + str(p))
		moved += 1


func _local(x: float, y: float) -> void:
	_walk(block.origin + Vector2(x, y))


func _flat(east: bool, x: float, y: float) -> void:
	_walk(block._wing_local_to_world(east, x, y))


func _projected_hit(c: Dictionary) -> Dictionary:
	# Feed projected cursor coordinates to the real hover path without
	# changing the desktop pointer. Allow a different face if a leaf overlaps.
	for dx in [0,-4,4,-2,2]:
		for fraction: float in [.55, .85, .18]:
			var z: float = c.z_offset + (c.slices - 1) * c.spacing_mul * game._renderer.layer_spacing * fraction
			var cursor: Vector2 = c.pos + Vector2(dx,0) + Vector2.UP.rotated(game._cam_angle) * z
			game._hovered_interact = {}
			game._find_hover_candidate(cursor)
			var hit: Dictionary = game._hovered_interact
			if hit.get("kind") == c.kind and is_same(hit.ref, c.ref) and hit.in_range:
				hit_checks += 1
				return hit
	return {}


func _open(ref: Dictionary) -> void:
	for candidate in block.get_interactable_candidates(game.player_pos):
		if candidate.kind == "apt_door" and candidate.ref == ref and candidate.in_range:
			assert(not ref.door_open)
			var hit := _projected_hit(candidate)
			assert(not hit.is_empty(), "Door hit test " + str(ref.pos))
			game.do_interact(hit)
			assert(ref.door_open)
			return
	assert(false, "No reachable door at " + str(ref.pos))


func _check_room(room: String) -> void:
	assert(not broken_route and block.active_room == room, "Expected %s, got %s" % [room, block.active_room])
	game._update_apartment(.35)
	game._tick_camera(.35)
	game._render_frame()
	assert(game.light_probe.occ_params.w == 2.0)
	assert(game._renderer.lens.opening == 0.0)
	var found := 0
	for c in block.get_interactable_candidates(game.player_pos):
		if c.kind != "container":
			continue
		assert(c.ref.room == room and c.ref.unit_id == block.active_unit_id and c.ref.floor == block.current_floor)
		assert(c.in_range and not seen.has(c.ref.id))
		assert(block._room_at_world(block.units[block.active_unit_id].is_east, c.pos) == room)
		assert(game._is_target_lit_enough(c.pos, game._current_actor_z() + 6.0), "Unlit at noon " + c.ref.id)
		assert(not c.ref.searched_world)
		var hit := _projected_hit(c)
		assert(not hit.is_empty(), "Search hit test " + c.ref.id)
		game.do_interact(hit)
		assert(c.ref.searched_world and game.hud.backpack.is_open)
		assert(is_same(game.hud.backpack.active_container, c.ref))
		game.hud.backpack.close_bag()
		assert(not game.hud.backpack.is_open and game.hud.backpack.active_container.is_empty())
		game._hovered_interact = {}
		seen[c.ref.id] = true
		found += 1
	assert(found == 1, "No isolated search point in %s, %s" % [block.active_unit_id, room])


func _route(u: Dictionary, target: Vector2, room: String) -> void:
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(block._world_rect(u.is_east,u.layout.frame))
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	var obstacles: Array = block._unit_colliders_cache[u.id].duplicate()
	for fixture:Dictionary in u.tilted: obstacles.append(fixture.bounds)
	var half:Vector2=u.dining_table.half
	if not u.dining_table.broken: obstacles.append(Rect2(u.dining_table.pos-half,half*2.))
	for door in u.room_doors:
		if not door.door_open:
			obstacles.append(Rect2(door.pos-door.half,door.half*2))
	for r: Rect2 in obstacles:
		var lo := (r.position-Vector2(3.2,3.2)).ceil()
		var hi := (r.end+Vector2(3.2,3.2)).ceil()
		grid.fill_solid_region(Rect2i(lo,hi-lo))
	var start := Vector2i(game.player_pos.round())
	var goal := start
	var best := INF
	var area: Rect2 = block._world_rect(u.is_east,u.layout.interiors[room])
	if room == "living":
		for annex: Rect2i in u.layout.extensions.values()+[u.layout.balcony.grow(-3)]:
			var section: Rect2 = block._world_rect(u.is_east,annex)
			if section.has_point(target):
				area = section
				break
	for x in range(int(area.position.x),int(area.end.x)):
		for y in range(int(area.position.y),int(area.end.y)):
			var d := target.distance_squared_to(Vector2(x,y))
			if d < best and not grid.is_point_solid(Vector2i(x,y)):
				best = d
				goal = Vector2i(x,y)
	var path := grid.get_id_path(start,goal)
	assert(not path.is_empty(), "Unreachable %s %s %s %s" % [u.id,room,start,goal])
	for i in path.size():
		if i==0 or i==path.size()-1 or path[i]-path[i-1] != path[i+1]-path[i]:
			_walk(path[i])


func _visit(uid: int) -> void:
	var home: Dictionary = block.units[uid]
	var east: bool = home.is_east
	var x := 12 if east else -12
	_local(x, -26)
	assert(block.collides(home.door_pos, 4.5))
	assert(game._under_roof() and block.get_occ_lighting_params().rect.z == Plan.LANDING.size.x)
	_open(home)
	_walk(home.door_pos)
	game.do_interact({"kind": "apt_door", "ref": home, "pos": home.door_pos})
	assert(home.door_open, "Must not close a door through the player")
	var entry: Vector2 = home.door_pos+Vector2(10 if east else -10,0)
	_walk(entry)
	_route(home,home.containers[2].pos,"living")
	assert(block.active_unit_id == uid)
	_check_room("living")
	if uid == 601:
		game._on_backpack_item_dropped("water", "水", 1)
		var drop: Dictionary = game.world.misc_pickups.back()
		assert(drop.apt_floor == 6 and not drop.apt_roof and game._is_misc_pickup_hoverable(drop))
		assert(not game.world.apartments[0].owns_drop(drop))
	for door in home.room_doors:
		var area: Rect2 = block._world_rect(east,home.layout.interiors[door.room])
		var normal: Vector2 = (area.get_center()-Vector2(door.pos))
		normal = Vector2(0,signf(normal.y)) if door.half.x>door.half.y else Vector2(signf(normal.x),0)
		_route(home,door.pos-normal*7,"living")
		assert(block.collides(door.pos,4.5))
		_open(door)
		_route(home,door.pos+normal*9,door.room)
		_check_room(door.room)
	_route(home,entry,"living")
	_walk(home.door_pos)
	_local(x, -26)
	assert(block.active_unit_id == 0)


# Flood from the entrance with every door open and the actual collision
# code. A small cell is narrower than the thinnest wall. The door route
# below separately checks that each closed leaf really does block entry.
func _reachable(b: LaneResidence, uid: int, seat: Vector2) -> void:
	var u: Dictionary = b.units[uid]
	u.dining_table.pos = b._wing_local_to_world(u.is_east, seat.x, seat.y)
	assert(not b.collides_dining_table(u.dining_table.pos, uid))
	u.door_open = true
	for d in u.room_doors:
		d.door_open = true
	var queue: Array[Vector2i] = [Vector2i(u.layout.body.end.x-9,u.layout.entry)]
	var visited := {queue[0]: true}
	var rooms := {}
	var balcony := false
	var count := 0
	while count < queue.size():
		var k := queue[count]
		count += 1
		var p := b._wing_local_to_world(u.is_east, k.x, k.y)
		if b.collides_for_actor(p, 4.5, u.floor * 2 - 1, uid):
			continue
		var room := Plan.room_at(u.layout, Vector2(k) + Vector2(.5,.5))
		rooms[room] = rooms.get(room, 0) + 1
		balcony = balcony or u.layout.balcony.has_point(k)
		for dir: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
			var next := k + dir * 2
			if not u.layout.frame.has_point(next) or visited.has(next):
				continue
			queue.append(next)
			visited[next] = true
	for room in Plan.ROOMS:
		assert(rooms.get(room, 0) >= 6, "Sealed room on row %d, %s" % [u.row, room])
	assert(balcony, "No path to the balcony on row %d" % u.row)


func _plans() -> void:
	var checks := preload("res://tools/home_layout_checks.gd").new()
	var args := OS.get_cmdline_user_args()
	var runs := maxi(100, int(args[1])) if args.size() > 1 else 100
	var times := []
	var counts := {}
	var arrangements := {}
	for seed_value in runs:
		var source := WorldChunkStore.new(seed_value)
		var start := Time.get_ticks_usec()
		var plans := [Plan.generate(source,Plan.LANE_ID,Plan.LANE_CENTER,6),
			Plan.generate(source,Plan.GARDEN_ID,Plan.GARDEN_CENTER,3,true),
			Plan.generate(source,Plan.LOFT_ID,Plan.LOFT_CENTER,4)]
		var samples := []
		for plan in plans:
			var sample := LaneResidence.new()
			sample.build(plan)
			samples.append(sample)
		times.append((Time.get_ticks_usec()-start)/1000.0)
		for sample in samples:
			var plan: Dictionary = plans[samples.find(sample)]
			assert(plan == Plan.generate(source,plan.id,plan.center,plan.floors,plan.garden))
			for uid in sample.units:
				var u: Dictionary = sample.units[uid]
				var layout: Dictionary = u.layout
				var key: int = layout.profile
				if not counts.has(key):
					counts[key] = {}
				counts[key][hash(layout.interiors)] = true
				for room in Plan.ROOMS:
					var room_key := "%d/%s" % [key,room]
					var signature := []
					var area: Rect2i = layout.interiors[room]
					for item in layout.furniture:
						var r: Rect2i = layout.furniture[item]
						if area.encloses(r):
							signature.append([item,r.position-area.position,layout.turns[item]])
					if not arrangements.has(room_key):
						arrangements[room_key] = {}
					arrangements[room_key][hash(signature)] = true
				checks.check(sample, uid, seed_value)
				if sample.units.has(uid-100):
					var below: Dictionary = sample.units[uid-100].layout
					assert(below.interiors != layout.interiors, "Duplicate neighbouring floor")
					assert(below.windows == layout.windows, "Lost facade alignment")
					for room in ["kitchen", "bath"]:
						assert(below.interiors[room].intersection(layout.interiors[room]).size.x >= 19)
				var wardrobe: Rect2i = layout.furniture.wardrobe
				var bedroom: Rect2i = layout.interiors.master_bed
				assert(wardrobe.position.x==bedroom.position.x or wardrobe.position.y==bedroom.position.y or wardrobe.end.x==bedroom.end.x or wardrobe.end.y==bedroom.end.y)
				if seed_value < 3:
					_reachable(sample,uid,plan.homes[uid].table)
	assert(checks.count == runs*22 and checks.errors.is_empty(), str(checks.errors))
	print("PASS ", checks.count, " homes, door sweeps, functional clearances and walking routes")
	for key in counts:
		assert(counts[key].size() >= 100)
		print("Profile ",key," distinct geometries ",counts[key].size())
	var minimum := 1000000
	for room_key in arrangements:
		minimum = mini(minimum,arrangements[room_key].size())
		assert(arrangements[room_key].size() >= 12,room_key)
	print("Minimum distinct furniture arrangements per profile/room ",minimum)
	times.sort()
	print("PASS ", runs, " seeds x 22 flats. Three buildings inclusive build ms median ",
		times[runs/2], " p95 ", times[ceili(runs*.95)-1], " max ", times.back())


func _restart_inside() -> void:
	var original_seed: int = game.chunk_store.world_seed
	game.apt = block
	game.crowd._apt = block
	var home: Dictionary = block.units[601]
	var location := {"building": block.building_id, "unit": 601, "roof": false, "stage": 11}
	var fallback := block.restore_visitor(home.dining_table.pos, location, .85)
	assert(block.stair_stage == 11 and not block.collides(fallback, 4.5) and block.active_unit_id == 0)
	var position: Vector2 = home.door_pos+Vector2(-12,0)
	game.player_pos = block.restore_visitor(position, location, .85)
	assert(block.active_unit_id == 601 and block.active_room == "living")
	game._on_radio_menu_action("restart")
	await scene_changed
	game = current_scene
	game.set_process(false)
	block = game.apt
	assert(block is LaneResidence and game.crowd._apt == block)
	assert(game.chunk_store.world_seed == original_seed)
	assert(block.active_unit_id == 601 and block.stair_stage == 11 and block.current_floor == 6)
	assert(game.player_pos.is_equal_approx(position) and not block.collides(game.player_pos, 4.5))
	assert(not block.units[601].door_open and not block.units[601].containers[0].searched_world)
	assert(absf(game._current_actor_z() - block.floor_z_height(6)) < .01)
	print("PASS restart in 601, seed and elevation retained, fresh contents")


func _garden(index := 2) -> void:
	var east := block
	block = game.world.apartments[index]
	assert(block.units.size() == (6 if index==2 else 4))
	assert(game.world.chunks.apartment_at(block.origin) == block)
	assert(block.units.has(101) == (index==2))
	var junction := Vector2(0, block.origin.y + 113)
	_walk(junction)
	_tour_residence()
	_walk(junction)
	assert(not broken_route and not block.in_building and seen.size() == block.units.size()*5 and hit_checks == block.units.size()*10)
	assert(not east.units[101].door_open)
	print("PASS ",block.building_id," searches ",seen.size())
	seen.clear()
	hit_checks = 0
	block = east


func _tour_residence() -> void:
	_local(-9, 113)
	_local(-9, 43)
	var up := -12 * block.flight_sign
	assert(game.apt == block and not broken_route)
	for floor_no in range(1, block.floor_count+1):
		_local(up, 43)
		_local(up, -26)
		assert(block.current_floor == floor_no)
		if block.units.has(floor_no * 100 + 1):
			_visit(floor_no * 100 + 1)
		if block.units.has(floor_no * 100 + 2):
			_visit(floor_no * 100 + 2)
		_local(-up, -26)
		_local(-up, 43)
	_local(up, 43)
	_local(up, Plan.EXIT.y)
	_local(11, Plan.EXIT.y)
	assert(block.stair_stage == block.top_stage)
	var before: Vector2 = game.player_pos
	game.do_interact(block.get_interactable_candidates(before)[0])
	assert(game.player_pos == before and not block.on_roof)
	_local(38, Plan.EXIT.y)
	assert(block.on_roof and not game._under_roof())
	_local(up, Plan.EXIT.y)
	assert(not block.on_roof)
	_local(up, 43)
	for floor_no in range(block.floor_count, 0, -1):
		_local(-up, 43)
		_local(-up, -26)
		_local(up, -26)
		_local(up, 43)
	_local(-9, 43)
	_local(-9, 113)


func _check_court() -> void:
	var w: WorldData = game.world
	var site: Dictionary = w.court
	var origin := Vector2(site.origin)
	# Trace the south road, open gate, guard desk, parking aisle and west link.
	var p := origin+Vector2(110,396)
	for point in [Vector2(110,330),Vector2(45,330),Vector2(45,303),
			Vector2(45,330),Vector2(110,330),Vector2(110,79),
			Vector2(110,202),Vector2(-161,202),Vector2(-161,153)]:
		var goal: Vector2 = origin+point
		while p.distance_to(goal)>.001:
			p = p.move_toward(goal,1.0)
			assert(not w.collides(p,4.5),"Blocked court route at "+str(p))
	for rect: Rect2i in site.obstacles:
		assert(w.collides(Vector2(rect.get_center()),1.0))
	for car in site.parked:
		assert(w.collides(car.pos,4.5))
	assert(site.interior.has_point(origin+Vector2(45,303)))
	for light in site.lights:
		assert(w.lamps.has(origin+Vector2(light)))
	print("PASS court access ",site.slots.size()," spaces, ",site.parked.size()," parked")


func _market() -> void:
	block = game.world.apartments[4]
	assert(not block.units.has(102))
	var curb:Dictionary = game.world.west_street
	assert(curb.crossing>=0)
	var landing:Vector2 = curb.edge+curb.axis*curb.crossing
	game.player_pos = landing-curb.normal*(curb.half*2+14)
	_walk(landing+curb.normal*WorldData.StreetPlan.WALK)
	for u in [8,curb.length-8,curb.crossing]:
		_walk(curb.edge+curb.axis*u+curb.normal*WorldData.StreetPlan.WALK)
	_walk(landing-curb.normal*8)
	assert(not broken_route)
	for prop in curb.props:
		assert(game.world.collides(prop.pos,1.0))
		if prop.id==WorldData.StreetPlan.LAMP:
			assert(game.world.lamps.has(prop.pos))
			assert(Vector2.RIGHT.rotated(game.world.lamp_angles[prop.pos]).is_equal_approx(-curb.normal))
	print("PASS west street crossing, pavement and fixtures ",curb.props.size())
	_walk(Vector2(-555,-48))
	game._update_apartment(.016)
	var trades := []
	var loop:Dictionary = game.world.south_block
	var link:Dictionary = loop.roads[2]
	var south := false
	var route_y := -48
	var west_count := 0
	for sh: EnterableShop in game.world.enterable_shops:
		if not sh.local_mask:
			continue
		if not south and sh.corner.y>0:
			south = true
			west_count=trades.size()
			assert(west_count in [2,3,4])
			_walk(Vector2(link.a.x,route_y))
			route_y=link.a.y
			_walk(Vector2(link.a))
			assert(not broken_route)
		else:
			assert(trades.is_empty() or trades.back()!=sh.trade)
		trades.append(sh.trade)
		var x := sh.door_center.x
		_walk(Vector2(x,route_y))
		_walk(sh.door_center+Vector2(0,13))
		assert(game.world.collides(sh.door_center,4.5) or game.apt.collides(sh.door_center,4.5))
		game._tick_camera(.3)
		game._render_frame()
		var door_hit := _projected_hit({"kind":"shop_door","ref":sh,"pos":sh.door_center,
			"slices":25,"spacing_mul":1.0,"z_offset":0.0})
		assert(not door_hit.is_empty())
		game.do_interact(door_hit)
		assert(sh.door_open)
		_walk(sh.door_center)
		game.do_interact({"kind":"shop_door","ref":sh,"pos":sh.door_center})
		assert(sh.door_open)
		var cash: Dictionary = {}
		for c in game.world.searchable_containers:
			if c.id==sh.id+"_cash":
				cash=c
		var cross_y:float = cash.pos.y+13
		_walk(Vector2(x,cross_y))
		_walk(Vector2(cash.pos.x,cross_y))
		assert(not broken_route and not game.apt.in_building and game._under_roof())
		sh.tick(1.,game.player_pos)
		assert(sh.roof_alpha==0)
		game._tick_camera(.3)
		game._render_frame()
		assert(game._renderer.occ_origin==sh.corner)
		assert(not cash.is_empty() and not cash.zones[0].items.is_empty())
		assert(game._has_line_of_sight(game.player_pos,cash.pos))
		var hit := _projected_hit({"kind":"container","ref":cash,"pos":cash.pos,
			"slices":14,"spacing_mul":1.0,"z_offset":0.0})
		assert(not hit.is_empty())
		game.do_interact(hit)
		assert(cash.searched_world and game.hud.backpack.is_open)
		game.hud.backpack.close_bag()
		if cash.pos.y-sh.corner.y>30:
			var access_x:float = sh.corner.x+(15 if x>sh.center.x else sh.size.x-15)
			_walk(Vector2(access_x,cross_y))
			_walk(Vector2(access_x,sh.corner.y+15))
			assert(game._under_roof() and not broken_route)
			_walk(Vector2(access_x,cross_y))
		_walk(Vector2(x,cross_y))
		_walk(Vector2(x,route_y))
		sh.tick(1.,game.player_pos)
		assert(not broken_route and sh.roof_alpha==1.)
	assert(south and trades.size()>west_count)
	_walk(Vector2(link.b))
	_walk(Vector2(link.b.x,-48))
	assert(not broken_route)
	print("PASS south loop shops ",trades.size()-west_count)
	_walk(Vector2(block.origin.x-9,-48))
	_tour_residence()
	assert(not broken_route and not block.in_building and seen.size()==block.units.size()*5)
	print("PASS market route ",trades," floors ",block.floor_count," homes ",block.units.size())


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var random_lane := "--random-residence" in args
	if not random_lane and not "--market" in args:
		_plans()
	seed(114)
	game = load("res://main.tscn").instantiate()
	if random_lane or "--market" in args:
		game.chunk_store.set_world_seed(int(args[0]))
	elif not args.is_empty():
		game.chunk_store.set_world_seed(WorldChunkStore.parse_seed_code(args[0]))
	root.add_child(game)
	current_scene = game
	game.set_process(false)
	await process_frame
	print("Route seed ", game.chunk_store.export_seed_code())
	game._hour = 12.0
	game._update_lighting()
	assert(game.world.apartments.size() == 5 and game.world.apartments[4].building_id == WorldData.MarketPlan.MIXED)
	_check_court()
	var original: ApartmentBuildingSystem = game.world.apartments[0]
	block = game.world.apartments[1]
	if "--market" in args:
		_market()
		quit()
		return
	if random_lane:
		assert(block.modular)
		_walk(Vector2(0, -34))
		_walk(Vector2(0, -300))
		_walk(Vector2(210, -300))
		_walk(Vector2(210, -242))
		_tour_residence()
		assert(not broken_route and not block.in_building)
		assert(seen.size()==block.units.size()*5 and hit_checks==block.units.size()*10)
		print("PASS modular route ",args[0]," core ",block.core," flats ",block.units.size()," searches ",seen.size())
		quit()
		return
	assert(block.floor_count == 6 and block.units.size() == 12 and original.units.size() == 10)
	assert(game.world.chunks.apartment_at(block.origin + Vector2(130, 0)) == block)
	assert(not original.units[101].door_open and original.units[102].locked)
	assert(game.rv._hits_world(block.origin, 0.0, game.world))
	assert(game.crowd.is_blocked_for_actor(block.origin + Vector2(-60, 0), 5.5))
	assert(not game.world.collides(block.origin + Plan.ENTRY, 4.5))
	for piece in [Plan.RACK, Plan.PLAQUE, Plan.SEATS[0], Plan.PLANTERS[0]]:
		assert(game.world.collides(block.origin + Vector2(piece.get_center()), 1.0))
	_walk(Vector2(0, -34))
	_walk(Vector2(0, -300))
	_garden()
	_garden(3)
	_walk(Vector2(210, -300))
	_walk(Vector2(210, -242))
	_local(-9, 114)
	_local(-9, 43)
	assert(game.apt == block and block.in_building and block.stair_stage == 0)
	for f in range(1, 7):
		_local(-12, 43)
		_local(-12, -26)
		assert(block.stair_stage == f * 2 - 1 and block.current_floor == f)
		_visit(f * 100 + 1)
		_visit(f * 100 + 2)
		if broken_route:
			quit(1)
			return
		_local(12, -26)
		_local(12, 43)
		assert(block.stair_stage == f * 2)
		var top := block.get_interactable_candidates(game.player_pos)
		assert(top.is_empty())
	_local(-12, 43)
	_local(-12, Plan.EXIT.y)
	_local(11, Plan.EXIT.y)
	assert(block.stair_stage == 13 and block.current_floor == 6)
	game._update_apartment(.4)
	var door := block.get_interactable_candidates(game.player_pos)
	assert(door.size() == 1 and door[0].kind == "apt_door")
	var before: Vector2 = game.player_pos
	var z: float = game._current_actor_z()
	assert(absf(z - block.roof_deck_z()) < .01 and block.collides(block.roof_door, 4.5))
	game.do_interact(door[0])
	assert(door[0].ref.door_open and game.player_pos == before and game._current_actor_z() == z)
	assert(not block.on_roof and game._under_roof() and not block.collides(block.roof_door, 4.5))
	_local(Plan.EXIT.x, Plan.EXIT.y)
	game.do_interact(door[0])
	assert(door[0].ref.door_open and not block.on_roof)
	_local(38, Plan.EXIT.y)
	assert(block.on_roof and absf(game._current_actor_z() - z) < .01)
	_local(38, 7)
	_local(54, 7)
	assert(not game._under_roof() and not block.get_occ_lighting_params().active)
	assert(not block.collides(game.player_pos, 4.5) and block.collides(block.origin, 4.5))
	assert(not game._is_misc_pickup_hoverable(game.world.misc_pickups.back()))
	game._on_backpack_item_dropped("water", "水", 1)
	var rooftop: Dictionary = game.world.misc_pickups.back()
	assert(rooftop.apt_roof and game._is_misc_pickup_hoverable(rooftop))
	_local(38, 7)
	_local(38, Plan.EXIT.y)
	before = game.player_pos
	game.do_interact(block.get_interactable_candidates(game.player_pos)[0])
	assert(not door[0].ref.door_open and block.on_roof and game.player_pos == before)
	assert(block.collides(block.roof_door, 4.5))
	game.do_interact(block.get_interactable_candidates(game.player_pos)[0])
	assert(block.on_roof and game.player_pos == before)
	_local(11, Plan.EXIT.y)
	assert(not block.on_roof and game._under_roof() and not game._is_misc_pickup_hoverable(rooftop))
	assert(absf(game._current_actor_z() - z) < .01)
	print("PASS terrace walked both ways, wardrobe wall contact, no indoor opening")
	_local(-12, Plan.EXIT.y)
	_local(-12, 43)
	assert(block.stair_stage == 12)
	for f in range(6, 0, -1):
		_local(12, 43)
		_local(12, -26)
		assert(block.stair_stage == f * 2 - 1)
		_local(-12, -26)
		_local(-12, 43)
		assert(block.stair_stage == (f - 1) * 2)
	_local(-9, 114)
	assert(not block.in_building and not broken_route and seen.size() == 60)
	assert(not original.units[101].door_open and block.units[101].door_open)
	_walk(Vector2(210, -242))
	_walk(Vector2(210, -300))
	_walk(Vector2(0, -300))
	_walk(Vector2(0, -31))
	_walk(original.origin + Vector2(-9, 141))
	_walk(original.origin + Vector2(-9, -26))
	assert(game.apt == original and original.stair_stage == 1 and not broken_route)
	assert(game.crowd._apt == original and original.is_roof_drop({"apt_floor": 6}))
	assert(not game._is_misc_pickup_hoverable(rooftop))
	assert(hit_checks == 120)
	print("PASS ", hit_checks, " projected cursor hits at door and search targets")
	await _restart_inside()
	unload_current_scene()
	game = null
	block = null
	# Let the Dummy mixer release voices from the door and search sequence.
	for i in 20:
		await process_frame
		OS.delay_msec(10)
	print("PASS residential routes, street to roof and back, 22 flats, 110 room searches, steps ", moved)
	quit()
