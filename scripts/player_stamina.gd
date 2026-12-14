class_name PlayerStamina
extends RefCounted

## Minimal Zelda-style stamina pool owned by game_main.gd.
## - Run (Shift hold): 12.0/s
## - Sprint (double-tap + hold Shift): 26.0/s
## - Fire Axe charge: MAX_STAMINA / 3.0 across min_charge, then 8.0/s while holding full
## - Recovery: after 1.0s without spending stamina (22.0/s), even while walking

const MAX_STAMINA := 100.0
const RUN_DRAIN := 12.0
const SPRINT_DRAIN := 26.0
const AXE_COST := MAX_STAMINA / 3.0
const AXE_HOLD_DRAIN := 8.0
const REGEN_DELAY := 1.0
const REGEN_RATE := 22.0

var value: float = MAX_STAMINA
var _regen_wait: float = 0.0


func reset() -> void:
	value = MAX_STAMINA
	_regen_wait = 0.0


func ratio() -> float:
	return clampf(value / MAX_STAMINA, 0.0, 1.0)


func spend(amount: float) -> bool:
	if amount > 0.0 and value > 0.0:
		value = maxf(0.0, value - amount)
		_regen_wait = REGEN_DELAY
	return value > 0.0


func recover(dt: float, still: bool) -> void:
	var regen_dt := maxf(0.0, dt - _regen_wait)
	_regen_wait = maxf(0.0, _regen_wait - dt)
	if still and regen_dt > 0.0 and value < MAX_STAMINA:
		value = minf(MAX_STAMINA, value + REGEN_RATE * regen_dt)


func axe_cost(dt: float, elapsed: float, min_charge: float, auto_release: bool) -> float:
	var safe_min := maxf(0.05, min_charge)
	var charging_dt := clampf(safe_min - elapsed, 0.0, dt)
	var holding_dt := 0.0 if auto_release else maxf(0.0, dt - charging_dt)
	return AXE_COST * (charging_dt / safe_min) + AXE_HOLD_DRAIN * holding_dt
