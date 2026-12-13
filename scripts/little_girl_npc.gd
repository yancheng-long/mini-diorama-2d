class_name LittleGirlNpc
extends NpcBase

## First concrete NPC subclass placed inside BarberShop.
## Enables ALL 8 capability flags with authentic Korean-zombie-cinema reactions:
## shorter silhouette, timid startle freeze, door closing, dark-corner hiding,
## safe-only searching, and panicked ammo-free pistol shots when cornered.


func _init() -> void:
	id = "barber_little_girl"
	display_name = "小女孩"
	outfit_idx = 3
	tex = WorldData.TEX_OUTFITS[outfit_idx]
	height_scale = 0.84
	body_scale = 0.88
	radius = 4.0
	max_hp = 5
	hp = 5
	courage = 0.32
	walk_speed = 28.0
	run_speed = 62.0
	immune_to_player = true

	# Enable ALL 8 capability flags!
	can_move = true
	can_run = true
	can_startle = true
	can_hide = true
	can_interact = true
	can_search = true
	can_shoot = true
	can_die = true

	# Anchor inside BarberShop interior (safe away from door & furniture colliders)
	home_rect = BarberShop.INTERIOR.grow(-6.0)
	pos = BarberShop.CORNER + Vector2(46.0, 42.0)
	door_pos = BarberShop.DOOR_CENTER
	door_kind = "barber"
	# Darkest corner behind counter / away from front windows
	hide_spot = BarberShop.CORNER + Vector2(20.0, 22.0)
	search_points = [
		BarberShop.CORNER + Vector2(42.0, 36.0),
		BarberShop.CORNER + Vector2(68.0, 48.0),
		BarberShop.CORNER + Vector2(76.0, 34.0),
	]
	angle = PI * 0.5
