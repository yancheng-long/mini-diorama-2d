class_name UiSpring
extends RefCounted

## Shared 2nd-order damped spring integration helper (pure scalar math).
## Callers preserve their own dt cap, overshoot clamps, impulses, and settle thresholds.

static func step_velocity(
	value: float,
	velocity: float,
	target: float,
	stiffness: float,
	damping: float,
	dt: float
) -> float:
	return velocity + ((target - value) * stiffness - velocity * damping) * dt
