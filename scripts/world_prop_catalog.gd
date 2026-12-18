class_name WorldPropCatalog
extends RefCounted

# Single-Source Categorized Prop & Infrastructure Registry + Safe Procedural Placement Rules:
# - Every crafted street prop, vegetation asset & infrastructure piece is registered here with:
#   * category: "street_furniture" | "vegetation" | "infrastructure"
#   * placement_zone: "road_edge" | "sidewalk_curb" | "sidewalk_back" | "courtyard" | "overpass"
#   * exact texture, slices, collider size, clearance radius, min_spacing & shadow height
# - Guarantees any future random/procedural district generator places props cleanly with ZERO doorway blocking,
#   ZERO crosswalk obstruction, ZERO building clipping, and ZERO clumping!

const Stock := preload("res://scripts/street_stock.gd")
static var _catalog := {}

# World and streamed chunks share the same immutable specifications. Instance
# transforms, wind, lamp anchors and collisions belong to the returned bundle.
static func get_catalog() -> Dictionary:
	if not _catalog.is_empty():
		return _catalog
	_catalog = _original_catalog()
	for key:String in Stock.MODELS:
		var info:Dictionary = Stock.MODELS[key].duplicate()
		var role:String = info.role
		var size:Vector2 = info.col_size
		info.category = "street_furniture"
		info.zone = "sidewalk_curb"
		if role in ["tree","plant"]:
			info.category = "vegetation"
			info.zone = "sidewalk_curb_or_courtyard"
			info.wind_sway = 1.2 if role=="tree" else .22
			info.wind_trunk_frac = .39 if role=="tree" else .64
		elif role in ["lamp","junction","guard","works","stop"]:
			info.category = "infrastructure"
			info.zone = "road_edge"
		elif role in ["car","bus"]:
			info.category = "vehicles"
			info.zone = "parking"
		elif role in ["stall","square"]:
			info.zone = "courtyard"
		info.clearance_r = maxf(size.x,size.y)*.5 + 3.0
		info.min_spacing = Stock.SPACING[role]
		info.shadow_h = float(info.slices*int(info.get("tiers",1)) - 1)*.85
		_catalog[key] = info
	return _catalog


static func _original_catalog() -> Dictionary:
	return {
		# === 1. 街景小物件 (street_furniture) ===
		"lane_bikes": {
			"name": "弄堂自行车架", "category": "street_furniture", "zone": "courtyard",
			"tex": preload("res://assets/sprites/lane_bikes.png"), "slices": 14, "rows": 2,
			"col_size": Vector2(LaneResidence.P.RACK.size), "clearance_r": 32.0,
			"min_spacing": 76.0, "shadow_h": 13.0,
			"rule": "沿山墙平行放置，避开单元门、人行道和转角",
		},
		"lane_plaque": {
			"name": "桂花里搪瓷里弄牌", "category": "street_furniture", "zone": "courtyard",
			"tex": preload("res://assets/sprites/lane_plaque.png"), "slices": 22,
			"col_size": Vector2(LaneResidence.P.PLAQUE.size), "clearance_r": 7.0,
			"min_spacing": 120.0, "shadow_h": 21.0,
			"rule": "放在花坛背面，字面朝向进弄的人行道",
		},
		"yj_guardrail": {
			"name": "灰铁双杠人行护栏",
			"category": "street_furniture",
			"zone": "road_edge",
			"tex": WorldData.TEX_YJ_GUARDRAIL,
			"slices": 11,
			"col_size": Vector2(30.0, 4.0),
			"clearance_r": 6.0,
			"min_spacing": 32.0,
			"shadow_h": 0.0,
			"rule": "沿路缘石外侧 (+3u) 排布，必须避开斑马线、路口转角及所有建筑门洞 ±24u",
		},
		"yj_phone_booth": {
			"name": "红色双亭公用电话亭",
			"category": "street_furniture",
			"zone": "sidewalk_back",
			"tex": WorldData.TEX_YJ_PHONE_BOOTH,
			"slices": 27,
			"col_size": Vector2(18.0, 10.0),
			"clearance_r": 14.0,
			"min_spacing": 240.0,
			"shadow_h": 23.0,
			"rule": "仅放于人行道外侧退线区 (+20u)，避开门洞与树坑，间隔 >= 240u",
		},
		"yj_utility_pole": {
			"name": "黄黑防撞电线杆(含变压器)",
			"category": "street_furniture",
			"zone": "sidewalk_curb",
			"tex": WorldData.TEX_YJ_UTILITY_POLE,
			"slices": 46,
			"col_size": Vector2(6.0, 6.0),
			"clearance_r": 10.0,
			"min_spacing": 180.0,
			"shadow_h": 38.0,
			"rule": "沿人行道靠路缘侧 (+9u) 排布，避开斑马线与车行道，间隔 180..260u",
		},
		"yj_hydrant": {
			"name": "红色铸铁消防栓",
			"category": "street_furniture",
			"zone": "sidewalk_curb",
			"tex": WorldData.TEX_YJ_HYDRANT,
			"slices": 11,
			"col_size": Vector2(5.6, 5.6),
			"clearance_r": 8.0,
			"min_spacing": 160.0,
			"shadow_h": 0.0,
			"rule": "紧贴花岗岩路缘 (+8u)，多位于路口或商铺拐角附近，间隔 >= 160u",
		},
		"yj_vehicle_signal": {
			"name": "老式车行信号灯", "category": "street_furniture", "zone": "road_edge",
			"tex": WorldData.TEX_YJ_VEHICLE_SIGNAL, "slices": 50,
			"col_size": Vector2(5, 5), "clearance_r": 6.0, "min_spacing": 33.0, "shadow_h": 42.0,
			"rule": "杆底在路缘外，灯箱朝向管控车道",
		},
		"yj_ped_signal": {
			"name": "行人小信号灯", "category": "street_furniture", "zone": "sidewalk_curb",
			"tex": WorldData.TEX_YJ_PED_SIGNAL, "slices": 36,
			"col_size": Vector2(5, 5), "clearance_r": 5.0, "min_spacing": 24.0, "shadow_h": 30.0,
			"rule": "放在斑马线两侧的路缘外，保留过街入口",
		},
		"yj_street_sign": {
			"name": "蓝底双向路名牌", "category": "street_furniture", "zone": "sidewalk_curb",
			"tex": WorldData.TEX_YJ_STREET_SIGN, "slices": 43,
			"col_size": Vector2(5, 5), "clearance_r": 6.0, "min_spacing": 44.0, "shadow_h": 34.0,
			"rule": "两块牌分别平行于各自指示的道路",
		},
		"street_lamp": {
			"name": "街角路灯",
			"category": "street_furniture",
			"zone": "sidewalk_curb",
			"tex": WorldData.TEX_LAMP,
			"slices": 28,
			"col_size": Vector2(5.0, 5.0),
			"clearance_r": 10.0,
			"min_spacing": 140.0,
			"shadow_h": 24.0,
			"rule": "路口四角与主干道人行道边，自动绑定夜间点光源",
		},

		# === 2. 写实植被 (vegetation) ===
		"tree_real": {
			"name": "写实摇曳行道树/庭院树 (6款随机)",
			"category": "vegetation",
			"zone": "sidewalk_curb_or_courtyard",
			"tex": WorldData.TEX_TREE_REAL[0],
			"slices": 44,
			"col_size": Vector2(7.0, 7.0),
			"clearance_r": 22.0,
			"min_spacing": 68.0,
			"shadow_h": 37.0,
			"wind_sway": 1.0,
			"wind_trunk_frac": 0.44,
			"rule": "沿主路人行道 (68..96u 间距) 或院落/山坡生成，距建筑外墙 >= 22u、距门洞 >= 28u",
		},

		# === 3. 立体交通基础设施 (infrastructure) ===
		"overpass_pier": {
			"name": "清水混凝土 Y 型高架桥墩",
			"category": "infrastructure",
			"zone": "overpass_under",
			"tex": WorldData.TEX_OVERPASS_PIER,
			"slices": 45,
			"col_size": Vector2(15.0, 15.0),
			"clearance_r": 12.0,
			"min_spacing": 56.0,
			"shadow_h": 38.0,
			"rule": "仅放于高架桥面下方且严格避开下穿车行道与路缘，仅写入 TerrainSystem.layer0_colliders",
		},
		"overpass_deck": {
			"name": "双车道高架桥面 (含隔音屏)",
			"category": "infrastructure",
			"zone": "overpass_deck",
			"tex": WorldData.TEX_OVERPASS_DECK,
			"slices": 13,
			"col_size": Vector2(96.0, WorldData.CityPlan.R.BRIDGE_HALF*2),
			"clearance_r": 0.0,
			"min_spacing": 96.0,
			"shadow_h": 0.0,
			"rule": "base_z = 38.0 (沥青面 43.5 Z)，注册至 TerrainSystem.overpass_decks 自动支持桥下淡出与 Layer 1 护栏",
		},
		"overpass_ramp": {
			"name": "4.9° 缓坡高架匝道 (5段×96u)",
			"category": "infrastructure",
			"zone": "overpass_ramp",
			"tex": WorldData.TEX_OVERPASS_RAMP_LOW,
			"slices": 10,
			"col_size": Vector2(96.0, WorldData.CityPlan.R.BRIDGE_HALF*2),
			"clearance_r": 0.0,
			"min_spacing": 96.0,
			"shadow_h": 0.0,
			"rule": "连续 5 段 (480u 跨度, 坡度 4.9° < 20°)，接入 TerrainSystem.add_ramp(connects_overpass=true) 并驱动车辆俯仰倾角",
		},

		# === 4. 永嘉路实景模块化氛围外壳楼 (buildings — 1:1 真实层高 36+32*N+屋顶) ===
		"bldg_yj_villa_3f": {
			"name": "永嘉路红砖门套花园洋房(分层模块化+锁死铁门)",
			"category": "buildings",
			"zone": "block_frontage",
			"tex": WorldData.Buildings.FRONTAGES.villa.base,
			"slices": 36,
			"col_size": WorldData.Buildings.FRONTAGES.villa.size,
			"col_offset": WorldData.Buildings.FRONTAGES.villa.offset,
			"clearance_r": 58.0,
			"min_spacing": 112.0,
			"shadow_h": 118.0,
			"rule": "1F 36层 + N×32层标准层 + 28层红瓦老虎窗坡顶，墙挨墙连排排布，正面(+Y)朝向道路",
		},
		"bldg_yj_shophouse_3f": {
			"name": "永嘉路拉毛粉墙底商洋房(遮阳棚+中文牌匾+锁死门)",
			"category": "buildings",
			"zone": "block_frontage",
			"tex": WorldData.Buildings.FRONTAGES.shophouse.base,
			"slices": 36,
			"col_size": WorldData.Buildings.FRONTAGES.shophouse.size,
			"col_offset": WorldData.Buildings.FRONTAGES.shophouse.offset,
			"clearance_r": 60.0,
			"min_spacing": 116.0,
			"shadow_h": 116.0,
			"rule": "1F 36层底商(条纹遮阳棚+真实中文字牌匾+卷帘门) + N×32层防盗笼/小阳台 + 26层坡顶",
		},
		"bldg_yj_lobby_glass_5f": {
			"name": "80-90年代水刷石玻璃底商大楼(困尸玻璃大厅)",
			"category": "buildings",
			"zone": "block_frontage",
			"tex": WorldData.Buildings.FRONTAGES.lobby_glass.base,
			"slices": 36,
			"col_size": WorldData.Buildings.FRONTAGES.lobby_glass.size,
			"col_offset": WorldData.Buildings.FRONTAGES.lobby_glass.offset,
			"clearance_r": 62.0,
			"min_spacing": 120.0,
			"shadow_h": 140.0,
			"rule": "1F 36层内凹玻璃大厅叠加 8 只 24 层真实身高 4 帧困尸切片(0 AI开销) + N×32层 + 18层水箱太阳能平顶",
		},
	}


static func list_by_category(category: String) -> Array[String]:
	var cat := get_catalog()
	var out: Array[String] = []
	for k in cat.keys():
		if String(cat[k].category) == category:
			out.append(String(k))
	return out


static func can_place_safely(
	prop_id: String,
	pos: Vector2,
	existing_colliders: Array[Rect2],
	forbidden_zones: Array[Rect2],
	same_type_positions: Array[Vector2],
	world_half_w: float,
	world_half_h: float
) -> bool:
	var cat := get_catalog()
	if not cat.has(prop_id):
		return false
	var spec: Dictionary = cat[prop_id]
	var clr := float(spec.clearance_r)
	if absf(pos.x) > world_half_w - clr or absf(pos.y) > world_half_h - clr:
		return false
	for fz in forbidden_zones:
		if fz.grow(clr * 0.5).has_point(pos):
			return false
	for rc in existing_colliders:
		if rc.grow(clr).has_point(pos):
			return false
	var min_sp := float(spec.min_spacing)
	var min_sp2 := min_sp * min_sp
	for sp in same_type_positions:
		if pos.distance_squared_to(sp) < min_sp2:
			return false
	return true


static func make_prop_bundle(prop_id: String, pos: Vector2, rot: float = 0.0, rng: RandomNumberGenerator = null) -> Dictionary:
	# One-line factory returning {item, collider, shadow_caster} ready for WorldData / WorldChunkManager!
	var cat := get_catalog()
	var spec: Dictionary = cat.get(prop_id, {})
	if spec.is_empty():
		return {}
	var tex: Texture2D = spec.tex
	var sc := Vector2.ONE
	var sp_mul := 1.0
	if prop_id == "tree_real":
		var idx := rng.randi() % WorldData.TEX_TREE_REAL.size() if rng != null else (int(absf(pos.x + pos.y)) % WorldData.TEX_TREE_REAL.size())
		tex = WorldData.TEX_TREE_REAL[idx]
		var s := rng.randf_range(0.84, 1.20) if rng != null else 1.0
		sc = Vector2(s, s)
		sp_mul = s
	var rows := int(spec.get("rows", 1))
	var item := {
		"tex": tex, "slices": int(spec.slices), "rows": rows,
		"row": rng.randi_range(0, rows - 1) if rng and rows > 1 else 0,
		"pos": pos, "rot": rot, "scale": sc,
		"spacing_mul": sp_mul, "flash": 0.0, "outline": 0.0,
		"lean_vec": Vector2.ZERO, "z_offset": 0.0, "shadow_slice": 0, "lod_step": 1, "_depth": 0.0,
	}
	if spec.has("role"):
		item.art_id = prop_id
		item.anchor = pos
		item.pos = pos + Vector2(spec.get("offset",Vector2.ZERO)).rotated(rot)
	if spec.has("tiers"):
		item.rows = spec.tiers
		item.tiers = spec.tiers
	if spec.has("wind_sway"):
		item["wind_sway"] = float(spec.wind_sway)
		item["wind_trunk_frac"] = float(spec.wind_trunk_frac)
	var csz: Vector2 = spec.col_size
	if absf(sin(rot)) > 0.7:
		csz = Vector2(csz.y, csz.x)
	var col_rect := Rect2(pos - csz * 0.5, csz)
	var sh_h := float(spec.shadow_h)
	var caster: Dictionary = {"rect": col_rect, "height": sh_h} if sh_h > 0.1 else {}
	if spec.has("canopy_from"):
		var size := Vector2(float(tex.get_width())/spec.slices,tex.get_height())
		var along := Vector2.RIGHT.rotated(rot).abs()
		var reach := along*size.x + Vector2(along.y,along.x)*size.y
		caster.canopy = Rect2(item.pos-reach*.5,reach)
		caster.canopy_from = spec.canopy_from
	if spec.has("crown"):
		var radius := Vector2.ONE * float(spec.crown)
		caster.rect = Rect2(pos-radius,radius*2.0)
		caster.crown_height = spec.slices-1
	elif spec.get("role","") in ["stop","stall","bus"]:
		caster.view_height = sh_h
	return {"id": prop_id, "category": String(spec.category), "item": item, "collider": col_rect, "shadow_caster": caster}
