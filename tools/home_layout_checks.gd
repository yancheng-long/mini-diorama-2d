extends RefCounted
## Offline architectural checks. The grids and door sweeps run only here,
## never while generating a block or drawing a frame. All open door leaves
## count as obstacles here even when runtime collision lets the actor pass.
const P := preload("res://scripts/slab_plan.gd")

const DIRECTIONS := [Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT]
var errors := {}
var count := 0
var grid := AStarGrid2D.new()
var keys := P.Layout.ITEMS.keys()
var start: Vector2i
var profile: int
var specimen: String


func _issue(key: String, detail) -> void:
	var name := str(profile) + " " + key
	if not errors.has(name):
		print("FAIL ", name, " at ", specimen, " ", detail)
	errors[name] = int(errors.get(name, 0)) + 1


func _close(area: Rect2, radius: float) -> void:
	var lo := (area.position - Vector2.ONE * radius).ceil()
	var hi := (area.end + Vector2.ONE * radius).ceil()
	grid.fill_solid_region(Rect2i(lo, hi-lo))


func _reaches(to: Vector2i) -> bool:
	return grid.is_in_boundsv(to) and not grid.is_point_solid(to) and not grid.get_id_path(start, to).is_empty()


# Stand near the useful face, never on the other side of a wall.
func _use(box: Rect2i, normal: Vector2i, offset := 5) -> bool:
	var reach := box.size.x if normal.x else box.size.y
	var tangent := Vector2i(normal.y, -normal.x)
	var width := box.size.x if tangent.x else box.size.y
	var center := box.get_center() + normal * (reach/2 + offset)
	if normal.x+normal.y > 0:
		center += normal * (reach%2)
	for i in [0, -2, 2, -4, 4, -7, 7]:
		if absi(i)*2 >= width:
			continue
		if _reaches(center + tangent * i) or _reaches(center + tangent * i + normal*3):
			return true
	return false


func _walk(home: Dictionary, radius: float) -> void:
	grid.region = home.frame
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	grid.fill_solid_region(grid.region, false)
	for rect in home.walls:
		_close(rect, radius)
	for rect in home.furniture.values():
		_close(rect, radius)
	_close(Rect2(Vector2(home.table)-Vector2(8,8),Vector2(17,17)), radius)
	# Close the stair end to prevent an outside shortcut. The open entrance
	# projects 12 units beyond the jamb into the front hall.
	var edge: int = home.body.end.x-3
	_close(Rect2(edge,0,3,home.frame.size.y), radius)
	start = Vector2i(edge - 6, home.entry)
	_close(Rect2(edge-12,home.entry-10,12,4), radius)
	for key in home.doors:
		var opening: Rect2i = home.doors[key]
		var axis := Vector2(home.axes[key])
		var normal := (Rect2(home.interiors[key]).get_center() - Rect2(opening).get_center())
		normal = Vector2(0,signf(normal.y)) if opening.size.x == 14 else Vector2(signf(normal.x),0)
		var hinge := Rect2(opening).get_center() - axis * 6.5
		var half := normal.abs() * 7 + axis.abs() * 1.3
		_close(Rect2(hinge + normal * 6.5 - half, 2 * half), radius)
	if grid.is_point_solid(start):
		_issue("entry",start)
		return
	for key in home.doors:
		var door: Rect2i = home.doors[key]
		if not _reaches(door.get_center()):
			_issue("path "+str(key),door)
	var gap: Rect2i = home.gap
	var gate := gap.get_center() + (Vector2i.LEFT*8 if gap.size.x == 3 else Vector2i.DOWN*8)
	if not _reaches(gate):
		_issue("balcony",gate)
	for key in ["desk", "counter", "wardrobe", "vanity", "fridge", "cabinet", "wc", "washer"]:
		var face: Vector2i = DIRECTIONS[home.turns[key]]
		var box: Rect2i = home.furniture[key]
		if not _use(box,face,11 if key=="desk" else 5):
			_issue("use "+str(key),box)
	for key in ["bed","cot"]:
		var box: Rect2i = home.furniture[key]
		var dir: Vector2i = DIRECTIONS[(home.turns[key]+1)%4]
		if not (_use(box,dir) or _use(box,-dir)):
			_issue("use "+str(key),box)


# Test the actual 2 x 14 pixel room door, or the 2 x 16 entrance,
# at its real pivot. A separating-axis test includes the two outer corners.
func _sweep(leaf: Dictionary, obstacles: Dictionary, entry := false) -> void:
	var span := 8.0 if entry else 7.0
	var base := float(leaf.get("angle0", 0.0))
	var swing := float(leaf.get("swing", -1.65 if leaf.is_east else 1.65))
	var pivot: Vector2 = leaf.door_pos - Vector2.DOWN.rotated(base) * (span-.5)
	var near := []
	for key in obstacles:
		if obstacles[key].grow(2*span+1).has_point(pivot):
			near.append(key)
	if near.is_empty():
		return
	for frame in 25:
		var axis := Vector2.DOWN.rotated(base + swing * frame / 24.0)
		var lateral := axis.orthogonal()
		var pos := pivot + axis * (span-.5)
		var extent := axis.abs()*span + lateral.abs()
		for key in near:
			var obj: Rect2 = obstacles[key]
			var offset := obj.get_center() - pos
			var half := obj.size*.5
			if absf(offset.x) >= extent.x+half.x or absf(offset.y) >= extent.y+half.y:
				continue
			if absf(axis.dot(offset)) >= span + half.dot(axis.abs()):
				continue
			if absf(lateral.dot(offset)) >= 1.0 + half.dot(lateral.abs()):
				continue
			_issue("sweep %s / %s" % [leaf.get("room", "entry"),key], [frame,obj,leaf.door_pos])
			return


func _relations(block: LaneResidence, u: Dictionary) -> void:
	var l: Dictionary = u.layout
	var f: Dictionary = l.furniture
	var cells: Array = l.interiors.values() + l.extensions.values()
	var gross := 0
	var partition := []
	# Partitions and portals tile the interior exactly, including the
	# recessed entrance and private hall. Do not count balcony glazing.
	for box: Rect2i in cells + l.inner + l.doors.values():
		gross += box.get_area()
		for other in partition:
			if box.intersects(other):
				_issue("partition overlap", [box,other])
		partition.append(box)
	if gross != (l.body.end.x-7)*(l.body.end.y-9):
		_issue("incomplete plan",gross)
	for win: Rect2i in l.windows:
		for key in ["fridge","wardrobe","books","media","cabinet"]:
			if f.has(key) and win.grow(1).intersects(f[key]):
				_issue("blocked window "+key,[win,f[key]])
		for wall: Rect2i in l.inner:
			if win.grow(1).intersects(wall):
				_issue("window split", [win,wall])
	var obstacles := {"table":Rect2(u.dining_table.pos-u.dining_table.half, u.dining_table.half*2)}
	for name in f:
		var box: Rect2i = f[name]
		var area := block._world_rect(u.is_east,box)
		for key in obstacles:
			if area.intersects(obstacles[key]):
				_issue("overlap %s / %s" % [name,key], box)
		obstacles[name] = area
		var fits: bool = l.balcony.encloses(box)
		for r: Rect2i in cells:
			if r.encloses(box):
				fits = true
				break
		if not fits:
			_issue("outside room "+str(name),box)
		for wall: Rect2i in l.walls:
			if wall.intersects(box):
				_issue("wall collision "+str(name),box)
	for leaf in u.room_doors:
		_sweep(leaf,obstacles)
	_sweep(u,obstacles,true)
	for key in ["bed", "wardrobe", "cot", "desk", "fridge", "vanity", "wc", "counter", "cabinet"]:
		var back: Vector2i = -DIRECTIONS[l.turns[key]]
		var mounted: Rect2i = f[key]
		mounted.position += back
		var contact := false
		for wall: Rect2i in l.walls:
			if wall.intersects(mounted):
				contact = true
				break
		if not contact:
			_issue("unanchored "+key, mounted)
	var away: Vector2 = DIRECTIONS[l.turns.bed]
	var stand := Rect2(f.nightstand).get_center()-Rect2(f.bed).get_center()
	if stand.dot(away) > -6 or absf(stand.dot(away.orthogonal())) > 17:
		_issue("nightstand",stand)
	# Check the submitted directions of the mirrored seats and TV.
	var facing := {}
	for part in u.parts:
		var key: String = keys[part.row % P.Layout.ITEMS.size()]
		facing[key] = Vector2(DIRECTIONS[(part.turn + int(P.Layout.Fit.NATIVE.get(key,0)))%4])
	var toward: Vector2 = facing.sofa
	var sofa: Vector2 = obstacles.sofa.get_center()
	var tv: Vector2 = obstacles.media.get_center()-sofa
	var tea: Vector2 = obstacles.tea.get_center()-sofa
	if facing.media != -toward or tv.dot(toward) < 24 or absf(tv.dot(toward.orthogonal())) > 9:
		_issue("screen axis",tv)
	if tea.dot(toward) < 13 or tea.dot(toward) >= tv.dot(toward) or absf(tea.dot(toward.orthogonal())) > 5:
		_issue("coffee table",tea)
	if Rect2(l.doors.kitchen).get_center().distance_to(Vector2(l.table)+Vector2(.5,.5)) > 42:
		_issue("long carry",l.table)
	if l.interiors.kitchen.get_area()<l.interiors.bath.get_area():
		_issue("wet rooms",l.interiors)
	if not l.extensions.has("foyer") and l.interiors.living.position.y > l.entry-8:
		_issue("narrow entrance",l.entry)


func check(b: LaneResidence, uid: int, seed_value: int) -> void:
	var u: Dictionary = b.units[uid]
	var home: Dictionary = u.layout
	specimen = "%d / %s / %d" % [seed_value,b.building_id,uid]
	profile = home.profile
	count += 1
	_relations(b,u)
	_walk(home, 4.5)
