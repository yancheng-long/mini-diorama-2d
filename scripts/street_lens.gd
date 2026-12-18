extends RefCounted

## A 2.5D sight line and a small set of solid envelopes for the existing lens
## pass. No physics queries, depth viewport or changes to gameplay visibility.
const MAX_BLOCKS := 16
const PROP := 0.46
const WALL := 0.47
const FACADE := 121.0/255.0
const TILE := 0.48
const CASEMENT := 124.0/255.0
const PANE := 0.49
const SHOPFRONT := 0.496
# Distinct 8-bit keys in the existing scenery interval.
const STOCK := 128.0/255.0
const PARKED := 129.0/255.0
const LAMP := 0.51
const ROOM_CEILING := 0.517

var surface := {}
var opening := 0.0
var indoors := 0.0
var _first := true
var _blocks: Array[Vector4] = []
var _planes: Array[Vector4] = []
var _buildings: Array[Dictionary] = []
var _props: Array[Vector4] = []
var _count := 0
var _target := 0.0


func _init() -> void:
	_bind_materials()


func _bind_materials() -> void:
	_blocks.resize(MAX_BLOCKS)
	_planes.resize(MAX_BLOCKS)
	# Only scenery can open up. Actors, hand items, decals, loot and the
	# hologram keep their own material key, even at the very same height.
	for spec in WorldPropCatalog.Stock.MODELS.values():
		surface[spec.tex] = PARKED if spec.role in ["car","bus"] else STOCK
	surface[WorldData.TEX_LAMP] = LAMP
	surface[WorldData.TEX_BLDG_YJ_LOBBY_GLASS_FRONT] = SHOPFRONT
	for tex in [WorldData.TEX_YJ_PHONE_BOOTH, WorldData.TEX_YJ_UTILITY_POLE,
			WorldData.TEX_YJ_VEHICLE_SIGNAL, WorldData.TEX_YJ_PED_SIGNAL, WorldData.TEX_YJ_STREET_SIGN,
			WorldData.TEX_OVERPASS_PIER, WorldData.TEX_OVERPASS_DECK, WorldData.TEX_RV_MOD_RAIN_ROOF, WorldData.TEX_RV_MOD_WATER_TANK,
			WorldData.TEX_PROP_TRAPPED_ZOMBIES_4F]:
		surface[tex] = PROP
	for spec in WorldData.Buildings.FRONTAGES.values():
		surface[spec.base] = WALL
		surface[spec.mid] = WALL
		surface[spec.roof] = WALL if spec.glass else TILE
	for detail in WorldData.Buildings.Finishes.FITTINGS.values():
		surface[detail.tex] = FACADE
	for part in WorldData.Buildings.PARTS:
		surface[part.shell] = WALL
		surface[part.base] = WALL
	for roof in WorldData.Buildings.ROOFS:
		surface[roof.tex] = TILE
	for tex in [WorldData.TEX_APT_BASE_W, WorldData.TEX_APT_BASE_E, WorldData.TEX_APT_ROOF,
			WorldData.TEX_APT_DOOR, WorldData.TEX_APT_ROOM_DOOR, WorldData.TEX_APT_ROOF_DOOR,
			LaneResidence.GARDEN_PORCH, LaneResidence.PORCH, LaneResidence.STAIR, LaneResidence.TURN, LaneResidence.LINTEL,
			WorldData.TEX_APT_STAIR_LOWER, WorldData.TEX_APT_STAIR_UPPER, WorldData.TEX_APT_STAIR_TOP,
			WorldData.TEX_APT_STAIR_GROUND, WorldData.TEX_APT_WING_EXT_W, WorldData.TEX_APT_WING_EXT_E,
			WorldData.TEX_SHOP_ROOF, WorldData.TEX_SHOP_WALL_BACK, WorldData.TEX_SHOP_WALL_FRONT,
			WorldData.TEX_SHOP_WALL_LEFT, WorldData.TEX_SHOP_WALL_RIGHT, WorldData.TEX_DOOR,
			WorldData.TEX_SHOP_WALL_LEFT_BROKEN, WorldData.TEX_SHOP_WALL_RIGHT_BROKEN,
			WorldData.TEX_SHOP_WALL_FRONT_BROKEN, WorldData.TEX_DOOR_BROKEN,
			BarberShop.SHELL, BarberShop.ROOF, BarberShop.DOOR]:
		surface[tex] = WALL
	for tex in LaneResidence.RUNS + LaneResidence.TURNS + LaneResidence.LINTELS + [LaneResidence.STRIP,LaneResidence.LOFT_PORCH]:
		surface[tex] = WALL
	surface[LaneResidence.GARDEN_COURT] = PROP
	surface[LaneResidence.COURT] = PROP
	surface[preload("res://assets/sprites/lane_bikes.png")] = PROP
	surface[preload("res://assets/sprites/lane_plaque.png")] = WALL
	surface[LaneResidence.BULKHEAD] = TILE
	surface[WorldData.GUARD] = WALL
	surface[WorldData.GUARD_ROOF] = TILE
	surface[WorldData.REFUSE] = PROP
	surface[WorldData.HEDGE] = PROP
	for tex in WorldData.FENCES.values():
		surface[tex] = WALL


func bind(world: WorldData, spacing: float) -> void:
	surface.clear()
	_bind_materials()
	_buildings.clear()
	_props.clear()
	for obstacle in world.shadow_casters:
		if obstacle.has("view_height"):
			_buildings.append(obstacle)
	for item in world.static_props:
		if item.has("field_stock"):
			surface[item.tex] = STOCK
		elif item.has("frontage"):
			surface[item.tex] = TILE if item.frontage=="roof" else FACADE
		elif item.has("anchor") and world.lamp_heads.has(item.anchor):
			_props.append(Vector4(item.anchor.x,item.anchor.y,world.lamp_heads[item.anchor].z * spacing,2.5))
		elif item.tex == WorldData.TEX_LAMP or item.tex == WorldData.TEX_OVERPASS_PIER:
			var extent := 8.0 if item.tex == WorldData.TEX_OVERPASS_PIER else 2.0
			_props.append(Vector4(item.pos.x, item.pos.y, (int(item.slices) - 1) * spacing, extent))
	for block in world.apartments:
		if block is LaneResidence:
			for tex in block.facade_textures.values():
				surface[tex] = WALL
	for shop in world.enterable_shops:
		surface[shop.shell_tex] = FACADE if shop.trade >= 0 else WALL
		surface[shop.roof_tex] = TILE if world.authored else WALL
		surface[shop.door_tex] = WALL


# Segment versus box in the blocker’s local frame. Projection along -up
# moves one horizontal unit per unit of height. The third separating axis
# prevents false openings at the empty corners of a rotated bounding box.
static func coverage(offset: Vector2, half_size: Vector2, down: Vector2, reach: float) -> float:
	if reach <= 1.0:
		return 0.0
	var side := down.orthogonal()
	var side_gap := absf(offset.dot(side)) - half_size.dot(side.abs())
	var center := down * ((reach + 1.0) * 0.5)
	var gap := (offset - center).abs() - half_size - down.abs() * ((reach - 1.0) * 0.5)
	var edge := maxf(side_gap, maxf(gap.x, gap.y))
	return 1.0 - smoothstep(-1.0, 7.0, edge)


# A plane over a rectangle. The usual case is flat. A ramp has
# z = top + grade * (x - center.x) and x = projected.x + down.x * z.
func _push(rect: Rect2, top: float, camera: Vector2, half_view: Vector2, down: Vector2, grade := 0.0) -> void:
	var side := down.orthogonal()
	var half_size := rect.size * .5
	var center := rect.get_center()
	var rel := center - camera
	var h := top + absf(grade) * half_size.x
	var x := rel.dot(side)
	var width := half_size.dot(side.abs())
	if (_count == MAX_BLOCKS or absf(x) > half_view.x + width + 6.0
			or absf(rel.dot(down) - h * .5) > half_view.y + half_size.dot(down.abs()) + h * .5 + 6.0):
		return
	_blocks[_count] = Vector4(rect.position.x, rect.position.y, rect.end.x, rect.end.y)
	var plane := Vector2(top - grade * center.x, grade) / (1.0 - grade * down.x)
	_planes[_count] = Vector4(plane.x, plane.y, x, width)
	_count += 1


func update(dt: float, world: WorldData, apt: ApartmentBuildingSystem, rv: RvSystem,
		cars: Array, eye: Vector3, inside: bool, down: Vector2, camera: Vector2,
		half_view: Vector2, tilt: ShaderMaterial, spacing: float) -> void:
	var actor := Vector2(eye.x, eye.y)
	_count = 0
	_target = 0.0
	var street := not inside and not apt.in_building and not rv.driving and not rv.is_in_transit()
	# The character aperture is a street effect. Do not carry an outdoor
	# fade into the first indoor frame, even if the simulation is paused.
	if inside or apt.in_building:
		opening = 0.0
	for block in world.apartments:
		var roof := block.roof_deck_z(spacing)
		var top := lerpf(eye.z + 12.0, roof, block.roof_alpha) if block.in_building else roof
		for piece:Rect2 in block.footprint_parts():
			_push(piece,top,camera,half_view,down)
	for building in _buildings:
		_push(building.rect, building.view_height, camera, half_view, down)
	for deck in world.terrain.overpass_decks:
		if deck.deck_alpha <= .004:
			continue
		var rect: Rect2 = deck.rect
		_push(rect, deck.z * deck.deck_alpha, camera, half_view, down)
		if street:
			_target = maxf(_target, coverage(rect.get_center() - actor, rect.size * .5, down, deck.z - eye.z))
	for ramp in world.terrain.ramps:
		var rect: Rect2 = ramp.rect
		var grade := (float(ramp.z1) - float(ramp.z0)) / rect.size.x
		var top := (float(ramp.z1) + float(ramp.z0)) * .5
		_push(rect, top, camera, half_view, down, grade)
		if street and not rect.has_point(actor):
			var offset := rect.get_center() - actor
			var reach := (top - grade * offset.x - eye.z) / (1.0 - grade * down.x)
			_target = maxf(_target, coverage(offset, rect.size * .5, down, reach))
	if street:
		for obstacle: Dictionary in world.chunks.shade_near(actor):
			var rect: Rect2 = obstacle.rect
			var h: float = obstacle.get("view_height", obstacle.height)
			if obstacle.has("apartment"):
				h = obstacle.apartment.roof_deck_z(spacing)
			elif obstacle.has("crown_height"):
				h = obstacle.crown_height * spacing
			elif obstacle.has("ridge"):
				var ridge: Rect2 = obstacle.ridge
				_target = maxf(_target, coverage(ridge.get_center() - actor, ridge.size * .5, down, h - eye.z))
				h = obstacle.eaves
			# A blade sign can cover the actor even with its post far to
			# one side. Use only the projecting layers for this second test.
			if obstacle.has("canopy"):
				var panel:Rect2 = obstacle.canopy
				var start := maxf(0., obstacle.canopy_from*spacing-eye.z-23.)
				var delta := panel.get_center()-actor-down*start
				_target = maxf(_target, coverage(delta,panel.size*.5,down,h-eye.z-start))
			var amount := coverage(rect.get_center() - actor, rect.size * .5, down, h - eye.z)
			_target = maxf(_target, amount * (.42 if rect.size.length_squared() < 225.0 else 1.0))
			if _target >= .999:
				break
	if street and _target < .999:
		for prop in _props:
			var half_size := Vector2.ONE * prop.w
			_target = maxf(_target, coverage(Vector2(prop.x, prop.y) - actor, half_size, down, prop.z - eye.z))
		_target = maxf(_target, coverage((rv.pos - actor).rotated(-rv.angle),
			Vector2(RvSystem.HALF_LEN, RvSystem.HALF_WID), down.rotated(-rv.angle),
			rv.terrain_z + 61.0 * spacing * RvSystem.RV_SCALE * RvSystem.RV_SP_MUL - eye.z))
		for car in cars:
			var offset: Vector2 = car.pos - actor
			if offset.length_squared() < 4096.0:
				var model: Dictionary = VehicleVisuals.MODELS[car.model]
				_target = maxf(_target, coverage(offset.rotated(-car.rot),
					Vector2(model.length * .5, model.track_half), down.rotated(-car.rot),
					float(model.slices) * VehicleVisuals.TRAFFIC_SLICE_STEP * spacing - eye.z))
	var rate := 27.0 if _target > opening else 11.0
	opening = lerpf(opening, _target, 1.0 if _first else 1.0 - exp(-rate * dt))
	indoors = lerpf(indoors, float(inside), 1.0 if _first else 1.0 - exp(-6.5 * dt))
	_first = false
	tilt.set_shader_parameter("lens_camera", Vector4(camera.x, camera.y, half_view.x, half_view.y))
	tilt.set_shader_parameter("lens_down", down)
	tilt.set_shader_parameter("lens_actor", eye)
	tilt.set_shader_parameter("lens_indoor", indoors)
	tilt.set_shader_parameter("block_count", _count)
	if _count:
		tilt.set_shader_parameter("blocks", _blocks)
		tilt.set_shader_parameter("planes", _planes)
