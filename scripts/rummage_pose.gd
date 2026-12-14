extends RefCounted

# One local voxel pose for both cameras. X points forward, Y to the actor's right.
const SIZE := 20
const LAYERS := 19
const BAG_X := 5.5
var texture: ImageTexture
var hand := Vector3.ZERO
var support := Vector3.ZERO
var spacing := 1.0
var item_id := ""
var _source: Texture2D
var _outfit: Image
var _frame := Image.create(SIZE * LAYERS, SIZE, false, Image.FORMAT_RGBA8)
var _target := Vector2.ZERO
var _raise := 0.0
var _last := Vector4i(-99, 0, 0, 0)
var _sleeve: Color
var _skin: Color


func start(outfit: Texture2D, has_bag: bool) -> void:
	_target = Vector2.ZERO
	_raise = 0.0
	update(outfit, has_bag, Vector2.ZERO, "", 0.0, 0.0, 0.0, 0.0)


func update(outfit: Texture2D, has_bag: bool, target: Vector2, dragged: String,
		outside: float, kick: float, bounce: float, dt: float) -> void:
	_target = _target.lerp(target, 1.0 - exp(-17.0 * dt))
	_raise = lerpf(_raise, outside, 1.0 - exp(-16.0 * dt))
	item_id = dragged if _raise > 0.18 else ""
	var reach := clampf(_raise + kick * 0.65, 0.0, 1.0)
	var x := clampf(_target.x, -1.0, 1.0)
	var y := clampf(_target.y, -1.0, 1.0)
	spacing = 1.0 + 0.045 * reach - clampf(bounce, -0.4, 0.6) * 0.06
	# The left hand stays on the rim. The right hand reaches down or lifts out.
	support = Vector3(5, -2, 6) if has_bag else Vector3(3, -2, 5)
	var rest := Vector3(BAG_X - 0.6 - y, 0.8 - x * 2.1, 6.5 - y * 1.6)
	if not has_bag:
		rest = Vector3(3, 2, 5)
	hand = rest.lerp(Vector3(4.5 + kick * 2.0, 3.0 + kick, 11.0), reach).round()
	var key := Vector4i(int(hand.x), int(hand.y), int(hand.z), int(has_bag))
	if _source == outfit and key == _last:
		return
	_last = key
	if _source != outfit:
		_source = outfit
		_outfit = outfit.get_image()
		if _outfit.is_compressed():
			_outfit.decompress()
		_outfit.convert(Image.FORMAT_RGBA8)
		_sleeve = _color(16)
		_skin = _color(19)
	_build()


func _color(layer: int) -> Color:
	return _outfit.get_pixel(layer * 12 + 6, 6)


func _block(p: Vector3, color: Color) -> void:
	var at := Vector2i(roundi(p.z) * SIZE + 9 + roundi(p.x), 9 + roundi(p.y))
	_frame.fill_rect(Rect2i(at, Vector2i(2, 2)), color)


func _bone(a: Vector3, b: Vector3, color: Color) -> void:
	var count := maxi(1, ceili(a.distance_to(b)))
	for i in count + 1:
		_block(a.lerp(b, float(i) / count), color)


func _arm(side: float, wrist: Vector3, shoulder: Vector3) -> void:
	var elbow := (shoulder + wrist) * 0.5 + Vector3(-0.8, side * 0.8, -1.1)
	_bone(shoulder, elbow, _sleeve.darkened(0.12))
	_bone(elbow, wrist, _sleeve)
	_block(wrist, _skin)


func _build() -> void:
	_frame.fill(Color.TRANSPARENT)
	# Bent shins and thighs, with the feet planted apart.
	for side in [-1.0, 1.0]:
		var foot := Vector3(0, side * 2, 1)
		var knee := Vector3(3, side * 2, 5)
		_bone(foot, knee, _color(4).darkened(0.12))
		_bone(knee, Vector3(-1, side, 6), _color(9))
		_bone(foot, foot + Vector3.RIGHT, _color(1))
	# The crouched thighs run almost horizontally. Fill the pelvis underneath
	# the waistband so adjacent slices overlap even in a diagonal projection.
	var pants := _color(9)
	_frame.fill_rect(Rect2i(4 * SIZE + 8, 8, 4, 4), pants.darkened(0.14))
	_frame.fill_rect(Rect2i(5 * SIZE + 8, 8, 5, 4), pants.darkened(0.06))
	_frame.fill_rect(Rect2i(6 * SIZE + 8, 8, 4, 4), pants)
	var shift := clampi(roundi((hand.y - 1.0) * 0.42), -1, 1)
	var forward := 1 if hand.z >= 9 else 2
	# Preserve the actual clothing, face and hat from the 24-slice idle row.
	for z in range(6, LAYERS):
		var src := z + 4
		var fraction := smoothstep(6.0, 15.0, float(z))
		var center := Vector2i(z * SIZE + 10 + roundi(lerpf(-1, forward, fraction)), 10 + roundi(shift * fraction))
		var half := 2 if z < 15 else 4
		# Transparent outfit margins must not erase the thighs or seat below.
		_frame.blend_rect(_outfit, Rect2i(src * 12 + 6 - half, 6 - half, half * 2, half * 2), center - Vector2i(half, half))
	_arm(-1.0, support, Vector3(forward, shift - 2, 13))
	_arm(1.0, hand, Vector3(forward, shift + 2, 13))
	if texture == null:
		texture = ImageTexture.create_from_image(_frame)
	else:
		texture.update(_frame)
