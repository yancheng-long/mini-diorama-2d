extends RefCounted

# One eight-row cycle. Rows 3 and 7 have the widest foot separation.
var phase := 0.0
var intensity := 0.0
var effort := 0.0
var lean := Vector2.ZERO
var twist := 0.0
var hip_turn := 0.0
var lift := 0.0
var compression := 0.0
var pack_bob := 0.0
var stride_scale := 1.0
var row := 0
var landed := false


func reset() -> void:
	phase = 0.0
	intensity = 0.0
	effort = 0.0
	lean = Vector2.ZERO
	twist = 0.0
	hip_turn = 0.0
	lift = 0.0
	compression = 0.0
	pack_bob = 0.0
	stride_scale = 1.0
	row = 0
	landed = false


func advance(dt: float, travel: Vector2, running: bool, sprinting: bool, crouch: bool) -> void:
	landed = false
	if dt <= 0.0:
		return
	var speed := travel.length() / dt
	var moving := speed > 5.0
	if not moving and intensity == 0.0 and row == 0:
		return
	var blend := 1.0 - exp(-16.0 * dt)
	intensity = lerpf(intensity, smoothstep(5.0, 38.0, speed), blend)
	if not moving and intensity < 0.01:
		reset()
		return
	var target := 2.0 if sprinting else (1.0 if running else 0.0)
	effort = lerpf(effort, target, blend)
	var run := minf(effort, 1.0)
	var dash := maxf(effort - 1.0, 0.0)
	# Measure distance after collision. Do not restart the cycle on gear changes.
	var stride := 25.0 if crouch else 43.0 + 7.0 * run + 9.0 * dash
	var previous := phase
	if moving:
		phase += minf(travel.length() / stride, dt * 2.65)
	landed = floori(previous * 2.0 + 0.5) != floori(phase * 2.0 + 0.5)
	phase = fposmod(phase, 1.0)
	row = 1 + roundi(phase * 8.0) % 8 if moving else 0

	var swing := sin(phase * TAU)
	var contact := swing * swing
	var weight := intensity * (0.55 if crouch else 1.0)
	var pitch := 0.15 + 0.21 * run + 0.22 * dash
	lean = lean.lerp(travel.normalized() * pitch * weight, blend)
	twist = swing * weight * (0.055 + 0.055 * run + 0.045 * dash)
	hip_turn = -twist * 0.65
	stride_scale = 1.0 + weight * (0.12 * run + 0.15 * dash) * contact
	compression = weight * (contact * (0.022 + 0.015 * run) + 0.025 * run + 0.03 * dash)
	lift = weight * (0.55 * run + 0.65 * dash) * maxf(0.0, 1.0 - 1.6 * contact)
	pack_bob = weight * (0.12 + 0.18 * run + 0.12 * dash) * cos(phase * TAU * 2.0 - 0.8)
