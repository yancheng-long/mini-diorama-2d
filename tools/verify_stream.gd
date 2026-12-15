extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var g = load("res://main.tscn").instantiate()
	g.chunk_store.set_world_seed(230)
	root.add_child(g)
	current_scene = g
	g.set_process(false)
	var stream = g.city_stream
	var w = g.world
	var base = w.enterable_shops.size()
	var homes = w.apartments.size()
	var start = w.misc_pickups.size()
	var point = Vector2(1560,220)
	stream.tick(g,Vector2.ZERO)
	assert(stream.active.is_empty() and w.collides(point,2))
	for i in 120:
		stream.tick(g,point)
	assert(w.enterable_shops.size()>base and w.apartments.size()>homes)
	_check_doors(w)
	_check_walks(stream)
	var shop = w.enterable_shops[base]
	var center = shop.center
	shop.door_open = true
	var desk = w.searchable_containers.back()
	var id = desk.id
	desk.searched_world = true
	desk.zones[0].items.clear()
	var house = w.apartments[homes]
	var building = house.building_id
	house.terrace.hp = 29
	var unit = house.units.values()[0]
	unit.door_open = true
	unit.dining_table.pos += Vector2(1,2)
	unit.room_doors[0].broken = true
	unit.containers[0].searched_world = true
	var probe = house.bounds.get_center()
	assert(w.chunks.apartment_at(probe,24)==house)
	w.misc_pickups.append({"pos":point,"count":3,"collected":false})
	var streamed_door = Vector2.ZERO
	for i in range(base,w.enterable_shops.size()):
		if not w.enterable_shops[i].mixed and not w.enterable_shops[i].door_open:
			streamed_door = w.enterable_shops[i].door_center
			break
	assert(streamed_door != Vector2.ZERO)
	for cycle in 2:
		stream.tick(g,Vector2.ZERO,true)
		assert(not w.chunks.hits_shop_door(streamed_door,6,w.enterable_shops))
		assert(w.enterable_shops.size()==base and w.apartments.size()==homes)
		assert(w.misc_pickups.size()==start and w.chunks.apartment_at(probe,24)==null)
		stream.tick(g,point,true)
		assert(w.chunks.hits_shop_door(streamed_door,6,w.enterable_shops))
		assert(w.misc_pickups.size()==start+1 and w.misc_pickups.back().count==3)
		assert(w.enterable_shops[base].center==center and w.enterable_shops[base].door_open)
		assert(w.searchable_containers.back().id==id and w.searchable_containers.back().searched_world)
		assert(w.searchable_containers.back().zones[0].items.is_empty())
		var rebuilt = w.apartments[homes]
		assert(rebuilt!=house and rebuilt.building_id==building and rebuilt.terrace.hp==29)
		assert(rebuilt.units.values()[0].door_open and rebuilt.units.values()[0].containers[0].searched_world)
		assert(rebuilt.units.values()[0].dining_table.pos==unit.dining_table.pos)
		assert(rebuilt.units.values()[0].room_doors[0].broken)
	w.misc_pickups.back().collected = true
	stream.tick(g,Vector2.ZERO,true)
	stream.tick(g,point,true)
	assert(w.misc_pickups.size()==start)
	for dest in [Vector2(-1800,-610),Vector2(0,1400),Vector2(0,-1600),Vector2.ZERO]:
		stream.tick(g,dest,true)
		assert(stream.active.size()<=16)
		_check_walks(stream)
		await process_frame
	# Approach at four world units per frame without forcing synchronous loads.
	for x in range(0,4500,4):
		var pos = Vector2(x,0)
		stream.tick(g,pos)
		if x>=700:
			assert(not w.collides(pos,4))
		assert(stream.active.size()<=16)
		if x%100==0:
			await process_frame
	var checked:=0
	for x in range(-10,11,2):
		for y in range(-9,10,3):
			stream.tick(g,Vector2(x*512+187,y*512+132),true)
			_check_walks(stream)
			checked+=stream.active.size()
			await process_frame
	print("PASS city stream, access checks ",checked)
	quit()

func _check_doors(w:WorldData) -> void:
	for door in w.enterable_shops:
		var initial := door.door_open
		for opened in [false,true]:
			door.door_open = opened
			for radius in [0.5,6.0,24.0,32.0]:
				for offset in [Vector2.ZERO,Vector2(7,0),Vector2(0,23),Vector2(-27,-1)]:
					var point:Vector2 = door.door_center + offset
					var expected := false
					for other in w.enterable_shops:
						if not other.mixed and not other.door_open and other.door_rect.grow(radius).has_point(point):
							expected = true
							break
					assert(w.chunks.hits_shop_door(point,radius,w.enterable_shops)==expected)
		door.door_open = initial

func _check_walks(stream) -> void:
	for d in stream.active.values():
		var b:Dictionary=d.blocks[0]
		var r:=Rect2(b.bounds)
		for obstacle:Rect2 in d.part.colliders:
			# Two metres clear, three in front of commercial streets.
			assert(not obstacle.intersects(Rect2(r.position.x+16,r.position.y+16,r.size.x-32,24)))
			assert(not obstacle.intersects(Rect2(r.position.x+16,r.end.y-b.front_walk,r.size.x-32,b.front_walk-16)))
			for x in [r.position.x+16,r.end.x-40]:
				assert(not obstacle.intersects(Rect2(x,r.position.y+16,24,r.size.y-32)))
			for drive:Rect2i in d.access:
				assert(not obstacle.intersects(Rect2(drive)))
