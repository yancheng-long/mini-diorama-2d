extends SceneTree
var app
var mark: String
func _initialize() -> void:
	mark=OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args() else ""
	call_deferred("_review")


func _snap(name_:String) -> void:
	await process_frame
	await process_frame
	if mark=="": return
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	assert(im.save_png("res://audit/"+mark+"_plate_"+name_+".png")==OK)


func _review() -> void:
	app=load("res://levels/library.tscn").instantiate()
	root.add_child(app)
	await _snap("default")
	assert(app.survey.plan==null)
	app._act("map")
	var map=app.survey
	assert(map.visible and map.chosen.id=="house/court")
	assert(app.view.model.label.contains("2 号楼"))
	assert(app.view.model.size.x<=app.view.model.body.x+32 and app.view.model.size.y<=app.view.model.body.y+32)
	assert(map.anchors.size()>400)
	var loose:Dictionary=map.places["field/qinghe"][0]
	assert(not loose.is_empty() and loose.entry.contacts.is_empty())
	assert(not app.catalog.entries[loose.id].contacts.is_empty())
	await _snap("site")
	app._act("arcade")
	assert(map.chosen.id=="house/arcade" and map.chosen.entry.flats.has(101))
	assert(map.chosen.token=="east/east_four")
	assert(map.pick(map.local(Vector2(1110,-66))).get("id")!="house/arcade")
	assert(map.pick(map.local(Vector2(1161,-70))).token=="east/east_four")
	assert(map.pick(map.local(Vector2(1110,-173))).token=="east/east_four_2")
	for wing:Dictionary in map.places["house/arcade"]:
		var viewport:=Rect2(Vector2.ZERO,map.size)
		assert(viewport.has_point(map.local(wing.pos-wing.extent*.5)))
		assert(viewport.has_point(map.local(wing.pos+wing.extent*.5)))
	await _snap("east_house")
	app._act("focus/1")
	assert(map.chosen.token=="east/east_four_2" and map.chosen.entry.flats.has(103))
	app._act("jump/2")
	var mark:Dictionary=map.pick(map.local(Vector2(91,52)))
	assert(mark.id=="field/stove")
	app._locate(mark)
	assert(app.selected=="field/stove")
	var before:Vector2=map.world_pos(Vector2(230,130))
	map.zoom_at(Vector2(230,130),1)
	assert(before.distance_to(map.world_pos(Vector2(230,130)))<.01)
	await _snap("stove")
	app._locate(map.focus("field/boards"))
	var a:String=map.chosen.token
	app._act("focus/1")
	assert(a!=map.chosen.token)
	app._locate(map.focus("house/walk"))
	assert(app.view.model.label.contains("6F"))
	app._act("row_next")
	await _snap("house")
	for floor_no in range(2,7):
		app._act("row_next")
		assert(app.row==floor_no and app.view.cells.size()>100)
		assert(app.view.contacts==app.view.model.floor_contacts[floor_no])
	app._act("featured")
	assert(app.apartment==101 and app.row==1 and app.view.contact_angles.size()==3)
	assert(app.view.model.label.contains("101 室"))
	await _snap("flat101")
	app._act("collision")
	await _snap("bounds101")
	app._act("collision")
	assert(app.plan_view.visible and app.plan_view.model.rooms.size()==6)
	for key:String in app.plan_view.model.rooms:
		var r:Rect2=app.plan_view.model.rooms[key]
		var at:Vector2=app.plan_view.position+app.plan_view.pivot+r.get_center()*app.plan_view.factor
		assert(app._room_at(at)==key)
		var mouse:=InputEventMouseButton.new()
		mouse.position=app.board.position+at*app.scale_ui
		mouse.button_index=MOUSE_BUTTON_LEFT
		mouse.pressed=true
		app._input(mouse)
		assert(app.room==key and app.view.model.body==r.size and not app.view.cells.is_empty())
		if key!="balcony":
			var leaves:int=app.view.model.sets[0].filter(func(layer):return layer[0]==WorldData.TEX_APT_ROOM_DOOR.resource_path).size()
			assert(leaves==(4 if key=="living" else 1),key)
		await _snap("room_"+key)
		app._input(mouse)
		assert(app.room=="" and app.apartment==101 and app.view.model==app.plan_view.model)
	var units:=0
	var east_count:=0
	for house in map.anchors:
		if not house.entry.has("flats"): continue
		app._locate(house)
		for uid:int in house.entry.flats:
			app._act("unit/"+str(uid))
			assert(app.row==uid/100 and app.apartment==uid)
			assert(app.view.contacts.size()>10 and app.view.cells.size()>120 and app.view.model.label.contains(str(uid)))
			for key:String in app.plan_view.model.rooms:
				assert(app.ROOMS.has(key),key)
				app._room(key)
				assert(not app.view.cells.is_empty())
			app._room("")
			if house.id=="house/arcade":
				east_count+=1
				if uid==103:
					assert(app.plan_view.model.rooms.has("hall"))
					await _snap("arc103")
				if uid==101 and app.plan_view.model.rooms.has("third_bed"):
					app._room("third_bed")
					await _snap("arc_bed")
					app._room("")
			else: units+=1
	assert(units==22 and east_count==24)
	app._locate(map.focus("room/threads"))
	assert(map.chosen.token=="compound/north/101/yarn")
	app._act("owner")
	assert(app.apartment==101 and app.selected=="house/walk" and app.room=="second_bed")
	app._act("row_next")
	assert(app.apartment==201 and app.row==2)
	app._act("unit/0")
	assert(not app.apartment and app.view.contacts==app.view.model.floor_contacts[2])
	app._act("reset")
	app._act("index")
	app._act("clear")
	assert(not map.visible and app.selected=="house/court")
	app._act("row_next")
	await _snap("plan")
	app._act("group/商铺")
	app._act("row_next")
	await _snap("shop")
	app._act("topic/废旧小区")
	app._act("compare")
	app._act("weather/2")
	app._act("collision")
	app._act("ruler")
	await _snap("compare")
	app._act("clear")
	app._act("reset")
	app._act("group/滨水")
	app._act("weather/3")
	await _snap("bank")
	app._act("group/室内")
	assert(app.selected=="home/bed")
	app._act("row_next")
	app._act("ruler")
	await _snap("home")
	app._act("reset")
	app._act("filter/可放")
	app._act("collision")
	app.angle=deg_to_rad(47.)
	for kind in ["fridge","counter"]:
		var idx:int=app.keys.find("home/"+kind)
		assert(idx>=0)
		app._select(idx)
		await _snap(kind)
		assert(app.view.contacts[0]==app.view.cells[0][4])
	app._act("reset")
	app._act("rules")
	app._act("class/ambient")
	assert(app.keys.size()==28 and app.selected.begins_with("room/"))
	assert(app.catalog.entries[app.selected].interaction.salvage==1)
	await _snap("ambient")
	app._act("class/device")
	app._act("group/物品")
	app.query.text="world/turntable"
	app._reload()
	assert(app.keys==["world/turntable"])
	await _snap("device")
	app._act("topics")
	app._act("clear")
	assert(app.category=="" and not app.show_rules)
	app.query.text="z_nonexistent"
	app._reload()
	assert(app.keys.is_empty() and not app.view.visible)
	await _snap("empty")
	app._act("clear")
	assert(app.keys.size()==app.catalog.entries.size())
	for i in range(1,ceili(app.keys.size()/float(app.N))):
		app._page(1)
		await process_frame
	print("PASS all catalogue thumbnails, topic, row, weather, comparison and empty results")
	quit()
