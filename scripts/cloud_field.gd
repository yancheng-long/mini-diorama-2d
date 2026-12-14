extends RefCounted

# One small wrapping density field. CPU probes read the same texels as lit surfaces.
# The two offsets remain bounded even after hours of simulated wind.
const SIZE := 256
const SCALE := Vector2(1.0 / 820.0, 1.0 / 650.0)
const DETAIL := 2.73
const ORIGIN := Vector2(0.34, 0.43)
const EDGE_LOW := 0.36
const EDGE_HIGH := 0.655

var _image: Image
var texture: ImageTexture
var drift := Vector4.ZERO
var strength := 0.0
var projection := Vector2.ZERO


func _init() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 7189
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.016
	noise.fractal_octaves = 5
	noise.fractal_gain = 0.49
	_image = noise.get_seamless_image(SIZE, SIZE, false, false, 0.16, true)
	texture = ImageTexture.create_from_image(_image)


func advance(time: float, gain: float, night: float, sun_projection: Vector2) -> void:
	var t := time + 0.48 * sin(time * 0.23)
	drift = Vector4(
		fposmod(ORIGIN.x - t * 0.0093, 1.0), fposmod(ORIGIN.y - t * 0.0045, 1.0),
		fposmod(0.81 - t * 0.0146, 1.0), fposmod(0.15 + t * 0.0097, 1.0))
	projection = sun_projection
	strength = gain * (1.0 - smoothstep(0.38, 0.85, night))


func bind(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("u_cloud_map", texture)
	mat.set_shader_parameter("u_cloud_scale", Vector3(SCALE.x, SCALE.y, DETAIL))
	mat.set_shader_parameter("u_cloud_edge", Vector2(EDGE_LOW, EDGE_HIGH))


func submit(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("u_cloud_drift", drift)
	mat.set_shader_parameter("u_cloud_strength", strength)


func _bilinear(uv: Vector2) -> float:
	var xy := uv * SIZE - Vector2(0.5, 0.5)
	var x := floori(xy.x) & (SIZE - 1)
	var y := floori(xy.y) & (SIZE - 1)
	var x1 := (x + 1) & (SIZE - 1)
	var y1 := (y + 1) & (SIZE - 1)
	var f := xy - xy.floor()
	var a := lerpf(_image.get_pixel(x, y).r, _image.get_pixel(x1, y).r, f.x)
	var b := lerpf(_image.get_pixel(x, y1).r, _image.get_pixel(x1, y1).r, f.x)
	return lerpf(a, b, f.y)


func coverage(point: Vector2, height: float = 0.0) -> float:
	if strength <= 0.0001:
		return 0.0
	var uv := (point + projection * height) * SCALE
	var body := _bilinear(uv + Vector2(drift.x, drift.y))
	var detail := _bilinear(Vector2(uv.y, -uv.x) * DETAIL + Vector2(drift.z, drift.w))
	return smoothstep(EDGE_LOW, EDGE_HIGH, lerpf(body, detail, 0.21)) * strength
