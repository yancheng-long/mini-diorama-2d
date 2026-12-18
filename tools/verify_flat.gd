extends "res://tools/verify_courtyard.gd"
# Enter the actual flat from the courtyard. Never move through a closed door
# or override a roof to capture these views.
var prefix:String
var unit:Dictionary

func _snap(label:String,angle:float,zoom:float,hour:=14.,weather:="clear") -> void:
	if prefix.is_empty(): return
	game._hovered_interact={}
	game._cam_pos=game.player_pos
	game._cam_angle=angle
	game._cam_zoom=zoom
	game._zoom_goal=zoom
	game._camera.position=game.player_pos
	game._camera.rotation=angle
	game._hour=hour
	game.hand.climate.set_weather(game,weather,1.,true)
	game._update_lighting()
	for i in 4:
		game._update_apartment(.35)
		game._tick_camera(.35)
		game._render_frame()
		await process_frame
	assert(game._under_roof() and block.active_unit_id==101)
	await RenderingServer.frame_post_draw
	var picture:Image=root.get_texture().get_image()
	assert(picture.save_png("res://audit/"+prefix+"_flat_"+label+".png")==OK)
	print("Shot ",label," ",block.active_room," ",block._world_to_wing_local(false,game.player_pos)," zoom ",game._cam_zoom," pitch ",block.pitch)

# Exercise the original multi-item interactions in a private in-memory fixture.
func _multi_item_fixture(g) -> void:
	var slot:Dictionary=g.hand.data.regions.filter(func(r):return r.id=="compound")[0]
	var region:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://levels/qinghe/compound.json"))
	region.homes[0].flats["101"].interior.decor.erase("max_count")
	slot.erase("file")
	slot.merge(region,true)
	var pos:Vector2=g.player_pos
	g.hand.tick(g,Vector2(1450.,2.),true)
	g.hand.tick(g,pos,true)


func _enter_flat(multi:=false) -> void:
	var args:=OS.get_cmdline_user_args()
	assert(args.has("--no-save"))
	prefix=args[0] if args.has("--capture") else ""
	game=load("res://levels/courtyard.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	game.set_process(false)
	await process_frame
	game._clock_paused=true
	game._lightning_cd=9999.
	game._hour=12.
	game._update_lighting()
	game.hud.hide()
	game._dbg_time_label.get_parent().get_parent().hide()
	var live:Dictionary=game.world.apartments.filter(func(b):return b.building_id=="north")[0].units[101]
	assert(live.locations.size()==25 and live.loose.size()==3)
	assert(live.details.filter(func(d):return d.interaction.kind=="ambient").map(func(d):return d.id)==["keys"])
	if multi: _multi_item_fixture(game)
	block=game.world.apartments.filter(func(b):return b.building_id=="north")[0]
	unit=block.units[101]
	assert(not block.units[102].has("locations") and unit.locations.size()==(38 if multi else 25))
	assert(unit.tilted.size()==3 and unit.loose.size()==3)
	var by_room:={}
	for d:Dictionary in unit.details:
		if d.interaction.kind!="ambient": continue
		by_room[d.room]=by_room.get(d.room,0)+1
	print("decor per room ",by_room," ",unit.details.map(func(d):return d.id))
	assert(by_room==({"living":6,"kitchen":2,"bath":2,"master_bed":2,"second_bed":2} if multi else {"living":1}))
	assert(unit.bare_desk and not unit.story.rug and unit.dining_table.half==Vector2(6,8))
	assert(not block.units[102].has("bare_desk") and block.units[102].dining_table.tex==block.DINING)
	for gear in unit.loose: assert(not game._is_misc_pickup_hoverable(gear))
	_grid()
	_street(block.origin+Vector2(-9,113))
	_local(-9,43)
	_local(-12*block.flight_sign,43)
	_local(-12*block.flight_sign,-26)
	_local(-12,-26)
	_open(unit)
	_walk(unit.door_pos)


# Keep density independent of insertion order, drops, saved progress and
# angle. Exercise the full reserve, including the parts absent from this mix.
func _check_decor_pool() -> void:
	const Kit:=preload("res://scripts/hand/buildings.gd")
	var site:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://levels/qinghe/compound.json")).homes[0]
	var decor:Dictionary=site.flats["101"].interior.decor
	var mix:=decor.duplicate()
	assert(mix.density==.5 and mix.max_count==1)
	decor.erase("max_count")
	decor.density=1.
	var sample:={"part":WorldData.new(),"spec":{"homes":[site]}}
	Kit.place(sample,{})
	var house:LaneResidence=sample.part.apartments[0]
	var u:Dictionary=house.units[101]
	assert(u.details.size()==31 and u.loose.size()==3 and u.locations.size()==52)
	var full:=Kit.Flat.select_decor(u.details,decor,"north/101")
	assert(full.size()==28 and u.dining_table.half==Vector2(9,8))
	assert(Kit.Flat.select_decor(u.details,{"density":0.},"north/101").is_empty())
	var actual:=Kit.Flat.select_decor(u.details,mix,"north/101")
	assert(actual.size()==1 and actual.has("keys"))
	for cap in range(30):
		assert(Kit.Flat.select_decor(u.details,{"density":.5,"max_count":cap},"north/101").size()==mini(14,cap))
	var expanded:Array=u.details.duplicate()
	for i in 100:
		expanded.append({"id":"test%d"%i,"room":"kitchen","interaction":{"kind":"ambient"}})
	assert(Kit.Flat.select_decor(expanded,mix,"north/101").size()==1)
	for id in full: assert(unit.locations.has(id)==actual.has(id),id)
	var reverse:Array=u.details.duplicate()
	reverse.reverse()
	for d:Dictionary in reverse:
		if d.has("collected"): d.collected=true
	assert(Kit.Flat.select_decor(reverse,mix,"north/101")==actual)
	house.fit_dining_set(u)
	assert(u.dining_table.half==Vector2(6,8))
	var union:={}
	for variant in 32:
		var ids:=Kit.Flat.select_decor(reverse,{"density":.5,"variant":variant},"north/101")
		assert(ids.size()==14)
		union.merge(ids)
	assert(union==full)
	print("PASS 28 decor options, stable half, full and empty, 32 variants and chair clearance")


func _run() -> void:
	await _enter_flat()
	if prefix.is_empty(): _check_decor_pool()
	var entry:Vector2=unit.door_pos+Vector2(-10,0)
	_walk(entry)
	await _snap("entry",.21,5.)
	_route(unit,block._world_rect(false,unit.layout.interiors.living).get_center(),"living")
	await _snap("living",-.32,5.7)
	await _snap("reverse",2.9,5.7)
	for door in unit.room_doors:
		var area:Rect2=block._world_rect(false,unit.layout.interiors[door.room])
		var normal:Vector2=area.get_center()-Vector2(door.pos)
		normal=Vector2(0,signf(normal.y)) if door.half.x>door.half.y else Vector2(signf(normal.x),0)
		_route(unit,door.pos-normal*7,"living")
		_open(door)
		_route(unit,area.get_center(),door.room)
		assert(block.active_room==door.room)
		await _snap(door.room,.20,7.1)
		if door.room=="master_bed": await _snap("wardrobe",1.26,5.5)
		if door.room=="second_bed": await _snap("atelier",-.61,5.5)
		for gear in unit.loose:
			assert(game._is_misc_pickup_hoverable(gear)==(door.room==gear.apt_room))
		_route(unit,entry,"living")
	await _snap("rain",.21,5.,18.,"rain")
	var balcony:Rect2=block._world_rect(false,unit.layout.balcony.grow(-3))
	_route(unit,balcony.get_center(),"living")
	assert(balcony.has_point(game.player_pos) and block.active_unit_id==101)
	await _snap("balcony",2.85,5.5,17.)
	_route(unit,entry,"living")
	assert(not broken_route)
	# Keep the undisturbed flat in the reference views. Then use the actual
	# hover, pickup, hotbar and table movement paths rather than editing saves.
	if prefix!="":
		print("PASS interior views ",moved," steps")
		quit()
		return
	_take("backpack_olive")
	_take("shoes_sneaker")
	_take("shirt_red")
	_route(unit,entry,"living")
	_pull()
	assert(not broken_route)
	print("PASS flat interactions ",moved," steps, three items and a moved table")
	quit()


func _take(kind:String) -> void:
	var item:Dictionary=unit.loose.filter(func(o):return o.kind==kind)[0]
	assert(not item.collected and item.apt_building=="north" and item.apt_floor==1 and item.apt_unit==101)
	_route(unit,item.pos,item.apt_room)
	game._update_apartment(.5)
	print("reach ",kind," ",game.player_pos.distance_to(item.pos)," ",block.active_room)
	assert(game._is_misc_pickup_hoverable(item) and game.player_pos.distance_to(item.pos)<2.)
	_select("misc_pickup",item,item.pos,ItemCatalog.world_slices(item.kind),item.z_offset)
	assert(item.collected and not game.world.misc_pickups.is_empty())


func _meal(table:Dictionary) -> void:
	game._render_frame()
	var moving:Array=unit.details.filter(func(d):return d.moving)
	if moving.is_empty():
		assert(not unit.locations.has("meal"))
		return
	var supper:Dictionary=moving[0]
	var pieces:Array=game._draw_items.filter(func(piece):return piece.tex==supper.tex and piece.row==supper.row)
	assert(pieces.size()==(0 if table.broken else 1))
	if not table.broken:
		assert(pieces[0].pos.distance_to(table.pos+supper.offset)<.001)


func _pull() -> void:
	var t:Dictionary=unit.dining_table
	var start:Vector2=t.pos
	_route(unit,start+Vector2(0,14),"living")
	game._update_apartment(.5)
	game._cam_angle=0.
	_meal(t)
	_select("apt_dining_table",t,start,9,block.floor_z_height(1,.85)+block.slice_step(.85)*2.,block.pitch)
	assert(is_same(t,game._drag_table))
	Input.action_press("walk_left")
	for i in 10: game._tick_player(1./60.)
	Input.action_release("walk_left")
	game._release_drag_table(false)
	assert(t.pos.x<start.x-.5 and not block.collides_dining_table(t.pos,101))
	_meal(t)
	for ob:Dictionary in unit.tilted:
		# Probe the real rotated edge in both actor queries. The enclosing
		# axis-aligned rectangle must not block empty corners.
		for dir in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
			var edge:Vector2=ob.shape.size*.5*dir
			var inside:Vector2=ob.frame*(edge-dir*.15)
			var outside:Vector2=ob.frame*(edge+dir*.15)
			assert(block.collides_for_actor(inside,.01,1,101) and block.collides(inside,.01))
			assert(not block.collides_for_actor(outside,.01,1,101) and not block.collides(outside,.01))
		assert(block.collides_for_actor(ob.frame.origin,.01,1,101))
		assert(block.collides_dining_table(ob.frame.origin,101))
	t.broken=true
	_meal(t)
