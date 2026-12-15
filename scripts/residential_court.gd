extends RefCounted

## South entrance, west pedestrian link. Local pixel coordinates are also
## consumed by the offline baker. Additional bays need a clear west apron.
const SIZE := Vector2i(156,388)
const LANE_OFFSET := Vector2i(152,-88)
const LINK := Rect2i(0,190,145,24)
# Through clearance between the parking row and the narrowest gate pier.
const DRIVE := Rect2i(80,69,62,319)
const BOOTH := Rect2i(24,284,46,38)
const BOOTH_SOLIDS := [
	Rect2i(0,0,46,3),Rect2i(0,3,3,32),Rect2i(43,3,3,32),
	Rect2i(0,35,12,3),Rect2i(30,35,16,3), Rect2i(31,5,11,26),
	Rect2i(4,4,12,7)
]
const BAYS := [Rect2i(80,11,32,58),Rect2i(112,11,32,58),
	Rect2i(10,11,32,58),Rect2i(42,11,32,58)]
const BACK := Rect2i(80,2,72,5)
const GATE := Rect2i(0,338,72,5)
const WEST := Rect2i(1,218,5,120)
const BIN_PAD := Rect2i(11,220,48,24)
const BED := Vector2i(52,16)
const EAST := Rect2i(150,7,5,336)


# The west wing may project further south, but only the actual east
# envelope (including its eaves and balcony) borders this side of the site.
static func beside_lane(center: Vector2i, east_profile: int, seed_value: int) -> Dictionary:
	var edge := preload("res://scripts/slab_plan.gd").wing_box(east_profile,2)
	edge.position += center
	return plan(center+LANE_OFFSET,edge,seed_value)


static func plan(origin: Vector2i, footprint: Rect2i, seed_value: int) -> Dictionary:
	# Only the northwest pocket can be shared with a projecting wing.
	# Reject sites that would cover the link, vehicle lane or service strip.
	var parking_strip := Rect2i(origin+Vector2i(80,0),Vector2i(SIZE.x-80,SIZE.y))
	var service_strip := Rect2i(origin+Vector2i(0,165),Vector2i(80,SIZE.y-165))
	if footprint.intersects(parking_strip) or footprint.intersects(service_strip):
		return {}
	var rng := WorldChunkStore.make_rng(seed_value)
	var free := not footprint.intersects(Rect2i(origin,Vector2i(79,182)))
	var extra := free and rng.randi_range(0,2)!=0
	var positions := [Vector2i(13,260),Vector2i(13,165)]
	if free:
		positions.append(Vector2i(13,128))
		if not extra:
			positions.append(Vector2i(13,22))
	var beds := []
	for p: Vector2i in positions:
		var r := Rect2i(p+Vector2i(rng.randi_range(-2,3),0),BED)
		r.position += origin
		if not r.grow(3).intersects(footprint):
			beds.append({"rect":r,"row":rng.randi_range(0,1)})
	var walls := [BACK,GATE,WEST,EAST,Rect2i(142,338,8,5)]
	if free:
		walls.append(Rect2i(8,2,72,5))
	var slots := []
	for i in (4 if extra else 2):
		slots.append(BAYS[i])
	# Keep one bay free in every pair. Only the short passenger bodies fit.
	var parked := []
	for pair in slots.size()/2:
		var slot: Rect2i = slots[pair*2 + rng.randi_range(0,1)]
		var model := rng.randi_range(0,1)
		var half := Vector2i(10,26) if model==0 else Vector2i(11,27)
		var pos := origin+slot.get_center()
		parked.append({"pos":Vector2(pos),"model":model,"paint":rng.randi_range(0,5),
			"rot":PI*.5 if rng.randi_range(0,1) else -PI*.5, "steer_angle":0.0,
			"wheel_phase":0.0,"bounds":Rect2i(pos-half,half*2)})
	var lights := [Vector2i(147,85),Vector2i(74,270)]
	var obstacles := []
	for r: Rect2i in walls+[BIN_PAD]:
		obstacles.append(Rect2i(origin+r.position,r.size))
	for r: Rect2i in BOOTH_SOLIDS:
		obstacles.append(Rect2i(origin+BOOTH.position+r.position,r.size))
	for bed in beds:
		obstacles.append(bed.rect)
	for car in parked:
		obstacles.append(car.bounds)
	for p: Vector2i in lights:
		obstacles.append(Rect2i(origin+p-Vector2i(2,2),Vector2i(5,5)))
	return {"parked":parked,"origin":origin,"slots":slots,"walls":walls,"beds":beds,"lights":lights,
		"obstacles":obstacles,"extra":extra,"bins":rng.randi_range(0,1),
		"interior":Rect2(origin+BOOTH.position+Vector2i(2,2),BOOTH.size-Vector2i(4,4))}
