class_name StackRenderer2D
extends Node2D

# High-performance batched 2.5D Sprite Stacking renderer with:
# - True per-pixel 3D normal-mapped sunlight & dynamic multi-source point/spot lights
# - Crisp outer-edge pixel outline for interactables
# - Continuous, gap-free, uniform-alpha CanvasGroup projected sun & point-light shadows
# - Frustum culling & adaptive horde LOD

const SHADER_SHADOW := preload("res://shaders/shadow_union.gdshader")
const SHADER_STACK := preload("res://shaders/stack_lighting.gdshader")
const SHADER_OUTLINE := preload("res://shaders/stack_outline.gdshader")
const MAX_LIGHTS := 16
const MAX_DARK_Z := 8
const Z_BUCKETS := 640
const Z_MIN_OFFSET := 32.0
const Z_BUCKET_SCALE := 2.0  # 0.5u precision covering z = -32..+287.5 (sunken lowlands -> overpasses -> 5+ story rooftops!)

var items: Array[Dictionary] = []
var tracers: Array[Dictionary] = []
var muzzle_flashes: Array[Dictionary] = []
var particles: Array[Dictionary] = []
var slashes: Array[Dictionary] = []
var sound_ripples: Array[Dictionary] = []
var dark_zombies: Array[Dictionary] = []
var leaves: Array[Dictionary] = []
var blood_pools: Array[Dictionary] = []
var active_lights: Array[Dictionary] = []
var player_pos_3d: Vector3 = Vector3.ZERO

var camera_rotation: float = 0.0
var layer_spacing: float = 0.85
var lens := preload("res://scripts/street_lens.gd").new()
var clouds := preload("res://scripts/cloud_field.gd").new()
var wetness := 0.0
var _sun_mat := ShaderMaterial.new()
var _local_shadow_mat := ShaderMaterial.new()
var _ground_ref: ShaderMaterial
var shadow_gain := 1.0
var sun_dir: Vector3 = Vector3(0.55, 0.35, 0.75)
var sun_color: Color = Color(1.05, 0.88, 0.70)
var ambient_color: Color = Color(0.36, 0.38, 0.44)
var night_mix: float = 0.0
var clock_hour := 0.0
var wind_time: float = 0.0
var wind_strength: float = 1.0
var _leaf_phase := 0.0
var outline_color: Color = Color(0.95, 0.96, 0.98, 0.96)
var occ_tex: Texture2D = null
var occ_origin: Vector2 = Vector2.ZERO
var occ_ax: Vector2 = Vector2.RIGHT
var occ_ay: Vector2 = Vector2.DOWN
var occ_size: Vector2 = Vector2.ONE
var occ_params: Vector4 = Vector4(0.0, 0.0, 2.0, 0.0) # floor_z, ceil_z, step_len, active
var view_center: Vector2 = Vector2.ZERO
var view_half_extents: Vector2 = Vector2(360.0, 220.0)

var _stack_mat := ShaderMaterial.new()
var _outline_mat := ShaderMaterial.new()
var _visible_cache: Array[Dictionary] = []
var _view_up := Vector2.UP
var _view_right := Vector2.RIGHT
var _z_buckets: Array = []
var _contacts := Node2D.new()
var _footprint := GradientTexture2D.new()
var _blood_node := Node2D.new()
var _sun_shadow_group := CanvasGroup.new()
var _sun_shadow_node := Node2D.new()
var _shadow_group := CanvasGroup.new()
var _shadow_node := Node2D.new()
var _static_node := Node2D.new()
# On an elevated landing only the middle buckets are immutable. Draw the
# occupants above this band as normal, preserving the same half-unit order.
var deck_plane:=0.
var _deck_node:=Node2D.new()
var _deck_bin:=Z_BUCKETS
var _deck_items:Array[Dictionary]=[]
var _static_items: Array[Dictionary] = []
var _static_sig: int = -1
# Reuse only a contiguous suffix of the SAME sorted buckets. Move the
# split up when a moving object reaches it, then fall back to the full pass
# when elevated actors reach the last boundary. Never move a whole
# building under actors. Cut at the lower edge of a rounded half-unit bin.
const STREET_SPLIT := 24.0 - 0.5 / Z_BUCKET_SCALE
# A resident can be lifted by 15 units and stretch to 1.2 times its height.
# Keep that entire animation below one split instead of toggling every vault.
const VAULT_SPLIT := 40.0 - 0.5 / Z_BUCKET_SCALE
const BRIDGE_SPLIT := 56.0 - 0.5 / Z_BUCKET_SCALE
var _cache_anchor := Vector2(INF, INF)
var _draw_angle := INF
var reserve_climb := false
var _split_z := STREET_SPLIT
var _upper_bin := 0
var _reuse_upper := false
var _depth_order: Array[Vector2] = []


var power_wires: Array[Array] = []
var axe_charge_arc: Dictionary = {}
var _outline_group := CanvasGroup.new()
var _outline_node := Node2D.new()
var _fx_node := Node2D.new()

var _u_pos: Array[Vector4] = []
var _u_col: Array[Vector4] = []
var _u_dir: Array[Vector2] = []
var _u_dark_z_pos: Array[Vector4] = []
var _u_dark_z_dir: Array[Vector2] = []
var _last_stack_occ_tex: Texture2D = null
var _last_ground_occ_tex: Texture2D = null
var _atlas := StackTextureAtlas.new()
var _tower_shadows: Array[LaneResidence] = []
var _prime_residences := false
var _shadow_ground := PackedVector2Array()
var room_extent := Vector4.ZERO
var room_reveal := 0.0
var room_annexes := PackedVector4Array()


var _wire_node := Node2D.new()
var _wire_mat := ShaderMaterial.new()
var _wire_angle := INF
var _wire_count := -1
var hand_surface := false
var _measured_windows := false


func _select_stack_shader() -> void:
	if hand_surface:
		_stack_mat.shader = preload("res://shaders/hand_stack.gdshader")
	elif _measured_windows:
		_stack_mat.shader = preload("res://shaders/residence_stack.gdshader")
	else:
		_stack_mat.shader = SHADER_STACK
	clouds.bind(_stack_mat)


func _ready() -> void:
	_select_stack_shader()
	material = _stack_mat
	_sun_mat.shader = SHADER_SHADOW
	_local_shadow_mat.shader = SHADER_SHADOW
	clouds.bind(_sun_mat)
	clouds.bind(_local_shadow_mat)
	_sun_shadow_group.material = _sun_mat
	_shadow_group.material = _local_shadow_mat
	_local_shadow_mat.set_shader_parameter("u_penumbra", 1.65)

	_u_pos.resize(MAX_LIGHTS)
	_u_col.resize(MAX_LIGHTS)
	_u_dir.resize(MAX_LIGHTS)
	for i in MAX_LIGHTS:
		_u_pos[i] = Vector4.ZERO
		_u_col[i] = Vector4.ZERO
		_u_dir[i] = Vector2.RIGHT
	_u_dark_z_pos.resize(MAX_DARK_Z)
	_u_dark_z_dir.resize(MAX_DARK_Z)
	for i in MAX_DARK_Z:
		_u_dark_z_pos[i] = Vector4.ZERO
		_u_dark_z_dir[i] = Vector2.RIGHT

	_z_buckets.resize(Z_BUCKETS)
	for b in Z_BUCKETS:
		_z_buckets[b] = []

	_footprint.gradient = Gradient.new()
	_footprint.gradient.offsets = PackedFloat32Array([0.0, 0.65, 0.82, 1.0])
	_footprint.gradient.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0.58), Color(1, 1, 1, 0)])
	_footprint.fill = GradientTexture2D.FILL_SQUARE
	_footprint.fill_from = Vector2(0.5, 0.5)
	_footprint.fill_to = Vector2(1, 0.5)
	_footprint.width = 96
	_footprint.height = 96
	_contacts.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_contacts.z_index = -7
	_contacts.draw.connect(_draw_contacts)
	add_child(_contacts)

	_blood_node.z_index = -8
	_blood_node.use_parent_material = false
	_blood_node.draw.connect(_draw_blood_pools)
	add_child(_blood_node)

	# Dedicated CanvasGroup for directional Sun shadows -> smooth dawn/dusk fade-in/out with ZERO night overhead!
	_sun_shadow_group.z_index = -6
	_sun_shadow_group.use_parent_material = false
	_sun_shadow_group.self_modulate = Color(1.0, 1.0, 1.0, 0.34)
	add_child(_sun_shadow_group)

	_sun_shadow_node.use_parent_material = false
	_sun_shadow_node.draw.connect(_draw_sun_shadows)
	_sun_shadow_group.add_child(_sun_shadow_node)

	# Dedicated CanvasGroup for dynamic point-light & spotlight shadows -> smooth distance/cone fade-in/out!
	_shadow_group.z_index = -5
	_shadow_group.use_parent_material = false
	_shadow_group.self_modulate = Color(1.0, 1.0, 1.0, 0.44)
	add_child(_shadow_group)

	_shadow_node.use_parent_material = false
	_shadow_node.draw.connect(_draw_light_shadows)
	_shadow_group.add_child(_shadow_node)

	# Flattened CanvasGroup for pure outer-contour-only silhouette outlines (zero internal slice lines!)
	_outline_mat.shader = SHADER_OUTLINE
	_outline_group.z_index = 2
	_outline_group.use_parent_material = false
	_outline_group.material = _outline_mat
	_outline_group.fit_margin = 16.0
	add_child(_outline_group)

	_outline_node.use_parent_material = false
	_outline_node.draw.connect(_draw_outlines)
	_outline_group.add_child(_outline_node)

	_wire_mat.shader = preload("res://shaders/wire_clearance.gdshader")
	_wire_node.material = _wire_mat
	_wire_node.z_index = 10
	_wire_node.draw.connect(_draw_wires)
	add_child(_wire_node)
	_fx_node.z_index = 10
	_fx_node.use_parent_material = false
	_fx_node.draw.connect(_draw_fx)
	add_child(_fx_node)

	_static_node.z_index = 1
	_static_node.use_parent_material = true
	_static_node.draw.connect(_draw_static_cache)
	add_child(_static_node)
	_deck_node.z_index=1
	_deck_node.use_parent_material=true
	_deck_node.draw.connect(_draw_deck)
	add_child(_deck_node)


func view_radius() -> float:
	return view_half_extents.length() + 340.0


func bind_district(world: WorldData) -> void:
	lens.bind(world, layer_spacing)
	_cache_anchor = Vector2(INF, INF)
	# Immutable street props only. Radius includes all rotations, contacts,
	# grade, foliage and the longest point-light shadow (1.85 times height).
	# The player, moving cars, doors, loot and actors never use these bounds.
	for prop in world.static_props:
		if prop.has("fixed_span"):
			continue
		prop.erase("slice_run")
		var tex: Texture2D = prop.tex
		if world.ready_districts.is_empty():
			_atlas.prepare(tex,prop.slices,prop.rows)
		var size := tex.get_size() * Vector2(prop.scale) / Vector2(prop.slices, prop.rows)
		var pad := 12.0 + absf(float(prop.get("surface_grade", 0.0))) * size.x
		pad += absf(float(prop.get("wind_sway", 0.0))) * 3.0 + Vector2(prop.lean_vec).length() * 5.0
		pad += absf(float(prop.get("z_offset", 0.0)))
		var reach := (int(prop.slices) - 1) * float(prop.spacing_mul) * Vector2(prop.scale).y
		prop["fixed_span"] = Vector2(size.length() * .5 + pad, reach * (1.0 if prop.get("no_shadow", false) else 1.85))
	var edge := WorldData.TEX_GROUND.get_size() * .5
	if not world.ready_districts.is_empty():
		edge = Vector2(world.world_half_w,world.world_half_h)
	_shadow_ground = PackedVector2Array([-edge, Vector2(edge.x, -edge.y), edge, Vector2(-edge.x, edge.y)])
	_tower_shadows.clear()
	var has_windows := false
	for block in world.apartments:
		if block is LaneResidence:
			_tower_shadows.append(block)
			has_windows = has_windows or block.uses_window_heights()
	# Only opted-in districts need the aperture path. Keep old worlds on
	# their original program without a per-fragment building type check.
	if not hand_surface and has_windows != _measured_windows:
		_measured_windows = has_windows
		if is_node_ready(): _select_stack_shader()
	if world.ready_districts.is_empty():
		_prime_residences = not _tower_shadows.is_empty()


func apartment_in_view(block: ApartmentBuildingSystem) -> bool:
	# Test the complete rotated projection including eaves, court furniture,
	# and the local shadows of low props. The distant sun shadow is independent.
	var lot: Rect2 = block.render_bounds
	var up := Vector2.UP.rotated(camera_rotation)
	var right := up.orthogonal()
	var rel := lot.get_center() - view_center
	var half_size := lot.size * .5
	if absf(rel.dot(right)) > view_half_extents.x + half_size.dot(right.abs()) + 44.0:
		return false
	var height := block.roof_deck_z(layer_spacing) + block.slice_step(layer_spacing) * 27.0
	return absf(rel.dot(up) + height * .5) <= view_half_extents.y + half_size.dot(up.abs()) + height * .5 + 44.0


# One typed light buffer is shared by both lit materials and the CPU
# shadow pass. No per-caster dictionary lookups or repeated unpacking.
func _prepare_lights() -> int:
	var count := mini(active_lights.size(), MAX_LIGHTS)
	for i in count:
		var l: Dictionary = active_lights[i]
		var lp: Vector2 = l.pos
		var lz: float = l.z
		var rad: float = l.radius
		var col: Color = l.color
		var cone: float = l.get("cone_cos", -1.0)
		var ldir: Vector2 = l.get("dir", Vector2.RIGHT)
		_u_pos[i] = Vector4(lp.x, lp.y, lz, rad)
		_u_col[i] = Vector4(col.r, col.g, col.b, cone)
		_u_dir[i] = ldir
	return count


func _submit_floor_cover() -> void:
	# A single pair of wings is enough as a conservative optimisation.
	# Additional districts and moving actors never rely on this for visibility.
	for block in _tower_shadows:
		if not apartment_in_view(block):
			continue
		if block.modular or block.loft or block.garden:
			continue
		var plate := block.solid_wing()
		var half_span := plate.size * .5
		var pitch := block.slice_step(layer_spacing) * ApartmentBuildingSystem.STORY_SLICES
		var center := plate.get_center()
		_stack_mat.set_shader_parameter("u_plate_origin", Vector3(block.origin.x, center.y, pitch))
		_stack_mat.set_shader_parameter("u_plate_run", Vector4(half_span.x, half_span.y,
			block.origin.x - center.x, block.solid_top(layer_spacing)))
		return
	_stack_mat.set_shader_parameter("u_plate_run", Vector4.ZERO)


func sync_and_redraw(ground_mat: ShaderMaterial) -> void:
	var up_dir := Vector2.UP.rotated(camera_rotation)
	_view_up = up_dir
	_view_right = -up_dir.orthogonal()
	var down_dir := -up_dir
	# Rotation-safe frustum radius so rotating the camera NEVER pops wide buildings or items near edges!
	var view_rad := view_radius()
	if view_center.distance_squared_to(_cache_anchor) > 16.0:
		_cache_anchor = view_center
	var drift := view_center - _cache_anchor

	_depth_order.clear()
	for idx in items.size():
		var item := items[idx]
		var op: float = item.get("opacity", 1.0)
		if op <= 0.004:
			continue
		var p: Vector2 = item.pos
		if absf(p.x - view_center.x) > view_rad or absf(p.y - view_center.y) > view_rad:
			continue
		# Let the initial atlas fill remain independent of fine camera motion.
		# Reject offscreen scenery before building the depth and shadow lists.
		if not _prime_residences and item.has("fixed_span"):
			var span: Vector2 = item.fixed_span
			var radius := span.x + span.y * layer_spacing
			var rel := p - view_center
			if absf(rel.dot(_view_right)) > view_half_extents.x + radius or absf(rel.dot(up_dir)) > view_half_extents.y + radius:
				continue
		# Native lexicographic sort. Submission index resolves every depth tie.
		var depth := down_dir.dot(p) + float(item.get("depth_bias", 0.0))
		_depth_order.append(Vector2(depth, idx))
	_depth_order.sort()
	_visible_cache.clear()
	_static_items.clear()
	# A rotating view changes every upper transform. Bucket it once together
	# with the street, with the same per-slice clipping and depth ties. The
	# first stable frame records a reusable suffix at the new orientation.
	_deck_items.clear()
	_deck_bin=roundi((deck_plane+Z_MIN_OFFSET)*Z_BUCKET_SCALE) if deck_plane>72. else Z_BUCKETS
	_reuse_upper = camera_rotation == _draw_angle
	_draw_angle = camera_rotation
	_split_z = VAULT_SPLIT if reserve_climb else STREET_SPLIT
	for order in _depth_order:
		var item := items[int(order.y)]
		_visible_cache.append(item)
		_atlas.prepare(item.tex, item.slices, item.rows)
		if not _reuse_upper:
			continue
		var z: float = item.get("z_offset", 0.0)
		var step := float(item.spacing_mul) * layer_spacing * Vector2(item.scale).y
		var top := z + (int(item.slices) - 1) * step
		if top < STREET_SPLIT:
			continue
		if _deck_bin<Z_BUCKETS and roundi((top+Z_MIN_OFFSET)*Z_BUCKET_SCALE)>=_deck_bin:
			_deck_items.append(item)
			if roundi((z+Z_MIN_OFFSET)*Z_BUCKET_SCALE)>=_deck_bin and not item.has("surface_grade"):
				continue
		var material_key: float = item.get("holo",lens.surface.get(item.tex, 0.0))
		# Cull the upper sweep before hashing, not when replaying it. Panning
		# only changes the cache when another roof can actually enter the frame.
		var tex: Texture2D = item.tex
		var size:Vector2=item.sub_rect.size if item.has("sub_rect") else tex.get_size()/Vector2(item.slices,item.rows)
		var radius := (size * Vector2(item.scale)).length() * .5 + Vector2(item.lean_vec).length() * 5.0 + 8.0
		var p: Vector2 = item.pos
		if item.has("surface_grade"):
			radius += absf(float(item.surface_grade)) * size.x
		# Keep four units of camera shake inside the eight-unit safety margin
		# without changing the cached set. Actual draw transforms remain exact.
		p += drift
		if not item.has("indoor_shadow") and not _sweep_reaches_view(p + up_dir * maxf(z, STREET_SPLIT), p + up_dir * top, radius):
			continue
		var residential:=item.has("slice_extent")
		var scenery := residential or material_key != 0.0 or item.has("wind_sway") or tex == WorldData.TEX_RV_ROOF
		if (not scenery or item.has("split_layer") or item.has("glass_panes")
				or item.has("crack_stage") or item.has("indoor_shadow") or (item.has("holo") and not residential) or item.get("outline_only", false)):
			_split_z = maxf(_split_z, VAULT_SPLIT if top < VAULT_SPLIT else BRIDGE_SPLIT)
			_reuse_upper = top < BRIDGE_SPLIT
			continue
		_static_items.append(item)
	# The cut can rise during a vault. Changes below the new cut cannot
	# invalidate a cached roof and must not re-record its drawing commands.
	var sig := hash(Vector2(camera_rotation, layer_spacing))
	for item in _static_items:
		var z: float = item.get("z_offset", 0.0)
		var step := float(item.spacing_mul) * layer_spacing * Vector2(item.scale).y
		if z + (int(item.slices) - 1) * step < _split_z:
			continue
		sig = hash([sig, item.tex, item.pos, item.rot, item.scale, item.row, item.rows, item.lean_vec,
			item.slices, step, item.lod_step, z, item.get("wind_sway"), item.get("wind_trunk_frac"),
			item.get("sub_rect"), item.get("holo"), item.get("surface_grade"), item.get("opacity"), item.get("painted"), item.flash])
	# Stages of a resident can change en route without its position changing.
	# Include the small shared roster and trees before sealing the initial
	# page, independently of which ones happen to be in the starting view.
	if _prime_residences:
		for tex in WorldData.TEX_TREE_REAL:
			_atlas.prepare(tex, 44, 1)
		for tex in WorldData.TEX_OUTFITS:
			_atlas.prepare(tex, 24, 15)
		for tex in WorldData.TEX_ZOMBIES + [WorldData.TEX_ZOMBIE_BURN_1,
				WorldData.TEX_ZOMBIE_BURN_2, WorldData.TEX_ZOMBIE_SKELETON]:
			_atlas.prepare(tex, 24, 23)
		_tower_shadows[0].prepare_textures(_atlas, layer_spacing)
		# Seal shared facade variants and shop doors before camera rotation.
		for run in LaneResidence.RUNS:
			_atlas.prepare(run,28,4)
		for lintel in LaneResidence.LINTELS:
			_atlas.prepare(lintel,28,1)
		for part in WorldData.Buildings.PARTS:
			_atlas.prepare(part.base,16,2)
			_atlas.prepare(part.shell,32,4)
		for roof in WorldData.Buildings.ROOFS:
			_atlas.prepare(roof.tex,29,1)
		for porch in [LaneResidence.PORCH,LaneResidence.LOFT_PORCH,LaneResidence.GARDEN_PORCH]:
			_atlas.prepare(porch,12,1)
		_atlas.prepare(LaneResidence.GARDEN_COURT,18,1)
		_atlas.prepare(WorldData.GUARD_ROOF,7,1)
		for door in EnterableShop.MARKET_DOORS:
			_atlas.prepare(door,EnterableShop.DOOR_SLICES,1)
		_prime_residences = false
	_atlas.flush()
	_upper_bin = roundi((_split_z + Z_MIN_OFFSET) * Z_BUCKET_SCALE)
	sig = hash(Vector3i(sig, _upper_bin, _deck_bin))
	_deck_node.visible=_reuse_upper and _deck_bin<Z_BUCKETS
	if _deck_node.visible: _deck_node.queue_redraw()
	var was_visible := _static_node.visible
	_static_node.visible = _reuse_upper and not _static_items.is_empty()
	if _static_node.visible and (sig != _static_sig or not was_visible):
		_static_node.queue_redraw()
	_static_sig = sig

	var count := _prepare_lights()

	var sun_v3 := Vector3(sun_color.r, sun_color.g, sun_color.b)
	var amb_v3 := Vector3(ambient_color.r, ambient_color.g, ambient_color.b)

	clouds.submit(_stack_mat)
	_stack_mat.set_shader_parameter("u_wetness", wetness)
	_stack_mat.set_shader_parameter("u_opening", lens.opening)
	_stack_mat.set_shader_parameter("u_night", night_mix)
	var minute := clock_hour*TAU
	_stack_mat.set_shader_parameter("u_hands",Vector4(sin(minute/12.),cos(minute/12.),sin(minute),cos(minute)))
	_stack_mat.set_shader_parameter("u_sun_dir", sun_dir)
	_stack_mat.set_shader_parameter("u_sun_color", sun_v3)
	_stack_mat.set_shader_parameter("u_ambient_color", amb_v3)
	_stack_mat.set_shader_parameter("u_up_dir", up_dir)
	_stack_mat.set_shader_parameter("u_wind_strength", wind_strength)
	_stack_mat.set_shader_parameter("u_leaf_phase", _leaf_phase)
	_stack_mat.set_shader_parameter("u_wind_phase", fposmod(wind_time * 1.35, TAU * 100.0))
	_stack_mat.set_shader_parameter("u_sun_proj", WorldData.shadow_proj_vec(sun_dir))
	_stack_mat.set_shader_parameter("u_shadow_step", layer_spacing)
	_stack_mat.set_shader_parameter("u_light_count", count)
	_stack_mat.set_shader_parameter("u_light_pos", _u_pos)
	_stack_mat.set_shader_parameter("u_light_col", _u_col)
	_stack_mat.set_shader_parameter("u_light_dir", _u_dir)
	if occ_tex != null and occ_tex != _last_stack_occ_tex:
		_stack_mat.set_shader_parameter("u_occ_map", occ_tex)
		_last_stack_occ_tex = occ_tex
	_stack_mat.set_shader_parameter("u_occ_origin", occ_origin)
	_stack_mat.set_shader_parameter("u_occ_ax", occ_ax)
	_stack_mat.set_shader_parameter("u_occ_ay", occ_ay)
	var dz_count := mini(dark_zombies.size(), MAX_DARK_Z)
	for i in dz_count:
		var dz: Dictionary = dark_zombies[i]
		var zp: Vector2 = dz.pos
		_u_dark_z_pos[i] = Vector4(zp.x, zp.y, float(dz.z), float(dz.alpha))
		_u_dark_z_dir[i] = Vector2(dz.dir)

	_stack_mat.set_shader_parameter("u_occ_size", occ_size)
	_stack_mat.set_shader_parameter("u_occ_params", occ_params)
	_stack_mat.set_shader_parameter("u_room_extent", room_extent)
	_stack_mat.set_shader_parameter("u_room_reveal", room_reveal)
	_stack_mat.set_shader_parameter("u_annex_count", room_annexes.size())
	if not room_annexes.is_empty():
		_stack_mat.set_shader_parameter("u_annexes", room_annexes)
	_submit_floor_cover()
	_stack_mat.set_shader_parameter("u_player_pos", player_pos_3d)
	_stack_mat.set_shader_parameter("u_dark_z_count", dz_count)
	_stack_mat.set_shader_parameter("u_dark_z_pos", _u_dark_z_pos)
	_stack_mat.set_shader_parameter("u_dark_z_dir", _u_dark_z_dir)

	if ground_mat != null:
		if _ground_ref != ground_mat:
			_ground_ref = ground_mat
			_last_ground_occ_tex = null
			clouds.bind(ground_mat)
		clouds.submit(ground_mat)
		ground_mat.set_shader_parameter("u_up_dir", up_dir)
		ground_mat.set_shader_parameter("u_sun_dir", sun_dir)
		ground_mat.set_shader_parameter("u_sun_color", sun_v3)
		ground_mat.set_shader_parameter("u_ambient_color", amb_v3)
		ground_mat.set_shader_parameter("u_light_count", count)
		ground_mat.set_shader_parameter("u_light_pos", _u_pos)
		ground_mat.set_shader_parameter("u_light_col", _u_col)
		ground_mat.set_shader_parameter("u_light_dir", _u_dir)
		if occ_tex != null and occ_tex != _last_ground_occ_tex:
			ground_mat.set_shader_parameter("u_occ_map", occ_tex)
			_last_ground_occ_tex = occ_tex
		ground_mat.set_shader_parameter("u_occ_origin", occ_origin)
		ground_mat.set_shader_parameter("u_occ_ax", occ_ax)
		ground_mat.set_shader_parameter("u_occ_ay", occ_ay)
		ground_mat.set_shader_parameter("u_occ_size", occ_size)
		ground_mat.set_shader_parameter("u_occ_params", occ_params)
		ground_mat.set_shader_parameter("u_player_pos", player_pos_3d)
		ground_mat.set_shader_parameter("u_dark_z_count", dz_count)
		ground_mat.set_shader_parameter("u_dark_z_pos", _u_dark_z_pos)
		ground_mat.set_shader_parameter("u_dark_z_dir", _u_dark_z_dir)

	# Smooth dawn/dusk fade for directional Sun shadows (hidden completely at deep night -> zero GPU cost!)
	var sun_strength := clampf(1.0 - night_mix * 1.15, 0.0, 1.0)
	var sun_fade := shadow_gain * smoothstep(0.02, 0.42, sun_strength)
	_sun_shadow_group.visible = sun_fade > 0.005
	if _sun_shadow_group.visible:
		clouds.submit(_sun_mat)
		_sun_mat.set_shader_parameter("u_penumbra", 1.0 + (1.0 - sun_dir.z) * 0.9)
		_sun_shadow_group.self_modulate = Color(1.0, 1.0, 1.0, 0.44 * sun_fade)
		_sun_shadow_node.queue_redraw()

	# Dynamic point/spotlight shadows (hidden when no lights are active -> zero daytime cost!)
	_shadow_group.visible = active_lights.size() > 0
	if _shadow_group.visible:
		_shadow_group.self_modulate = Color(1.0, 1.0, 1.0, lerpf(0.36, 0.48, night_mix))
		_shadow_node.queue_redraw()

	_contacts.queue_redraw()
	_blood_node.queue_redraw()
	queue_redraw()
	_outline_mat.set_shader_parameter("outline_color", outline_color)
	_outline_node.queue_redraw()
	_wire_mat.set_shader_parameter("body", Vector2(player_pos_3d.x, player_pos_3d.y) + up_dir * (player_pos_3d.z + 9.0))
	if _wire_angle != camera_rotation or _wire_count != power_wires.size():
		_wire_angle = camera_rotation
		_wire_count = power_wires.size()
		_wire_node.queue_redraw()
	_fx_node.queue_redraw()


func _draw_contacts() -> void:
	# Ambient contact on the ground plane survives overcast weather.
	# Roof cutaways, upper floors, passengers and bridges do not stamp the street.
	for item in _visible_cache:
		if item.get("no_shadow", false) or item.get("indoor_shadow", false) or item.get("z_offset", 0.0) > 1.5:
			continue
		if item.has("contact_size"):
			var size: Vector2 = item.contact_size
			_contacts.draw_set_transform(item.pos, item.rot)
			_contacts.draw_texture_rect(_footprint, Rect2(-size * 0.5, size), false, Color(0.012, 0.019, 0.033, 0.59))
		elif item.has("split_layer") or item.has("wind_sway"):
			var span := 23.0 if item.has("wind_sway") else 17.0
			_contacts.draw_set_transform(item.pos, item.rot)
			var rect := Rect2(-0.5 * span, -0.5 * span, span, span)
			_contacts.draw_texture_rect(LightLayer2D.GLOW_TEX, rect, false, Color(0.012, 0.019, 0.033, 0.55 * item.get("opacity", 1.0)))


func _draw_blood_pools() -> void:
	var max_dx := view_half_extents.x + 88.0
	var max_dy := view_half_extents.y + 88.0
	var dark_col := Color(0.32, 0.03, 0.04, 0.92)
	for bp in blood_pools:
		var p: Vector2 = bp.pos
		if absf(p.x - view_center.x) > max_dx or absf(p.y - view_center.y) > max_dy:
			continue
		var r: float = bp.radius
		if r < 0.7:
			continue
		# Crisp pixel-snapped organic irregular blood pool (zero smooth circles!)
		var cx := floorf(p.x)
		var cy := floorf(p.y)
		var seed_f := float(bp.get("seed", int(absf(p.x * 13.0 + p.y * 29.0)) % 997))
		var ir := int(ceilf(r * 1.25))
		for dy in range(-ir, ir + 1):
			var span_start := 9999
			var span_end := -9999
			for dx in range(-ir, ir + 1):
				var ang := atan2(float(dy), float(dx))
				var wob := 0.78 + 0.24 * sin(ang * 3.0 + seed_f) + 0.18 * cos(ang * 5.0 - seed_f * 1.7) + 0.12 * sin(ang * 2.0 + seed_f * 0.6)
				var rr := r * wob
				if float(dx * dx + dy * dy) <= rr * rr:
					if span_start == 9999:
						span_start = dx
					span_end = dx
				elif span_start != 9999:
					_blood_node.draw_rect(Rect2(cx + float(span_start), cy + float(dy), float(span_end - span_start + 1), 1.0), dark_col)
					span_start = 9999
			if span_start != 9999:
				_blood_node.draw_rect(Rect2(cx + float(span_start), cy + float(dy), float(span_end - span_start + 1), 1.0), dark_col)
		# Irregular stray pixel blood splatters flicked around the puddle perimeter
		if r >= 2.2:
			var drops := mini(6, int(r * 0.75))
			for k in drops:
				var da := seed_f * 1.37 + float(k) * 2.39996
				var dist := r * (1.12 + 0.35 * fposmod(sin(da * 4.1) * 43.7, 1.0))
				var sx := floorf(cx + cos(da) * dist)
				var sy := floorf(cy + sin(da) * dist)
				var sz := 2.0 if (k % 3 == 0 and r > 5.0) else 1.0
				_blood_node.draw_rect(Rect2(sx, sy, sz, 1.0), dark_col)


func advance_wind(dt: float, time: float, gust: bool) -> void:
	wind_time = time
	wind_strength = lerpf(wind_strength, 1.85 if gust else 1.0, 1.0 - exp(-dt * 3.72))
	# Integrate flutter velocity. Both shader oscillators (1 and 0.87)
	# return to the same phase after 100 turns, even across a gust.
	_leaf_phase = fposmod(_leaf_phase + dt * (3.2 + 1.1 * wind_strength), TAU * 100.0)


func _tree_wind_sample(pos: Vector2, frac: float, sway: float, trunk_frac: float) -> Vector4:
	# Returns Vector4(dx, dy, drot, leaf_weight) — trunk stays 100% still, canopy has ultra-gentle breeze breath while leaves rustle!
	var w := smoothstep(trunk_frac, 1.0, frac)
	if w <= 0.001:
		return Vector4.ZERO
	var phase := wind_time * 1.35 + pos.x * 0.032 + pos.y * 0.021 + frac * 1.35
	var wave := sin(phase) + 0.30 * sin(phase * 1.97 + 1.15)
	var amp := w * sway * clampf(wind_strength, 0.5, 1.65)
	return Vector4(wave * 0.22 * amp, cos(phase * 0.82 + 0.4) * 0.10 * amp, sin(phase * 0.75) * 0.004 * amp, w)


func _sweep_reaches_view(start: Vector2, end: Vector2, radius: float) -> bool:
	# All slices lie along this sweep. A circle enclosing the whole footprint
	# covers arbitrary rotations, split-body poses and pixel rasterization.
	var a := start - view_center
	var b := end - view_center
	var limit_x := view_half_extents.x + radius
	var ax := a.dot(_view_right)
	var bx := b.dot(_view_right)
	if minf(ax, bx) > limit_x or maxf(ax, bx) < -limit_x:
		return false
	var limit_y := view_half_extents.y + radius
	var ay := a.dot(_view_up)
	var by := b.dot(_view_up)
	return minf(ay, by) <= limit_y and maxf(ay, by) >= -limit_y


# Project the complete envelope once, clipping to the physical district.
# Even at low sun the building cannot stamp a shadow on the diorama matte.
func _project_shell(rect: Rect2, offset: Vector2) -> void:
	var a := rect.position
	var b := Vector2(rect.end.x, rect.position.y)
	var c := rect.end
	var d := Vector2(rect.position.x, rect.end.y)
	var swept := Geometry2D.convex_hull(PackedVector2Array([
		a, b, c, d, a + offset, b + offset, c + offset, d + offset]))
	swept.resize(swept.size() - 1)  # Godot repeats the first point at the end.
	for face in Geometry2D.intersect_polygons(swept, _shadow_ground):
		_sun_shadow_node.draw_colored_polygon(face, Color(.02, .03, .05))


func _draw_sun_shadows() -> void:
	# Directional Sun Shadows (CanvasGroup self_modulate smoothly fades them in at dawn & out at dusk!)
	var proj := WorldData.shadow_proj_vec(sun_dir)
	for block in _tower_shadows:
		var offset := proj * block.roof_deck_z(layer_spacing)
		var middle:=block.bounds.get_center()
		if _sweep_reaches_view(middle, middle + offset, block.bounds.size.length() * .5):
			_sun_shadow_node.draw_set_transform(Vector2.ZERO)
			for piece:Rect2 in block.footprint_parts(): _project_shell(piece,offset)
	for item in _visible_cache:
		if item.get("no_shadow", false) or item.has("projected_shell") or item.get("z_offset", 0.0) > 4.0:
			continue
		var op: float = float(item.get("opacity", 1.0))
		if op <= 0.02:
			continue
		# Smoothly fade shadow when an object/roof itself fades in or out!
		var sh_a := op * op
		var sh_col := Color(0.02, 0.03, 0.05, sh_a)
		var tex: Texture2D = item.tex
		var slices: int = item.slices
		var rows: int = item.rows
		var row: int = item.row
		var sw := float(tex.get_width()) / float(slices)
		var sh := float(tex.get_height()) / float(rows)
		var sub: Rect2 = item.get("sub_rect", Rect2(0, 0, sw, sh))
		var sc: Vector2 = item.scale
		var sp_mul: float = item.spacing_mul
		var dst := Rect2(-sub.size.x * 0.5, -sub.size.y * 0.5, sub.size.x, sub.size.y)
		var step_h := layer_spacing * sp_mul * sc.y

		var split_l: int = item.get("split_layer", -1)
		var u_rot: float = item.get("upper_rot", item.rot)
		var upper_scale: Vector2 = item.get("upper_scale", sc) if split_l >= 0 else sc
		var u_row: int = item.get("upper_row", row)
		var wind_sway := float(item.get("wind_sway", 0.0))
		var trunk_frac := float(item.get("wind_trunk_frac", 0.34))
		var p: Vector2 = item.pos
		var radius := (sub.size * sc).length() * 0.5 + 3.0 + absf(wind_sway)
		if not _sweep_reaches_view(p, p + proj * (float(slices - 1) * step_h), radius):
			continue
		var inv_max := 1.0 / float(maxi(1, slices - 1))
		var stride := 2 if slices >= 24 else 1
		var ae := _atlas.lookup(tex, slices, rows)
		var use_atlas := not ae.is_empty()
		var draw_tex: Texture2D = ae.tex if use_atlas else tex
		var regions: Array = ae.regions if use_atlas else []
		var full := use_atlas and not item.has("sub_rect")
		var angle: float = item.rot
		var i := 0
		while i < slices:
			var is_up := (split_l >= 0 and i >= split_l)
			var r_use := u_row if is_up else row
			var ang_use := u_rot if is_up else angle
			var src: Rect2
			if full:
				src = regions[r_use * slices + i]
			else:
				var src_pos := (regions[r_use * slices + i] as Rect2).position if use_atlas else Vector2(i * sw, r_use * sh)
				src = Rect2(src_pos + sub.position, sub.size)
			var off := proj * (float(i) * step_h)
			var cur_stride := stride
			if wind_sway > 0.0:
				var frac := float(i) * inv_max
				if frac >= trunk_frac:
					# Project every 3rd porous canopy slice with synchronized wind sway -> moving dappled Komorebi ground shadows!
					var ws := _tree_wind_sample(item.pos, frac, wind_sway, trunk_frac)
					off += Vector2(ws.x, ws.y)
					ang_use += ws.z
					cur_stride = 3
			_sun_shadow_node.draw_set_transform(p + off, ang_use, upper_scale if is_up else sc)
			_sun_shadow_node.draw_texture_rect_region(draw_tex, dst, src, sh_col)
			i += cur_stride


# A single projected silhouette per caster. Weight the displacement itself so
# opposing pools of light shorten the shadow continuously through the crossing.
# Normalizing the sum would flip the shadow by 180 degrees at its midpoint.
func _local_shadow_projection(p: Vector2, point_fade: float) -> Vector3:
	var projected := Vector2.ZERO
	var weight := 0.0
	var strongest := 0.0
	for i in mini(active_lights.size(), MAX_LIGHTS):
		var light := _u_pos[i]
		var offset := p - Vector2(light.x, light.y)
		var radius := light.w
		var d2 := offset.length_squared()
		if d2 <= 6.25 or d2 >= radius * radius:
			continue
		var color := _u_col[i]
		var cone := color.w
		var spot := cone > -0.5
		var visibility := 1.0 if spot else point_fade
		if visibility <= 0.0:
			continue
		var d := offset.length()
		var dir := offset / d
		visibility *= smoothstep(2.5, 9.5, d) * (1.0 - smoothstep(radius * 0.62, radius, d))
		if spot:
			visibility *= smoothstep(cone - 0.10, cone + 0.16, dir.dot(_u_dir[i]))
		var att := 1.0 - d / radius
		var energy := att * att * maxf(color.x, maxf(color.y, color.z)) * (1.45 if spot else 1.0)
		var fade := smoothstep(0.03, 0.24, energy) * visibility
		if fade <= 0.0:
			continue
		var ratio := clampf(d / maxf(9.0, light.z), 0.55, 1.85) if spot else clampf(d / maxf(14.0, light.z), 0.35, 1.35)
		var w := energy * fade
		projected += dir * (w * ratio)
		weight += w
		strongest = maxf(strongest, fade)
	if weight <= 0.0:
		return Vector3.ZERO
	projected /= weight
	return Vector3(projected.x, projected.y, strongest)


func _draw_light_shadows() -> void:
	# Point-Light & Spotlight Shadows with smooth continuous distance, cone-edge & intensity fade-in/out!
	if active_lights.is_empty():
		return
	var sun_strength := clampf(1.0 - night_mix * 1.15, 0.0, 1.0)
	var point_night_fade := 1.0 - smoothstep(0.02, 0.45, sun_strength)

	for item in _visible_cache:
		var slices: int = item.slices
		if slices >= 30 or item.get("no_shadow", false) or item.get("z_offset", 0.0) > 4.0:
			continue
		var op: float = float(item.get("opacity", 1.0))
		if op <= 0.02:
			continue
		var p: Vector2 = item.pos
		var shadow := _local_shadow_projection(p, point_night_fade)
		if shadow.z > 0.015:
			var projection := Vector2(shadow.x, shadow.y)
			var f_comb := clampf(shadow.z * op, 0.0, 1.0)
			# Quadratic per-slice alpha + smooth length emergence so shadows glide in/out seamlessly with ZERO pop!
			var slice_a := f_comb * f_comb
			var len_scale := lerpf(0.28, 1.0, smoothstep(0.0, 0.55, f_comb))
			var sh_col := Color(0.02, 0.03, 0.05, slice_a)
			var tex: Texture2D = item.tex
			var rows: int = item.rows
			var row: int = item.row
			var sw := float(tex.get_width()) / float(slices)
			var sh := float(tex.get_height()) / float(rows)
			var sc: Vector2 = item.scale
			var sp_mul: float = item.spacing_mul
			var dst := Rect2(-sw * 0.5, -sh * 0.5, sw, sh)
			var step_h := layer_spacing * sp_mul * sc.y
			var shadow_end := p + projection * (float(slices - 1) * step_h * len_scale)
			var radius := (Vector2(sw, sh) * sc).length() * 0.5 + 3.0
			if not _sweep_reaches_view(p, shadow_end, radius):
				continue
			var split_l: int = item.get("split_layer", -1)
			var u_rot: float = item.get("upper_rot", item.rot)
			var upper_scale: Vector2 = item.get("upper_scale", sc) if split_l >= 0 else sc
			var u_row: int = item.get("upper_row", row)
			var ae := _atlas.lookup(tex, slices, rows)
			var use_atlas := not ae.is_empty()
			var draw_tex: Texture2D = ae.tex if use_atlas else tex
			var regions: Array = ae.regions if use_atlas else []
			var angle: float = item.rot
			var i := 0
			while i < slices:
				var is_up := (split_l >= 0 and i >= split_l)
				var r_use := u_row if is_up else row
				var ang_use := u_rot if is_up else angle
				var src: Rect2 = regions[r_use * slices + i] if use_atlas else Rect2(i * sw, r_use * sh, sw, sh)
				var off := projection * (float(i) * step_h * len_scale)
				_shadow_node.draw_set_transform(p + off, ang_use, upper_scale if is_up else sc)
				_shadow_node.draw_texture_rect_region(draw_tex, dst, src, sh_col)
				i += 1


func _draw_glass_pane(pane: PackedVector3Array, band: int, tex: Texture2D, origin: Vector2, up_dir: Vector2) -> void:
	# Split only for depth ordering. Each half is one continuous sloped surface.
	var t0 := float(band) * 0.5
	var t1 := t0 + 0.5
	var vertices := [
		pane[0].lerp(pane[2], t0), pane[1].lerp(pane[3], t0),
		pane[1].lerp(pane[3], t1), pane[0].lerp(pane[2], t1),
	]
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for vertex: Vector3 in vertices:
		points.append(origin + Vector2(vertex.x, vertex.y) + up_dir * vertex.z)
		colors.append(Color((vertex.z + Z_MIN_OFFSET) / 320.0, 0.0, lens.PANE, 1.0))
	if absf((points[1] - points[0]).cross(points[3] - points[0])) <= 0.001:
		return
	var uvs := PackedVector2Array([Vector2(0.0, 1.0 - t0), Vector2(1.0, 1.0 - t0), Vector2(1.0, 1.0 - t1), Vector2(0.0, 1.0 - t1)])
	draw_set_transform(Vector2.ZERO)
	draw_polygon(points, colors, uvs, tex)


class StackFrame:
	var tex: Texture2D
	var atlas_tex: Texture2D
	var atlas_rid: RID
	var sw: float
	var sh: float
	var sub: Rect2
	var pos: Vector2
	var rot: float
	var rows: int
	var slices: int
	var has_grade: bool
	var grade: float
	var material_key: float
	var dst: Rect2
	var sc: Vector2
	var upper_scale: Vector2
	var row: int
	var flash: float
	var crack_stage: int
	var lean_vec: Vector2
	var opacity: float
	var split_l: int
	var u_rot: float
	var u_row: int
	var wind_sway: float
	var wind_trunk_frac: float
	var inv_max: float
	var glass_panes: Array
	var glass_tex: Texture2D
	var atlas_stack: bool
	var cropped: bool
	var regions: Array[Rect2]
	var basis: Transform2D
	var upper_basis: Transform2D
	var row_start: int
	var upper_start: int


# A settled facade can keep the same slice rectangles, bins and material
# inputs while the camera spins. Project its translation at draw time.
# Cached data belongs to the immutable item and dies with the district or
# exterior plan. A new atlas, spacing, texture or material invalidates it.
class FixedSlice:
	var basis: Transform2D
	var region: Rect2
	var dest: Rect2
	var texture: RID
	var z: float
	var bin: int
	var tint: Color


class SliceRun:
	var atlas_id: int
	var texture: Texture2D
	var step: float
	var key: float
	var layers: Array[FixedSlice] = []


var _fixed_enabled := true


func _build_run(item: Dictionary, tex: Texture2D, step: float, key: float, base_z: float,
		extent: Vector2, wind: float) -> SliceRun:
	var slices: int = item.slices
	var ae := _atlas.lookup(tex, slices, item.rows)
	# Runtime shop sheets already contain every slice. Keep their RIDs
	# on the owning item so unloading never leaves an atlas reference.
	var direct := ae.is_empty() and wind == 0.0 and not item.has("sub_rect")
	if ae.is_empty() and not direct:
		return null
	var record := SliceRun.new()
	record.atlas_id = _atlas.get_instance_id()
	record.texture = tex
	record.key = key
	record.step = step
	var first: int = item.row * slices
	var trunk: float = item.get("wind_trunk_frac", .34)
	var inv := 1.0 / float(maxi(1, slices - 1))
	var alpha: float = item.get("opacity", 1.0)
	var basis := Transform2D(item.rot, item.scale, 0.0, item.pos)
	var dest := Rect2(-extent * .5, extent)
	var rid: RID = tex.get_rid() if direct else ae.tex.get_rid()
	for i in slices:
		var cell := FixedSlice.new()
		var z := base_z + i * step
		cell.bin = clampi(roundi((z + Z_MIN_OFFSET) * Z_BUCKET_SCALE), 0, Z_BUCKETS - 1)
		# The ordinary path transports Z in a Vector3. Round at exactly that
		# boundary, after binning, to keep rotated texels bit-identical.
		cell.z = Vector3(0, 0, z).z
		cell.basis = basis
		cell.dest = dest
		cell.texture = rid
		cell.region = Rect2(Vector2(i,item.row)*extent,extent) if direct else ae.regions[first + i]
		if item.has("sub_rect"):
			cell.region = Rect2(cell.region.position + item.sub_rect.position,extent)
		cell.tint = Color((cell.z + Z_MIN_OFFSET) / 320.0, item.flash, key, alpha)
		if wind > 0.0:
			var frac := i * inv
			var weight := smoothstep(trunk, 1.0, frac)
			cell.tint.b = .02 + .42 * frac if weight > .025 else lens.PROP
			cell.tint.g = weight * wind if weight > .025 else 0.0
		record.layers.append(cell)
	item["slice_run"] = record
	return record


# Reuse typed per-object metadata across all slices and frames.
var _frames: Array[StackFrame] = []


func _draw() -> void:
	_draw_layers(self, _visible_cache, false)


func _draw_static_cache() -> void:
	_draw_layers(_static_node, _static_items, true)


func _draw_deck() -> void:
	_draw_layers(_deck_node,_deck_items,false,true)


func _draw_layers(target: Node2D, d_list: Array[Dictionary], upper_pass: bool, deck:=false) -> void:
	var up_dir := _view_up
	var canvas := target.get_canvas_item()
	var first := _deck_bin if deck else (_upper_bin if upper_pass else 0)
	var last := _deck_bin if upper_pass else (_upper_bin if _reuse_upper and not deck else Z_BUCKETS)
	for b in range(first, last):
		(_z_buckets[b] as Array).clear()

	while _frames.size() < d_list.size():
		_frames.append(StackFrame.new())
	for idx in d_list.size():
		var item := d_list[idx]
		if bool(item.get("outline_only", false)):
			continue
		var base_z: float = item.get("z_offset", 0.0)
		var has_grade := item.has("surface_grade")
		# The first six concrete strips are sorted six units below their
		# geometric center. A road edge may straddle the replay boundary.
		if _reuse_upper and not upper_pass and not deck and base_z - (6.0 if has_grade else 0.0) >= _split_z:
			continue
		var tex: Texture2D = item.tex
		var slices: int = item.slices
		var rows: int = item.rows
		var row: int = item.row
		var sw := float(tex.get_width()) / float(slices)
		var sh := float(tex.get_height()) / float(rows)
		var sub: Rect2 = item.get("sub_rect", Rect2(0, 0, sw, sh))
		var sc: Vector2 = item.scale
		var step := layer_spacing * float(item.spacing_mul) * sc.y
		var lod_step: int = item.lod_step
		var inv_max := 1.0 / float(maxi(1, slices - 1))
		var lean := Vector2(item.lean_vec)
		var sway := float(item.get("wind_sway", 0.0))
		var grade := float(item.get("surface_grade", 0.0))
		var indoor_shadow := bool(item.get("indoor_shadow", false))
		var crack_stage := int(item.get("crack_stage", 0))
		var p: Vector2 = item.pos
		var i := 0
		var stop := slices
		var top := base_z + float(slices - 1) * step
		if upper_pass and top < _split_z:
			continue
		if _reuse_upper and not deck and top >= _split_z and step > 0.0:
			# Resolve a boundary slice with the same rounding as insertion.
			var split := maxi(0, floori((_split_z - base_z) / (step * lod_step))) * lod_step
			if roundi((base_z + split * step + Z_MIN_OFFSET) * Z_BUCKET_SCALE) < _upper_bin:
				split += lod_step
			# Sort height is still monotonic on a graded strip. The first
			# six slices may remain below the cut even if their center is above.
			if has_grade:
				while split < 6 and roundi((base_z + split * step - 6.0 + Z_MIN_OFFSET) * Z_BUCKET_SCALE) < _upper_bin:
					split += lod_step
			if upper_pass:
				i = split
			else:
				stop = mini(stop, split)
		if (deck or upper_pass) and _deck_bin<Z_BUCKETS and step>0.:
			# Use the same rounding as insertion, including odd spacing.
			var plane:float=(_deck_bin-.5)/Z_BUCKET_SCALE-Z_MIN_OFFSET
			var cut:=maxi(0,floori((plane-base_z)/(step*lod_step)))*lod_step
			if roundi((base_z+cut*step+Z_MIN_OFFSET)*Z_BUCKET_SCALE)<_deck_bin: cut+=lod_step
			if has_grade:
				while cut < 6 and roundi((base_z+cut*step-6.+Z_MIN_OFFSET)*Z_BUCKET_SCALE)<_deck_bin:
					cut+=lod_step
			if deck: i=cut
			else: stop=mini(stop,cut)
		# Glass bands have their own depth bins. Reject the whole vehicle
		# only when both the body and all inset panes miss the viewport.
		if item.has("glass_panes") and not upper_pass:
			var radius := (sub.size * sc).length() * .5 + lean.length()*5.0 + 4.0
			if not _sweep_reaches_view(p + up_dir*base_z,p + up_dir*top,radius):
				continue
		# The cached suffix must survive camera translation. For everything
		# else clip the slice span along camera up, without shifting its LOD phase.
		if not upper_pass and not indoor_shadow and crack_stage == 0 and not item.has("glass_panes"):
			var rel := p - view_center
			var x := absf(rel.dot(_view_right))
			var y := rel.dot(up_dir) + base_z
			var extent := (sub.size * sc).abs() * .5
			var extra := 3.0 + absf(sway) + lean.length() * 5.0 + (extent.x + 1.0) * absf(grade)
			var tight := sway == 0.0 and not item.has("split_layer") and not has_grade
			var half_size := Vector2.ONE * extent.length()
			if tight:
				var axis := Vector2.RIGHT.rotated(item.rot - camera_rotation).abs()
				half_size = Vector2(axis.dot(extent), axis.x * extent.y + axis.y * extent.x)
			elif item.has("upper_scale"):
				half_size = Vector2.ONE * maxf(half_size.x, (sub.size * Vector2(item.upper_scale)).length() * .5)
			var h := view_half_extents.y + half_size.y + extra
			if x > view_half_extents.x + half_size.x + extra or y > h or y + step * (stop - 1) < -h:
				continue
			if step > 0.0:
				# A view crop may narrow the deck interval but must never reopen
				# its cached lower buckets. Those are not cleared on every draw.
				i = maxi(i, ceili((-h - y) / (step * lod_step)) * lod_step)
				stop = mini(stop, floori((h - y) / step) + 1)
		# The baker gives exact nonempty slice bounds. Cropping preserves the
		# original source stride, physical height, material and depth ties.
		if item.has("slice_extent"):
			var occupied:Vector2i=item.slice_extent
			i=maxi(i,occupied.x)
			stop=mini(stop,occupied.y)
			if i>=stop: continue
		# Parked bodies still need paint tint and independently sorted glass panes.
		if (_fixed_enabled and (item.has("fixed_span") or item.has("static_slab"))
				and not item.has("glass_panes") and not item.get("painted",false)
				and not has_grade and lean == Vector2.ZERO and crack_stage == 0):
			var key: float = item.get("holo",lens.surface.get(tex, 0.0))
			var run: SliceRun = item.get("slice_run")
			if run == null or run.texture != tex or run.step != step or run.key != key or run.atlas_id != _atlas.get_instance_id():
				run = _build_run(item, tex, step, key, base_z, sub.size, sway)
			if run != null:
				while i < stop:
					var cell := run.layers[i]
					(_z_buckets[cell.bin] as Array).append(cell)
					i += lod_step
				continue
		var ae := _atlas.lookup(tex, slices, rows)
		var frame := _frames[idx]
		frame.atlas_stack = not ae.is_empty() and not has_grade and crack_stage == 0
		frame.cropped = item.has("sub_rect")
		frame.tex = tex
		frame.atlas_tex = ae.get("tex")
		if not ae.is_empty():
			frame.regions = ae.regions
		frame.sw = sw
		frame.sh = sh
		frame.sub = sub
		frame.pos = p
		frame.rot = item.rot
		frame.rows = rows
		frame.slices = slices
		frame.has_grade = has_grade
		frame.grade = grade
		# Blue 0.50..0.52 marks the lamp, 0.84..0.85 marks painted panels.
		frame.material_key = 0.845 if item.get("painted", false) else item.get("holo", 0.0)
		if frame.material_key == 0.0:
			frame.material_key = lens.surface.get(tex, 0.0)
		frame.dst = Rect2(-sub.size * 0.5, sub.size)
		frame.sc = sc
		frame.row = row
		frame.flash = item.flash
		frame.crack_stage = crack_stage
		frame.lean_vec = lean
		frame.opacity = item.get("opacity", 1.0)
		frame.split_l = item.get("split_layer", -1)
		frame.upper_scale = item.get("upper_scale", sc) if frame.split_l >= 0 else sc
		frame.u_rot = item.get("upper_rot", item.rot)
		frame.u_row = item.get("upper_row", row)
		frame.row_start = row * slices
		frame.upper_start = frame.u_row * slices
		if frame.atlas_stack:
			frame.atlas_rid = frame.atlas_tex.get_rid()
			frame.basis = Transform2D(frame.rot, sc, 0.0, p)
			if frame.split_l >= 0:
				frame.upper_basis = Transform2D(frame.u_rot, frame.upper_scale, 0.0, p)
		frame.wind_sway = sway
		frame.wind_trunk_frac = item.get("wind_trunk_frac", 0.34)
		frame.inv_max = inv_max
		frame.glass_panes = item.get("glass_panes", [])
		frame.glass_tex = item.get("glass_tex")
		if item.has("glass_panes"):
			var panes: Array = item.glass_panes
			for pane_idx in panes.size():
				var pane: PackedVector3Array = panes[pane_idx]
				for band in 2:
					var z := lerpf(pane[0].z, pane[2].z, 0.25 + float(band) * 0.5)
					var glass_bin := clampi(roundi((z + Z_MIN_OFFSET) * Z_BUCKET_SCALE), 0, Z_BUCKETS - 1)
					if glass_bin < first or glass_bin >= last: continue
					var glass_bucket: Array = _z_buckets[glass_bin]
					glass_bucket.append(Vector3(idx, -2 - pane_idx * 2 - band, z))
		if indoor_shadow:
			# Place shadow at base_z + 1.35 -> strictly ABOVE the 2-slice floor slab (z=0..1 -> +0.89)
			# and strictly UNDER the character's body! Works on Ground, 1F..5F, Balconies, Rooftop & RV!
			var sh_z := base_z + 1.35
			var sh_bin := clampi(roundi((sh_z + Z_MIN_OFFSET) * Z_BUCKET_SCALE), 0, Z_BUCKETS - 1)
			if sh_bin >= first and sh_bin < last:
				var sb: Array = _z_buckets[sh_bin]
				sb.append(Vector3(idx, -1, sh_z))
		while i < stop:
			var z_h := base_z + float(i) * step
			var sort_z := z_h
			if i < 6 and has_grade:
				# Adjacent ramp strips can differ in center Z by an entire strip's rise.
				# Their concrete undersides must still sort behind the shared asphalt.
				sort_z -= 6.0
			var bin := clampi(roundi((sort_z + Z_MIN_OFFSET) * Z_BUCKET_SCALE), 0, Z_BUCKETS - 1)
			var bucket: Array = _z_buckets[bin]
			bucket.append(Vector3(idx, i, z_h))
			i += lod_step

	# Draw all buckets strictly from lowest Z to highest Z!
	var sun_str := clampf(1.0 - night_mix * 1.15, 0.0, 1.0)
	var sun_fade := shadow_gain * smoothstep(0.02, 0.42, sun_str)
	for b in range(first, last):
		var bucket: Array = _z_buckets[b]
		for packet in bucket:
			if packet is FixedSlice:
				var cell: FixedSlice = packet
				RenderingServer.canvas_item_add_set_transform(canvas, cell.basis.translated(up_dir * cell.z))
				RenderingServer.canvas_item_add_texture_rect_region(canvas, cell.dest, cell.texture, cell.region, cell.tint, false, true)
				continue
			var slice: Vector3 = packet
			var m := _frames[int(slice.x)]
			var i := int(slice.y)
			var z_h := slice.z
			if i >= 0 and m.atlas_stack:
				# Atlas regions and the lower/upper pose transforms are shared
				# across all slices. Wind still follows the original per-layer curve.
				var upper := m.split_l >= 0 and i >= m.split_l
				var src := m.regions[(m.upper_start if upper else m.row_start) + i]
				if m.cropped:
					src = Rect2(src.position + m.sub.position, m.sub.size)
				var offset := up_dir * z_h
				var enc := Color((z_h + Z_MIN_OFFSET) / 320.0, m.flash, m.material_key, m.opacity)
				if m.lean_vec != Vector2.ZERO:
					offset += m.lean_vec * (float(i) * m.inv_max * 5.0)
				if m.wind_sway > 0.0:
					var frac := i * m.inv_max
					var weight := smoothstep(m.wind_trunk_frac, 1.0, frac)
					enc.b = .02 + .42 * frac if weight > .025 else lens.PROP
					enc.g = weight * m.wind_sway if weight > .025 else 0.0
				# Atlas pages own stable RIDs for the renderer's lifetime.
				# Submit the same two CanvasItem commands directly per slice.
				RenderingServer.canvas_item_add_set_transform(canvas, (m.upper_basis if upper else m.basis).translated(offset))
				RenderingServer.canvas_item_add_texture_rect_region(canvas, m.dst, m.atlas_rid, src, enc, false, true)
				continue
			if i < -1:
				var band_index := -i - 2
				_draw_glass_pane(m.glass_panes[band_index / 2], band_index % 2, m.glass_tex, m.pos, up_dir)
				continue
			if i == -1:
				# Exact 1-Pass 24-Slice Pixel-Art Shadow Union (100% identical to outdoor street CanvasGroup shadow!)
				if sun_fade > 0.01:
					var s_base: Vector2 = m.pos + up_dir * z_h
					var s_sc: Vector2 = m.sc
					var s_op: float = m.opacity
					var s_tex: Texture2D = m.tex
					var s_rows: int = int(m.rows)
					var s_row: int = int(m.row)
					var src0 := Rect2(0.0, float(s_row) * float(m.sh), float(m.sw), float(m.sh))
					var q_dst := Rect2(-38.0, -38.0, 76.0, 76.0)
					# This pass uses R/G for the sprite sheet. Pack floor height into
					# the reserved blue interval to align clouds on upper floors.
					var floor_key := 0.54 + clampf(z_h, -10.0, 200.0) * 0.001
					var s_enc := Color(float(s_row) / 25.0, float(s_rows) / 25.0, floor_key, 0.36 * sun_fade * s_op)
					target.draw_set_transform(s_base, float(m.rot), s_sc)
					target.draw_texture_rect_region(s_tex, q_dst, src0, s_enc)
				continue
			var tex: Texture2D = m.tex
			var sub: Rect2 = m.sub
			var dst: Rect2 = m.dst
			var sc: Vector2 = m.sc
			var opacity: float = m.opacity
			var frac := float(i) * float(m.inv_max)
			var layer_pos: Vector2 = m.pos + up_dir * z_h + Vector2(m.lean_vec) * (frac * 5.0)
			var is_up: bool = (int(m.split_l) >= 0 and i >= int(m.split_l))
			var r_use: int = int(m.u_row) if is_up else int(m.row)
			var ang_use: float = float(m.u_rot) if is_up else float(m.rot)
			var b_enc: float = m.material_key
			var w_sway: float = float(m.wind_sway)
			if w_sway > 0.0:
				var ws := _tree_wind_sample(m.pos, frac, w_sway, float(m.wind_trunk_frac))
				layer_pos += Vector2(ws.x, ws.y)
				ang_use += ws.z
				if b_enc < 0.5:
					b_enc = clampf(ws.w * 0.45, 0.0, 0.45) if ws.w > .025 else lens.PROP
			var a_tex: Texture2D = m.atlas_tex
			var use_atlas := a_tex != null
			var src_pos := m.regions[r_use * m.slices + i].position if use_atlas else Vector2(i * m.sw, r_use * m.sh)
			var src := Rect2(src_pos + sub.position, sub.size)

			var enc := Color(clampf((z_h + Z_MIN_OFFSET) / 320.0, 0.0, 1.0), float(m.flash), b_enc, opacity)
			if m.has_grade:
				# Project the same endpoint height on both sides of each join.
				# Bleed half a world pixel across each edge to cover rasterization at rotated joins.
				# Sample inside the atlas slice so the lighting shader never sees a
				# neighboring height slice when reconstructing the surface normal.
				src.position.x += 2.0
				src.size.x -= 4.0
				var bleed := 0.5 / sc.x
				dst.position.x -= bleed
				dst.size.x += bleed * 2.0
				var slope_axis := Vector2.RIGHT + up_dir * float(m.grade)
				target.draw_set_transform_matrix(Transform2D(slope_axis * sc.x, Vector2.DOWN * sc.y, layer_pos))
			else:
				target.draw_set_transform(layer_pos, ang_use, m.upper_scale if is_up else sc)
			target.draw_texture_rect_region(a_tex if use_atlas else tex, dst, src, enc)
			# Progressive dark fracture cracks on damaged destructible doors & movable props (zero extra textures!)
			var c_stage: int = m.crack_stage
			if c_stage >= 1 and (i == int(m.slices) - 1 or i == int(m.slices) / 2):
				var basis := Transform2D(ang_use, m.upper_scale if is_up else sc, 0.0, layer_pos)
				var cr_col := Color(0.0, 0.0, 0.80, 0.82 * opacity)
				var hw := minf(sub.size.x, 14.0) * 0.38
				var hh := minf(sub.size.y, 14.0) * 0.38
				_draw_crack(basis, a_tex if use_atlas else tex, Vector2(-hw, -hh * 0.5), Vector2(0.0, 0.2), cr_col, 1.1)
				_draw_crack(basis, a_tex if use_atlas else tex, Vector2(0.0, 0.2), Vector2(hw * 0.8, hh * 0.7), cr_col, 1.1)
				if c_stage >= 2:
					_draw_crack(basis, a_tex if use_atlas else tex, Vector2(hw * 0.7, -hh * 0.7), Vector2(-0.5, 0.5), cr_col, 1.2)
					_draw_crack(basis, a_tex if use_atlas else tex, Vector2(-0.5, 0.5), Vector2(-hw * 0.6, hh * 0.8), cr_col, 1.2)
					_draw_crack(basis, a_tex if use_atlas else tex, Vector2(-hw * 0.2, -hh), Vector2(hw * 0.2, hh), cr_col, 1.0)


func _draw_crack(basis: Transform2D, tex: Texture2D, a: Vector2, b: Vector2, color: Color, width: float) -> void:
	# Use the same textured-quad pipeline as the slices. A first draw_line
	# would compile an entire lighting primitive variant at the first impact.
	# The shader's fracture branch ignores the sample and uses the union color.
	var axis := (b - a).normalized()
	draw_set_transform_matrix(basis * Transform2D(axis, -axis.orthogonal(), a))
	draw_texture_rect_region(tex, Rect2(0.0, -width * 0.5, a.distance_to(b), width), Rect2(0, 0, 1, 1), color)


func _draw_outlines() -> void:
	# Draws all slices of any outlined item as a unified solid silhouette inside _outline_group;
	# stack_outline.gdshader then extracts ONLY the crisp outermost perimeter around the entire 3D stack!
	var up_dir := Vector2.UP.rotated(camera_rotation)
	var sil_col := Color(1.0, 1.0, 1.0, 1.0)
	for item in _visible_cache:
		var outline: float = float(item.outline)
		if outline <= 0.01:
			continue
		draw_silhouette(_outline_node, item, up_dir, layer_spacing, sil_col)


static func draw_silhouette(canvas: Node2D, item: Dictionary, up_dir: Vector2, spacing: float, sil_col: Color) -> void:
	var base_z: float = item.get("z_offset", 0.0)
	var tex: Texture2D = item.tex
	var slices: int = item.slices
	var rows: int = item.rows
	var row: int = item.row
	var sw := float(tex.get_width()) / float(slices)
	var sh := float(tex.get_height()) / float(rows)
	var sub: Rect2 = item.get("sub_rect", Rect2(0, 0, sw, sh))
	var sc: Vector2 = item.scale
	var step := spacing * float(item.spacing_mul) * sc.y
	var lean_vec: Vector2 = item.lean_vec
	var dst := Rect2(-sub.size.x * 0.5, -sub.size.y * 0.5, sub.size.x, sub.size.y)
	var inv_max := 1.0 / float(maxi(1, slices - 1))
	var split_l: int = item.get("split_layer", -1)
	var u_rot: float = item.get("upper_rot", item.rot)
	var upper_scale: Vector2 = item.get("upper_scale", sc) if split_l >= 0 else sc
	var u_row: int = item.get("upper_row", row)
	var i := 0
	while i < slices:
		var is_up := (split_l >= 0 and i >= split_l)
		var r_use := u_row if is_up else row
		var ang_use := u_rot if is_up else float(item.rot)
		var frac := float(i) * inv_max
		var z_h := base_z + float(i) * step
		var layer_pos: Vector2 = item.pos + up_dir * z_h + lean_vec * (frac * 5.0)
		var src := Rect2(i * sw + sub.position.x, r_use * sh + sub.position.y, sub.size.x, sub.size.y)
		canvas.draw_set_transform(layer_pos, ang_use, upper_scale if is_up else sc)
		canvas.draw_texture_rect_region(tex, dst, src, sil_col)
		i += 1


func _draw_wires() -> void:
	var up_dir := Vector2.UP.rotated(camera_rotation)
	if not power_wires.is_empty():
		var wire_col := Color(0.05, 0.05, 0.08, 0.62)
		var wire_drop_col := Color(0.05, 0.05, 0.08, 0.46)
		var wire_hi := Color(0.32, 0.36, 0.44, 0.20)
		for sp in power_wires:
			# Supports [pos_a, z_a, pos_b, z_b, kind] where kind 0 = main 3-strand trunk, 1 = thin building service drop
			var pa: Vector2 = Vector2(sp[0]) + up_dir * float(sp[1])
			var pb: Vector2 = Vector2(sp[2]) + up_dir * float(sp[3])
			var kind: int = int(sp[4]) if sp.size() >= 5 else 0
			var span_len := pa.distance_to(pb)
			var is_drop := (kind == 1)
			var strand_count := 2 if is_drop else 3
			var sag_base := minf(8.0 if is_drop else 15.0, span_len * (0.09 if is_drop else 0.052))
			var col := wire_drop_col if is_drop else wire_col
			for strand in strand_count:
				var off_v := Vector2(0.0, (float(strand) - (float(strand_count - 1) * 0.5)) * (0.95 if is_drop else 1.2))
				var sag := sag_base + float(strand) * (1.1 if is_drop else 1.8)
				var ctrl := (pa + pb) * 0.5 - up_dir * sag + off_v
				var pts := PackedVector2Array()
				var segs := 14
				for si in segs + 1:
					var u := float(si) / float(segs)
					pts.append((pa + off_v).lerp(ctrl, u).lerp(ctrl.lerp(pb + off_v, u), u))
				var w := 0.42 if is_drop else (0.72 if strand == 1 else 0.50)
				_wire_node.draw_polyline(pts, col, w, true)
				if not is_drop and strand == 0:
					_wire_node.draw_polyline(pts, wire_hi, 0.42, true)


func _draw_fx() -> void:
	var up_dir := Vector2.UP.rotated(camera_rotation)
	var max_dx := view_half_extents.x + 88.0
	var max_dy := view_half_extents.y + 88.0

	for pt in particles:
		var p2: Vector2 = pt.pos + up_dir * float(pt.z)
		var s: float = pt.size
		_fx_node.draw_rect(Rect2(p2 - Vector2(s * 0.5, s * 0.5), Vector2(s, s)), pt.col)

	for lf in leaves:
		var lp: Vector2 = lf.pos
		if absf(lp.x - view_center.x) > max_dx or absf(lp.y - view_center.y) > max_dy:
			continue
		var p2 := lp + up_dir * float(lf.z)
		_fx_node.draw_line(p2, p2 + Vector2(2.2, 1.0), lf.col, 1.4)

	# 1. Realistic supersonic traveling bullets (short blazing slug + faint wispy air wake, NO laser beams!)
	for tr in tracers:
		var z_off: Vector2 = up_dir * float(tr.z)
		var orig: Vector2 = tr.origin
		var dir: Vector2 = tr.dir
		var dist: float = tr.dist
		var travel: float = tr.travel
		var tail: float = tr.tail
		var head_d := minf(dist, travel)
		var tail_d := clampf(travel - tail, 0.0, dist)

		# Subtle dissipating ballistic air-wake / gunsmoke whisper behind the bullet
		var wake_a := clampf(float(tr.smoke_life) / maxf(0.01, float(tr.smoke_max)), 0.0, 1.0) * 0.14
		if wake_a > 0.01 and head_d > 4.0:
			var wake_start := orig + dir * maxf(0.0, head_d - 42.0) + z_off
			var wake_end := orig + dir * head_d + z_off
			_fx_node.draw_line(wake_start, wake_end, Color(0.84, 0.82, 0.78, wake_a), 0.9)

		# Short blazing supersonic projectile streak + white-hot tip
		if head_d > tail_d + 0.5:
			var p_tail := orig + dir * tail_d + z_off
			var p_head := orig + dir * head_d + z_off
			var p_tip := orig + dir * maxf(tail_d, head_d - 3.5) + z_off
			_fx_node.draw_line(p_tail, p_head, Color(1.0, 0.68, 0.24, 0.65), float(tr.width))
			_fx_node.draw_line(p_tip, p_head, Color(1.0, 0.97, 0.86, 0.96), float(tr.width) * 1.15)

	# 2. Realistic pixel-art directional muzzle blast (crisp stepped flame blocks + side gas jets + hot core!)
	for mf in muzzle_flashes:
		var k := clampf(float(mf.life) / maxf(0.001, float(mf.max_life)), 0.0, 1.0)
		var base: Vector2 = mf.pos + up_dir * float(mf.z)
		var d: Vector2 = mf.dir
		var ang := d.angle()
		var flen: float = float(mf.length) * (0.65 + 0.35 * k)
		var fw: float = float(mf.width) * (0.72 + 0.28 * k)

		_fx_node.draw_set_transform(base, ang, Vector2.ONE)
		# Outer jagged pixel flame blocks (stepped rectangles, authentic to 12x12 pixel world!)
		_fx_node.draw_rect(Rect2(0.0, -fw * 0.45, flen * 0.48, fw * 0.90), Color(1.0, 0.44, 0.10, 0.86 * k))
		_fx_node.draw_rect(Rect2(flen * 0.38, -fw * 0.26 + float(mf.jitter) * 0.25, flen * 0.62, fw * 0.52), Color(1.0, 0.50, 0.12, 0.80 * k))
		# Side cylinder-gap / compensator gas-port pixel flash
		_fx_node.draw_rect(Rect2(0.0, -fw * 0.92, 1.4, fw * 1.84), Color(1.0, 0.64, 0.20, 0.78 * k))
		# Mid hot amber-yellow core flame
		_fx_node.draw_rect(Rect2(0.0, -fw * 0.28, flen * 0.56, fw * 0.56), Color(1.0, 0.84, 0.38, 0.94 * k))
		# Incandescent white-hot muzzle tip pixel block
		_fx_node.draw_rect(Rect2(-0.5, -fw * 0.18, 2.6, fw * 0.36), Color(1.0, 0.98, 0.90, 0.98 * k))
		_fx_node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	for sl in slashes:
		_fx_node.draw_arc(sl.pos + up_dir * float(sl.z), sl.radius, sl.a0, sl.a1, 14, sl.col, sl.width)

	# 3. Darkness Auditory Sound-Wave Ripples (zero-cost subtle concentric rings when unseen zombies make noise!)
	for sr in sound_ripples:
		var k := clampf(1.0 - float(sr.life) / maxf(0.001, float(sr.max_life)), 0.0, 1.0)
		var ease_k := 1.0 - pow(1.0 - k, 2.0)
		var rad := lerpf(3.0, float(sr.max_r), ease_k)
		var fade := (1.0 - k) * (1.0 - k)
		var c: Color = sr.col
		var col_outer := Color(c.r, c.g, c.b, c.a * fade)
		var center := Vector2(sr.pos) + up_dir * float(sr.z)
		_fx_node.draw_arc(center, rad, 0.0, TAU, 16, col_outer, 1.35 if bool(sr.get("loud", false)) else 1.05)
		if bool(sr.get("loud", false)) and rad > 7.0:
			var col_inner := Color(c.r, c.g, c.b, c.a * fade * 0.52)
			_fx_node.draw_arc(center, rad * 0.56, 0.0, TAU, 14, col_inner, 0.95)
