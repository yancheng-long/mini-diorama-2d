extends RefCounted

## The manual route replaces the source of city cells. WorldData, the
## chunk indices, interactive objects, stack renderer and camera are shared.
const Assembly := preload("res://scripts/hand/assembly.gd")
const Ground := preload("res://scripts/hand/ground.gd")
const Progress := preload("res://scripts/hand/level_state.gd")
const Tables := preload("res://scripts/city_stream.gd").TABLES
const REACH := 552.0
const ArcadeSection:=preload("res://scripts/residence/section.gd")
var data := {}
var active := {}
var ground_spec:Dictionary = {}
var _yaw:=INF
var progress := Progress.new()
var discovery := preload("res://scripts/hand/room_discovery.gd").new()
var climate := preload("res://scripts/hand/climate.gd").new()
var vacant := ApartmentBuildingSystem.new()
var _last := Vector2.INF
var _dir := ""
var _save_elapsed := 0.0


func setup(game,path:String) -> void:
	_dir = path.get_base_dir()
	data = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert(data.format==1 and String(data.id).is_valid_identifier())
	var w:WorldData = game.world
	w.authored = true
	game._renderer.hand_surface = true
	discovery.bind(game._renderer)
	if data.has("terrain"): ground_spec=Ground.configure(game,_dir.path_join(data.terrain))
	var size := Vector2.ZERO
	for spec in data.regions:
		var r := Assembly.bounds(spec.rect)
		size = size.max(r.position.abs()).max(r.end.abs())
	w.world_half_w = size.x
	w.world_half_h = size.y
	# Outside any house the actor uses an inert context, never an invisible
	# legacy building with a real entry, collision volume, roof or Z offset.
	vacant.bounds = Rect2(Vector2(-1e8,-1e8),Vector2.ZERO)
	vacant.building_id = ""
	game.apt = vacant
	var start:=data
	if data.has("east_court") and OS.get_cmdline_user_args().has("--east-court"):
		start=data.east_court
	game.player_pos = Assembly.point(start.spawn)
	game.rv.pos = Assembly.point(data.rv)
	game.rv.angle = deg_to_rad(data.get("rv_angle",0))
	if start.has("view"):
		game._cam_angle = float(start.view[0])
		game._zoom_goal = float(start.view[1])
		game._cam_zoom = game._zoom_goal
		game._hour = float(start.view[2])
	progress.open(data.id,game.chunk_store,data.get("persist",true) and not OS.get_cmdline_user_args().has("--no-save"))
	progress.restore_drops(w)


func _activate(game,slot:Dictionary,area:Rect2) -> Dictionary:
	var spec := slot.duplicate(true)
	if slot.has("file"):
		var region:Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_dir.path_join(slot.file)))
		assert(region.id==slot.id, "区域 ID 不匹配")
		spec.merge(region,true)
	var d := {"spec":spec, "area":area, "part":WorldData.new(), "root":Node2D.new()}
	d.part.authored = true
	game.add_child(d.root)
	Ground.mount(game,d,_dir,ground_spec)
	Assembly.objects(d)
	for shop in d.part.enterable_shops:
		var floor_piece:Sprite2D = game.city_stream._sprite(game,d,shop.floor_tex,shop.center,-90)
		floor_piece.vframes = shop.floor_rows
		floor_piece.frame = shop.finish_row
	progress.bind(d)
	return d


func _bind(game) -> void:
	discovery.clear()
	var w:WorldData = game.world
	for field in Tables:
		w.get(field).clear()
	# User drops survive the rebind. Site pickups follow their region and
	# are reattached by stable ID, including any previous collected flag.
	w.misc_pickups.assign(w.misc_pickups.filter(func(mp): return not mp.has("placement")))
	w.ready_districts.clear()
	w.colliders.clear()
	w.lamp_angles.clear()
	w.lamp_heads.clear()
	w.locked_doors.clear()
	w.trapped_lobbies.clear()
	w.chunks.reset_stream()
	# Stable file order irrespective of the side from which a region was entered.
	for slot in data.regions:
		if not active.has(slot.id): continue
		var d:Dictionary = active[slot.id]
		var p:WorldData = d.part
		w.ready_districts.append(d.area)
		w.colliders.append_array(p.colliders)
		w.misc_pickups.append_array(p.misc_pickups)
		w.chunks.attach_stream(p,w.searchable_containers.size())
		for field in Tables:
			w.get(field).append_array(p.get(field))
		w.lamp_angles.merge(p.lamp_angles)
		w.lamp_heads.merge(p.lamp_heads)
		for door in p.locked_doors:
			var copy:Dictionary = door.duplicate()
			if int(copy.get("lobby_idx",-1))>=0: copy.lobby_idx+=w.trapped_lobbies.size()
			w.locked_doors.append(copy)
		w.trapped_lobbies.append_array(p.trapped_lobbies)
	if not w.apartments.has(game.apt):
		game.apt = vacant
		game.crowd._apt = vacant
	game._renderer.bind_district(w)


func tick(game,point:Vector2,force:=false) -> void:
	if not force and point.distance_squared_to(_last)<256: return
	_last = point
	var changed := false
	for slot in data.regions:
		var r := Assembly.bounds(slot.rect)
		var resident := active.has(slot.id)
		var wanted := r.grow(REACH + (64 if resident else 0)).has_point(point)
		if resident == wanted: continue
		changed = true
		if wanted:
			active[slot.id] = _activate(game,slot,r)
		else:
			var old:Dictionary = active[slot.id]
			progress.capture(old)
			old.root.queue_free()
			active.erase(slot.id)
	if changed:
		_bind(game)


# The active block already cuts its own roof. For a different building,
# project each storey towards the occupied floor and cut only those that
# cross the indoor view. Keep the cached exterior and physical walls intact.
func draw_home(game,block:LaneResidence,items:Array[Dictionary],spacing:float) -> void:
	var down:=Vector2.DOWN.rotated(game._cam_angle)
	var start:=items.size()
	if block==game.apt: block.wall_view=down
	block.append_draw_items(items,spacing,game._hovered_interact,game._active_search)
	if block==game.apt: return
	var delta:=block.bounds.get_center()-Vector2(game.player_pos)
	var half:=block.bounds.size*.5
	# Separating axes for the building footprint swept up the screen.
	var side:=down.orthogonal()
	var across:=absf(delta.dot(side))-half.dot(side.abs())
	if across>=36.: return
	for i in range(start,items.size()):
		var part:=items[i]
		var reach:float=part.z_offset+(part.slices-1)*spacing*part.spacing_mul-game.apt.player_z
		if reach<=0.: continue
		var mid:=down*(reach*.5)
		var gap:Vector2=(delta-mid).abs()-half-mid.abs()
		var alpha:=smoothstep(17.,36.,maxf(across,maxf(gap.x,gap.y)))
		if alpha>=1.: continue
		items[i]=part.duplicate(false)
		items[i].erase("static_slab")
		items[i].erase("slice_run")
		items[i].opacity*=alpha


func frame(game,dt:float) -> void:
	climate.tick(game,dt)
	if ground_spec.is_empty(): return
	game._ground_mat.set_shader_parameter("u_weather_time",game._weather_time)
	if _yaw!=game._cam_angle:
		_yaw=game._cam_angle
		for d in active.values(): Ground.project(d,_yaw)


func autosave(game,delta:float) -> void:
	_save_elapsed += delta
	if _save_elapsed >= 30.0:
		_save_elapsed = 0
		save(game)


func survivors(game) -> void:
	Progress.Carry.restore(game)
	for data_ in data.get("residents",[]):
		var npc:=MerchantNpc.make_seller() if data_.trade=="sell" else MerchantNpc.new()
		npc.id=data_.id
		npc.display_name=data_.name
		npc.outfit_idx=int(data_.outfit)
		npc.tex=WorldData.TEX_OUTFITS[npc.outfit_idx]
		npc.pos=Assembly.point(data_.pos)
		npc.home_rect=Rect2(npc.pos-Vector2(4,3),Vector2(8,6))
		npc.hide_spot=npc.pos
		npc.can_move=false
		npc.can_hide=false
		npc.angle=deg_to_rad(data_.get("angle",90))
		if data_.has("stock"): npc.stock_items.assign(data_.stock)
		var past:Dictionary=game.chunk_store.get_delta("resident/"+npc.id)
		npc.has_traded=past.get("traded",false)
		npc.alive=past.get("alive",true)
		game.npc_manager.spawn(npc)


func save(game) -> bool:
	if not progress.writable or not Progress.Carry.capture(game): return false
	for npc in game.npc_manager.npcs:
		if npc is MerchantNpc:
			var key:String="resident/"+npc.id
			if npc.has_traded or not npc.alive:
				game.chunk_store.record_delta(key,"traded",npc.has_traded)
				game.chunk_store.record_delta(key,"alive",npc.alive)
			else: game.chunk_store.clear_delta(key)
	return progress.save(game.world,active)


func lights(game,items:Array[Dictionary],points:Array[Dictionary],glows:Array[Dictionary]) -> void:
	# A single local lamp follows the occupied floor. It cannot illuminate
	# the same room on six storeys or consume six slots in the light budget.
	var block=game.apt
	if block is ArcadeSection and block.active_unit_id>0 and game._night_mix>.01:
		var u:Dictionary=block.units[block.active_unit_id]
		if u.powered:
			var pos:Vector2=block.world(u.lamp+Vector2(u.lamp_dir*3.,0.))
			var z:float=block.floor_z_height(u.floor,game._renderer.layer_spacing)+block.slice_step(game._renderer.layer_spacing)*20.
			points.append({"pos":pos,"z":z,"radius":64.,"color":Color("ffbc76")*(game._night_mix*1.43),
				"cone_cos":-1.,"dir":Vector2.RIGHT})
	var now:float=game._weather_time
	var center:Vector2=game._renderer.view_center
	var reach:float=game._renderer.view_radius()+155.
	for d in active.values():
		for fx in d.effects:
			if center.distance_to(fx.item.pos)>reach: continue
			fx.item.row=int(now*fx.fps)%int(fx.item.rows)
			items.append(fx.item)
		for em in d.emitters:
			if center.distance_to(em.pos)>reach: continue
			var level:=lerpf(em.sun,1.,game._night_mix)
			if em.flicker: level*=.94+.094*sin(7.9*now)+.055*cos(13.3*now)
			if level<.01: continue
			var tint:Color=em.rgb*level
			points.append({"pos":em.pos,"z":em.z,"radius":em.radius,"color":tint,
				"cone_cos":-1.,"dir":Vector2.RIGHT})
			tint.a=minf(.35,level*.28)
			glows.append({"pos":em.pos,"z":em.z,"radius":em.radius*.28,"rot":0.,"scale":Vector2.ONE,"color":tint})
