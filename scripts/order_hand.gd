extends RefCounted

# A single owner for the paper and its cargo until cancellation or delivery.
# Motion lives here, never in the persistent inventory records.
var drag: Dictionary = {}
var pieces: Array[Dictionary] = []
var _pointer := Vector2.ZERO
var _speed := Vector2.ZERO


func begin(source: Dictionary, goods: Array[Dictionary], pointer: Vector2) -> void:
	drag = source
	_pointer = pointer
	_speed = Vector2.ZERO
	pieces.clear()
	var total := 0
	for part in goods:
		total += int(part.amount)
	var grouped: Array[Dictionary] = []
	var id_order: Array[String] = []
	for part in goods:
		var pid := String(part.held.get("id", ""))
		if not id_order.has(pid):
			id_order.append(pid)
	for gid in id_order:
		for part in goods:
			if String(part.held.get("id", "")) == gid:
				grouped.append(part)
	var index := 0
	for part in grouped:
		for unit in int(part.amount):
			# Line up neatly in a row to the LEFT of the pointer, grouping identical items together!
			var offset := Vector2(-32.0 - float(index) * 26.0, float(index) * 3.0 - 2.0)
			_add(part.held, part.origin, offset, clampf(-0.08 * float(index + 1), -0.35, 0.0))
			index += 1
	# Paper stays nearest to the pointer and draws last.
	_add(source.item, pointer, Vector2.ZERO, 0.0)


func _add(item: Dictionary, start: Vector2, offset: Vector2, angle: float) -> void:
	var id := String(item.id)
	pieces.append({
		"tex": ItemCatalog.hd_tex(id), "layers": ItemCatalog.hd_slices(id, 1),
		"scale": float(ItemCatalog.spec(id).get("hd_scale", 1.0)),
		"pos": start, "vel": Vector2.ZERO, "offset": offset,
		"rest": angle, "angle": float(item.get("rot", 0.0)), "spin": 0.0,
		"lift": 0.78, "rise": 4.5, "tilt": Vector2.ZERO,
	})


func clear() -> void:
	drag = {}
	pieces.clear()


func tick(dt: float, pointer: Vector2, viewport_size: Vector2) -> void:
	if dt <= 0.0 or pieces.is_empty():
		return
	var delta := minf(0.05, dt)
	var motion := ((pointer - _pointer) / delta).limit_length(2200.0)
	_speed = _speed.lerp(motion, 1.0 - exp(-18.0 * delta))
	_pointer = pointer
	var steps := ceili(delta * 120.0)
	var h := delta / steps
	for i in pieces.size():
		var p := pieces[i]
		var paper := i == pieces.size() - 1
		var offset: Vector2 = p.offset
		var goal := pointer + offset
		goal.x = clampf(goal.x, 18.0, viewport_size.x - 18.0)
		goal.y = clampf(goal.y, 18.0, viewport_size.y - 18.0)
		var stiffness := 1800.0 if paper else 435.0 - 38.0 * (i % 4)
		var damping := 64.0 if paper else 20.0
		var pos: Vector2 = p.pos
		var vel: Vector2 = p.vel
		var angle := float(p.angle)
		var spin := float(p.spin)
		var lift := float(p.lift)
		var rise := float(p.rise)
		var lean := clampf(-_speed.x * 0.00029, -0.38, 0.38)
		for substep in steps:
			vel.x = UiSpring.step_velocity(pos.x, vel.x, goal.x, stiffness, damping, h)
			vel.y = UiSpring.step_velocity(pos.y, vel.y, goal.y, stiffness, damping, h)
			pos += vel * h
			spin = UiSpring.step_velocity(angle, spin, float(p.rest) + lean, 240.0, 17.0, h)
			angle += spin * h
			rise = UiSpring.step_velocity(lift, rise, 1.08 + minf(0.09, vel.length() * 0.00005), 230.0, 15.0, h)
			lift += rise * h
		p.pos = pos
		p.vel = vel
		p.angle = angle
		p.spin = spin
		p.lift = lift
		p.rise = rise
		var tilt := (vel * -0.006 + (goal - pos) * 0.04).limit_length(9.0)
		p.tilt = Vector2(p.tilt).lerp(tilt, 1.0 - exp(-20.0 * delta))


func draw(cv: CanvasItem, alpha: float) -> void:
	for p in pieces:
		if p.tex == null:
			continue
		var count := maxi(1, int(p.layers))
		var tilt: Vector2 = p.tilt
		var stretch := clampf(tilt.length() * 0.012, 0.0, 0.11)
		var sc := Vector2(1.0 + stretch, 1.0 - stretch) * float(p.scale) * float(p.lift)
		var step := Vector2.UP * (1.15 * sc.y / 2.4) + tilt / maxi(1, count - 1)
		var base := Vector2(p.pos) - step * (count - 1) * 0.5
		UiStackDraw.draw_slices(cv, p.tex, count, 1, 0, 0, count - 1, base, sc,
			float(p.angle), step, Color(1.0, 1.0, 1.0, alpha))
