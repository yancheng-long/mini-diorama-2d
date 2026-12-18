extends SceneTree
## Test the real collision index on both sides of each region seam.
const R:=preload("res://scripts/city_rules.gd")
const S:=preload("res://scripts/hand/stock.gd")
const A:=preload("res://scripts/hand/assembly.gd")
var game
var blocked:={}
var checks:=0
var conflicts:=[]
var solids:={}

func _initialize() -> void: call_deferred("_run")


func _record(id:String,rect:Rect2) -> void:
	for prev:String in solids:
		var shared:Rect2=rect.intersection(solids[prev])
		if minf(shared.size.x,shared.size.y)>.5:
			conflicts.append([prev,solids[prev].get_center(),id,rect.get_center(),shared.size])
	solids[id]=rect


func _footprints(d:Dictionary) -> void:
	for h in d.part.apartments: _record(h.building_id,h.bounds)
	for sh in d.part.enterable_shops:
		print(sh.id," door ",sh.door_center)
		for i in sh.footprint.size(): _record(sh.id+str(i),sh.footprint[i])
	for p in d.spec.get("objects",[]):
		if not p.has("asset") or not p.get("solid",true): continue
		var frame:Transform2D=d.frames[p.id]
		if p.asset.begins_with("world/"):
			assert(not game.world.collides(frame.origin,1.),p.id)
			continue
		if "/" in p.asset:
			var pack:=S.pieces(p.asset,int(p.get("row",0)))
			var dims:=S.span(pack.body,frame.get_rotation())
			var pillars:=S.supports(pack,frame)
			for i in pillars.size(): _record(p.id+str(i),pillars[i])
			if dims.x>0 and dims.y>0: _record(p.id,Rect2(frame.origin-dims*.5,dims))
		else:
			_record(p.id,WorldPropCatalog.make_prop_bundle(p.asset,frame.origin,frame.get_rotation()).collider)
	for npc in game.npc_manager.npcs:
		if d.area.has_point(npc.pos): _record(npc.id,Rect2(npc.pos-Vector2.ONE*npc.radius,Vector2.ONE*2.*npc.radius))
	for i in d.spec.get("barriers",[]).size():
		_record(d.spec.id+"_"+str(i),A.bounds(d.spec.barriers[i]))


func _sweep(label:String,start:Vector2,end:Vector2) -> void:
	var v:=(end-start).normalized()
	var count:=ceili(start.distance_to(end)/3.)
	var w:WorldData=game.world
	for i in count+1:
		var location:=start.lerp(end,float(i)/count)
		game.hand.tick(game,location)
		checks+=1
		if game.rv._hits_world(location,v.angle(),w): blocked[label+" RV"]=location
		for side:int in [-1,0,1]:
			var test:=location+v.orthogonal()*side*(R.MIN_CLEAR*.5-.25)
			if w.collides(test,.2) or w.chunks.apartment_at(test)!=null:
				blocked[label]=test


func _run() -> void:
	assert("--no-save" in OS.get_cmdline_user_args())
	change_scene_to_file("res://levels/courtyard.tscn")
	await scene_changed
	game=current_scene
	game.set_process(false)
	await process_frame
	var hand=game.hand
	var w:WorldData=game.world
	assert(not w.collides(game.player_pos,4.5))
	assert(not game.rv._hits_world(game.rv.pos,game.rv.angle,w))
	for c in w.searchable_containers: print("case ",c.id," ",c.pos)
	for x in [0,-1100,1100]:
		hand.tick(game,Vector2(x,0),true)
		var d:Dictionary=hand.active["compound" if x==0 else ("west" if x<0 else "east")]
		_footprints(d)
	for road in hand.ground_spec.layers:
		if not road.has("lanes"): continue
		var r:=A.bounds(road.rect)
		var axis:=Vector2.RIGHT if road.axis=="x" else Vector2.DOWN
		var lane_width:float=absf(r.size.dot(axis.orthogonal()))/road.lanes
		assert(lane_width>=R.MIN_CLEAR)
		var extent:=axis*(r.size.dot(axis)/2.-72.)
		for i in int(road.lanes):
			var offset:float=lane_width*(i+.5-road.lanes*.5)
			var mid:=r.get_center()+axis.orthogonal()*offset
			var direction:=extent if i==0 else -extent
			_sweep(road.id+str(i),mid-direction,mid+direction)
	for x in [-1459,1473]:
		hand.tick(game,Vector2(signi(x)*1400,0),true)
		assert(w.collides(Vector2(x,0),4.5))
	hand.tick(game,Vector2(610,376),true)
	for x in [504,555,685,730]:
		assert(w.collides(Vector2(x,511),4.5)==(x<542 or x>=698))
	for grade in hand.ground_spec.relief:
		var r:=A.bounds(grade.rect)
		var v:=Vector2.RIGHT if grade.get("axis","y")=="x" else Vector2.DOWN
		for t in [.001,.25,.5,.75,.999]:
			var point:Vector2=r.get_center()+v*(t-.5)*r.size.dot(v)
			var z:float=w.terrain.get_elevation(point)
			assert(absf(z-lerpf(grade.z[0],grade.z[1],t))<.01)
			for yaw in [-1.2,0.,.73,2.45]:
				for d in hand.active.values():
					hand.Ground.project(d,yaw)
					for part in d.relief:
						if not part.rect.has_point(point): continue
						var screen:Vector2=part.sprite.transform*(point-part.rect.position)
						assert(screen.distance_to(point+Vector2.UP.rotated(yaw)*z)<.002)
	for pair in conflicts: print("shared ",pair)
	print("solids ",solids.size()," intersections ",conflicts.size()," blocked ",blocked)
	assert(blocked.is_empty() and conflicts.is_empty())
	print("PASS authored site ",checks," RV samples, relief, bridge, boundaries and solid placements")
	quit()
