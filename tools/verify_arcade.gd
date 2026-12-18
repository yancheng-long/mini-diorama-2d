extends "res://tools/verify_lane.gd"

## Use production collision and movement, including the turn around the open
## stairwell in section two. Never set a floor, unit or room during the route.
var wing
var nav:=AStarGrid2D.new()
var course:Dictionary
var count:=0
var rooms_seen:=0
var step_visits:=0
var route:=""
var measure:FileAccess
var shot_count:=0
var bed_types:={}
var checked_cabinets:=0
var tables:={}
var living_camera:=Transform2D.IDENTITY


func _run() -> void:
	var args:=OS.get_cmdline_user_args()
	assert("--no-save" in args)
	if "--capture" in args: route=args[0]
	if "--measure" in args:
		assert(not route.is_empty())
		measure=FileAccess.open("res://audit/"+route+"_house.csv",FileAccess.WRITE)
		measure.store_line("scenario,frame,us,items,calls")
	change_scene_to_file("res://levels/courtyard.tscn")
	await scene_changed
	game=current_scene
	game.set_process(false)
	if "--east-court" in args:
		assert(game.player_pos==Vector2(1161,-125))
		assert(game.world.apartments.any(func(h):return h.building_id=="east_four"))
	else:
		assert(game.player_pos==Vector2(-7,-24))
	await process_frame
	game._clock_paused=true
	game._hour=13.
	game._lightning_cd=999.
	game.hud.hide()
	game._dbg_time_label.get_parent().get_parent().hide()
	game.hand.tick(game,Vector2(970,0),true)
	_street_grid()
	for id in ["east_four","east_four_2"]:
		wing=game.world.apartments.filter(func(h):return h.building_id==id)[0]
		block=wing
		course=wing.course
		var entry:Vector2=wing.street_entry
		var dir:Vector2=wing.axis.y
		if id=="east_four":
			_street_to(Vector2(1050,177))
			await _shot("street",-.20,1.55,14.,Vector2(42,-162))
			await _shot("facade",-.35,2.1,12.,Vector2(61,-128))
			await _shot("evening",-.35,2.1,19.,Vector2(61,-128),"rain")
		_street_to(entry+dir*12.)
		game._update_apartment(1.)
		assert(game.apt==wing and not wing.in_building)
		if wing.building_id=="east_four":
			await _shot("yard",3.72,1.12,15.,Vector2(-66,-102))
			await _shot("entrance",3.46,2.9,12.,Vector2(0,76))
			await _shot("back",-.27,1.41,12.,Vector2(-56,24))
			await _shot("porch",3.6,2.6,20.,Vector2(-32,45),"rain")
		_check_outer_doors(false)
		await _tour()
		if broken_route: break
		_check_outer_doors(true)
	assert(not broken_route and count==24 and rooms_seen==118 and step_visits==44,str([count,rooms_seen,step_visits]))
	if measure: measure.close()
	_save_check()
	print("PASS 24 occupied addresses, ",rooms_seen," rooms, ",step_visits," stair runs in both directions, ",moved," steps, ",checked_cabinets," storage positions, ",hit_checks," cursor hits, ",shot_count," views")
	quit()


func _check_outer_doors(open:bool) -> void:
	game._update_apartment(1.)
	var pieces:Array[Dictionary]=[]
	wing.append_draw_items(pieces,game._renderer.layer_spacing,{}, {})
	var leaves:=pieces.filter(func(i):return i.tex==wing.FacadeKit.TRIM[0] and i.row==6)
	assert(leaves.size()==wing.units.size()+1,str([wing.building_id,leaves.size(),wing._core_view,open]))
	for u:Dictionary in wing.units.values()+[wing.terrace]:
		var roof:=is_same(u,wing.terrace)
		var base:float=wing.axis.get_rotation()-PI*.5 if roof else u.angle0
		var angle:float=base+((-.5*PI if roof else u.swing) if open else 0.)
		var pos:Vector2=u.door_pos+Vector2.UP.rotated(base)*7.5+Vector2.DOWN.rotated(angle)*7.5
		var z:float=wing.roof_deck_z() if roof else wing.floor_z_height(u.floor)+wing.slice_step()
		assert(leaves.any(func(i):return i.pos.distance_to(pos)<.01 and absf(i.z_offset-z)<.01 and absf(sin(i.rot-angle-PI*.5))<.001),"Outside door mismatch at "+u.name)
	print("PASS ",leaves.size()," exterior doors align with ",("open" if open else "closed")," interior poses")


func _street_grid() -> void:
	nav.region=Rect2i(-150,-410,1570,640)
	nav.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER
	nav.update()
	for building in game.world.apartments:
		for shape:Rect2 in building.footprint_parts(): _avoid(shape)
	for r:Rect2 in game.world.colliders: _avoid(r)
	for shop in game.world.enterable_shops: _avoid(Rect2(shop.corner,shop.size))
	_avoid(Rect2(game.rv.pos-Vector2(87,56),Vector2(174,112)))


func _avoid(r:Rect2) -> void:
	var safe:=Rect2i(r.grow(7)).intersection(nav.region)
	if safe.has_area(): nav.fill_solid_region(safe)


func _street_to(target:Vector2) -> void:
	var start:=Vector2i(game.player_pos.round())
	var end:=Vector2i(target.round())
	var path:=nav.get_id_path(start,end)
	assert(not path.is_empty(),str("Street blocked ",start," to ",end))
	for i in range(1,path.size()):
		if i==path.size()-1 or path[i]-path[i-1]!=path[i+1]-path[i]:
			_walk(path[i])
	assert(not broken_route and game.player_pos.distance_to(target)<.1)
	print("street ",start," to ",end," in ",path.size()," via ",path.slice(0,path.size(),180))


func _settle() -> void:
	if game._interact_t>0.:
		for frame in 23: game._tick_player(1./60.)
	game._update_apartment(.5)
	game._tick_camera(.35)
	game._camera.force_update_scroll()
	game._render_frame()
	assert(game._renderer.lens.opening==0.)
	assert(game.light_probe.occ_params.w==3. or wing.on_roof)


func _hit(c:Dictionary) -> Dictionary:
	if not game.hand.discovery.applies(wing):
		return _projected_hit(c)
	for fraction in [.55,.82,.24,.96,.09]:
		var z:float=c.z_offset+(c.slices-1)*c.spacing_mul*game._renderer.layer_spacing*fraction
		for delta in [Vector2.ZERO,Vector2(-3,0),Vector2(3,0),Vector2(0,3),Vector2(0,-3)]:
			var mouse:Vector2=c.pos+delta+Vector2.UP.rotated(game._cam_angle)*z
			var hit:Dictionary=game.hand.discovery.step(game,.016,mouse,false,true)
			if hit.get("kind")==c.kind and is_same(hit.ref,c.ref) and hit.in_range:
				hit_checks+=1
				return hit
	push_error("Unreachable %s in %s/%s/%s"%[c.kind,wing.building_id,wing.active_unit_id,wing.active_room])
	return {}


func _apertures(u:Dictionary) -> void:
	var probe=game.light_probe
	var bay:Dictionary=wing.plan.bays[u.bay]
	var image:Image=wing._mask(1).image
	assert(image==wing._mask(1).image and probe.occ_params.w==3.)
	for pane:Dictionary in bay.lights:
		var center:Vector2=wing.area_at(pane.box).get_center()
		var side:=center+Vector2(4,0)
		assert(absf(probe.sample_occ(side)-.53)<.01)
		assert(probe.opening_weight(side,pane.sill-2.)<.01)
		assert(probe.opening_weight(side,19.)>.94)
		assert(probe.opening_weight(side,pane.head+2.)<.01)
		assert(probe.opening_weight(center,19.)<.01)
		assert(probe.opening_weight(side,pane.head-5.)<.4)
	print("PASS ",bay.lights.size()," real window openings, sills, mullions, transoms and lintels")


func _collect_cell(u:Dictionary) -> void:
	var cell:Dictionary=u.loose[0]
	assert(game._world_view._is_misc_pickup_visible(cell,wing))
	_route(u,cell.pos,cell.apt_room)
	_settle()
	var icon:=RvSystem.pickup_visual(cell.kind)
	var c:={"kind":"misc_pickup","ref":cell,"pos":cell.pos,"z_offset":cell.z_offset,
		"slices":icon.slices,"spacing_mul":1.}
	var hit:=_hit(c)
	assert(not hit.is_empty())
	game.do_interact(hit)
	assert(cell.collected)
	assert(not game.hand.discovery.can_commit(game,hit))
	print("PASS visible in bedroom only, picked up battery from floor")


func _save_check() -> void:
	var old=wing
	var level_id:="qa_court_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	game.hand.progress.open(level_id,game.chunk_store,true)
	assert(game.hand.save(game))
	game.hand.progress.writable=false
	var path:String=game.hand.progress.path
	game.hand.tick(game,Vector2.ZERO,true)
	assert(game.world.apartments.size()==3 and not game.world.apartments.has(old))
	game.hand.tick(game,game.player_pos,true)
	assert(game.world.apartments.size()==5 and not game.world.apartments.has(old))
	var fresh:=WorldChunkStore.new()
	assert(fresh.load_from_file(path))
	for id in ["east_four","east_four_2"]:
		var loaded=game.world.apartments.filter(func(h):return h.building_id==id)[0]
		assert(loaded.terrace.door_open)
		if id=="east_four":
			var cell:Dictionary=loaded.units[101].loose[0]
			assert(cell.collected and fresh.get_delta("pickup/"+cell.placement).has("v1"))
		for uid in loaded.units:
			var u:Dictionary=loaded.units[uid]
			assert(u.door_open and u.room_doors.all(func(d):return d.door_open))
			var key:String="house/"+id+"/"+str(uid)
			assert(fresh.get_delta(key).has("v1"))
			if tables.has(key):
				assert(fresh.get_delta(key+"/table").has("v1"))
				assert(u.dining_table.pos.distance_to(tables[key])<.01)
			for c:Dictionary in u.containers:
				assert(c.searched_world==(id=="east_four" and uid==101),c.id)
				if c.searched_world: assert(fresh.get_delta("container/"+c.id).has("v1"))
	assert(path.begins_with("user://hand_qa_court_"))
	assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(path))==OK)
	assert(tables.size()==5)
	print("PASS five dragged tables in mirrored and rotated flats, unload and disk")
	print("PASS 24 isolated door histories, active addresses and container deltas on disk")


func _go(x:float,y:float) -> void:
	_walk(wing.world(Vector2(x,y)))
	if broken_route: print("course local ",wing.local_at(game.player_pos)," to ",Vector2(x,y))


func _door(ref:Dictionary) -> void:
	game._update_apartment(.55)
	for c in wing.get_interactable_candidates(game.player_pos):
		if is_same(c.ref,ref) and c.in_range:
			var hit:Dictionary=c
			if wing.active_unit_id==0 or wing.current_floor==1:
				_settle()
				hit=_hit(c)
				assert(not hit.is_empty(),"Unreachable door "+str(ref.name)+" "+str(c.pos))
			game.do_interact(hit)
			assert(ref.door_open)
			game._update_apartment(.45)
			return
	assert(false,"Unavailable "+str(ref.name)+" at "+str(game.player_pos))


func _tour() -> void:
	var x:float=course.base.x
	var y:float=course.base.y
	var a:float=course.entry.x
	var c:bool=course.corner
	_go(a,y+61)
	assert(wing.in_building and wing.stair_stage==0)
	for f in range(1,wing.floor_count+2):
		_go(a,y+10)
		if broken_route: return
		assert(wing.stair_stage==f*2-1)
		step_visits+=1
		if f>wing.floor_count: break
		if f==1: await _shot("stairs"+wing.plan.unit,wing.axis.get_rotation()+.3,3.9,11.)
		_go(a,y-12)
		for uid in wing.units_on_floor(f):
			await _home(uid)
			if broken_route: return
		_go(a,y-12)
		_go(a,y+10)
		var b:=x+(24. if c else 11.)
		_go(b,y+10)
		_go(b,y+60)
		_go(a,y+60)
		assert(wing.stair_stage==f*2)
		step_visits+=1
	assert(wing.stair_stage==wing.top_stage and not wing.on_roof)
	assert(wing.collides(wing.roof_door,4.5))
	_door(wing.terrace)
	_go(a,y-24)
	assert(wing.on_roof and not game._under_roof())
	_go(a,y-10)
	var old:Vector2=game.player_pos
	var leaf:Dictionary=wing.get_interactable_candidates(old)[0]
	assert(is_same(leaf.ref,wing.terrace) and leaf.in_range)
	game.do_interact(leaf)
	assert(not wing.terrace.door_open and wing.collides(wing.roof_door,4.5))
	assert(wing.on_roof and game.player_pos==old)
	_door(wing.terrace)
	assert(wing.on_roof and game.player_pos==old)
	_go(a,y-46)
	await _shot("deck"+wing.plan.unit,wing.axis.get_rotation()+.32,2.8,15.)
	_go(a,y+10)
	assert(not wing.on_roof)
	for f in range(wing.floor_count,0,-1):
		_go(a,y+60)
		var b:=x+(24. if c else 11.)
		_go(b,y+60)
		_go(b,y+10)
		_go(a,y+10)
		if broken_route: return
		assert(wing.stair_stage==f*2-1)
		step_visits+=2
	_go(a,y+82)
	step_visits+=1
	assert(not wing.in_building)
	print("walked ",wing.building_id," from street to roof and back")


func _home(uid:int) -> void:
	var u:Dictionary=wing.units[uid]
	var p:Vector2=wing.local_at(u.door_pos)
	_go(p.x,wing.plan.depth+12.)
	assert(wing.active_unit_id==0 and wing.collides(u.door_pos,4.5))
	_door(u)
	var inside:Vector2=wing.world(p-Vector2(0,9))
	_walk(inside)
	if broken_route: return
	assert(wing.active_unit_id==uid and wing.active_room=="living",str(uid))
	assert(u.details.size()==1)
	count+=1
	rooms_seen+=1
	bed_types[u.layout.interiors.size()-3]=true
	var living:Vector2=wing._world_rect(false,u.layout.interiors.living).get_center()
	_route(u,living,"living")
	assert(game.player_pos.distance_to(living)<14.)
	var balcony:Rect2=wing._world_rect(false,u.layout.balcony.grow(-3))
	_route(u,balcony.get_center(),"living")
	assert(balcony.has_point(game.player_pos))
	if uid==101 and wing.plan.unit=="1":
		_settle()
		_apertures(u)
		assert(not game._world_view._is_misc_pickup_visible(u.loose[0],wing))
		await _shot("balcony",.32,4.4,10.)
	await _cabinet(u,"living")
	for rd in u.room_doors:
		var toward:=Vector2(wing.axis.y)*(1. if rd.room in ["kitchen","bath"] else -1.)
		var outside:Vector2=rd.door_pos-toward*9.
		_route(u,outside,"living")
		if broken_route: return
		assert(wing.active_room=="living" and wing.collides(rd.door_pos,4.5))
		var check_cell:bool=uid==101 and wing.plan.unit=="1" and rd.room=="master_bed"
		var before:Image=wing._mask(1).image if check_cell else null
		_door(rd)
		if check_cell:
			_settle()
			assert(before!=wing._mask(1).image)
			assert(game.light_probe.sample_occ(rd.door_pos)<.4)
			assert(not game._world_view._is_misc_pickup_visible(u.loose[0],wing))
			assert(not game._is_misc_pickup_hoverable(u.loose[0]))
		_walk(rd.door_pos+toward*8.)
		if broken_route: return
		assert(wing.active_room==rd.room,str([uid,wing.active_room,rd.room]))
		rooms_seen+=1
		if uid==101 and wing.plan.unit=="1":
			await _shot(rd.room,.38,5.,11.)
		if check_cell:
			_settle()
			_collect_cell(u)
			if not route.is_empty():
				game.set_process(true)
				for i in 42: await process_frame
				game.set_process(false)
				assert(game._flying_pickups.is_empty())
		await _cabinet(u,rd.room)
		_route(u,outside,"living")
		if broken_route: return
	if uid==101 and wing.plan.unit=="1":
		_route(u,living,"living")
		# Let the closing inventory spring release the camera before
		# comparing identical window projections across hours.
		if not route.is_empty():
			for i in 48:
				if game.hud.backpack.get_open_progress()<=.00001: break
				await process_frame
		await _shot("morning",2.88,4.1,9.)
		await _shot("living",2.88,4.1,11.8)
		await _shot("later",2.88,4.1,15.)
		await _shot("whole",-.13,2.55,12.,Vector2(-9,-32))
		await _shot("turn",2.12,4.,15.)
		await _shot("rain",2.88,4.1,16.,Vector2.ZERO,"rain")
		await _shot("night",2.88,4.1,22.)
	if u.floor==1: _move_set(u)
	_route(u,inside,"living")
	_go(p.x,wing.plan.depth+12.)
	assert(wing.active_unit_id==0)


func _move_set(u:Dictionary) -> void:
	var table:Dictionary=u.dining_table
	var location:Vector2=table.pos
	_route(u,location-wing.axis.y*14.,"living")
	var yaw:float=game._cam_angle
	game._cam_angle=0.
	_settle()
	var choice:Dictionary=wing.get_interactable_candidates(game.player_pos).filter(func(t):return is_same(t.ref,table))[0]
	var hit:=_hit(choice)
	assert(not hit.is_empty() and hit.kind=="apt_dining_table")
	game.do_interact(hit)
	assert(is_same(game._drag_table,table))
	for action in ["walk_left","walk_right","walk_up","walk_down"]:
		Input.action_press(action)
		for i in 5: game._tick_player(1./60.)
		Input.action_release(action)
		if table.pos.distance_to(location)>.6: break
	game._release_drag_table(false)
	assert(table.pos.distance_to(location)>.5 and not wing.collides_dining_table(table.pos,u.id))
	var key:String="house/"+wing.building_id+"/"+str(u.id)
	tables[key]=table.pos
	game._cam_angle=yaw


func _cabinet(u:Dictionary,key:String) -> void:
	for c:Dictionary in u.containers:
		if c.room!=key: continue
		_route(u,c.pos,key)
		assert(game.player_pos.distance_to(c.pos)<20.,str([u.id,key,c.pos,game.player_pos]))
		game._update_apartment(.5)
		var visible:bool=wing.get_interactable_candidates(game.player_pos).any(func(t):return is_same(t.ref,c) and t.in_range)
		assert(visible)
		if u.floor==1:
			_settle()
			var choice:Dictionary=wing.get_interactable_candidates(game.player_pos).filter(func(t):return is_same(t.ref,c))[0]
			var hit:=_hit(choice)
			assert(not hit.is_empty(),"Cannot touch "+c.id)
			if wing.building_id=="east_four" and u.id==101:
				game.do_interact(hit)
				assert(c.searched_world and game.hud.backpack.is_open and is_same(game.hud.backpack.active_container,c))
				game.hud.backpack.close_bag()
				assert(not game.hud.backpack.is_open)
		checked_cabinets+=1


func _shot(label:String,yaw:float,zoom:float,time:float,offset:=Vector2.ZERO,sky:="clear") -> void:
	if route.is_empty(): return
	game._cam_angle=yaw
	game._cam_zoom=zoom
	game._zoom_goal=zoom
	game._hour=time
	game.hand.climate.set_weather(game,sky,1.,true)
	game._update_lighting()
	for i in 5:
		game._update_apartment(.35)
		game._tick_camera(.35)
		game._camera.position+=offset
		game._cam_pos=game._camera.position
		game._camera.force_update_scroll()
		game._render_frame()
		await process_frame
	await RenderingServer.frame_post_draw
	if label=="morning": living_camera=game._camera.get_canvas_transform()
	if label in ["living","later","rain","night"]:
		assert(living_camera.is_equal_approx(game._camera.get_canvas_transform()),"Camera drift "+label)
	var path:="res://audit/"+route+"_house_"+label+".png"
	assert(root.get_texture().get_image().save_png(path)==OK)
	print("View ",label," ",game.player_pos," z ",wing.player_z," angle ",game._cam_angle," zoom ",game._cam_zoom)
	shot_count+=1
	if measure and label in ["facade","entrance","stairs1","living","deck1"]: await _measure(label)
	game._hour=13.
	game.hand.climate.set_weather(game,"clear",0.,true)
	game._update_lighting()

# Estimate the true frame cost with the game loop, inventory HUD and effects
# enabled. The five setup views above use separate still-frame camera offsets.
func _measure(label:String) -> void:
	game.hud.show()
	game._dbg_time_label.get_parent().get_parent().show()
	game.set_process(true)
	for i in 30: await process_frame
	var prev:=Time.get_ticks_usec()
	for i in 120:
		await process_frame
		var stamp:=Time.get_ticks_usec()
		measure.store_line("%s,%d,%d,%d,%d"%[label,i,stamp-prev,game._draw_items.size(),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		prev=stamp
	measure.flush()
	if label=="deck1":
		var r=game._renderer
		assert(r._deck_node.visible)
		var first:=_cached_entries(r)
		var stamp:int=r._static_sig
		for i in 6: await process_frame
		if stamp==r._static_sig:
			assert(first==_cached_entries(r),"Growing slice buckets below the roof")
		print("PASS roof replay ",first," cached slices, ",_cached_entries(r)," after six frames")
	game.set_process(false)
	game.hud.hide()
	game._dbg_time_label.get_parent().get_parent().hide()


func _cached_entries(r) -> int:
	var n:=0
	for i in range(r._upper_bin,r._deck_bin): n+=r._z_buckets[i].size()
	return n
