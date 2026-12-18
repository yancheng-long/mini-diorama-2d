extends "res://tools/verify_lane.gd"
# Walk outdoor paths with a real radius, then reuse the district harness for
# door hits, stairs, room visibility, containers, lighting and roof access.
const OUTSIDE:=Rect2i(-645,-375,1148,575)
var nav:=AStarGrid2D.new()

func _grid() -> void:
	nav.region=OUTSIDE
	nav.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER
	nav.update()
	for b in game.world.apartments:
		nav.fill_solid_region(Rect2i(b.bounds.grow(6)))
	for area:Rect2 in game.world.colliders:
		nav.fill_solid_region(Rect2i(area.grow(6)))
	for sh in game.world.enterable_shops:
		nav.fill_solid_region(Rect2i(sh.corner-Vector2(6,6),Vector2(sh.size)+Vector2(12,12)))


func _street(target:Vector2) -> void:
	var from:=Vector2i(game.player_pos.round())
	var to:=Vector2i(target.round())
	assert(not nav.is_point_solid(from),"Street start "+str(from))
	assert(not nav.is_point_solid(to),"Street goal "+str(to))
	var path:=nav.get_id_path(from,to)
	assert(not path.is_empty(),"No pedestrian route from %s to %s"%[from,to])
	for i in path.size():
		if i==0 or i==path.size()-1 or path[i]-path[i-1]!=path[i+1]-path[i]:
			_walk(path[i])
	assert(not broken_route and target.distance_to(game.player_pos)<1.)


func _select(kind:String,ref,pos:Vector2,n:int,z:=0.,spacing:=1.) -> Dictionary:
	game._tick_camera(.5)
	game._render_frame()
	var hit:=_projected_hit({"kind":kind,"ref":ref,"pos":pos,"slices":n,"z_offset":z,"spacing_mul":spacing})
	assert(not hit.is_empty(),"%s at %s from %s"%[kind,pos,game.player_pos])
	game.do_interact(hit)
	game._hovered_interact={}
	return hit


func _search(crate:Dictionary) -> void:
	_select("container",crate,crate.pos,crate.world_slices)
	assert(crate.searched_world and game.hud.backpack.is_open)
	assert(is_same(game.hud.backpack.active_container,crate))
	assert(not crate.zones[0].items.is_empty())
	game.hud.backpack.close_bag()


func _camp() -> void:
	var checks_before:=hit_checks
	var w:WorldData=game.world
	_street(Vector2(49,40))
	var item:Dictionary=w.misc_pickups.filter(func(o):return o.get("placement")=="water_left")[0]
	_select("misc_pickup",item,item.pos,ItemCatalog.world_slices(item.kind))
	assert(item.collected)
	for i in game.npc_manager.npcs.size():
		var npc:MerchantNpc=game.npc_manager.npcs[i]
		_street([Vector2(55,40),Vector2(116,38)][i])
		_select("npc_merchant",npc,npc.pos,24,npc.climb_z,npc.height_scale)
		assert(game._active_search.get("ref")==npc)
		game._active_search={}
		game._open_merchant_trade_now(npc)
		assert(game.hud.merchant_trade.is_open)
		if npc.mode==MerchantNpc.TradeMode.SELL:
			assert(game.hud.backpack.active_container.zones[0].items.size()==3)
		game._on_merchant_trade_cancelled()
		assert(game._trade_phase.is_empty() and not game.hud.backpack.is_open)
	for i in [1,2]:
		_street([Vector2.ZERO,Vector2(155,66),Vector2(182,67)][i])
		_search(w.searchable_containers[i])
	var shop:EnterableShop=w.enterable_shops[0]
	_street(shop.door_center+Vector2(0,20))
	assert(not shop.door_open)
	_select("shop_door",shop,shop.door_center,EnterableShop.DOOR_SLICES)
	assert(shop.door_open)
	shop.tick(.5,game.player_pos)
	_walk(shop.door_center+Vector2(0,-40))
	assert(shop.contains_point(game.player_pos))
	shop.tick(.5,game.player_pos)
	_search(w.searchable_containers[0])
	_walk(shop.door_center+Vector2(0,20))
	assert(not broken_route and not shop.contains_point(game.player_pos))
	assert(hit_checks==checks_before+7)
	print("PASS trade opening and rollback, pickup, hardware store, two supplies and cashier")


func _run() -> void:
	assert("--no-save" in OS.get_cmdline_user_args())
	game=load("res://levels/courtyard.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	game.set_process(false)
	await process_frame
	game._hour=12.
	game._update_lighting()
	assert(game.world.apartments.size()==3)
	assert(game.npc_manager.npcs.size()==2)
	assert(game.world.enterable_shops.size()==1 and game.world.searchable_containers.size()==3)
	for npc in game.npc_manager.npcs:
		assert(not game.world.collides(npc.pos,npc.radius),npc.id)
	_grid()
	var homes:=0
	for h in game.world.apartments:
		block=h
		homes+=block.units.size()
		print("Walk ",h.building_id," ",h.units.size())
		_street(h.origin+Vector2(-9,113))
		_tour_residence()
		assert(not broken_route and not block.in_building)
	assert(seen.size()==homes*5 and hit_checks==homes*10)
	_camp()
	_street(Vector2(15,156))
	_street(Vector2(27,26))
	print("PASS authored tour ",homes," flats ",seen.size()," searches ",hit_checks," hits ",moved," movement steps")
	quit()
