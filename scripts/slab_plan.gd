extends RefCounted

## Common dimensions shared by the offline voxel baker,
## the gameplay floor plan and the district. All boxes use half-open edges.
const Layout := preload("res://scripts/home_layout.gd")
const LOFT_ID := "yunqi_04"
const LOFT_CENTER := Vector2(-311,-399)
const LANE_ID := "lane_06"
const LANE_CENTER := Vector2(392, -356)
const GARDEN_ID := "wutong_03"
const GARDEN_CENTER := Vector2(-538, -398)
const GARDEN_PATH := Rect2i(-166, 66, 642, 74)
const GARDEN_BEDS := [Rect2i(-132, 78, 38, 38), Rect2i(-89, 78, 42, 14), Rect2i(78, 76, 54, 16)]
const GARDEN_SEATS := [Rect2i(-83, 93, 32, 7), Rect2i(87, 93, 32, 7)]
const GARDEN_RAILS := [Rect2i(-149, 130, 175, 5), Rect2i(86, 130, 64, 5)]
const W := 112
const H := 132
const SIZE := Vector2(272, H)
# The solid slab shared by every storey and the terrace. The offset
# balcony, stair hole and glass never participate in opaque face rejection.
const FLOOR_PLATE := Rect2i(2, 3, 110, 107)
const ENTRY := Vector2(-9, 58)
const ROOMS := ["living", "kitchen", "master_bed", "bath", "second_bed"]
const FAMILIES := ["园艺师的家", "裁缝的家", "插画师的家", "三口之家", "旧书店主的家", "搬走的住户"]
# A family determines the palette and the way a spare room is used.
# Materials, objects on the desk and remaining supplies tell them apart.
const HOUSEHOLDS := [[3, 5], [0, 4], [1, 2]]
enum Departure { SHELTERED, PACKING, STRIPPED }
const RESIDENTS := [
	{"floor":0, "trim":2, "desk":["sponge","water","sponge"], "cabinet":["water","battery"]},
	{"floor":1, "trim":0, "desk":["scrap","scrap","sponge"], "cabinet":["scrap","flashlight"]},
	{"floor":0, "trim":1, "desk":["water","sponge","battery"], "cabinet":["sponge","water"]},
	{"floor":1, "trim":0, "desk":["battery","battery","pcb"], "cabinet":["water","flashlight"]},
	{"floor":2, "trim":1, "desk":["flashlight","battery","battery"], "cabinet":["battery","scrap"]},
	{"floor":2, "trim":2, "desk":["scrap","scrap","pcb"], "cabinet":["scrap","sponge"]},
]
const PALETTES := 3
const WINDOW_SETS := 2
const PITCH := 1.19  # 32 slices x .85 x 1.19 = 32.37 Z or ~2.78 m at actor scale.
const FLIGHT_NORTH := -6
const RISERS := 8
const TREAD := 4
const FLIGHT_SOUTH := FLIGHT_NORTH + RISERS * TREAD
# Relative to the stair axis. Changes to a run also move the landing lips.
const CORES := [
	{"north":FLIGHT_NORTH, "run":FLIGHT_SOUTH-FLIGHT_NORTH, "sign":1, "entry_shift":0, "suffix":""},
	{"north":0, "run":32, "sign":-1, "entry_shift":3, "suffix":"_reverse"},
	{"north":-4, "run":28, "sign":1, "entry_shift":3, "suffix":"_short"},
]
const LANDING := Rect2i(-24, -66, 48, H)
# One aperture shared by the stair prefab, terrace, door leaf and collision.
const EXIT := Vector2(LANDING.end.x - 1, FLIGHT_NORTH - 17)
const EXIT_HALF := Vector2(3, 8)
const ROOF_WALK := Rect2(28, -58, 101, 100)
const ROOF_SOUTH := Rect2(28, 39, 54, 15)
const TANK := Rect2(75, -52, 33, 33)
const SHED := Rect2(28, -58, 31, 24)
const BEDS := [Rect2(114, -4, 15, 24), Rect2(94, 38, 27, 12)]
const CONTAINERS := {
	"vanity": ["bath", "洗手台柜", Layout.ITEMS.vanity, 9],
	"desk": ["second_bed", "写字台", Layout.ITEMS.desk, 10],
	"cabinet": ["living", "玄关柜", Layout.ITEMS.cabinet, 15],
	"fridge": ["kitchen", "冰箱", Layout.ITEMS.fridge, 21],
	"wardrobe": ["master_bed", "衣柜", Layout.ITEMS.wardrobe, 24],
}
const COURT := Rect2i(-166, 66, 332, 74)
const PAVING := Rect2i(-310, 36, 476, 104)
const RACK := Rect2i(-174, -44, 24, 60)
const PLAQUE := Rect2i(-162, 72, 46, 3)
const PLANTERS := [Rect2i(-132, 75, 67, 19), Rect2i(66, 74, 65, 20)]
const SEATS := [Rect2i(-112, 94, 32, 7), Rect2i(81, 94, 32, 7)]
const GARDEN_WALLS := [Rect2i(-149, 130, 106, 5), Rect2i(25, 130, 125, 5)]


const Catalog := preload("res://scripts/building_catalog.gd")
const PARTS := Catalog.PARTS
const DECKS := [LANE_ID,GARDEN_ID,LOFT_ID]
const PRESETS := {
	LANE_ID: {"name":"桂花里 · 6号", "levels":6, "profiles":{2:0,1:0}},
	GARDEN_ID: {"name":"梧桐院 · 3号", "levels":3, "profiles":{2:2,1:1}},
	LOFT_ID: {"name":"云栖公寓 · 4号", "levels":4, "profiles":{2:3}},
}


static func wing_box(profile: int, side: int) -> Rect2i:
	var frame: Rect2i = Layout.envelope(profile, 0).frame
	frame.position = Vector2i(24 if side == 2 else -24-frame.size.x, -66)
	var roof: Rect2i = Catalog.ROOFS[PARTS[profile].roof].box
	if side == 1:
		roof.end = Vector2i(-24, roof.end.y)
	else:
		roof = Rect2i(-24, roof.position.y, roof.end.x+24, roof.size.y)
	return frame.merge(roof)


# South road along lot.end.y. An optional fixed stair axis preserves authored streets.
# Reject unsupported sites before building any furniture or touching the world.
static func from_lot(store: WorldChunkStore, id: String, lot: Rect2i, options := {}) -> Dictionary:
	var levels: Vector2i = options.get("levels", Vector2i(3,6))
	var year: int = options.get("year", 0)
	var grade: int = options.get("grade", -1)
	if id.strip_edges().is_empty() or options.get("use","residential") != "residential" or options.get("road",Vector2i.DOWN) != Vector2i.DOWN:
		return {}
	if levels.x < 1 or levels.y > 7 or levels.x > levels.y or grade < -1 or grade > 2 or year < 0:
		return {}
	var fixed := options.has("axis")
	var anchor: Vector2i = options.get("axis", lot.get_center())
	var root := store.building_seed(WorldChunkStore.chunk_coord_for(Vector2(anchor)), id)
	var shape := WorldChunkStore.make_rng(WorldChunkStore.hash_int(root ^ 0x14d63))
	var floors := shape.randi_range(levels.x, levels.y)
	var boxes := {}
	for i in PARTS.size():
		for side in [1,2]:
			if PARTS[i].side in [0,side]:
				boxes[Vector2i(i,side)] = wing_box(i,side)
	var candidates := {}
	var best := 2147483647
	for left in range(-1, PARTS.size()):
		if left >= 0 and PARTS[left].side == 2:
			continue
		for right in PARTS.size():
			if PARTS[right].side == 1:
				continue
			var box := Rect2i(-28,-70,56,152).merge(boxes[Vector2i(right,2)])
			if left >= 0:
				box = box.merge(boxes[Vector2i(left,1)])
			var axis := anchor if fixed else Vector2i(lot.get_center().x-box.get_center().x, lot.position.y-box.position.y)
			box.position += axis
			if not lot.encloses(box):
				continue
			var age_distance := 0
			var grade_distance := 0
			for index in [left, right]:
				if index < 0:
					continue
				var part: Dictionary = PARTS[index]
				if year:
					age_distance = maxi(age_distance, absi(year-int(part.year)))
				if grade >= 0:
					grade_distance = maxi(grade_distance, absi(grade-int(part.grade)))
			var score := age_distance + grade_distance * 15
			if options.get("fit_frontage",false):
				score += maxi(0,lot.size.x-box.size.x-32)
			if score < best:
				candidates.clear()
				best = score
			if score == best:
				if not candidates.has(left):
					candidates[left] = []
				candidates[left].append([left,right,axis,box])
	if candidates.is_empty():
		return {}
	# Preserve the two independent draws used by existing saved district seeds.
	var west: int = candidates.keys()[shape.randi_range(0,candidates.size()-1)]
	var choices: Array = candidates[west]
	var pick: Array = choices[shape.randi_range(0,choices.size()-1)]
	var profiles := {2:pick[1]}
	var west_top := 0
	if pick[0] >= 0:
		profiles[1] = pick[0]
		west_top = shape.randi_range(mini(floors,2), floors)
	var core: int = options.get("core",WorldChunkStore.hash_int(root ^ 0x38fa) % CORES.size())
	var facade: int = options.get("facade",WorldChunkStore.hash_int(root ^ 0x615a) % 2)
	if core < 0 or core >= CORES.size() or facade < 0 or facade > 1:
		return {}
	var plan := _assemble(root,id,Vector2(pick[2]),floors,profiles,west_top,true,false,core,facade)
	plan.lot = lot
	plan.footprint = pick[3]
	plan.identity = {"use":"residential","year":year,"grade":grade}
	plan.name = options.get("name",id)
	plan.court = false
	return plan


static func district(store: WorldChunkStore, random_lane: bool) -> Array:
	var result := []
	for id in [LANE_ID, GARDEN_ID, LOFT_ID]:
		var center: Vector2 = {LANE_ID:LANE_CENTER, GARDEN_ID:GARDEN_CENTER, LOFT_ID:LOFT_CENTER}[id]
		var levels: int = 0 if id == LANE_ID and random_lane else PRESETS[id].levels
		result.append(generate(store,id,center,levels,id == GARDEN_ID))
	return result


static func generate(store: WorldChunkStore, id: String, center: Vector2, floors := 0, garden := false, clearance := Vector2i(146,228)) -> Dictionary:
	if floors == 0:
		var lot := Rect2i(Vector2i(center)-Vector2i(clearance.x,70), Vector2i(clearance.x+clearance.y,160))
		var plan := from_lot(store,id,lot,{"axis":Vector2i(center)})
		if not plan.is_empty() and PRESETS.has(id):
			plan.name = PRESETS[id].name
			plan.court = id == LANE_ID
		return plan
	var root := store.building_seed(WorldChunkStore.chunk_coord_for(center), id)
	var preset: Dictionary = PRESETS[LOFT_ID if id == LOFT_ID else GARDEN_ID if garden else LANE_ID]
	return _assemble(root,id,center,floors,preset.profiles,floors,false,garden)


# Separate stream: decor may change without reshuffling partitions or neighbours.
static func household_story(seed_value: int, family: int, style: int) -> Dictionary:
	var rng := WorldChunkStore.make_rng(seed_value ^ 0x48f25)
	var roll := rng.randi_range(0,99)
	var state := Departure.SHELTERED if roll < 43 else Departure.PACKING if roll < 77 else Departure.STRIPPED
	if family == 5:
		state = Departure.STRIPPED if roll < 55 else Departure.PACKING
	var resident: Dictionary = RESIDENTS[family]
	return {"state":state, "floor":resident.floor if rng.randf()<.75 else style,
		"trim":resident.trim if rng.randf()<.65 else style, "rug":state!=Departure.STRIPPED and family!=5}


static func _assemble(root: int, id: String, center: Vector2, floors: int, profiles: Dictionary, west_top: int, modular: bool, garden: bool, core := 0, facade := 0) -> Dictionary:
	var homes := {}
	var wings := {}
	var extent := Rect2(LANDING)
	for side: int in profiles:
		var bay := WorldChunkStore.hash_int(root ^ side) % WINDOW_SETS
		var shell := Layout.envelope(profiles[side], bay, WorldChunkStore.hash_int(root + side * 31), CORES[core].entry_shift, facade==1)
		shell.variant = (1 + facade) if CORES[core].entry_shift else (3 * facade)
		shell.levels = west_top if side == 1 else floors
		wings[side] = shell
		var frame: Rect2i = shell.frame
		extent = extent.merge(Rect2(24 if side == 2 else -24-frame.size.x,-66,frame.size.x,frame.size.y))
		var prev := -1
		var deck := []
		var occupants := HOUSEHOLDS.duplicate(true)
		for floor_no in range(1, shell.levels + 1):
			var uid: int = floor_no * 100 + side
			var household := WorldChunkStore.hash_int(root ^ uid)
			var rng := WorldChunkStore.make_rng(household)
			if deck.is_empty():
				deck = range(PALETTES)
			var choices := deck.duplicate()
			choices.erase(prev)
			var style: int = choices[rng.randi_range(0, choices.size() - 1)]
			deck.erase(style)
			prev = style
			var family_pool: Array = occupants[style]
			if family_pool.is_empty():
				family_pool.assign(HOUSEHOLDS[style])
			var family: int = family_pool.pop_at(rng.randi_range(0, family_pool.size() - 1))
			var layout := Layout.new().make(shell, household, style, floor_no-1)
			var story := household_story(household,family,style)
			# Take portable pieces away before deriving collisions and draw lists.
			if story.state == Departure.STRIPPED or family == 5:
				for key in ["plant","chair","books"]:
					if key=="plant" and family==0:
						continue
					layout.furniture.erase(key)
					layout.turns.erase(key)
			homes[uid] = {
				"story":story, "seed": household, "family": family, "style": style, "bay": bay,
				"row": bay * 2 + (side - 1),
				"layout": layout, "table": layout.table,
			}
	var deck_id: String = DECKS[PARTS[profiles[2]].roof]
	return {"core":core, "facade":facade, "id": id, "name":PRESETS.get(id,{}).get("name",id), "court":id != LOFT_ID, "garden": garden, "modular": modular, "seed": root, "center": center, "floors": floors,
		"wings": wings, "bounds": Rect2(center + extent.position,extent.size), "entry": center + ENTRY, "homes": homes,
		"terrace": terrace(deck_id)}


static func terrace(id := LANE_ID) -> Dictionary:
	# A separate outdoor room, reached by walking through the common landing.
	var aperture := Rect2(EXIT - EXIT_HALF, EXIT_HALF * 2.0)
	var approach := Rect2(EXIT - Vector2(12, EXIT_HALF.y), Vector2(26, EXIT_HALF.y * 2.0))
	if id == LOFT_ID:
		return {"aperture": aperture,"approach":approach,"fixtures":[TANK,SHED,Rect2(145,-56,3,3),Rect2(145,-17,3,3),Rect2(209,-56,3,3),Rect2(209,-17,3,3)]+BEDS,
			"areas":[Rect2(28,-58,189,100),Rect2(31,39,183,20)]}
	if id == GARDEN_ID:
		return {"aperture": aperture,"approach":approach,"fixtures":[SHED]+BEDS,
			"areas":[Rect2(28,-58,96,109)]}
	var fixtures := [TANK, SHED] + BEDS
	assert(ROOF_WALK.has_point(approach.end))
	for fixture: Rect2 in fixtures:
		assert(not fixture.intersects(approach))
	return {"aperture": aperture, "approach": approach, "fixtures": fixtures,
		"areas": [ROOF_WALK, ROOF_SOUTH]}


static func room_at(plan: Dictionary, at: Vector2) -> String:
	for room in plan.interiors:
		if Rect2(plan.interiors[room]).has_point(at):
			return room
	return "living"
