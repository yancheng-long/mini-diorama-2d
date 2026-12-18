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
	await _snap("site")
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
