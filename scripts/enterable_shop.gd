class_name EnterableShop
extends RefCounted
## Reusable data-driven 1:1 single-story enterable streetfront shop (Rule 19).
## Shares identical 3D-printed shell, door hinge, roof cutaway & occ_map architecture with BarberShop.

const MARKET_DOORS := [preload("res://assets/sprites/lane_market_entry_0.png"),
	preload("res://assets/sprites/lane_market_entry_1.png"),
	preload("res://assets/sprites/lane_market_entry_2.png"),
	preload("res://assets/sprites/lane_market_entry_3.png"),
	preload("res://assets/sprites/lane_market_entry_4.png"),
	preload("res://assets/sprites/lane_market_entry_5.png"),
	preload("res://assets/sprites/lane_market_entry_6.png"),
	preload("res://assets/sprites/lane_market_entry_7.png")]
const DOOR_SLICES := 25
const SHELL_SLICES := 35

var id := ""
var mixed := false
var local_mask := false
var trade := -1
var footprint:Array[Rect2] = []
var finish_row := 0
var shell_row := 0
var shell_rows := 1
var roof_rows := 1
var floor_rows := 1
var sight_walls: Array[Rect2] = []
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


func setup_market(plan: Dictionary, walls: Array[Rect2]) -> void:
	mixed = plan.mixed
	local_mask = true
	trade = plan.trade
	var layers := preload("res://scripts/market_art.gd").build(plan)
	var image := Image.create(plan.size.x,plan.size.y,false,Image.FORMAT_RGBA8)
	footprint.clear()
	for part:Rect2i in plan.outline:
		footprint.append(Rect2(Vector2(plan.corner+part.position),part.size))
		image.fill_rect(part,Color(.16,.72,0))
	for r: Rect2i in plan.walls+plan.partitions:
		sight_walls.append(Rect2(Vector2(plan.corner+r.position),r.size))
		image.fill_rect(r,Color(1,.25,0))
		if r in plan.front:
			image.fill_rect(r.grow_side(SIDE_LEFT,-2).grow_side(SIDE_RIGHT,-2),Color(.36,.95,0))
		elif r in plan.glass:
			image.fill_rect(r,Color(.36,.95,0))
	for r: Rect2i in plan.shelves:
		image.fill_rect(r,Color(.55,.58,0))
	image.fill_rect(plan.cash,Color(.55,.58,0))
	var door := Rect2i(plan.hinge-Vector2i(0,2),Vector2i(18,4))
	image.fill_rect(door,Color(.08,1,0))
	var opened := ImageTexture.create_from_image(image)
	image.fill_rect(door,Color(.8,.58,0))
	setup({"id":plan.id,"corner":plan.corner,"size":plan.size,"door_hinge_local":plan.hinge,
		"roof_slices":22 if mixed else 6,"depth_bias":.2,
		"floor_tex":layers[1],"shell_tex":layers[0],"roof_tex":layers[2],
		"door_tex":MARKET_DOORS[trade],"occ_closed":ImageTexture.create_from_image(image),
		"occ_open":opened,"local_colliders":plan.local_colliders},walls)
	interior = Rect2(corner+Vector2(4,5),Vector2(size.x-8,size.y-13))


func contains_point(pos:Vector2) -> bool:
	if not interior.has_point(pos):
		return false
	if not local_mask:
		return true
	for part in footprint:
		if part.has_point(pos):
			return true
	return false


func tick(delta: float, player_pos: Vector2) -> void:
	door_angle = WorldData.step_shop_door(door_angle, door_open, delta)
	roof_t = WorldData.step_shop_roof(roof_t, contains_point(player_pos), delta)
	roof_alpha = WorldData.shop_roof_opacity(roof_t)


func door_leaf_center() -> Vector2:
	var arm := Vector2(0, 9) if door_vertical else Vector2(9, 0)
	return door_hinge + arm.rotated(door_angle)


var _shell_item := {}

func append_draw_items(items: Array[Dictionary], spacing: float, door_hovered: bool) -> void:
	if _shell_item.is_empty() or _shell_item.tex != shell_tex or _shell_item.row != shell_row or _shell_item.pos != center:
		_shell_item = WorldData._make_item(shell_tex, SHELL_SLICES, shell_rows, shell_row, center, 0.0, 1)
		_shell_item.no_shadow = true
		_shell_item.static_slab = true
	items.append(_shell_item)
	var door := WorldData._make_item(door_tex, DOOR_SLICES, 1, 0, door_leaf_center(), door_angle, 1)
	door.outline = 1.0 if door_hovered else 0.0
	door.no_shadow = true
	items.append(door)
	if roof_alpha > 0.004:
		var roof := WorldData._make_item(roof_tex, roof_slices, roof_rows, finish_row, center, 0.0, 0)
		roof.opacity = roof_alpha
		roof.z_offset = SHELL_SLICES * spacing
		roof.depth_bias = depth_bias
		roof.no_shadow = true
		items.append(roof)
