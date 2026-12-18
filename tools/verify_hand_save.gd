extends SceneTree
## Uses a new, non-gameplay save name even when run outside the quiet harness.
var level_id:="qa_hand_"+str(OS.get_process_id())+"_"+str(Time.get_ticks_usec())
var g
var total:=0
var seat:=Vector2.ZERO

func _initialize() -> void: call_deferred("_run")


func _start() -> void:
	change_scene_to_file("res://levels/courtyard.tscn")
	await scene_changed
	g=current_scene
	g.set_process(false)
	assert(not g.hand.progress.writable)
	g.hand.progress.open(level_id,g.chunk_store,true)
	assert(g.hand.progress.writable and g.hand.progress.path.contains("qa_hand_"))
	g.hand.progress.restore_drops(g.world)
	g.npc_manager.clear()
	g.hand.survivors(g)
	for d in g.hand.active.values(): g.hand.progress.bind(d)
	await process_frame


func _check() -> void:
	var unit:Dictionary=g.world.apartments[0].units[101]
	assert(unit.door_open and unit.room_doors[0].door_open)
	assert(unit.dining_table.pos==seat)
	assert(unit.containers[0].searched_world)
	assert(g.world.searchable_containers[1].searched_world)
	assert(g.world.searchable_containers[1].zones[0].items.is_empty())
	assert(g.world.enterable_shops[0].door_open)
	var loose:Array=g.world.misc_pickups.filter(func(p): return not p.has("placement"))
	assert(loose.size()==1 and loose[0].kind=="water")
	var fixed:Array=g.world.misc_pickups.filter(func(p): return p.get("placement")=="courier_key")
	assert(fixed.size()==1 and fixed[0].collected)
	var gear:Array=g.world.misc_pickups.filter(func(p):return p.get("apt_building","")=="north" and p.apt_unit==101)
	assert(gear.size()==3 and unit.loose.size()==3)
	for item in gear:
		assert(item.collected==(item.kind=="shoes_sneaker") and item.apt_floor==1)
		assert(unit.loose.has(item))
	assert(g.world.misc_pickups.size()==4+gear.size())
	assert(g.world.static_props.size()==total)
	assert(g.world.static_props.size()==g.world.chunks.all_props.size())


func _run() -> void:
	assert("--no-save" in OS.get_cmdline_user_args())
	await _start()
	var cloud=g.hand.climate
	var w:WorldData=g.world
	total=w.static_props.size()
	var unit:Dictionary=w.apartments[0].units[101]
	# An older drawing stored a large table offset. Applying it now would
	# land on the fan. A valid adjacent shift is tested through disk below.
	var simulated:=preload("res://scripts/hand/level_state.gd").new()
	simulated.open("scratch",WorldChunkStore.new(),false)
	var initial:Vector2=unit.dining_table.pos
	var old_move:Vector2=unit.locations.fan.frame.origin-Vector2(4,4)-initial
	simulated.store.record_delta("house/north/101/table","v1",simulated.Carry.encode({"pos":old_move,"hp":70.0}))
	simulated.bind({"part":w})
	assert(unit.dining_table.pos==initial and unit.dining_table.hp==70)
	unit.dining_table.hp=unit.dining_table.max_hp
	unit.door_open=true
	unit.room_doors[0].door_open=true
	seat=unit.dining_table.pos+Vector2(1,-1)
	unit.dining_table.pos=seat
	unit.containers[0].searched_world=true
	w.enterable_shops[0].door_open=true
	w.searchable_containers[1].searched_world=true
	w.searchable_containers[1].zones[0].items.clear()
	for item in w.misc_pickups:
		if item.placement in ["courier_key","flat/north/101/shoes"]: item.collected=true
	g._on_backpack_item_dropped("water","水",1)
	g.hud.backpack.add_pouch_item("battery","电池",ItemCatalog.world_tex("battery"),ItemCatalog.world_slices("battery"))
	var count:int=g.hud.backpack.pouch_items.size()
	g.rv.rain_water=31.
	g.rv.inner_containers[0].searched_world=true
	g.npc_manager.npcs[0].has_traded=true
	g.hud.gold_hud.gold=24
	for side in [-1,1]:
		g.hand.tick(g,Vector2(1450*side,2),true)
		var expected:=["east_four","east_four_2"] if side==1 else []
		assert(g.hand.active.size()==1 and w.apartments.map(func(b):return b.building_id)==expected)
		g.hand.tick(g,g.player_pos,true)
		_check()
	cloud.set_surface(0.,0.,0.)
	assert(not g._ground_mat.get_shader_parameter("hand_treated"))
	cloud.age_per_day=.15
	cloud.advance(48.)
	cloud.tick(g,0.)
	assert(is_equal_approx(cloud._last.x,.30))
	cloud.set_weather(g,"snow",1.,true)
	assert(cloud.snow==1. and not g._rain_active)
	cloud.toggle_clean()
	assert(cloud._last==Vector4(0.,0.,1.,0.))
	cloud.toggle_clean()
	assert(is_equal_approx(cloud._last.x,.30))
	cloud.set_weather(g,"rain",1.,true)
	assert(cloud.snow==0. and g._rain_active)
	cloud.set_weather(g,"clear",0.,true)
	assert(g.hand.save(g))
	g.hand.progress.writable=false
	await _start()
	_check()
	assert(g.npc_manager.npcs[0].has_traded)
	assert(g.hud.backpack.pouch_items.size()==count and g.hud.backpack.inventory.items.size()==count)
	assert(g.hud.backpack.pouch_items.back().id=="battery")
	assert(g.hud.backpack.pouch_items.back().tex is Texture2D)
	assert(g.hud.gold_hud.gold==24)
	assert(g.rv.inner_containers[0].searched_world and g.rv.rain_water==31.)
	g._simulate(0.,0.)
	g._render_frame()
	assert(g.hand.progress.path.begins_with("user://hand_qa_hand_") and level_id in g.hand.progress.path)
	g.hand.progress.writable=false
	assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(g.hand.progress.path))==OK)
	print("PASS authored unload, fresh scene, bag, merchants, container, doors, table, drop, RV and surface")
	quit()
