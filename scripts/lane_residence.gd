class_name LaneResidence
extends ApartmentBuildingSystem

## 桂花里. Geometry, layout, interiors, collisions and lighting come from one
## plan. The older block shares only stair movement and the interaction API.
const P := preload("res://scripts/slab_plan.gd")
const STAIR := preload("res://assets/sprites/lane_stair.png")
const TURN := preload("res://assets/sprites/lane_turn.png")
const LINTEL := preload("res://assets/sprites/lane_lintel.png")
const PORCH := preload("res://assets/sprites/lane_porch.png")
const BULKHEAD := preload("res://assets/sprites/lane_bulkhead.png")
const COURT := preload("res://assets/sprites/lane_court.png")
const DESK_OBJECTS := preload("res://assets/sprites/lane_desk.png")
const LANDING_NUMBER := preload("res://assets/sprites/lane_landing.png")
const PAVING := preload("res://assets/sprites/lane_paving.png")
const GARDEN_COURT := preload("res://assets/sprites/lane_garden_court.png")
const GARDEN_PORCH := preload("res://assets/sprites/lane_garden_porch.png")
const GARDEN_PATH := preload("res://assets/sprites/lane_garden_path.png")
const PROXIES := {
	"vanity": preload("res://assets/sprites/lane_hover_vanity.png"),
	"desk": preload("res://assets/sprites/lane_hover_desk.png"),
	"fridge": preload("res://assets/sprites/lane_hover_fridge.png"),
	"wardrobe": preload("res://assets/sprites/lane_hover_wardrobe.png"),
	"cabinet": preload("res://assets/sprites/lane_hover_cabinet.png"),
}
const DOORS := {"second_bed": "次卧门", "master_bed": "主卧门", "kitchen": "厨房门", "bath": "卫生间门", "third_bed": "小卧室门"}
const CORE_HALF := P.LANDING.size.x / 2
var garden := false
var terrace: Dictionary
var _bulkhead_alpha := 1.0
var _occ := {}
var wings: Dictionary
var loft := false
const RUNS := [STAIR, preload("res://assets/sprites/lane_stair_reverse.png"), preload("res://assets/sprites/lane_stair_short.png")]
const TURNS := [TURN, preload("res://assets/sprites/lane_turn_reverse.png"), preload("res://assets/sprites/lane_turn_short.png")]
const LINTELS := [LINTEL, preload("res://assets/sprites/lane_lintel_reverse.png"), preload("res://assets/sprites/lane_lintel_short.png")]
var storefronts: Array[EnterableShop] = []
var core := 0
var facade_textures := {}
var _sill_details := {}
var modular := false
var has_court := false
var street_entry: Vector2
const LOFT_PORCH := preload("res://assets/sprites/lane_loft_porch.png")
const DINING := preload("res://assets/sprites/lane_dining.png")
const HOUSEHOLD := preload("res://assets/sprites/lane_households.png")
const RUG := preload("res://assets/sprites/lane_rug.png")
const FURNITURE := preload("res://assets/sprites/lane_furniture.png")
const STRIP := preload("res://assets/sprites/lane_strip.png")
const TILES := preload("res://assets/sprites/lane_tiles.png")
var _stair_map: ImageTexture
var _stair_image: Image
# Book views leave this zero to show the complete cutaway.
var wall_view:=Vector2.ZERO


func build(plan: Dictionary) -> void:
	storefronts.clear()
	origin = plan.center
	building_id = plan.id
	modular = plan.modular
	garden = plan.garden
	wings = plan.wings
	facade_textures.clear()
	_sill_details.clear()
	for side in wings:
		facade_textures[side] = P.Catalog.shell_texture(wings[side].profile, wings[side].variant)
	loft = not modular and plan.id == P.LOFT_ID
	has_court = plan.court
	street_entry = plan.entry
	building_name = plan.name
	_stair_image = null
	bounds = plan.bounds
	render_bounds = bounds.grow(5.0)
	if modular:
		render_bounds = render_bounds.merge(Rect2(plan.footprint))
	if has_court or not modular:
		render_bounds = render_bounds.merge(Rect2(origin + Vector2(P.COURT.position), P.COURT.size))
	floor_count = plan.floors
	pitch = P.PITCH
	core = plan.core
	var spec: Dictionary = P.CORES[core]
	flight_sign = spec.sign
	flight_north = spec.north
	flight_south = flight_north + spec.run
	north_roof_landing = true
	var aperture: Rect2 = plan.terrace.aperture
	roof_door = origin + aperture.get_center()
	terrace = _solid(roof_door, aperture.size * .5, "露台门", 110)
	terrace.merge({"layout": plan.terrace, "door_pos": roof_door, "door_open": false,
		"door_angle": 0.0, "locked": false, "floor": floor_count + 1, "is_east": true})
	_bulkhead_alpha = 1.0
	_reset_state()
	_occ.clear()
	_exterior_colliders = [
		Rect2(origin + Vector2(-24, -62), Vector2(48, 110)),
		Rect2(origin + Vector2(-24, 56), Vector2(5, 6)),
		Rect2(origin + Vector2(1, 56), Vector2(23, 6)),
	]
	for side in wings:
		if not plan.homes.has(100+side):
			continue
		for r in [wings[side].body,wings[side].balcony]:
			_exterior_colliders.append(_world_rect(side == 2,r))
	_populate_units(plan)


func _populate_units(plan:Dictionary) -> void:
	var item_ids := P.Layout.ITEMS.keys()
	for uid: int in plan.homes:
		var config: Dictionary = plan.homes[uid]
		var custom:=config.has("threshold")
		var east := not custom and uid % 100 == 2
		var layout: Dictionary = config.layout
		var entry := origin + (Rect2(config.threshold).get_center() if custom else Vector2(23 if east else -23, layout.entry - P.H / 2))
		var unit := _solid(entry, Vector2(3, 8), "%s · %d室 · %s" % [building_name, uid, P.FAMILIES[config.family]], 110)
		unit.merge({"id": uid, "floor": uid / 100, "is_east": east, "layout": layout, "row": config.row,
			"door_label": "%d室" % uid,
			"story":config.story, "style": config.style, "family": config.family, "locked": false, "door_pos": entry, "door_open": false,
			"door_angle": 0.0, "room_doors": [], "containers": []})
		if custom:
			unit.half=Vector2(config.threshold.size)*.5
			unit.angle0=config.angle0
			unit.swing=config.swing
			unit.bay=config.bay
		var table := _solid(_wing_local_to_world(east, config.table.x, config.table.y), Vector2(8.5, 8.5), "餐桌", 90)
		table.merge({"unit_id": uid, "floor": uid / 100, "tex": DINING})
		if config.has("table_angle"): table.angle=-config.table_angle if east else config.table_angle
		table.weight = 6.0
		unit["dining_table"] = table
		units[uid] = unit
		if not custom and uid >= 200:
			_dress_windows(plan,config,uid,east)
		var walls: Array[Rect2] = []
		for wall in layout.walls:
			walls.append(_world_rect(east, wall))
		_unit_wall_colliders_cache[uid] = walls
		_unit_colliders_cache[uid] = walls.duplicate()
		unit.tilted=[]
		# Same rotated boxes for rendering, hit tests and collision. Resolve the
		# sprite rows and mirror direction only once when building the block.
		var parts := []
		var fits:Dictionary=config.get("fits",{})
		for key:String in layout.furniture:
			var box: Rect2i = layout.furniture[key]
			var fit:Dictionary=fits.get(key,{})
			var kind:String=fit.get("kind",key)
			var palette: int = config.story.trim if kind in ["sofa","chair","nightstand","books","sideboard"] else config.style
			var explicit_row:bool=fit.get("row",-1)>=0
			if explicit_row: palette=fit.row
			var row: int = palette * item_ids.size() + item_ids.find(kind)
			var special: bool = kind in ["cot","tea","bed"] and not explicit_row
			if special:
				match kind:
					"cot": row = config.family
					"tea": row = 6 + config.story.state
					"bed": row = 9 + config.story.state
			var turn := P.Layout.Fit.sprite_turn(kind, layout.turns[key], east)
			var spin:=float(fit.get("spin",0.))*(-1. if east else 1.)
			parts.append({"id":key,"kind":kind,"special":special,"row":row,"box":box,"turn":turn,"spin":spin})
			if is_zero_approx(spin):
				_unit_colliders_cache[uid].append(_world_rect(east, box))
			else:
				var frame:=Transform2D(turn*PI*.5+spin,_world_rect(east,box).get_center())
				register_fixture(unit,frame,Vector2(P.Layout.ITEMS[kind]))
		unit.parts = parts
		var zones := PackedVector4Array()
		for r: Rect2i in layout.extensions.values() + [layout.balcony.grow(-3)]:
			var rect := _world_rect(east, r)
			var center := rect.get_center()
			zones.append(Vector4(center.x, center.y, rect.size.x*.5, rect.size.y*.5))
		unit.zones = zones
		for room in layout.doors:
			var opening := _world_rect(east, layout.doors[room])
			var axis := Vector2(layout.axes[room])
			if east:
				axis.x *= -1
			var rd := _solid(opening.get_center(), opening.size * .5, DOORS[room], 60)
			rd.merge({"room": room, "is_east": east, "is_room_door": true, "door_pos": rd.pos,
				"door_label": DOORS[room],
				"angle0": Vector2.DOWN.angle_to(axis),
				"door_angle": 0.0, "door_open": false,
				"swing": layout.swings[room] * (-1.0 if east else 1.0)})
			unit.room_doors.append(rd)
		for key in P.CONTAINERS:
			if not layout.furniture.has(key): continue
			var container:=_container(key, uid, config)
			unit.containers.append(container)
			if key=="desk": unit.desk=container


static func _solid(pos: Vector2, half: Vector2, title: String, hp: float) -> Dictionary:
	return {"pos": pos, "half": half, "name": title, "hp": hp, "max_hp": hp, "weight": 0.0,
		"broken": false, "hit_t": 0.0, "hit_dir": Vector2.ZERO, "crack_stage": 0}


func _container(key: String, uid: int, config: Dictionary) -> Dictionary:
	var spec: Array = P.CONTAINERS[key]
	var rect := _world_rect(units[uid].is_east, units[uid].layout.furniture[key])
	var rng := WorldChunkStore.make_rng(int(config.seed) ^ key.hash()) if not config.has("supply") else null
	var fridge := key == "fridge"
	var c := SearchableContainer.create_instance("%s_%d_%s" % [building_id, uid, key],
		"rv_fridge" if fridge else "rv_cabinet", rect.get_center(), rect.size * .5, PROXIES[key], PROXIES[key],
		WorldData.TEX_UI_RV_FRIDGE_HD if fridge else WorldData.TEX_UI_RV_CABINET_HD, rng,
		config.supply.get(key,[]) if config.has("supply") else null)
	c.merge({"unit_id": uid, "fixture_id": key, "floor": uid / 100, "room": spec[0], "short_name": spec[1],
		"name": "%d室 · %s" % [uid, spec[1]], "hover_tex": PROXIES[key], "hover_slices": spec[3], "world_slices": spec[3]}, true)
	c.angle = P.Layout.Fit.sprite_turn(key, config.layout.turns[key], units[uid].is_east) * PI * .5
	if config.has("fits") and config.fits.has(key):
		c.angle+=config.fits[key].spin*(-1. if units[uid].is_east else 1.)
	if config.has("supply"): return c
	var resident: Dictionary = P.RESIDENTS[config.family]
	var pool: Array
	match key:
		"fridge": pool = ["water", "water", "moutai"] if config.family == 4 else ["water"]
		"wardrobe": pool = ["cap_black", "shirt_red", "pants_denim", "shoes_sneaker"]
		"vanity": pool = ["sponge", "water"]
		"desk": pool = resident.desk
		_: pool = resident.cabinet
	var state: int = config.story.state
	var chance: float = [.61,.42,.18][state]
	if state == P.Departure.PACKING and key in ["wardrobe","fridge"]:
		chance *= .55
	for zone in c.zones:
		var signature: bool = key=="desk" and zone.index==0 and state==P.Departure.SHELTERED
		if not signature and rng.randf() >= chance:
			continue
		var iid: String = pool[0] if signature else pool[rng.randi_range(0, pool.size() - 1)]
		zone.items.append({"id": iid, "count": 1, "pos": Vector2(rng.randf_range(-16,16), rng.randf_range(-8,8)),
			"vel": Vector2.ZERO, "rot": rng.randf_range(-.15,.15), "vrot": 0.0, "z_order": 1,
			"lift": 0.0, "sx": 1.0, "sy": 1.0, "vsx": 0.0, "vsy": 0.0})
		if iid == "moutai":
			zone.items.back()["is_fake"] = rng.randf() < .4
	return c


# Real window openings only. Keep the rig outside the wall, above the
# ground floor and within this lot. It has no interior or collision state.
func _dress_windows(plan:Dictionary, config:Dictionary, uid:int, east:bool) -> void:
	var wing:Dictionary = wings[2 if east else 1]
	var styles := ["lane","red","blue","terrace"]
	var variants:Array = P.Catalog.Finishes.FINISHES[styles[wing.profile]]
	var finish:Array = variants[int(plan.get("seed",0)) % variants.size()]
	var attachments := []
	for win:Rect2i in config.layout.windows:
		if win.size.x < 17 or win.end.y != wing.frame.end.y:
			continue
		var key := WorldChunkStore.hash_int(config.seed ^ win.position.x) if config.has("seed") else 0
		var on_loggia:bool = wing.balcony.encloses(win)
		var name := "cooler"
		var lift := 0
		if config.has("sills"):
			var list:Array = config.sills
			if list.is_empty(): continue
			if on_loggia:
				if "ivy" not in list or win.size.x < 31: continue
				name = "ivy"
				lift = 9
			else:
				name = list[0]
				if name=="ivy" or name=="": continue
				if name.begins_with("porch"):
					if win.size.x<21: continue
					lift=6
		elif on_loggia:
			if key%4 != 0 or win.size.x < 31: continue
			name = "ivy"
			lift = 9
		elif (uid/100+int(finish[3]))%3 != 0 and win.size.x >= 21 and key%3 != 0:
			name = "porch"+str((key>>5)%2)
			lift = 6
		elif key%5 >= 2:
			continue
		var fitting:Dictionary = P.Catalog.Finishes.FITTINGS[name]
		var size:Vector3 = fitting.size
		var pane := _world_rect(east,win)
		var point := Vector2(pane.get_center().x,pane.end.y+size.y*.5)
		var box := Rect2(point-Vector2(size.x,size.y)*.5,Vector2(size.x,size.y))
		if modular and not Rect2(plan.lot).encloses(box):
			continue
		render_bounds = render_bounds.merge(box)
		attachments.append({"part":name,"offset":point-origin,"z":lift})
	if not attachments.is_empty():
		_sill_details[uid] = attachments


func _world_rect(east: bool, area: Rect2i) -> Rect2:
	var width: int = wings[2 if east else 1].body.end.x
	var offset := Vector2(-CORE_HALF - width + area.position.x, area.position.y - P.H / 2)
	if east:
		offset.x = CORE_HALF + width - area.end.x
	return Rect2(origin + offset, area.size)


func _wing_local_to_world(is_east: bool, lx: float, ly: float) -> Vector2:
	var x := lx + .5 - CORE_HALF - int(wings[2 if is_east else 1].body.end.x)
	return origin + Vector2(-x if is_east else x, ly + .5 - P.H * .5)


func _world_to_wing_local(is_east: bool, wp: Vector2) -> Vector2:
	var p := wp - origin
	return Vector2(CORE_HALF + int(wings[2 if is_east else 1].body.end.x) + (-p.x if is_east else p.x), p.y + P.H * .5)


func _room_at_world(is_east: bool, wp: Vector2) -> String:
	if not units.has(active_unit_id):
		return ""
	return P.room_at(units[active_unit_id].layout, _world_to_wing_local(is_east, wp))


func update(player_pos: Vector2, dt: float, layer_spacing: float = .85) -> void:
	# The same door can be opened or closed from either side. Only walking
	# across its plane changes shelter, never clicking the handle.
	if in_building and stair_stage == top_stage and terrace.door_open:
		var offset := player_pos - origin
		if terrace.layout.approach.has_point(offset):
			on_roof = player_pos.x > roof_door.x
	super.update(player_pos, dt, layer_spacing)
	terrace.door_angle = lerpf(terrace.door_angle, PI * .5 if terrace.door_open else 0.0,
		1.0 - exp(-12.0 * dt))
	# Keep the landing legible from both sides while the player is at the sill.
	var cover := 1.0 if not in_building else 0.0
	if on_roof:
		cover = smoothstep(12.0, 30.0, player_pos.distance_to(roof_door))
	_bulkhead_alpha = lerpf(_bulkhead_alpha, cover, 1.0 - exp(-10.0 * dt))


func _terrace_leaf() -> Vector2:
	var pivot := Vector2(0, terrace.half.y - .5)
	return roof_door + pivot - pivot.rotated(terrace.door_angle)


func get_interactable_candidates(player_pos: Vector2, layer_spacing: float = .85) -> Array[Dictionary]:
	if not in_building or stair_stage != top_stage:
		return super.get_interactable_candidates(player_pos, layer_spacing)
	# Reuse the apartment door interaction, including the closing clearance.
	return [{
		"kind": "apt_door", "ref": terrace, "name": terrace.name, "pos": _terrace_leaf(),
		"interact_pos": roof_door, "rot": terrace.door_angle, "tex": WorldData.TEX_APT_ROOF_DOOR,
		"slices": ROOF_DOOR_SLICES, "spacing_mul": pitch, "z_offset": roof_deck_z(layer_spacing),
		"in_range": player_pos.distance_to(roof_door) <= 64.0,
		"action": "关闭" if terrace.door_open else "打开",
	}]


func _append_roof_door(draw_items: Array[Dictionary], hovered_interact: Dictionary, layer_spacing: float) -> void:
	if not in_building or stair_half_alpha[top_stage] <= .008:
		return
	var hovered := is_same(hovered_interact.get("ref"), terrace)
	_part(draw_items, WorldData.TEX_APT_ROOF_DOOR, ROOF_DOOR_SLICES, 1, 0,
		_terrace_leaf() - origin, roof_deck_z(layer_spacing), stair_half_alpha[top_stage], 1.0)
	draw_items.back().rot = terrace.door_angle
	draw_items.back().outline = 1.0 if hovered else 0.0


func collides(pos: Vector2, radius: float, ignore_dining_table := false) -> bool:
	if in_building and stair_stage == top_stage:
		var q := pos - origin
		var layout: Dictionary = terrace.layout
		if terrace.door_open and layout.approach.has_point(q) and absf(pos.y - roof_door.y) <= terrace.half.y - minf(radius, 3.2):
			return false
		if on_roof:
			for obs: Rect2 in layout.fixtures:
				if obs.grow(radius).has_point(q):
					return true
			for area: Rect2 in layout.areas:
				if area.has_point(q):
					return false
			return true
	return _blocked(pos, radius, stair_stage if in_building else -1, active_unit_id, ignore_dining_table)


func collides_for_actor(pos: Vector2, radius: float, stage: int, unit_id: int) -> bool:
	return _blocked(pos, radius, stage, unit_id, false)


# Only non-cardinal fittings need a local test. Keep the rectangular cache
# for the base plan and the moving table, and discard both with the unit.
func register_fixture(u:Dictionary,frame:Transform2D,size:Vector2) -> void:
	var half:=size*.5
	if is_zero_approx(frame.x.x) or is_zero_approx(frame.x.y):
		if is_zero_approx(frame.x.x): half=Vector2(half.y,half.x)
		_unit_colliders_cache[u.id].append(Rect2(frame.origin-half,half*2.))
		return
	var rect:=Rect2(-half,size)
	u.tilted.append({"frame":frame,"inverse":frame.inverse(),"shape":rect,"bounds":frame*rect})


func _blocked(pos: Vector2, radius: float, stage: int, unit_id: int, ignore_table: bool) -> bool:
	var r := minf(radius, 3.2)
	if stage < 0:
		if not bounds.grow(radius).has_point(pos):
			return false
		for shop in storefronts:
			if not shop.door_open and shop.door_rect.grow(radius).has_point(pos):
				return true
		for rect in _exterior_colliders:
			if rect.grow(r).has_point(pos):
				return true
		return false
	var q := pos - origin
	var ax := absf(q.x)
	var uid := ((stage + 1) / 2) * 100 + (2 if q.x >= 0 else 1)
	if ax <= 30 and ax >= 18 and stage % 2 == 1 and units.has(uid):
		var flat: Dictionary = units[uid]
		if (flat.door_open or flat.broken) and absf(pos.y - flat.door_pos.y) <= 8.0 - r:
			return false
	if ax <= 23:
		if ax > 18.0 or q.y < -55.0 or (stage > 0 and q.y > 51.0):
			return true
		if q.y > 52 and (q.x < -16 or q.x > -2):
			return true
		if q.y > flight_north - 2 and q.y < flight_south + 2:
			return ax < 4.0 or not _has_valid_flight(stage, q.x * flight_sign < 0)
		return false
	if unit_id <= 0 or unit_id != uid or not units.has(uid):
		return true
	for rect: Rect2 in _unit_colliders_cache[uid]:
		if rect.grow(r).has_point(pos):
			return true
	for turned:Dictionary in units[uid].tilted:
		if turned.shape.grow(r).has_point(turned.inverse*pos): return true
	for rd in units[uid].room_doors:
		if not rd.door_open and not rd.broken and Rect2(rd.pos - rd.half, rd.half * 2.0).grow(r).has_point(pos):
			return true
	var t: Dictionary = units[uid].dining_table
	return not ignore_table and not t.broken and Rect2(t.pos - t.half, t.half * 2.0).grow(r).has_point(pos)


# The detachable chair pair changes the table's occupied width. Recompute
# on installation, after restoring collected flags and when the set is taken.
func fit_dining_set(u:Dictionary) -> void:
	if not u.get("detached_seats",false): return
	var half:Vector2=Vector2(u.dining_table.tex.get_size()) / Vector2(9,1) * .5
	for d:Dictionary in u.details:
		if d.asset=="table_set" and d.moving and not d.collected:
			half=half.max(d.cut.size*.5)
	if absf(sin(u.dining_table.get("angle",0.)))>.5: half=Vector2(half.y,half.x)
	u.dining_table.half=half


func collides_dining_table(cand_pos: Vector2, uid: int) -> bool:
	if not units.has(uid):
		return true
	var p := _world_to_wing_local(units[uid].is_east, cand_pos)
	var layout: Dictionary = units[uid].layout
	var half:Vector2=units[uid].dining_table.half
	var box := Rect2(p - half, half*2.)
	var floor_area := Rect2(layout.interiors.living).intersection(box).get_area()
	if layout.extensions.has("dining"):
		floor_area += Rect2(layout.extensions.dining).intersection(box).get_area()
	if not is_equal_approx(floor_area, box.get_area()):
		return true
	# Test the axes of the table and both axes of each angled footprint.
	var world_box:=Rect2(cand_pos-box.size*.5,box.size)
	for turned:Dictionary in units[uid].tilted:
		if not world_box.intersects(turned.bounds): continue
		var frame:Transform2D=turned.frame
		var pad:=Vector2(frame.x.abs().dot(half),frame.y.abs().dot(half))
		var distance:Vector2=(turned.inverse*cand_pos).abs()
		if distance.x<turned.shape.size.x*.5+pad.x and distance.y<turned.shape.size.y*.5+pad.y: return true
	return super.collides_dining_table(cand_pos, uid)


# Glazing is stacked vertically. A single full-height field prevents lighting
# jumps as the player changes landings and avoids tracing through closed homes.
static func _make_stair_mask() -> Image:
	var img := Image.create(P.LANDING.size.x, P.H, false, Image.FORMAT_RGBA8)
	var solid := Color(1, .31, 0)
	var light := Color(.53, .84, 0)
	img.fill_rect(Rect2i(0, 4, 48, 123), solid)
	for y in range(7, 121):
		var distance := mini(y - 6, 121 - y)
		img.fill_rect(Rect2i(3, y, 42, 1), Color(.25, .84 * 54.0 / (54.0 + distance), 0))
	img.fill_rect(Rect2i(10, 4, 28, 3), light)
	img.fill_rect(Rect2i(7, 121, 34, 6), light)
	return img


# Retain a mask per visited level, built from the same partitions as collision,
# invalidating just that level after a door changes (including forced entry).
func _mask(level: int) -> Dictionary:
	var flags := 0
	for side in wings:
		if level > wings[side].levels:
			continue
		var u: Dictionary = units[level * 100 + side]
		flags = flags * 2 + int(u.door_open or u.broken)
		for d in u.room_doors:
			flags = flags * 2 + int(d.door_open or d.broken)
	if _occ.has(level) and _occ[level].flags == flags:
		return _occ[level]
	var img := Image.create(int(bounds.size.x), int(bounds.size.y), false, Image.FORMAT_RGBA8)
	# An open internal door extends free space. It does not emit a second
	# shaft of daylight in the middle of the flat.
	var passage := Color(.25, .48, 0)
	var solid := Color(1, .32, 0)
	img.blit_rect(_stair_image, Rect2i(Vector2i.ZERO, P.LANDING.size), Vector2i(origin-bounds.position)+P.LANDING.position)
	for side in wings:
		if level > wings[side].levels:
			continue
		var u: Dictionary = units[level * 100 + side]
		# In RGBA8, .10 rounds down to 25/255 (outdoors). Authored
		# interiors use the same unambiguous occupancy as open passages.
		var indoor:=passage.r if u.has("details") else .1
		for r in [u.layout.body,u.layout.balcony]:
			var floor_box := _world_rect(u.is_east,r)
			img.fill_rect(Rect2i(floor_box.position-bounds.position,floor_box.size),Color(indoor,.65,0))
		# Window light is clipped to the receiving room. Build short bands
		# on a door-state change, never run a pixel loop per frame.
		for win: Rect2i in u.layout.windows:
			for room: Rect2i in u.layout.interiors.values():
				if not room.grow(1).intersects(win):
					continue
				for distance in range(24,0,-4):
					var patch := _world_rect(u.is_east,room.intersection(win.grow(distance)))
					img.fill_rect(Rect2i(patch.position-bounds.position,patch.size),Color(indoor,1.0-distance*.014,0))
		for r in u.layout.walls+u.layout.windows:
			var box := _world_rect(u.is_east,r)
			img.fill_rect(Rect2i(box.position-bounds.position,box.size),Color(.3,1,0) if r in u.layout.windows else solid)
		for door in u.room_doors:
			var r := _world_rect(u.is_east, u.layout.doors[door.room])
			img.fill_rect(Rect2i(r.position - bounds.position, r.size), passage if door.door_open or door.broken else solid)
		var entry := _world_rect(u.is_east, Rect2i(u.layout.body.end.x-3, u.layout.entry - 8, 6, 16))
		img.fill_rect(Rect2i(entry.position - bounds.position, entry.size), passage if u.door_open or u.broken else solid)
	_occ[level] = {"flags": flags, "image": img, "tex": ImageTexture.create_from_image(img)}
	return _occ[level]


func _prepare_light_masks() -> void:
	# The building owns the runtime textures for its landing and occupied floors.
	if _stair_image == null:
		_stair_image = _make_stair_mask()
		_stair_map = ImageTexture.create_from_image(_stair_image)


func get_occ_lighting_params(layer_spacing := .85) -> Dictionary:
	if not in_building or on_roof:
		return super.get_occ_lighting_params(layer_spacing)
	_prepare_light_masks()
	var step := slice_step(layer_spacing)
	if active_unit_id <= 0:
		var corner := origin + Vector2(P.LANDING.position)
		return {"active": 2.0, "tex": _stair_map, "image": _stair_image,
			"rect": Vector4(corner.x, corner.y, P.LANDING.size.x, P.H),
			"floor_z": 0.0, "ceil_z": roof_deck_z(layer_spacing) + 20.0 * step}
	var start := floor_z_height(current_floor, layer_spacing)
	var u: Dictionary = units[active_unit_id]
	var area := _world_rect(u.is_east, u.layout.interiors.get(active_room, Rect2i()))
	var mid := area.get_center()
	var plate := _mask(current_floor)
	return {"active": 2.0, "tex": plate.tex, "image": plate.image,
		"rect": Vector4(bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y),
		"room": Vector4(mid.x, mid.y, area.size.x * .5, area.size.y * .5),
		"reveal": 1.0 - float(room_cap_alpha.get(active_room, 1.0)),
		"annexes": u.zones if active_room == "living" else PackedVector4Array(),
		"floor_z": start, "ceil_z": start + step * 31.0}


func _part(items: Array[Dictionary], tex: Texture2D, layers: int, rows: int, row: int,
		offset: Vector2, z: float, opacity: float, bias := 0.0, shadow := false) -> void:
	if opacity <= .008:
		return
	if opacity >= .9999:
		opacity = 1.0
	var item := WorldData._make_item(tex, layers, rows, row, origin + offset, 0.0, 0)
	item.merge({"spacing_mul": pitch, "z_offset": z, "opacity": opacity, "depth_bias": bias, "no_shadow": not shadow}, true)
	items.append(item)


# A continuous run of opaque floor plates. Never reject against a fading
# storey. Both the terrace and the regular floors cover this inset.
func solid_top(spacing: float) -> float:
	var closed := 0
	for a in floor_alpha:
		if a < .9999:
			return floor_z_height(closed, spacing)
		closed += 1
	return floor_z_height(closed + int(roof_alpha >= .9999), spacing)


func solid_wing() -> Rect2:
	return _world_rect(false, P.FLOOR_PLATE).grow(-2.0)


# Pack the shared sheets in the initial world upload, including the
# ceiling, door and search highlights needed at the first threshold.
func prepare_textures(atlas: StackTextureAtlas, spacing: float) -> void:
	_prepare_light_masks()
	atlas.prepare(FURNITURE,32,P.Layout.ITEMS.size()*3)
	atlas.prepare(STRIP,32,4)
	var items: Array[Dictionary] = []
	append_draw_items(items, spacing, {}, {})
	for item in items:
		atlas.prepare(item.tex, item.slices, item.rows)
	atlas.prepare(TILES,1,5)
	atlas.prepare(DESK_OBJECTS, 12, P.FAMILIES.size())
	atlas.prepare(LANDING_NUMBER, 1, 7)
	atlas.prepare(TURN, 2, 2)
	atlas.prepare(WorldData.TEX_APT_DOOR, 24, 1)
	atlas.prepare(WorldData.TEX_APT_ROOM_DOOR, 22, 1)
	atlas.prepare(WorldData.TEX_APT_ROOF_DOOR, ROOF_DOOR_SLICES, 1)
	atlas.prepare(DINING, 9, 1)
	atlas.prepare(RUG, 1, 9)
	atlas.prepare(HOUSEHOLD,32,12)
	for key in PROXIES:
		atlas.prepare(PROXIES[key], P.CONTAINERS[key][3], 1)


func _piece(items: Array[Dictionary], tex: Texture2D, layers: int, rows: int, row: int,
		unit: Dictionary, rect: Rect2i, z: float, alpha: float, turn := 0, margin := 0) -> void:
	if alpha <= .008:
		return
	var area := _world_rect(unit.is_east,rect)
	_part(items,tex,layers,rows,row,area.get_center()-origin,z,alpha,2)
	var size := area.size
	if turn%2:
		size = Vector2(size.y,size.x)
	items.back().sub_rect = Rect2(Vector2(margin,margin),size)
	if tex == TILES and row == 4:
		items.back().holo = preload("res://scripts/street_lens.gd").ROOM_CEILING
	items.back().rot = turn * PI * .5


func _surface(items: Array[Dictionary], u: Dictionary, r: Rect2i, tile: int,
		z: float, step: float, alpha: float, cover: float) -> void:
	_piece(items, TILES, 1, 5, 4, u, r, z+32*step, cover*alpha)
	if active_unit_id == u.id and tile >= 0:
		_piece(items, TILES, 1, 5, tile, u, r, z+1.1*step, alpha)


func _interior(items: Array[Dictionary], u: Dictionary, z: float, step: float, alpha: float) -> void:
	var layout: Dictionary = u.layout
	var active: bool = active_unit_id == u.id
	for room in P.ROOMS:
		var cap := float(room_cap_alpha[room]) if active else 1.0
		var tile := 3 if room in ["bath", "kitchen"] else int(u.story.floor)
		_surface(items, u, layout.interiors[room], tile, z, step, alpha, cap)
		if room == "living":
			for zone in layout.extensions:
				var finish := 3 if zone == "foyer" else int(u.story.floor)
				_surface(items, u, layout.extensions[zone], finish, z, step, alpha, cap)
			_surface(items, u, layout.balcony.grow(-3), -1, z, step, alpha, cap)
	for r: Rect2i in layout.inner:
		_piece(items, STRIP, 32, 4, u.story.trim, u, r, z, alpha, int(r.size.x == 3))
	for r: Rect2i in layout.doors.values():
		_piece(items, STRIP, 32, 4, 3, u, r, z, alpha, int(r.size.x == 3))
	if not active:
		return
	var rug: Rect2i = layout.rugs.lounge
	var row: int = u.style * 3 + P.Layout.Fit.RUGS.find(rug.size)
	if u.story.rug:
		_piece(items, RUG, 1, 9, row, u, rug, z+1.5*step, alpha)
	for part in u.parts:
		if part.has("bare"):
			_piece(items,part.bare,8,1,0,u,part.box,z,alpha,part.turn)
		else:
			_piece(items, HOUSEHOLD if part.special else FURNITURE, 32, 12 if part.special else P.Layout.ITEMS.size()*3, part.row, u, part.box, z, alpha, part.turn, P.Layout.Fit.SPRITE_MARGIN)
		if part.spin!=0.: items.back().rot+=part.spin
	# Draw the household's actual desk equipment in both the book and the game.
	if not u.get("bare_desk",false):
		var desk:Dictionary=u.desk
		_part(items,DESK_OBJECTS,12,P.FAMILIES.size(),u.family,desk.pos-origin,z+step*(2+P.CONTAINERS.desk[3]),alpha,1.)
		items.back().rot=desk.angle
	if not u.has("details"): return
	for d:Dictionary in u.details:
		var stack:=detail_stack(u,d,z,step,alpha)
		if not stack.is_empty(): items.append(stack)


# Shared by world drawing, hit testing, discovery silhouettes and gold flights.
func detail_stack(u:Dictionary,d:Dictionary,z:float,step:float,alpha:=1.) -> Dictionary:
	if d.get("collected",false): return {}
	var visibility:=alpha*(1.-float(room_cap_alpha.get(d.room,0.)))
	if d.front!=Vector2.ZERO and wall_view!=Vector2.ZERO:
		visibility*=smoothstep(-.55,.12,wall_view.dot(d.front))
	if visibility<=.008 or (d.moving and u.dining_table.broken): return {}
	var anchor:Vector2=u.dining_table.pos if d.moving else origin
	var stack:=WorldData._make_item(d.tex,d.count,d.rows,d.row,anchor+d.offset,d.angle,0)
	stack.merge({"spacing_mul":pitch,"z_offset":z+step*d.z,"opacity":1. if visibility>=.9999 else visibility,
		"depth_bias":3.,"no_shadow":true,"sub_rect":d.cut},true)
	if d.asset=="lounge_rug": stack.depth_bias=2.
	if wall_view==Vector2.ZERO and d.front!=Vector2.ZERO: stack.display_front=d.front
	return stack


func attach_storefront(shop: EnterableShop, fixtures: Array[Rect2]) -> void:
	assert(shop.mixed and not units.has(102))
	storefronts.append(shop)
	_exterior_colliders.append_array(fixtures)


func append_draw_items(items: Array[Dictionary], spacing: float, hovered: Dictionary, search: Dictionary) -> void:
	var cover := 1.0
	for shop in storefronts:
		cover = minf(cover,shop.roof_alpha)
	if cover >= .9999 or in_building:
		super.append_draw_items(items,spacing,hovered,search)
		return
	# Fade the upper building without changing the shared exterior snapshot.
	if cover > .004:
		var first := items.size()
		_append_structure(items,spacing,hovered,search)
		for i in range(first,items.size()):
			items[i].opacity *= cover


func _append_structure(draw_items: Array[Dictionary], layer_spacing: float,
		hovered_interact: Dictionary, active_search: Dictionary) -> void:
	var step := slice_step(layer_spacing)
	if has_court:
		_part(draw_items, GARDEN_COURT if garden else COURT, 18, 1, 0, Vector2(P.COURT.get_center()), 0, 1, -120, true)
	for side: int in wings:
		if not units.has(100+side):
			continue
		var frame := _world_rect(side==2,wings[side].frame)
		_part(draw_items,P.PARTS[wings[side].profile].base,16,2,side-1,frame.get_center()-origin,0,1,0,true)
		draw_items.back().contact_size = frame.size
		draw_items.back().projected_shell = true
	for stage in range(top_stage + 1):
		var row := 0 if stage == 0 else (3 if stage == top_stage else (1 if stage % 2 else 2))
		if stage == 1:
			_part(draw_items, LINTELS[core], 28, 1, 0, Vector2.ZERO, step * 16, stair_half_alpha[stage], -2)
		else:
			_part(draw_items, RUNS[core], 28, 4, row, Vector2.ZERO, step * 16 * stage, stair_half_alpha[stage], -2)
		if stage < top_stage and in_building and not on_roof:
			# Finish a visible run at the actual next platform, even while
			# cutting away both adjoining walls. Equal fades cancel exactly.
			var lip := stair_half_alpha[stage] - stair_half_alpha[stage + 1]
			_part(draw_items, TURNS[core], 2, 2, stage % 2, Vector2.ZERO,
				step * HALF_SLICES * (stage + 1), lip, -3.0)
		if stage % 2 == 1 and in_building and not on_roof and stage == current_floor * 2 - 1:
			_part(draw_items, LANDING_NUMBER, 1, 7, current_floor - 1, Vector2(0, -45),
				step * (16 * stage + 2), stair_half_alpha[stage], 3.0)
	_part(draw_items, LOFT_PORCH if loft else (GARDEN_PORCH if garden else PORCH), 12, 1, 0, Vector2(0,71), step * 17, stair_half_alpha[0])
	for f in range(1, floor_count + 1):
		var alpha := floor_alpha[f - 1]
		if alpha <= .008:
			continue
		var z := floor_z_height(f, layer_spacing)
		for side in [1,2]:
			if not units.has(f*100+side):
				_part(draw_items,STRIP,32,4,2,Vector2(-22.5 if side==1 else 22.5,-25+P.CORES[core].entry_shift),z,alpha)
				draw_items.back().sub_rect = Rect2(0,0,24,3)
				draw_items.back().rot = PI*.5
		for side: int in wings:
			var uid := f*100+side
			if not units.has(uid):
				continue
			var unit: Dictionary = units[uid]
			var frame := _world_rect(side==2,wings[side].frame)
			_part(draw_items,facade_textures[side],32,4,unit.row,frame.get_center()-origin,z,alpha)
			if _sill_details.has(uid) and (not in_building or f != current_floor):
				for detail in _sill_details[uid]:
					var fitting:Dictionary = detail if detail.has("tex") else P.Catalog.Finishes.FITTINGS[detail.part]
					_part(draw_items,fitting.tex,int(fitting.size.z),1,0,detail.offset,z+detail.z*step,alpha)
			if in_building and not on_roof and f == current_floor:
				_interior(draw_items,unit,z,step,alpha)
			if active_unit_id == uid:
				_append_furnishings(draw_items, hovered_interact, active_search, unit, z, step)
		_append_entry_doors(draw_items, hovered_interact, f, z, step)
	var deck_z := roof_deck_z(layer_spacing) - 2 * step
	var cover := maxf(roof_alpha, stair_half_alpha[top_stage])
	if modular:
		# Only the east roof carries the accessible landing. The west
		# pitch can terminate lower without a second set of stairs.
		for side: int in wings:
			var wing: Dictionary = wings[side]
			var level: int = wing.levels
			var opacity := cover if level == floor_count else floor_alpha[level]
			if opacity <= .008:
				continue
			var roof_index: int = P.PARTS[wing.profile].roof
			var tex: Texture2D = P.Catalog.ROOFS[roof_index].tex
			var corner := Vector2(P.Catalog.ROOFS[roof_index].box.position)
			var width := tex.get_width()/29
			var cut := -24-int(corner.x)
			var part := Rect2(0,0,cut,tex.get_height()) if side==1 else Rect2(cut,0,width-cut,tex.get_height())
			_part(draw_items,tex,29,1,0,corner+part.get_center(),floor_z_height(level+1,layer_spacing),opacity)
			draw_items.back().sub_rect = part
	else:
		_part(draw_items, P.Catalog.ROOFS[P.PARTS[wings[2].profile].roof].tex, 29, 1, 0, Vector2(100,2) if loft else (Vector2(0,2) if garden else Vector2.ZERO), deck_z, maxf(roof_alpha, stair_half_alpha[top_stage]))
	_part(draw_items, BULKHEAD, 25, 1, 0, Vector2.ZERO, deck_z, _bulkhead_alpha)
	_append_roof_door(draw_items, hovered_interact, layer_spacing)
