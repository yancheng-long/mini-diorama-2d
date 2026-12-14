class_name BarberShop
extends RefCounted
## One room on the south side of Yongjia Road.

const CORNER := Vector2(-422, 76)
const SIZE := Vector2(108, 86)
const CENTER := CORNER + SIZE * 0.5
const INTERIOR := Rect2(CORNER + Vector2(5, 7), Vector2(98, 73))
const DOOR_HINGE := CORNER + Vector2(78, 5)
const DOOR_CENTER := DOOR_HINGE + Vector2(9, 0)
const DOOR_RECT := Rect2(DOOR_HINGE - Vector2(0, 1.5), Vector2(18, 3))
const DOOR_SLICES := 25
const SHELL_SLICES := 35

const FLOOR := preload("res://assets/sprites/barber_floor.png")
const SHELL := preload("res://assets/sprites/barber_shell.png")
const ROOF := preload("res://assets/sprites/barber_roof.png")
const FIXTURES := preload("res://assets/sprites/barber_interior.png")
const DOOR := preload("res://assets/sprites/barber_door.png")
const OCC_CLOSED := preload("res://assets/sprites/barber_occ.png")
const OCC_OPEN := preload("res://assets/sprites/barber_occ_open.png")

var door_open := false
var door_angle := 0.0
var roof_t := 1.0
var roof_alpha := 1.0

func setup(colliders: Array[Rect2]) -> void:
	door_open = false
	door_angle = 0.0
	roof_t = 1.0
	roof_alpha = 1.0
	for bounds in [
		Rect2(2, 4, 3, 79), Rect2(103, 4, 3, 79), Rect2(5, 80, 98, 3),
		Rect2(5, 4, 73, 3), Rect2(96, 4, 7, 3),
		Rect2(23, 73, 17, 7), Rect2(52, 73, 17, 7),
		Rect2(26, 55, 11, 11), Rect2(55, 55, 11, 11),
		Rect2(6, 23, 7, 21), Rect2(91, 67, 11, 12),
	]:
		colliders.append(Rect2(CORNER + bounds.position, bounds.size))

func tick(delta: float, player_pos: Vector2) -> void:
	door_angle = WorldData.step_shop_door(door_angle, door_open, delta)
	roof_t = WorldData.step_shop_roof(roof_t, INTERIOR.has_point(player_pos), delta)
	roof_alpha = WorldData.shop_roof_opacity(roof_t)

func door_leaf_center() -> Vector2:
	return DOOR_HINGE + Vector2(9, 0).rotated(door_angle)

func append_draw_items(items: Array[Dictionary], spacing: float, door_hovered: bool) -> void:
	# Static interior furniture is baked into SHELL (barber_shell.png) and participates in the unified 640 Z-bucket pass!
	var shell := WorldData._make_item(SHELL, SHELL_SLICES, 1, 0, CENTER, 0.0, 1)
	shell.no_shadow = true
	items.append(shell)
	var door := WorldData._make_item(DOOR, DOOR_SLICES, 1, 0, door_leaf_center(), door_angle, 1)
	door.outline = 1.0 if door_hovered else 0.0
	door.no_shadow = true
	items.append(door)
	if roof_alpha > 0.004:
		var roof := WorldData._make_item(ROOF, 5, 1, 0, CENTER, 0.0, 0)
		roof.opacity = roof_alpha
		roof.z_offset = SHELL_SLICES * spacing
		roof.depth_bias = 0.1
		roof.no_shadow = true
		items.append(roof)
