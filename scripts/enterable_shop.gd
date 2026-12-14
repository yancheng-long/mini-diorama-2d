class_name EnterableShop
extends RefCounted
## Reusable data-driven 1:1 single-story enterable streetfront shop (Rule 19).
## Shares identical 3D-printed shell, door hinge, roof cutaway & occ_map architecture with BarberShop.

const DOOR_SLICES := 25
const SHELL_SLICES := 35

var id := ""
var corner := Vector2.ZERO
var size := Vector2(112, 86)
var center := Vector2.ZERO
var interior := Rect2()
var door_hinge := Vector2.ZERO
var door_center := Vector2.ZERO
var door_rect := Rect2()
var door_vertical := false
var roof_slices := 5
var depth_bias := 18.0

var floor_tex: Texture2D
var shell_tex: Texture2D
var roof_tex: Texture2D
var door_tex: Texture2D
var occ_closed: Texture2D
var occ_open: Texture2D

var door_open := false
var door_angle := 0.0
var roof_t := 1.0
var roof_alpha := 1.0


func setup(cfg: Dictionary, colliders: Array[Rect2]) -> void:
	id = String(cfg.id)
	corner = Vector2(cfg.corner)
	size = Vector2(cfg.size)
	center = corner + size * 0.5
	door_vertical = bool(cfg.get("door_vertical", false))
	roof_slices = int(cfg.get("roof_slices", 5))
	interior = Rect2(corner + Vector2(7, 5), size - Vector2(13, 10)) if door_vertical else Rect2(corner + Vector2(5, 7), size - Vector2(10, 13))
	door_hinge = corner + Vector2(cfg.door_hinge_local)
	door_center = door_hinge + (Vector2(0, 9) if door_vertical else Vector2(9, 0))
	door_rect = Rect2(door_hinge - Vector2(1.5, 0), Vector2(3, 18)) if door_vertical else Rect2(door_hinge - Vector2(0, 1.5), Vector2(18, 3))
	depth_bias = float(cfg.get("depth_bias", 18.0))

	floor_tex = cfg.floor_tex
	shell_tex = cfg.shell_tex
	roof_tex = cfg.roof_tex
	door_tex = cfg.door_tex
	occ_closed = cfg.occ_closed
	occ_open = cfg.occ_open

	door_open = false
	door_angle = 0.0
	roof_t = 1.0
	roof_alpha = 1.0

	for bounds in cfg.local_colliders:
		var r: Rect2 = bounds
		colliders.append(Rect2(corner + r.position, r.size))


func tick(delta: float, player_pos: Vector2) -> void:
	door_angle = WorldData.step_shop_door(door_angle, door_open, delta)
	roof_t = WorldData.step_shop_roof(roof_t, interior.has_point(player_pos), delta)
	roof_alpha = WorldData.shop_roof_opacity(roof_t)


func door_leaf_center() -> Vector2:
	var arm := Vector2(0, 9) if door_vertical else Vector2(9, 0)
	return door_hinge + arm.rotated(door_angle)


func append_draw_items(items: Array[Dictionary], spacing: float, door_hovered: bool) -> void:
	var shell := WorldData._make_item(shell_tex, SHELL_SLICES, 1, 0, center, 0.0, 1)
	shell.no_shadow = true
	items.append(shell)
	var door := WorldData._make_item(door_tex, DOOR_SLICES, 1, 0, door_leaf_center(), door_angle, 1)
	door.outline = 1.0 if door_hovered else 0.0
	door.no_shadow = true
	items.append(door)
	if roof_alpha > 0.004:
		var roof := WorldData._make_item(roof_tex, roof_slices, 1, 0, center, 0.0, 0)
		roof.opacity = roof_alpha
		roof.z_offset = SHELL_SLICES * spacing
		roof.depth_bias = depth_bias
		roof.no_shadow = true
		items.append(roof)
