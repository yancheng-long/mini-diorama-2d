class_name VehicleVisuals
extends RefCounted

const WHEELS := preload("res://assets/sprites/traffic_wheels.png")
const WHEEL_SLICES := 11
const WHEEL_FRAMES := 12
const PAINT_ROWS := 6
const TRAFFIC_SLICE_STEP := 0.5

const GLASS := preload("res://assets/sprites/traffic_vehicle_glass.png")
# Corners follow the artwork's window sill and roof, in source world units.
# Each pane lists its bottom edge then its top edge.
const SEDAN_PANES := [
	[Vector3(40.9, 3.7, 11.1), Vector3(40.9, 17.8, 11.1), Vector3(34.8, 5.6, 18.0), Vector3(34.8, 15.9, 18.0)],
	[Vector3(10.9, 3.7, 11.1), Vector3(10.9, 17.8, 11.1), Vector3(15.3, 5.6, 18.0), Vector3(15.3, 15.9, 18.0)],
	[Vector3(12.5, 2.0, 11.1), Vector3(39.4, 2.0, 11.1), Vector3(16.9, 4.35, 18.0), Vector3(33.1, 4.35, 18.0)],
	[Vector3(12.5, 19.5, 11.1), Vector3(39.4, 19.5, 11.1), Vector3(16.9, 17.15, 18.0), Vector3(33.1, 17.15, 18.0)],
]

const SUV_PANES := [
	[Vector3(42.8, 3.5, 12.5), Vector3(42.8, 19.5, 12.5), Vector3(37.4, 5.0, 23.4), Vector3(37.4, 18.0, 23.4)],
	[Vector3(3.5, 3.6, 12.5), Vector3(3.5, 19.4, 12.5), Vector3(4.75, 5.0, 23.4), Vector3(4.75, 18.0, 23.4)],
	[Vector3(4.95, 1.95, 12.5), Vector3(41.3, 1.95, 12.5), Vector3(6.2, 3.26, 23.4), Vector3(35.9, 3.26, 23.4)],
	[Vector3(4.95, 21.05, 12.5), Vector3(41.3, 21.05, 12.5), Vector3(6.2, 19.74, 23.4), Vector3(35.9, 19.74, 23.4)],
]
const TRUCK_PANES := [
	[Vector3(54.7, 3.1, 14.8), Vector3(54.7, 18.4, 14.8), Vector3(51.55, 4.3, 25.0), Vector3(51.55, 17.2, 25.0)],
	[Vector3(36.1, 3.1, 14.8), Vector3(36.1, 18.4, 14.8), Vector3(37.04, 4.3, 25.0), Vector3(37.04, 17.2, 25.0)],
	[Vector3(37.6, 1.6, 14.8), Vector3(53.2, 1.6, 14.8), Vector3(38.55, 2.82, 25.0), Vector3(50.1, 2.82, 25.0)],
	[Vector3(37.6, 19.9, 14.8), Vector3(53.2, 19.9, 14.8), Vector3(38.55, 18.68, 25.0), Vector3(50.1, 18.68, 25.0)],
]

const MODELS := [
	{"tex": preload("res://assets/sprites/traffic_sedan.png"), "slices": 40, "length": 54.0, "suspension": 1.0, "glass_panes": SEDAN_PANES,
		"axles": Vector2(14.5, -15.5), "track_half": 8.2, "tire_radius": 3.7, "tire_width": 3.1},
	{"tex": preload("res://assets/sprites/traffic_suv.png"), "slices": 52, "length": 56.0, "suspension": 1.12, "glass_panes": SUV_PANES,
		"axles": Vector2(15.0, -17.0), "track_half": 9.2, "tire_radius": 4.35, "tire_width": 3.6},
	{"tex": preload("res://assets/sprites/traffic_truck.png"), "slices": 54, "length": 56.0, "suspension": 0.76, "glass_panes": TRUCK_PANES,
		"axles": Vector2(16.0, -14.0), "track_half": 8.1, "tire_radius": 4.25, "tire_width": 3.8},
]

static func advance_wheel_phase(phase: float, distance: float, radius: float) -> float:
	return fposmod(phase + distance / radius, TAU)


static func tick_traffic_suspension(car: Dictionary, travel_acceleration: float, delta: float) -> void:
	if delta <= 0.0:
		return
	var model: Dictionary = MODELS[int(car.model)]
	var strength := float(model.get("suspension", 0.0))
	if strength <= 0.0:
		return
	var steer: float = car.steer_angle
	var speed: float = car.cur_speed
	var pitch := clampf(-travel_acceleration / 250.0, -1.0, 1.0) * 0.43
	var roll := -steer * clampf(speed / 65.0, 0.0, 1.0) * 0.67
	var target := Vector2(pitch, roll) * strength
	var offset: Vector2 = Vector2(car.get("suspension_offset", Vector2.ZERO)) - target
	var velocity: Vector2 = car.get("suspension_velocity", Vector2.ZERO)
	# Under-damped spring, evaluated directly so the pose behaves the same at different frame rates.
	const DAMPING := 10.0
	const FREQUENCY := 16.0
	var decay := exp(-DAMPING * delta)
	var phase := FREQUENCY * delta
	var sine := sin(phase)
	var cosine := cos(phase)
	var slope := (velocity + offset * DAMPING) / FREQUENCY
	var relative := offset * cosine + slope * sine
	car.suspension_offset = target + relative * decay
	car.suspension_velocity = ((slope * cosine - offset * sine) * FREQUENCY - relative * DAMPING) * decay
	var visual_steer: float = car.get("visual_steer", 0.0)
	car.visual_steer = lerpf(visual_steer, steer, 1.0 - exp(-delta * 15.0))


static func append_traffic_car(items: Array[Dictionary], car: Dictionary, spacing: float) -> void:
	var model: Dictionary = MODELS[int(car.model)]
	var body_angle: float = car.rot
	var suspension: Vector2 = car.get("suspension_offset", Vector2.ZERO)
	var lean := suspension.rotated(body_angle)
	var compression := clampf(suspension.length() * 0.022, 0.0, 0.018)
	var stretch := Vector2(1.0 + compression, 1.0 - compression)
	var body := WorldData._make_item(model.tex, model.slices, PAINT_ROWS, car.paint, car.pos, body_angle, 7)
	body.painted = true
	body.contact_size = Vector2(model.length + 10.0, model.track_half * 2.0 + 12.0)
	body.scale = stretch
	body.spacing_mul = TRAFFIC_SLICE_STEP
	body.lean_vec = lean
	items.append(body)
	var source_height := float(int(model.slices) - 1) * TRAFFIC_SLICE_STEP
	var body_height := source_height * spacing * stretch.y
	if model.has("glass_panes"):
		var texture: Texture2D = model.tex
		var center := Vector2(float(texture.get_width()) / float(model.slices), float(texture.get_height()) / PAINT_ROWS) * 0.5
		var glass: Array[PackedVector3Array] = []
		for pane in model.glass_panes:
			var corners := PackedVector3Array()
			for corner: Vector3 in pane:
				var local_xy := (Vector2(corner.x, corner.y) - center) * stretch
				var xy := local_xy.rotated(body_angle) + lean * (corner.z / source_height * 5.0)
				corners.append(Vector3(xy.x, xy.y, corner.z * spacing * stretch.y))
			glass.append(corners)
		body.glass_tex = GLASS
		body.glass_panes = glass

	append_wheels(items, car.pos, body_angle, stretch, 0.0, lean, body_height, spacing,
		model.axles, model.track_half, model.tire_radius, model.tire_width,
		float(car.get("visual_steer", car.steer_angle)), car.wheel_phase)


static func append_wheels(
	items: Array[Dictionary], pos: Vector2, angle: float, squash: Vector2, z: float,
	body_lean: Vector2, body_height: float, spacing: float, axles: Vector2,
	track_half: float, radius: float, width: float, steer: float, phase: float
) -> void:
	var phase_row := int(floor(fposmod(phase, TAU) / TAU * WHEEL_FRAMES))
	var scale := Vector2(2.0 * radius / 11.0, width / 5.0) * squash
	var wheel_height := radius * 2.0 * squash.y
	var spacing_mul := wheel_height / (float(WHEEL_SLICES - 1) * spacing * scale.y)
	var wheel_lean := body_lean * (wheel_height / maxf(wheel_height, body_height))
	var wheelbase := axles.x - axles.y
	for side in [-track_half, track_half]:
		var front_steer := steer
		if absf(steer) > 0.001:
			var turn_radius := wheelbase / tan(absf(steer))
			front_steer = signf(steer) * atan(wheelbase / maxf(1.0, turn_radius - side * signf(steer)))
		for axle in [axles.x, axles.y]:
			var anchor := pos + (Vector2(axle, side) * squash).rotated(angle)
			var heading := angle + (front_steer if axle == axles.x else 0.0)
			var wheel := WorldData._make_item(WHEELS, WHEEL_SLICES, WHEEL_FRAMES, phase_row, anchor, heading, 0)
			wheel.scale = scale
			wheel.spacing_mul = spacing_mul
			wheel.z_offset = z
			wheel.lean_vec = wheel_lean
			wheel.no_shadow = true
			items.append(wheel)
