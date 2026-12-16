extends SceneTree

const R := preload("res://scripts/city_rules.gd")
var checks:=0
var kinds:={}
var game
var blocked:={}
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	game=load("res://main.tscn").instantiate()
	game.chunk_store.set_world_seed(230)
	root.add_child(game)
	current_scene=game
	game.set_process(false)
	game.city_stream.tick(game,Vector2.ZERO,true)
	for axis:Vector2 in [Vector2.RIGHT,Vector2.DOWN]:
		var reach:=660 if axis==Vector2.RIGHT else 422
		for side:int in [-1,1]:
			var off:=axis.orthogonal()*side*R.MAIN_HALF*.5
			_sweep("main",off-axis*reach,off+axis*reach)
	for side:int in [-1,1]:
		var y:=R.BRIDGE_Y+side*R.MAIN_HALF*.5
		game.rv.road_layer=1
		_sweep("bridge",Vector2(-515,y),Vector2(515,y))
	game.rv.road_layer=0
	for road in game.world.south_block.roads.slice(1):
		_sweep("loop",Vector2(road.a),Vector2(road.b))
	for target in [Vector2(1450,280),Vector2(-1900,-900),Vector2(2100,2300),Vector2(3800,-820)]:
		game.city_stream.tick(game,target,true)
		var coords:Array=game.city_stream.active.keys()
		for coord in coords:
			var cell:=preload("res://scripts/city_plan.gd").cell(game.chunk_store,coord,true)
			game.city_stream.tick(game,Vector2(cell.blocks[0].bounds.get_center()),true)
			var d:Dictionary=game.city_stream.active[coord]
			for drive in d.access:
				assert(drive.size.y>=R.MIN_CLEAR)
				var p:=Vector2(drive.get_center())
				_sweep("drive",p-Vector2(27,0),p+Vector2(27,0))
			for r in d.roads:
				if r.lanes==0: continue
				var direct:=Vector2(r.b-r.a).normalized()
				for lane:int in r.centers:
					var off:=direct.orthogonal()*lane
					_sweep(r.kind,Vector2(r.a)+off,Vector2(r.b)+off)
		await process_frame
	print("road checks ",checks," ",kinds," blocked ",blocked)
	assert(blocked.is_empty())
	assert(kinds.has("one_way") and kinds.has("collector") and kinds.has("avenue") and kinds.has("drive"))
	print("PASS RV lane clearance")
	quit()

func _sweep(kind:String,a:Vector2,b:Vector2) -> void:
	kinds[kind]=true
	var axis:=(b-a).normalized()
	var count:=ceili(a.distance_to(b)/6.)
	for i in count+1:
		var pos:=a.lerp(b,float(i)/count)
		checks+=1
		if game.rv._hits_world(pos,axis.angle(),game.world):
			blocked[kind+" hull"]=pos
		for side:int in [-1,0,1]:
			var point:=pos+axis.orthogonal()*side*(R.MIN_CLEAR*.5-.25)
			if game.world.collides(point,.2,game.rv.road_layer) or (game.rv.road_layer==0 and game.world.chunks.apartment_at(point)!=null):
				blocked[kind]=point
