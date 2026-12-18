extends "res://tools/verify_flat.gd"
## Uses real light probes, inventory and art. Never move the desktop pointer.
const Light:=preload("res://scripts/hand/reveal.gd")
var focus
var wallet
var stand:Vector2
var bag:Dictionary
var shoes:Dictionary


func _view(angle:float,zoom:float,hour:float) -> void:
	game._hovered_interact={}
	game._interact_t=0.
	game._cam_pos=game.player_pos
	game._cam_angle=angle
	game._cam_zoom=zoom
	game._zoom_goal=zoom
	game._camera.position=game.player_pos
	game._camera.rotation=angle
	game._hour=hour
	game.hand.climate.set_weather(game,"clear",0.,true)
	game._update_lighting()
	for i in 3:
		game._update_apartment(.35)
		game._tick_camera(.35)
		game._camera.force_update_scroll()
		game._render_frame()
	assert(game.light_probe.occ_params.w==2. and focus.applies(block))


func _capture(label:String) -> void:
	if prefix.is_empty(): return
	game._render_frame()
	await process_frame
	await RenderingServer.frame_post_draw
	var shot:=root.get_texture().get_image()
	assert(shot.save_png("res://audit/"+prefix+"_focus_"+label+".png")==OK)


func _detail(id:String) -> Dictionary:
	for d in unit.details:
		if d.id==id: return d
	assert(false,id)
	return {}


func _point(d:Dictionary) -> Vector2:
	# Project the center of a real nontransparent source pixel, independent
	# of the runtime picking code. Nonzero rows and cuts are intentional.
	var tex:Image=d.tex.get_image()
	var cell:=Vector2i(tex.get_width()/d.count,tex.get_height()/d.rows)
	var cut:=Rect2i(d.cut)
	var step:=block.slice_step(game._renderer.layer_spacing)
	var level:=block.floor_z_height(1,game._renderer.layer_spacing)
	for i in range(d.height-1,-1,-1):
		for y in cut.size.y:
			for x in cut.size.x:
				var pixel:=Vector2i(i,d.row)*cell+cut.position+Vector2i(x,y)
				if tex.get_pixelv(pixel).a<.5: continue
				var offset:=(Vector2(x,y)+Vector2(.5,.5)-Vector2(cut.size)*.5).rotated(d.angle)
				var base:Vector2=unit.dining_table.pos if d.moving else block.origin
				return base+d.offset+offset+Vector2.UP.rotated(game._cam_angle)*(level+(d.z+i)*step)
	assert(false,d.id)
	return Vector2.INF


func _tick(z:=false,mouse:=Vector2.INF,dt:=1./60.) -> Dictionary:
	var hit:Dictionary=focus.step(game,dt,mouse,z,mouse!=Vector2.INF)
	game._hovered_interact=hit
	return hit


func _count(kind:String) -> int:
	var n:=0
	for mark in focus.ink.marks:
		if mark.kind==kind: n+=1
	return n


func _lit_profile() -> void:
	var spec:Dictionary=ItemCatalog.spec("flashlight").reveal
	assert(Light.accepts(spec,"loot",["医疗"],"green"))
	for kind in ["container","ambient","device","furniture","structure"]:
		assert(not Light.accepts(spec,kind,["医疗"],"green"))
	var custom:=spec.duplicate(true)
	custom.categories=["loot","device"]
	custom.include=["医疗","light"]
	custom.exclude=["破旧"]
	custom.min_rarity="blue"
	assert(Light.accepts(custom,"device",["light"],"purple"))
	assert(not Light.accepts(custom,"loot",["医疗"],"green"))
	assert(not Light.accepts(custom,"loot",["医疗","破旧"],"red"))
	assert(not Light.accepts(custom,"loot",["电子"],"purple"))
	assert(Light.accepts(custom,"loot",["医疗"],"blue"))
	custom.reveal_loot=false
	assert(not Light.accepts(custom,"loot",["医疗"],"blue"))
	assert(spec.reveal_loot and spec.include.is_empty())
	print("PASS reveal profile categories, tokens, rarity and exclusions")


func _equip() -> void:
	game.hud.hotbar.slots[0]={"id":"flashlight","name":"手电筒","count":1,"tex":ItemCatalog.hd_tex("flashlight"),
		"slices":ItemCatalog.hd_slices("flashlight")}
	game.hud.hotbar.select_slot(0)
	game.has_flashlight=true
	game.flashlight_battery=1.
	game.flashlight_has_battery=true
	game.flashlight_on=true
	assert(game._flashlight_active())


func _beam_test() -> void:
	var towards:Vector2=bag.pos.lerp(shoes.pos,.5)-game.player_pos
	_equip()
	game._player_angle=towards.angle()
	_view(-.32,5.5,1.)
	await _capture("lit")
	var probe:LightingProbe=game.light_probe
	var beam:Dictionary=focus._beam(game)
	assert(not beam.is_empty())
	for item in [bag,shoes]:
		print("item ",item.kind," d ",game.player_pos.distance_to(item.pos)," weight ",
			probe.light_weight(beam,item.pos,item.z_offset+1.)," lum ",probe.sample_luminance(item.pos,item.z_offset+1.))
	for i in 10: _tick()
	assert(_count("loot")==2 and focus.ink.marks.size()==2)
	print("beam ",focus.ink.marks.map(func(m):return [m.ref.kind,m.color]))
	await _capture("beam")
	# Swap just the policy on the emitted light. Its photometry is unchanged.
	beam=focus._beam(game)
	var ordinary:Dictionary=beam.reveal
	var policy:=ordinary.duplicate(true)
	var luminance:=probe.sample_luminance(shoes.pos,shoes.z_offset+1.)
	policy.include=["shoes_sneaker"]
	policy.outline_mode="quality"
	beam.reveal=policy
	focus.clear()
	for i in 9: _tick()
	assert(_count("loot")==1 and is_same(focus.ink.marks[0].ref,shoes))
	var rarity:String=ItemCatalog.spec(shoes.kind).get("rarity","")
	if rarity in WorldData.RARITY_DEFS:
		assert(focus.ink.marks[0].color.r==WorldData.RARITY_DEFS[rarity].col.r)
	policy.range=3.
	focus.clear()
	_tick()
	assert(focus.ink.marks.is_empty())
	assert(is_equal_approx(luminance,probe.sample_luminance(shoes.pos,shoes.z_offset+1.)))
	policy.range=176.
	policy.include=[]
	policy.categories=["container"]
	policy.reveal_loot=false
	focus.clear()
	for i in 9: _tick()
	print("fixture-only marks ",_count("container"))
	assert(_count("container")==1 and _count("loot")==0)
	beam.reveal=ordinary
	focus.clear()
	for i in 10: _tick()
	game._player_angle+=PI
	game._render_frame()
	_tick(false,Vector2.INF,.12)
	assert(_count("loot")==2)
	_tick(false,Vector2.INF,.19)
	assert(_count("loot")==2 and focus.ink.marks[0].color.a<.7)
	_tick(false,Vector2.INF,.23)
	assert(focus.ink.marks.is_empty())
	game.flashlight_on=false
	game._render_frame()
	for i in 12: _tick(true)
	var dark:=probe.sample_luminance(bag.pos,bag.z_offset+1.)
	print("night unlit ",dark," indoor mask ",probe.sample_occ(bag.pos))
	assert(probe.sample_occ(bag.pos)>.12 and dark<probe.MIN_INTERACT_LUMINANCE)
	assert(focus.ink.marks.is_empty())
	_tick(false,_point(_detail("papers")))
	assert(not _detail("papers").collected)
	focus.clear()
	print("PASS torch sweep and dark room")


func _sweep(id:String,at:=Vector2.INF) -> void:
	var d:=_detail(id)
	var cursor:=_point(d) if at==Vector2.INF else at
	var initial:int=wallet.gold
	assert(not d.collected and unit.id==101 and d.room==block.active_room)
	var result:=_tick(false,cursor)
	print("sweep ",id," d ",game.player_pos.distance_to((unit.dining_table.pos if d.moving else block.origin)+d.offset)," hit ",result.get("kind","")," gold ",wallet.gold)
	assert(d.collected and wallet.gold==initial+1 and result.is_empty(),id)
	assert(wallet._flying.back().credited)
	for i in 3: _tick(false,cursor)
	assert(wallet.gold==initial+1)
	game._render_frame()
	assert(not game._draw_items.any(func(it):return it.tex==d.tex and it.row==d.row))


func _overlap_test() -> void:
	# Two identical loose items at one anchor must remain independently
	# selectable. Equality of dictionaries is not object identity.
	var copy:=bag.duplicate(true)
	copy.erase("placement")
	game.world.misc_pickups.append(copy)
	var up:=Vector2.UP.rotated(game._cam_angle)
	var cursor:=Vector2.INF
	for i in ItemCatalog.world_slices(bag.kind):
		for dx in [0.,1.,-2.,2.,-1.]:
			var mouse:Vector2=bag.pos+Vector2(dx,0.)+up*(bag.z_offset+i*game._renderer.layer_spacing)
			var result:=_tick(false,mouse)
			if result.get("kind","")=="misc_pickup":
				cursor=mouse
				break
		if cursor!=Vector2.INF: break
	assert(cursor!=Vector2.INF)
	var first:=_tick(true,cursor)
	assert(first.kind=="misc_pickup" and first.in_range and not bag.collected and not copy.collected)
	game._trigger_key(KEY_Q)
	var second:=_tick(true,cursor)
	assert(not is_same(first.ref,second.ref) and second.name==first.name)
	assert(is_same(_tick(true,cursor).ref,second.ref))
	game._trigger_key(KEY_Q)
	assert(is_same(_tick(true,cursor).ref,first.ref))
	assert(game._hover_outline_color_for(first)==game._hover_outline_color_for(second))
	copy.apt_room="bath"
	var current:=_tick(true,cursor)
	assert(is_same(current.ref,bag) and not focus._in_room(game,copy))
	copy.apt_room="living"
	copy.apt_floor=2
	assert(not focus._in_room(game,copy))
	copy.apt_floor=1
	copy.apt_building="other"
	assert(not focus._in_room(game,copy))
	copy.apt_building=bag.apt_building
	var false_drop:Vector2=unit.locations.shirt.frame.origin
	assert(not game.apt._has_unit_wall_los(unit.id,game.player_pos,false_drop))
	copy.pos=false_drop
	assert(not focus._in_room(game,copy))
	game.world.misc_pickups.pop_back()
	assert(not bag.collected and not shoes.collected)
	focus.clear()
	print("PASS Q switches stacked items, rejected other room, building, floor and wall")


func _capture_sweep() -> void:
	if prefix.is_empty():
		_sweep("papers")
		_sweep("letter")
		return
	# Real Effects bus timing is independent of the fixed-step QA clock.
	var bus:=AudioServer.get_bus_index("Effects")
	assert(bus>0)
	var slot:=AudioServer.get_bus_effect_count(bus)
	var recorder:=AudioEffectRecord.new()
	AudioServer.add_bus_effect(bus,recorder)
	recorder.set_recording_active(true)
	var start:=Time.get_ticks_msec()
	while Time.get_ticks_msec()-start<100: await process_frame
	_sweep("papers")
	game.hud.show()
	for i in 3: await process_frame
	await _capture("flight")
	game.hud.hide()
	while Time.get_ticks_msec()-start<360: await process_frame
	_sweep("letter")
	assert(focus._chain==1)
	while Time.get_ticks_msec()-start<1350: await process_frame
	recorder.set_recording_active(false)
	var wav:=recorder.get_recording()
	assert(wav!=null and wav.stereo and wav.get_length()>.8)
	assert(wav.save_to_wav(ProjectSettings.globalize_path("res://audit/"+prefix+"_focus.wav"))==OK)
	AudioServer.remove_bus_effect(bus,slot)
	print("PASS two successive collections on Effects ",wav.get_length()," seconds")


func _other_rooms() -> void:
	var entry:Vector2=unit.door_pos+Vector2(-10,0)
	var rooms:={"kitchen":["receipt","lid"],"bath":["tray","mat"],"master_bed":["tickets","suitcase"],"second_bed":["pattern","vase"]}
	for door in unit.room_doors:
		if not rooms.has(door.room): continue
		var area:Rect2=block._world_rect(false,unit.layout.interiors[door.room])
		var normal:Vector2=area.get_center()-Vector2(door.pos)
		normal=Vector2(0,signf(normal.y)) if door.half.x>door.half.y else Vector2(signf(normal.x),0)
		_route(unit,door.pos-normal*7,"living")
		_open(door)
		_route(unit,area.get_center(),door.room)
		assert(block.active_room==door.room)
		_view(.75,4.2,13.)
		for i in 9: _tick(true)
		assert(_count("ambient")==rooms[door.room].size(),door.room)
		assert(_count("loot")==int(door.room=="master_bed"))
		if door.room=="second_bed": await _capture("atelier")
		for id in rooms[door.room]:
			var d:=_detail(id)
			for angle:float in [0.,.82,1.57,3.96]:
				_view(angle,3.8 if angle==.82 else 5.1,13.)
				var stack:Dictionary=block.detail_stack(unit,d,block.floor_z_height(1,.85),block.slice_step(.85))
				assert(focus._hit(game,stack,_point(d)),id)
			_sweep(id)
		_route(unit,entry,"living")
		_view(-.32,5.5,14.)
		_tick()
		assert(focus.ink.marks.is_empty())
	for id in ["fan","linen","yarn"]: assert(not _detail(id).has("collected"))
	assert(not broken_route)
	print("PASS all rooms, rotated atlas cuts and per-room visibility")


func _reload_check(expected:int) -> void:
	# Save immediately, before the last flight has time to arrive.
	assert(not wallet._flying.is_empty())
	var id:="qa_focus_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	game.hand.progress.open(id,game.chunk_store,true)
	assert(game.hand.save(game))
	game.hand.progress.writable=false
	game.hand.tick(game,Vector2(1450.,2.),true)
	assert(game.world.apartments.map(func(b):return b.building_id)==["east_four","east_four_2"] and focus.ink.marks.is_empty())
	game.hand.tick(game,game.player_pos,true)
	unit=game.world.apartments[0].units[101]
	assert(_detail("papers").collected and _detail("vase").collected)
	assert(wallet.gold==expected)
	change_scene_to_file("res://levels/courtyard.tscn")
	await scene_changed
	game=current_scene
	game.set_process(false)
	assert(not game.hand.progress.writable)
	_multi_item_fixture(game)
	game.hand.progress.open(id,game.chunk_store,true)
	for region in game.hand.active.values(): game.hand.progress.bind(region)
	game.hand.progress.Carry.restore(game)
	unit=game.world.apartments[0].units[101]
	var found:=0
	for d in unit.details:
		if d.get("collected",false): found+=1
	assert(found==14 and game.hud.gold_hud.gold==expected)
	assert(unit.details.size()==17 and unit.locations.size()==38)
	assert(not unit.details.any(func(d):return d.interaction.kind=="ambient" and not d.collected))
	assert(game.hud.gold_hud._flying.is_empty())
	assert(not unit.loose.any(func(mp):return mp.collected))
	var progress=game.hand.progress
	progress.writable=false
	assert(progress.path.begins_with("user://hand_qa_focus_") and id in progress.path)
	assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(progress.path))==OK)
	print("PASS 14 settlements, unload and disk restore during flight")


func _run() -> void:
	_lit_profile()
	await _enter_flat(true)
	wallet=game.hud.gold_hud
	focus=game.hand.discovery
	var entry:Vector2=unit.door_pos+Vector2(-10,0)
	_walk(entry)
	_route(unit,block._world_rect(false,unit.layout.interiors.living).get_center(),"living")
	stand=game.player_pos
	bag=unit.loose.filter(func(o):return o.kind=="backpack_olive")[0]
	shoes=unit.loose.filter(func(o):return o.kind=="shoes_sneaker")[0]
	print("stand ",stand," items ",bag.pos,shoes.pos," distance ",stand.distance_to(bag.pos)," ",stand.distance_to(shoes.pos))
	_view(-.32,5.5,14.)
	var initial:int=wallet.gold
	var start:Vector2=game.player_pos
	var far:Vector2=unit.door_pos+Vector2(-6,0)
	_route(unit,far,"living")
	_view(.21,4.,14.)
	var outside:=_detail("papers")
	assert(game.player_pos.distance_to(block.origin+outside.offset)>focus.REACH)
	_tick(false,_point(outside))
	assert(not outside.collected)
	_route(unit,start,"living")
	_view(-.32,5.5,14.)
	_tick()
	assert(focus.ink.marks.is_empty())
	await _capture("plain")
	for i in 10: _tick(true)
	print("observation ",focus.ink.marks.map(func(m):return [m.kind,m.ref.get("id",m.ref.get("kind",""))]))
	assert(_count("loot")==2 and _count("container")==1 and _count("ambient")==6)
	await _capture("observe")
	for i in 16: _tick()
	assert(focus.ink.marks.is_empty())
	_overlap_test()
	await _beam_test()
	_view(-.32,5.5,14.)
	var paper:=_point(_detail("papers"))
	game._aiming=true
	_tick(true,paper)
	game._aiming=false
	game.hud.backpack.is_open=true
	_tick(true,paper)
	game.hud.backpack.is_open=false
	game._dead=true
	_tick(true,paper)
	game._dead=false
	game.hud.radio_menu.is_open=true
	_tick(true,paper)
	game.hud.radio_menu.is_open=false
	game._active_search={"ref":unit.containers[0]}
	_tick(true,paper)
	game._active_search={}
	game._drag_table=unit.dining_table
	_tick(true,paper)
	game._drag_table={}
	game.hud.quick_wheel.is_open=true
	_tick(true,paper)
	game.hud.quick_wheel.is_open=false
	assert(wallet.gold==initial and focus.ink.marks.is_empty())
	await _capture_sweep()
	assert(not _detail("keys").collected and not bag.collected and not shoes.collected)
	for i in 40: wallet._process(.02)
	assert(wallet.gold==initial+2 and wallet._flying.is_empty())
	for id in ["keys","meal","parcel"]:
		_sweep(id)
	var corner:=_point(_detail("runner"))
	var door_hit:=_tick(false,corner)
	assert(door_hit.get("kind")=="apt_door" and not _detail("runner").collected)
	var mat:=_detail("runner")
	var h:=block.floor_z_height(1,.85)+block.slice_step(.85)*float(mat.z)
	var blocked:=_tick(false,block.origin+mat.offset+Vector2.UP.rotated(game._cam_angle)*h)
	assert(blocked.get("kind")=="container" and not mat.collected)
	_view(1.57,5.,14.)
	_sweep("runner",block.origin+mat.offset+Vector2.UP.rotated(game._cam_angle)*h)
	_view(-.32,5.5,14.)
	assert(wallet.gold==initial+6 and not unit.dining_table.broken)
	for i in 9: _tick(true)
	assert(_count("ambient")==0 and _count("loot")==2 and _count("container")==1 and _count("furniture")==1)
	for i in 20: _tick()
	await _capture("taken")
	await _other_rooms()
	assert(wallet.gold==initial+14)
	await _reload_check(initial+14)
	print("PASS 101 discovery ",moved," steps")
	quit()
