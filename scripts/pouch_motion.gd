extends RefCounted

# UI-local simulation. Geometry and input are supplied by BackpackUI.
var hand := Vector2.ZERO
var bounce := 0.0


func tick(dt: float, pouch_items: Array[Dictionary], _pouch_rect: Rect2,
		_dragging: Dictionary, _mouse_pos: Vector2, _anim_clock: float) -> void:
	bounce = 0.0
	var half_w := maxf(40.0, _pouch_rect.size.x * 0.5 - 12.0)
	var half_h := maxf(40.0, _pouch_rect.size.y * 0.5 - 12.0)
	var pouch_c := _pouch_rect.get_center()

	# 1. If dragging an item inside the pouch, rummage & shove neighbors with chain-reaction impulses!
	if not _dragging.is_empty():
		var dit: Dictionary = _dragging.item
		var drag_local := _mouse_pos - pouch_c
		var drag_vel := (_mouse_pos - Vector2(_dragging.prev_mouse)) / maxf(0.008, dt)
		_dragging.prev_mouse = _mouse_pos
		dit.pos = drag_local
		dit.lift_z = lerpf(float(dit.lift_z), 14.0, minf(1.0, dt * 18.0))
		dit.sx = lerpf(float(dit.sx), 1.08, minf(1.0, dt * 16.0))
		dit.sy = lerpf(float(dit.sy), 1.08, minf(1.0, dt * 16.0))

		# Sync Bongo-Cat hand target to dragged item!
		hand = Vector2(
			clampf(drag_local.x / maxf(1.0, half_w), -1.15, 1.15),
			clampf(drag_local.y / maxf(1.0, half_h), -1.0, 1.0)
		)

		# Shove nearby items in the pile (rummaging collision!)
		if _pouch_rect.grow(24.0).has_point(_mouse_pos):
			var dr: float = float(dit.radius) * 0.88
			for other in pouch_items:
				var diff: Vector2 = Vector2(other.pos) - drag_local
				var min_d: float = dr + float(other.radius) * 0.85
				var d2 := diff.length_squared()
				if d2 < min_d * min_d:
					var dist := sqrt(maxf(0.01, d2))
					var n := diff / dist if dist > 0.1 else Vector2.RIGHT.rotated(randf_range(-PI, PI))
					var pen := min_d - dist
					other.pos = Vector2(other.pos) + n * (pen * 0.55)
					var kick := n * (pen * 7.5) + drag_vel * 0.28
					other.vel = Vector2(other.vel) + kick.limit_length(340.0) * dt * 14.0
					other.vrot = clampf(float(other.vrot) + (n.x * drag_vel.y - n.y * drag_vel.x) * 0.008, -10.0, 10.0)
					if pen > 4.0:
						other.vsx = float(other.vsx) + 3.2
						other.vsy = float(other.vsy) - 3.2
						bounce += 1.6
	else:
		hand = Vector2(sin(_anim_clock * 1.4) * 0.16, cos(_anim_clock * 1.9) * 0.10)

	# 2. Integrate item motion + Q-elastic squash-stretch springs
	for it in pouch_items:
		it.pos = Vector2(it.pos) + Vector2(it.vel) * dt
		it.vel = Vector2(it.vel) * exp(-dt * 5.8)
		it.rot = wrapf(float(it.rot) + float(it.vrot) * dt, -PI, PI)
		it.vrot = float(it.vrot) * exp(-dt * 5.2)
		it.lift_z = lerpf(float(it.lift_z), 0.0, minf(1.0, dt * 14.0))

		# 2nd-order Q-elastic squash & stretch spring!
		var fx: float = (1.0 - float(it.sx)) * 280.0 - float(it.vsx) * 12.5
		var fy: float = (1.0 - float(it.sy)) * 280.0 - float(it.vsy) * 12.5
		it.vsx = float(it.vsx) + fx * dt
		it.vsy = float(it.vsy) + fy * dt
		it.sx = clampf(float(it.sx) + float(it.vsx) * dt, 0.70, 1.38)
		it.sy = clampf(float(it.sy) + float(it.vsy) * dt, 0.70, 1.38)

	# 3. Pair-wise elastic chain-reaction collisions (3 sub-passes for crisp domino cascades!)
	var n_items := pouch_items.size()
	for _pass in 3:
		for i in n_items:
			var a := pouch_items[i]
			for j in range(i + 1, n_items):
				var b := pouch_items[j]
				var diff: Vector2 = Vector2(b.pos) - Vector2(a.pos)
				# Slight stacking overlap allowed (0.78x) so pile feels naturally stuffed!
				var min_d: float = (float(a.radius) + float(b.radius)) * 0.78
				var d2 := diff.length_squared()
				if d2 < min_d * min_d:
					var dist := sqrt(maxf(0.01, d2))
					var n := diff / dist if dist > 0.1 else Vector2(cos(float(i * 3 + j)), sin(float(i * 3 + j)))
					var overlap := min_d - dist
					a.pos = Vector2(a.pos) - n * (overlap * 0.5)
					b.pos = Vector2(b.pos) + n * (overlap * 0.5)

					var rel_v: Vector2 = Vector2(b.vel) - Vector2(a.vel)
					var vn := rel_v.dot(n)
					if vn < 0.0:
						var restitution := 0.68
						var imp := -(1.0 + restitution) * vn * 0.52
						a.vel = Vector2(a.vel) - n * imp
						b.vel = Vector2(b.vel) + n * imp
						if absf(vn) > 32.0:
							var sq := clampf(absf(vn) * 0.025, 1.2, 4.8)
							a.vsx = float(a.vsx) + sq
							a.vsy = float(a.vsy) - sq
							b.vsx = float(b.vsx) + sq
							b.vsy = float(b.vsy) - sq
							a.vrot = float(a.vrot) + randf_range(-2.2, 2.2)
							b.vrot = float(b.vrot) + randf_range(-2.2, 2.2)

		# 4. Strict curved oval inner cloth wall collision (ZERO clipping into zipper rim or walls!)
		for it in pouch_items:
			var p: Vector2 = it.pos
			var v: Vector2 = it.vel
			var r: float = float(it.radius) * 0.94
			var rx := maxf(18.0, 94.0 - r)
			var ry := maxf(18.0, 78.0 - r)
			var nx := p.x / rx
			var ny := p.y / ry
			var el := nx * nx + ny * ny
			if el > 1.0:
				var inv := 1.0 / sqrt(el)
				p.x = nx * inv * rx
				p.y = ny * inv * ry
				var wall_n := Vector2(nx, ny).normalized()
				var vn := v.dot(wall_n)
				if vn > 0.0:
					v -= wall_n * (vn * 1.55)
					if vn > 32.0:
						it.vsx = float(it.vsx) - 2.6
						it.vsy = float(it.vsy) + 2.6
			it.pos = p
			it.vel = v
