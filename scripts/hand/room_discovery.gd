extends RefCounted
## Local to an authored flat. The caller supplies a simulated tick and cursor.
## The registry and world own the items. No reference survives a room change.
const Rules:=preload("res://scripts/hand/interaction_rules.gd")
const Reveal:=preload("res://scripts/hand/reveal.gd")
const Ink:=preload("res://scripts/hand/discovery_ink.gd")
const REACH:=44.
const NEAR:=56.
const PITCH:=[.93,1.,1.06,1.12,1.19]
var ink:Ink
var next_target:=false
var _unit:Dictionary={}
var _room:=""
var _observe:=0.
var _states:Array[Dictionary]=[]
var _selected:Dictionary={}
var _swept:=Vector2.INF
var _quiet:=0.
var _chain:=0


func bind(renderer:StackRenderer2D) -> void:
	ink=Ink.new()
	renderer.add_child(ink)


func applies(apt:ApartmentBuildingSystem) -> bool:
	return apt.in_building and not apt.on_roof and apt is LaneResidence and apt.active_unit_id>0 \
		and apt.units.get(apt.active_unit_id,{}).has("details")


func clear() -> void:
	next_target=false
	if _unit.is_empty(): return
	_unit={}
	_room=""
	_states.clear()
	_selected={}
	_observe=0.
	_quiet=0.
	_swept=Vector2.INF
	if is_instance_valid(ink): ink.submit([])


func _allowed(game) -> bool:
	return not (game._dead or game.rv.driving or game._camera_input_locked() or game.combat.axe_charging \
		or game._hitstop>0. or game._held or game._tt_place_hold_t>0. or game.combat.axe_auto_release \
		or not game.hud.backpack._dragging.is_empty() or not game.hud.backpack._scoop_items.is_empty())


func _visible(game,pos:Vector2) -> bool:
	return game.apt._has_unit_wall_los(_unit.id,game.player_pos,pos) and game._has_line_of_sight(game.player_pos,pos)


func _in_room(game,mp:Dictionary) -> bool:
	return not mp.collected and mp.get("apt_unit",0)==_unit.id and mp.get("apt_floor",0)==_unit.floor \
		and mp.get("apt_room","")==_room and game._is_misc_pickup_hoverable(mp) \
		and game._world_view._is_misc_pickup_visible(mp,game.apt) and _visible(game,mp.pos)


# A click can arrive between frames, e.g. after opening a bag or crossing a threshold.
func can_commit(game,target:Dictionary) -> bool:
	if not applies(game.apt) or not _allowed(game) or not target.in_range: return false
	if not is_same(_unit,game.apt.units[game.apt.active_unit_id]) or _room!=game.apt.active_room: return false
	if target.kind=="misc_pickup":
		return game.player_pos.distance_to(target.ref.pos)<=REACH and _in_room(game,target.ref) \
			and game.world.misc_pickups.any(func(obj):return is_same(obj,target.ref))
	for candidate in game.apt.get_interactable_candidates(game.player_pos,game._renderer.layer_spacing):
		if is_same(candidate.ref,target.ref): return candidate.in_range
	return false


func _pickup_targets(game,targets:Array[Dictionary]) -> void:
	# This is the same resident list used for dropped items. Player drops
	# intentionally need not have blueprint IDs. Don't key them by slot or type.
	for mp:Dictionary in game.world.misc_pickups:
		if not _in_room(game,mp): continue
		var visual:=RvSystem.pickup_visual(mp.kind)
		var stack:=WorldData._make_item(visual.tex,visual.slices,1,0,mp.pos,.2,0)
		stack.scale=game._world_view.pickup_scale("misc_pickup",mp)
		stack.z_offset=mp.z_offset
		var spec:=ItemCatalog.spec(visual.id)
		var tokens:Array=spec.get("tags",[]).duplicate()
		var traits:=Rules.item(visual.id)
		tokens.append_array([visual.id,traits.kind])
		tokens.append_array(traits.abilities)
		var hover:={"kind":"misc_pickup","ref":mp,"pos":mp.pos,"name":visual.name,"action":"拾取",
			"top_z":float(mp.z_offset)+5.,"in_range":game.player_pos.distance_to(mp.pos)<=REACH,"discovered":true}
		targets.append({"kind":"loot","ref":mp,"stack":stack,"tokens":tokens,"rarity":spec.get("rarity",""),
			"hover":hover,"active":true,"priority":0,"height":visual.slices})


func _detail_targets(game,targets:Array[Dictionary],profile:Dictionary) -> void:
	var apt:LaneResidence=game.apt
	var spacing:float=game._renderer.layer_spacing
	var z:=apt.floor_z_height(_unit.floor,spacing)
	for detail:Dictionary in _unit.details:
		var rule:Dictionary=detail.interaction
		if detail.room!=_room or detail.get("collected",false): continue
		# Only active ambient groups can settle on hover. Equipment keeps its own actions.
		var sweep:bool=rule.kind=="ambient"
		if not sweep and (rule.kind not in ["device","furniture"] or rule.kind not in profile.get("categories",[])): continue
		var stack:=apt.detail_stack(_unit,detail,z,apt.slice_step(spacing))
		if stack.is_empty() or stack.opacity<.35 or not _visible(game,stack.pos): continue
		var tokens:Array=rule.abilities.duplicate()
		tokens.append(detail.asset)
		# A mat cannot be collected through a cabinet or a door. Items on a
		# tabletop still take priority over the supporting surface.
		var priority:=3 if detail.on_floor else 1
		targets.append({"kind":rule.kind,"ref":detail,"stack":stack,"tokens":tokens,"rarity":"",
			"hover":{},"active":sweep,"priority":priority,"height":detail.height})


func _fixture_targets(game,targets:Array[Dictionary]) -> void:
	for c:Dictionary in game.apt.get_interactable_candidates(game.player_pos,game._renderer.layer_spacing):
		var kind:String={"container":"container","apt_dining_table":"furniture"}.get(c.kind,"door")
		var stack:=WorldData._make_item(c.tex,c.slices,1,0,c.pos,c.rot,0)
		stack.spacing_mul=c.spacing_mul
		stack.z_offset=c.z_offset
		var hover:={"kind":c.kind,"ref":c.ref,"name":c.get("name",c.get("label","")),"action":c.get("action","交互"),
			"in_range":c.in_range,"pos":c.interact_pos,"top_z":float(c.z_offset)+18.,"discovered":true}
		var tokens:=[]
		if kind!="door":
			var type:String="table" if kind=="furniture" else c.ref.fixture_id
			tokens=Rules.furniture(type).abilities.duplicate()
			tokens.append(type)
		targets.append({"kind":kind,"ref":c.ref,"stack":stack,"tokens":tokens,"rarity":"",
			"hover":hover,"active":true,"priority":2,"height":c.slices})


func _hit(game,stack:Dictionary,mouse:Vector2) -> bool:
	return game._mouse_in_stack(mouse,stack.pos,stack.rot,stack.tex,stack.slices,stack.scale,stack.spacing_mul,
		stack.z_offset,0.,Vector2.ZERO,stack.rows,stack.row,stack.get("sub_rect",Rect2()))


func _collect(game,t:Dictionary) -> void:
	var source:Dictionary=t.ref
	if source.get("collected",true) or source.interaction.kind!="ambient": return
	source.collected=true
	if source.asset=="table_set": game.apt.fit_dining_set(_unit)
	var projection:Transform2D=game.get_viewport().get_canvas_transform()
	game.hud.gold_hud.collect_detail(t.stack,t.height,projection,game.apt.slice_step(game._renderer.layer_spacing))
	_chain=mini(PITCH.size()-1,_chain+1) if _quiet>0. else 0
	_quiet=.68
	game.combat.play_sfx(game.SFX_COIN,-10.5,.012,PITCH[_chain])


func _choose(hits:Array[Dictionary]) -> Dictionary:
	if hits.is_empty():
		_selected={}
		next_target=false
		return {}
	hits.sort_custom(func(a,b):return a.priority<b.priority if a.priority!=b.priority else a.depth>b.depth)
	var i:=0
	for index in hits.size():
		if is_same(hits[index].ref,_selected) and hits[index].priority==hits[0].priority:
			i=index
			break
	if next_target:
		# Cycle through click targets of equal priority, not through money.
		var j:=(i+1)%hits.size()
		i=j if hits[j].priority==hits[0].priority else 0
	next_target=false
	_selected=hits[i].ref
	return hits[i]


func _beam(game) -> Dictionary:
	if not game._flashlight_active(): return {}
	for light in game.light_probe.active_lights:
		if light.has("held") and light.held==game._equipped_id(): return light
	return {}


func _mark(t:Dictionary,profile:Dictionary,dt:float,energy:float,observed:bool,states:Array[Dictionary]) -> Color:
	var state:Dictionary={}
	for prior in _states:
		if is_same(prior.ref,t.ref):
			state=prior
			break
	if not state.is_empty() or energy>0.:
		if state.is_empty(): state={"ref":t.ref,"power":0.}
		Reveal.update(state,profile,dt,energy,t.rarity)
		if state.power>.005: states.append(state)
	var outline:Color=Reveal.PALETTE[t.kind]
	if t.kind=="container" and t.ref.get("searched_world",false): outline=Color("a1a9a5")
	var strength:=smoothstep(0.,1.,_observe)*(.84 if t.kind in ["loot","ambient"] else .58) if observed else 0.
	if state.get("power",0.)>strength:
		outline=state.tint
		strength=state.power
	outline.a*=strength
	return outline


func step(game,dt:float,mouse:Vector2,observing:bool,pointer:bool) -> Dictionary:
	if not applies(game.apt) or not _allowed(game):
		clear()
		return {}
	var apt:LaneResidence=game.apt
	var u:Dictionary=apt.units[apt.active_unit_id]
	if not is_same(_unit,u) or _room!=apt.active_room:
		clear()
		_unit=u
		_room=apt.active_room
	if float(apt.room_cap_alpha.get(_room,1.))>=.65:
		clear()
		return {}
	_quiet=maxf(0.,_quiet-dt)
	_observe=move_toward(_observe,1. if observing else 0.,dt/(.12 if observing else .22))
	var light:=_beam(game)
	var profile:Dictionary=light.get("reveal",{})
	var targets:Array[Dictionary]=[]
	_pickup_targets(game,targets)
	_detail_targets(game,targets,profile)
	_fixture_targets(game,targets)
	var hits:Array[Dictionary]=[]
	var states:Array[Dictionary]=[]
	var marks:Array[Dictionary]=[]
	var up:=Vector2.UP.rotated(game._cam_angle)
	var transform:Transform2D=game.get_viewport().get_canvas_transform()
	var cursor:=transform*mouse if pointer else Vector2.ZERO
	var screen:Rect2=game.get_viewport_rect()
	pointer=pointer and screen.has_point(cursor)
	if pointer and cursor.distance_squared_to(_swept)>4.: _swept=Vector2.INF
	for t in targets:
		var s:Dictionary=t.stack
		var p:Vector2=s.pos
		var dist:float=game.player_pos.distance_to(p)
		var z:float=s.z_offset+float(t.height-1)*.5*s.spacing_mul*game._renderer.layer_spacing*s.scale.y
		var hit:bool=pointer and t.active and _hit(game,s,mouse)
		if t.kind=="door":
			if hit:
				t.depth=-p.dot(up)
				hits.append(t)
			continue
		if not screen.grow(24.).has_point(transform*(p+up*z)) and not hit: continue
		var within:=dist<=(REACH if t.kind=="ambient" else NEAR)
		var observe:bool=_observe>0. and t.active and within
		var accepts:=Reveal.accepts(profile,t.kind,t.tokens,t.rarity)
		if not (hit or observe or accepts or not _states.is_empty()): continue
		var lit:bool=game._is_target_lit_enough(p,z)
		var power:=Reveal.weight(game.light_probe,light,profile,p,z) if lit and accepts else 0.
		var color:=_mark(t,profile,dt,power,lit and observe,states)
		if color.a>.01: marks.append({"ref":t.ref,"stack":s,"color":color,"kind":t.kind})
		if not hit or not lit: continue
		if t.kind in ["ambient","loot"] and not within: continue
		if t.kind=="ambient" and (_swept!=Vector2.INF or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)): continue
		if not t.hover.is_empty() and not game._is_target_lit_enough(p,game._current_actor_z()+6.): continue
		t.depth=z-p.dot(up)
		hits.append(t)
	_states=states
	var target:=_choose(hits)
	var hover:Dictionary={}
	if not target.is_empty():
		if target.kind=="ambient":
			_collect(game,target)
			_swept=cursor
			_selected={}
		else:
			hover=target.hover
		# The normal hover shader owns the focused silhouette and rarity color.
		for i in range(marks.size()-1,-1,-1):
			if is_same(marks[i].ref,target.ref): marks.remove_at(i)
	ink.submit(marks)
	return hover
