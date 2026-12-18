extends RefCounted

# Assemble world visuals only. Caller owns simulation, camera and render submission.
var _pickup_hover_scales: Dictionary = {}


func tick_hover(dt: float, _hovered_interact: Dictionary) -> void:
	var blend := minf(1.0, dt * BackpackUI.FOCUS_ITEM_SPEED)
	var h_kind := String(_hovered_interact.get("kind", ""))
	var h_key := ""
	if h_kind in ["revolver", "flashlight"]:
		h_key = h_kind
	elif h_kind in ["ammo_box", "battery", "misc_pickup", "bottle"] and _hovered_interact.has("ref"):
		h_key = "%s:%d" % [h_kind, _hovered_interact.ref.hash()]
	if not h_key.is_empty() and not _pickup_hover_scales.has(h_key):
		_pickup_hover_scales[h_key] = 1.0
	var to_erase: Array[String] = []
	for k in _pickup_hover_scales.keys():
		var goal := 1.3 if k == h_key else 1.0
		var v := lerpf(float(_pickup_hover_scales[k]), goal, blend)
		if goal == 1.0 and absf(v - 1.0) < 0.002:
			to_erase.append(String(k))
		else:
			_pickup_hover_scales[k] = v
	for k in to_erase:
		_pickup_hover_scales.erase(k)


func pickup_scale(kind: String, ref_obj = null) -> Vector2:
	if _pickup_hover_scales.is_empty():
		return Vector2.ONE
	var key := kind if ref_obj == null else ("%s:%d" % [kind, ref_obj.hash()])
	return Vector2.ONE * float(_pickup_hover_scales.get(key, 1.0))


func _is_misc_pickup_visible(mp: Dictionary, apt: ApartmentBuildingSystem) -> bool:
	var af := int(mp.get("apt_floor", 0))
	if af <= 0:
		return true
	if not apt.owns_drop(mp):
		return false
	if apt.is_roof_drop(mp):
		return apt.roof_alpha > 0.08
	if af > apt.floor_alpha.size() or apt.floor_alpha[af - 1] <= 0.08:
		return false
	var au := int(mp.get("apt_unit", 0))
	if au == 0:
		return true
	if apt.active_unit_id != au:
		return false
	var ar := String(mp.get("apt_room", ""))
	return ar == "" or float(apt.room_cap_alpha.get(ar, 1.0)) < 0.85


func append_district(_draw_items: Array[Dictionary], world: WorldData, apt: ApartmentBuildingSystem,
		_renderer: StackRenderer2D, _hovered_interact: Dictionary, _active_search: Dictionary,
		_door_angle: float, _shop_roof_alpha: float) -> void:
	if not world.authored:
		world.barber.append_draw_items(_draw_items, _renderer.layer_spacing, _hovered_interact.get("kind", "") == "barber_door")
	# Bound the complete storefront, including roof and oblique shadows.
	var right := Vector2.RIGHT.rotated(_renderer.camera_rotation)
	var down := right.orthogonal()
	for sh in world.enterable_shops:
		if sh.local_mask:
			var rel:Vector2 = sh.center - _renderer.view_center
			var half:Vector2 = sh.size * .5
			var margin:float = 16.0 + (sh.SHELL_SLICES + sh.roof_slices) * _renderer.layer_spacing * 1.85
			if absf(rel.dot(right)) > _renderer.view_half_extents.x + half.dot(right.abs()) + margin:
				continue
			if absf(rel.dot(down)) > _renderer.view_half_extents.y + half.dot(down.abs()) + margin:
				continue
		var sh_hov: bool = (String(_hovered_interact.get("kind", "")) == "shop_door" and _hovered_interact.get("ref") == sh)
		sh.append_draw_items(_draw_items, _renderer.layer_spacing, sh_hov)

	# Step B2-1: Trapped-zombie glass lobbies (zero AI cost 4-frame sprite stack behind depth-sorted translucent glass!)
	var lobby_now := float(Time.get_ticks_msec()) * 0.001
	var view_r := _renderer.view_radius() + 120.0
	var view_r_sq := view_r * view_r
	for l_idx in world.trapped_lobbies.size():
		var lobby: Dictionary = world.trapped_lobbies[l_idx]
		var lpos: Vector2 = lobby.pos
		if lpos.distance_squared_to(_renderer.view_center) > view_r_sq:
			continue
		var rt := float(lobby.get("rattle_t", 0.0))
		var fps := 8.5 if rt > 0.05 else 3.4
		var z_row := int(floor(lobby_now * fps + float(lobby.phase))) % 4
		var fdir: Vector2 = lobby.front_dir
		var rattle_lean := fdir * (sin(rt * 42.0) * 1.1 * minf(1.0, rt * 2.0)) if rt > 0.01 else Vector2.ZERO
		_draw_items.append({
			"tex": WorldData.TEX_PROP_TRAPPED_ZOMBIES_4F,
			"slices": 24, "rows": 4, "row": z_row,
			"pos": Vector2(lobby.zombie_pos), "rot": float(lobby.rot), "scale": Vector2.ONE,
			"spacing_mul": 1.0, "flash": 0.0, "outline": 0.0,
			"lean_vec": rattle_lean * 0.65, "z_offset": 1.0 * _renderer.layer_spacing,
			"no_shadow": true, "shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
		})
		var is_l_hov: bool = (String(_hovered_interact.get("kind", "")) == "locked_door" and int(_hovered_interact.get("ref", {}).get("lobby_idx", -2)) == l_idx)
		_draw_items.append({
			"tex": WorldData.TEX_BLDG_YJ_LOBBY_GLASS_FRONT,
			"slices": 29, "rows": 1, "row": 0,
			"pos": Vector2(lobby.glass_pos), "rot": float(lobby.rot), "scale": Vector2.ONE,
			"spacing_mul": 1.0, "flash": 0.0, "outline": 1.0 if is_l_hov else 0.0,
			"lean_vec": rattle_lean, "z_offset": 0.0,
			"no_shadow": true, "shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
		})

	# Searchable containers (outer silhouette outline ONLY when hovered or actively being searched!)
	# Containers tagged `baked_in_shell` (like RV fridge/storage & BarberShop display cabinet) are already
	# baked pixel-perfectly into their building shell -> ONLY emit an outline_only hover overlay when inside!
	for cont in world.chunks.containers_near(world.searchable_containers, _renderer.view_center, _renderer.view_radius()):
		var cpos: Vector2 = cont.pos
		var is_hov: bool = (not _hovered_interact.is_empty() and String(_hovered_interact.kind) == "container" and _hovered_interact.ref == cont)
		var is_searching_this: bool = (not _active_search.is_empty() and _active_search.get("container") == cont)
		var is_baked := bool(cont.get("baked_in_shell", false))
		if is_baked:
			if not (is_hov or is_searching_this):
				continue
			if not world.authored and BarberShop.INTERIOR.has_point(cpos) and world.barber.roof_alpha >= 0.99:
				continue
			var hidden_by_shop := false
			for sh in world.enterable_shops:
				if sh.contains_point(cpos) and sh.roof_alpha >= 0.99:
					hidden_by_shop = true
					break
			if hidden_by_shop:
				continue
			_draw_items.append({
				"tex": cont.tex_closed,
				"slices": int(cont.world_slices), "rows": 1, "row": 0,
				"pos": cpos, "rot": 0.0, "scale": Vector2.ONE,
				"spacing_mul": 1.0, "flash": 0.12 if is_searching_this else 0.0, "outline": 1.0,
				"outline_only": true, "no_shadow": true,
				"lean_vec": Vector2.ZERO, "shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
			})
			continue
		var cout := 1.0 if (is_hov or is_searching_this) else 0.0
		_draw_items.append({
			"tex": cont.tex_opened if bool(cont.searched_world) else cont.tex_closed,
			"slices": int(cont.world_slices), "rows": 1, "row": 0,
			"pos": cpos, "rot": 0.0, "scale": Vector2.ONE,
			"spacing_mul": 1.0, "flash": 0.12 if is_searching_this else 0.0, "outline": cout,
			"lean_vec": Vector2.ZERO, "shadow_slice": 1, "lod_step": 1, "_depth": 0.0,
		})

	if not world.authored:
		var door_out := 1.0 if (String(_hovered_interact.get("kind", "")) == "door") else 0.0
		var s_fx := WorldData.destructible_spring_fx(world.shop_door) if not world.shop_door.is_empty() else {"scale": Vector2.ONE, "lean": Vector2.ZERO, "rot_jolt": 0.0, "flash": 0.0}
		_draw_items.append({
			"tex": WorldData.TEX_DOOR_BROKEN if world.door_broken else WorldData.TEX_DOOR,
			"slices": 26, "rows": 1, "row": 0,
			"pos": WorldData.DOOR_POS, "rot": _door_angle + float(s_fx.rot_jolt), "scale": Vector2(s_fx.scale),
			"spacing_mul": 1.0, "flash": float(s_fx.flash), "outline": door_out,
			"lean_vec": Vector2(s_fx.lean), "crack_stage": int(world.shop_door.get("crack_stage", 0)),
			"shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
		})

	# Revolver, Flashlight, Batteries & .38 ammo box pickups (outer contour outline ONLY when mouse hovers inside their silhouette!)
	if not world.revolver_pickup.is_empty() and not world.revolver_pickup.collected:
		var rpos: Vector2 = world.revolver_pickup.pos
		var rout := 1.0 if (String(_hovered_interact.get("kind", "")) == "revolver") else 0.0
		_draw_items.append({
			"tex": ItemCatalog.world_tex("revolver"), "slices": ItemCatalog.world_slices("revolver"), "rows": 1, "row": 0,
			"pos": rpos, "rot": 0.35, "scale": pickup_scale("revolver"),
			"spacing_mul": 1.0, "flash": 0.0, "outline": rout,
			"lean_vec": Vector2.ZERO, "shadow_slice": 0, "lod_step": 1,
			"z_offset": float(world.revolver_pickup.z_offset), "_depth": 0.0,
		})

	if not world.flashlight_pickup.is_empty() and not world.flashlight_pickup.collected:
		var fpos: Vector2 = world.flashlight_pickup.pos
		var fout := 1.0 if (String(_hovered_interact.get("kind", "")) == "flashlight") else 0.0
		_draw_items.append({
			"tex": ItemCatalog.world_tex("flashlight"), "slices": ItemCatalog.world_slices("flashlight"), "rows": 1, "row": 0,
			"pos": fpos, "rot": 0.25, "scale": pickup_scale("flashlight"),
			"spacing_mul": 1.0, "flash": 0.0, "outline": fout,
			"lean_vec": Vector2.ZERO, "shadow_slice": 0, "lod_step": 1,
			"z_offset": float(world.flashlight_pickup.z_offset), "_depth": 0.0,
		})

	for ab in world.ammo_pickups:
		if ab.collected:
			continue
		var apos: Vector2 = ab.pos
		var aout := 1.0 if (String(_hovered_interact.get("kind", "")) == "ammo_box" and _hovered_interact.get("ref") == ab) else 0.0
		_draw_items.append({
			"tex": ItemCatalog.world_tex("ammo_box"), "slices": ItemCatalog.world_slices("ammo_box"), "rows": 1, "row": 0,
			"pos": apos, "rot": 0.15, "scale": pickup_scale("ammo_box", ab),
			"spacing_mul": 1.0, "flash": 0.0, "outline": aout,
			"lean_vec": Vector2.ZERO, "shadow_slice": 0, "lod_step": 1,
			"z_offset": float(ab.get("z_offset", 0.0)), "_depth": 0.0,
		})

	for bt in world.battery_pickups:
		if bt.collected:
			continue
		var btpos: Vector2 = bt.pos
		var btout := 1.0 if (String(_hovered_interact.get("kind", "")) == "battery" and _hovered_interact.get("ref") == bt) else 0.0
		_draw_items.append({
			"tex": ItemCatalog.world_tex("battery"), "slices": ItemCatalog.world_slices("battery"), "rows": 1, "row": 0,
			"pos": btpos, "rot": 0.4, "scale": pickup_scale("battery", bt),
			"spacing_mul": 1.0, "flash": 0.0, "outline": btout,
			"lean_vec": Vector2.ZERO, "shadow_slice": 0, "lod_step": 1,
			"z_offset": float(bt.get("z_offset", 0.0)), "_depth": 0.0,
		})

	for mp in world.misc_pickups:
		if mp.collected:
			continue
		var building := apt
		if int(mp.get("apt_floor", 0)) > 0 and not apt.owns_drop(mp):
			building = world.chunks.apartment_at(mp.pos)
		if building == null or not _is_misc_pickup_visible(mp, building):
			continue
		var vis := RvSystem.pickup_visual(String(mp.kind))
		var mpout := 1.0 if (String(_hovered_interact.get("kind", "")) == "misc_pickup" and _hovered_interact.get("ref") == mp) else 0.0
		_draw_items.append({
			"tex": vis.tex, "slices": int(vis.slices), "rows": 1, "row": 0,
			"pos": Vector2(mp.pos), "rot": 0.2, "scale": pickup_scale("misc_pickup", mp),
			"spacing_mul": 1.0, "flash": 0.0, "outline": mpout,
			"lean_vec": Vector2.ZERO, "no_shadow": int(mp.get("apt_floor", 0)) > 0,
			"shadow_slice": 0, "lod_step": 1,
			"z_offset": float(mp.get("z_offset", 0.0)), "_depth": 0.0,
		})

	# Convenience store roof + Chinese 2020s signboard (smoothly fades out when player enters!)
	if not world.authored and _shop_roof_alpha > 0.004:
		_draw_items.append({
			"tex": WorldData.TEX_SHOP_ROOF, "slices": 12, "rows": 1, "row": 0,
			"pos": WorldData.SHOP_POS, "rot": 0.0, "scale": Vector2.ONE,
			"spacing_mul": 1.0, "flash": 0.0, "outline": 0.0,
			"lean_vec": Vector2.ZERO, "shadow_slice": 0, "lod_step": 1,
			"z_offset": 32.0 * _renderer.layer_spacing, "opacity": _shop_roof_alpha,
			"depth_bias": 48.0, "_depth": 0.0,
		})

	for b in world.bottles:
		if b.collected:
			continue
		var bout := 1.0 if (String(_hovered_interact.get("kind", "")) == "bottle" and _hovered_interact.get("ref") == b) else 0.0
		_draw_items.append({
			"tex": WorldData.TEX_BOTTLE, "slices": 5, "rows": 1, "row": 0,
			"pos": b.pos, "rot": 0.0, "scale": pickup_scale("bottle", b),
			"spacing_mul": 1.0, "flash": 0.0, "outline": bout,
			"lean_vec": Vector2.ZERO, "shadow_slice": 0, "lod_step": 1,
			"z_offset": float(b.get("z_offset", 0.0)), "_depth": 0.0,
		})

func append_crowd(_draw_items: Array[Dictionary], crowd: CrowdSystem, apt: ApartmentBuildingSystem,
		player_pos: Vector2, light_probe: LightingProbe) -> Array[Dictionary]:
	# Severed zombie limbs (arms/legs with exposed white bone!)
	for g in crowd.gibs:
		_draw_items.append({
			"tex": g.tex, "slices": 4, "rows": 1, "row": 0,
			"pos": g.pos, "rot": g.rot, "scale": Vector2.ONE,
			"spacing_mul": 1.0, "flash": 0.0, "outline": 0.0,
			"lean_vec": Vector2.ZERO, "z_offset": g.z, "no_shadow": true,
			"shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
		})

	# Always render full continuous slices (lod_step = 1) so hordes NEVER develop horizontal gaps!
	var dark_z_list: Array[Dictionary] = []
	for actor in crowd.residents:
		var z_apt_st := int(actor.get("apt_stage", -1))
		var z_apt_u := int(actor.get("apt_unit", 0))
		if z_apt_st >= 1 and not apt.bounds.has_point(actor.pos):
			continue
		if z_apt_u > 0:
			var in_door_seam := absf(float(actor.pos.x) - apt.origin.x) <= 30.0
			if apt.active_unit_id != z_apt_u and not (in_door_seam and apt.in_building and apt.stair_half_alpha[clampi(z_apt_st, 0, apt.top_stage)] > 0.08):
				continue
		elif z_apt_st >= 0:
			if (not apt.in_building and z_apt_st >= 1) or apt.stair_half_alpha[clampi(z_apt_st, 0, apt.top_stage)] <= 0.08:
				continue
		var flat_corpse: bool = actor.fallen and float(actor.fall_t) >= 0.16
		var hit_k := clampf(float(actor.hit_t) / 0.24, 0.0, 1.0)
		var is_stagger: bool = actor.infected and hit_k > 0.0 and not actor.crawling and not actor.fallen
		var u_ang: float = float(actor.get("upper_angle", actor.angle)) + (float(actor.hit_twist) * hit_k if is_stagger else 0.0)
		var use_split: bool = is_stagger or (actor.infected and not actor.crawling and not actor.fallen and absf(angle_difference(float(actor.angle), u_ang)) > 0.05)
		_draw_items.append({
			"tex": actor.tex, "slices": 24, "rows": 23 if actor.infected else 15, "row": actor.row,
			"pos": actor.pos, "rot": actor.angle, "scale": actor.squash,
			"split_layer": 11 if use_split else -1,
			"upper_rot": u_ang,
			"upper_row": actor.row,
			"spacing_mul": actor.spacing, "flash": float(actor.flash), "outline": 0.0,
			"lean_vec": actor.lean, "z_offset": actor.climb_z,
			"depth_bias": -12.0 if flat_corpse else 0.0,
			"no_shadow": flat_corpse or z_apt_st >= 0,
			"indoor_shadow": (not flat_corpse) and (z_apt_st >= 0),
			"shadow_slice": 1, "lod_step": 1, "_depth": 0.0,
		})
		# Dark-environment directional eerie green glow + subtle outer rim (exact same zero-cost shader pattern as player!)
		if actor.infected and not actor.fallen and not bool(actor.get("skeleton", false)):
			var d_sq: float = Vector2(actor.pos).distance_squared_to(player_pos)
			if d_sq < 48400.0: # within 220u of player
				var room_visible := true
				if z_apt_u > 0 and apt.active_unit_id == z_apt_u and apt.units.has(z_apt_u):
					var z_room: String = apt._room_at_world(bool(apt.units[z_apt_u].is_east), actor.pos)
					if z_room != "" and float(apt.room_cap_alpha.get(z_room, 1.0)) >= 0.72:
						room_visible = false
				if room_visible:
					var lum := light_probe.sample_luminance(actor.pos, float(actor.climb_z) + 12.0)
					if lum < LightingProbe.MIN_INTERACT_LUMINANCE:
						var dark_k := clampf((LightingProbe.MIN_INTERACT_LUMINANCE - lum) / 0.12, 0.0, 1.0)
						var ai_st := String(actor.get("ai_state", "lurk"))
						var alert_k := 1.0 if (ai_st == "frenzy" or ai_st == "startle") else 0.78
						dark_z_list.append({
							"pos": Vector2(actor.pos),
							"z": float(actor.climb_z),
							"dir": Vector2.RIGHT.rotated(u_ang),
							"alpha": dark_k * alert_k,
							"d_sq": d_sq,
						})
	if dark_z_list.size() > StackRenderer2D.MAX_DARK_Z:
		dark_z_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.d_sq) < float(b.d_sq))

	return dark_z_list


func append_overpass(_draw_items: Array[Dictionary], world: WorldData, spacing: float) -> void:
	# Slice 6 is the asphalt surface on the deck and ramps.
	var asphalt_height := 6.0 * spacing
	var stretch := WorldData.CityPlan.R.BRIDGE_SCALE
	for strip in world.overpass_ramp_visuals:
		_draw_items.append({
			"tex": WorldData.TEX_OVERPASS_DECK, "slices": 13, "rows": 1, "row": 0,
			"pos": strip.pos, "rot": 0.0, "scale": Vector2(strip.scale_x, stretch),
			"sub_rect": strip.source,
			"spacing_mul": 1.0/stretch, "flash": 0.0, "outline": 0.0, "opacity": 1.0,
			"lean_vec": Vector2.ZERO, "z_offset": float(strip.surface_z) - asphalt_height,
			"surface_grade": float(strip.grade),
			"no_shadow": false, "shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
		})
	# Step A3: Elevated Overpass Viaduct Deck Segments (smooth local cutaway when driving/walking underneath!)
	for ov in world.overpass_deck_visuals:
		var op := 1.0
		for od in world.terrain.overpass_decks:
			if String(od.id) == String(ov.id):
				op = float(od.deck_alpha)
				break
		if op == 0.0:
			continue
		_draw_items.append({
			"tex": WorldData.TEX_OVERPASS_DECK, "slices": 13, "rows": 1, "row": 0,
			"pos": ov.pos, "rot": 0.0, "scale": Vector2(ov.scale_x, stretch),
			"spacing_mul": 1.0/stretch, "flash": 0.0, "outline": 0.0, "opacity": op,
			"lean_vec": Vector2.ZERO, "z_offset": float(ov.surface_z) - asphalt_height, "surface_grade": 0.0,
			"no_shadow": false, "shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
		})
