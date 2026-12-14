extends RefCounted

# Visual offsets in the character's local space. Gameplay owns all timings.
const SETTLE := 0.16
var age := INF
var pull := 0.0
var twist := 0.0
var lean := Vector2.ZERO
var compression := 0.0
var grip := Vector2(3.8, 0.0)
var tool_angle := 0.55
var lift := 0.0


func release() -> void:
	age = 0.0
	pull = 0.0
	_sample(1.0, 0.0, 0.0)


func update(dt: float, combat: CombatSystem, equipped: bool) -> void:
	if not equipped:
		if pull > 0.0 or age < CombatSystem.AXE_SWING_DUR + SETTLE:
			_sample(0.0, 0.0, 0.0)
		age = INF
		pull = 0.0
		return
	if combat.axe_charging:
		age = INF
		pull = smoothstep(0.0, 1.0, combat.get_axe_charge_progress())
	else:
		pull = move_toward(pull, 0.0, dt * 7.0)
	var duration := CombatSystem.AXE_SWING_DUR
	age += dt
	if age >= duration + SETTLE:
		_sample(pull, 0.0, 0.0)
		return
	# Shoulder moves first. The held sprite follows, then settles without a snap.
	var turn := smoothstep(0.0, duration * 0.82, age)
	var follow := smoothstep(duration * 0.08, duration, age)
	var settle := 1.0 - smoothstep(duration, duration + SETTLE, age)
	_sample(settle, turn, follow)


func _sample(weight: float, turn: float, follow: float) -> void:
	twist = lerpf(-0.63, 0.48, turn) * weight
	lean = Vector2(lerpf(-0.33, 0.45, turn), lerpf(-0.09, 0.12, turn)) * weight
	compression = (0.045 + 0.025 * sin(turn * PI)) * weight
	tool_angle = lerpf(0.55, lerpf(-1.28, 1.05, follow), weight)
	var wrist := lerpf(-0.9, 0.66, follow) * weight
	var reach := 3.8 + (1.85 * sin(follow * PI) - 0.6 * (1.0 - follow)) * weight
	grip = Vector2.RIGHT.rotated(wrist) * reach
	lift = lerpf(2.4, -0.65, follow) * weight
