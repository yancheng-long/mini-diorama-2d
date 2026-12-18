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


# Broad phase overlaps are legal near the empty corners of a turned box.
# On each local axis the original 0.5 tolerance still applies.
func _record(id:String,rect:Rect2,frame:=Transform2D.IDENTITY) -> void:
	if is_zero_approx(frame.x.x) or is_zero_approx(frame.x.y):
		frame.x=frame.x.round()
		frame.y=frame.y.round()
	var center:=frame*rect.get_center()
	var x:=frame.x*rect.size.x*.5
	var y:=frame.y*rect.size.y*.5
	var bounds:=frame*rect
	for prev:String in solids:
		var other:Dictionary=solids[prev]
		if not bounds.intersects(other.bounds): continue
		var gap:=center-Vector2(other.center)
		var overlap:=INF
		for axis:Vector2 in [frame.x,frame.y,other.frame.x,other.frame.y]:
			var reach:=absf(x.dot(axis))+absf(y.dot(axis))+absf(axis.dot(other.x))+absf(axis.dot(other.y))
			overlap=minf(overlap,reach-absf(gap.dot(axis)))
		if overlap>.5:
			conflicts.append([prev,other.center,id,center,overlap])
	solids[id]={"center":center,"bounds":bounds,"x":x,"y":y,"frame":frame}


# Check each authored room against the same rotated shapes used in play.
# Door leaves sweep through free space even though open doors are passable.
func _room_clearance(h:LaneResidence,u:Dictionary) -> void:
	var outside:=solids
	solids={}
	var items:Array=h._unit_colliders_cache[u.id]
	var walls:int=h._unit_wall_colliders_cache[u.id].size()
	for i in range(walls,items.size()):
		_record("fixture "+str(i-walls),items[i])
	for i in u.tilted.size():
		var ob:Dictionary=u.tilted[i]
		_record("tilt "+str(i),ob.shape,ob.frame)
	var t:Dictionary=u.dining_table
	_record("table",Rect2(t.pos-t.half,t.half*2.))
	assert(not h.collides_dining_table(t.pos,u.id))
	for item in u.loose:
		var art:=RvSystem.pickup_visual(item.kind)
		var size:=Vector2(art.tex.get_width()/art.slices,art.tex.get_height())
		_record(item.placement,Rect2(item.pos-size*.5,size))
	for i in walls:
		_record("wall",items[i])
		solids.erase("wall")
	for rd:Dictionary in u.room_doors+[u]:
		var main:=is_same(u,rd)
		var radius:=7.5 if main else 6.5
		var rest:=float(rd.get("angle0",0.))
		var turn:=float(rd.get("swing",-1.65 if u.is_east else 1.65))
		var hinge:Vector2=rd.pos-Vector2(0,radius).rotated(rest)
		var name_:=str(rd.get("room","front"))+" door"
		var before:=conflicts.size()
		for step in 33:
			var angle:=rest+turn*step/32.
			_record(name_,Rect2(-1,0,2,radius*2),Transform2D(angle,hinge))
			solids.erase(name_)
			if conflicts.size()>before: break
	print(h.building_id,"/",u.id," solids ",solids.size()," doors ",u.room_doors.size()+1)
	solids=outside


func _footprints(d:Dictionary) -> void:
	for h in d.part.apartments:
		var n:=0
		for piece:Rect2 in h.footprint_parts():
			_record(h.building_id+"#"+str(n),piece)
			n+=1
		for u in h.units.values():
			if u.has("locations"): _room_clearance(h,u)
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
			var boxes:=S.contacts(pack)
			for i in boxes.size(): _record(p.id+"#"+str(i),boxes[i],frame)
		else:
			_record(p.id,S.prop_contact(WorldPropCatalog.get_catalog()[p.asset]),frame)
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
