class_name LightingProbe
extends RefCounted

# Reusable CPU Mirror of StackRenderer2D's Mathematical Occupancy-Map Ray-Marching Lighting!
# - Any item / container / pickup with perceived luminance < MIN_INTERACT_LUMINANCE cannot be hovered or interacted with.
# - Automatically accounts for real-time day/night sunlight, window shafts, indirect diffuse bounce,
#   streetlights, car/RV headlights, and wall-occluded handheld flashlight beams!

const CloudField := preload("res://scripts/cloud_field.gd")
const MIN_INTERACT_LUMINANCE := 0.24

var _clouds: CloudField
var sun_dir: Vector3 = Vector3(0.55, 0.35, 0.75)
var sun_color: Color = Color(1.05, 0.88, 0.70)
var ambient_color: Color = Color(0.36, 0.38, 0.44)
var active_lights: Array[Dictionary] = []

var occ_origin: Vector2 = Vector2.ZERO
var occ_ax: Vector2 = Vector2.RIGHT
var occ_ay: Vector2 = Vector2.DOWN
var occ_size: Vector2 = Vector2.ONE
var occ_params: Vector4 = Vector4(0.0, 0.0, 2.0, 0.0) # floor_z, ceil_z, step_len, active

var _occ_tex_ref: Texture2D = null
var _occ_img: Image = null
var _occ_w: int = 0
var _occ_h: int = 0


func sync_from_renderer(renderer: StackRenderer2D, source_image: Image = null) -> void:
	_clouds = renderer.clouds
	sun_dir = renderer.sun_dir
	sun_color = renderer.sun_color
	ambient_color = renderer.ambient_color
	active_lights = renderer.active_lights
	occ_origin = renderer.occ_origin
	occ_ax = renderer.occ_ax
	occ_ay = renderer.occ_ay
	occ_size = renderer.occ_size
	occ_params = renderer.occ_params
	if renderer.occ_tex != _occ_tex_ref:
		_occ_tex_ref = renderer.occ_tex
		if _occ_tex_ref != null:
			# Procedural door masks already exist on the CPU. Reuse the same
			# image instead of waiting for the just-uploaded GPU copy.
			_occ_img = source_image if source_image != null else _occ_tex_ref.get_image()
			if _occ_img != null:
				_occ_w = _occ_img.get_width()
				_occ_h = _occ_img.get_height()
		else:
			_occ_img = null
			_occ_w = 0
			_occ_h = 0


func sample_occ(world_xy: Vector2, skylight := false) -> float:
	if _occ_img == null or _occ_w <= 0 or _occ_h <= 0:
		return 0.0
	var rel := world_xy - occ_origin
	var loc := Vector2(rel.dot(occ_ax), rel.dot(occ_ay))
	var uv := Vector2(loc.x / maxf(occ_size.x, 1.0), loc.y / maxf(occ_size.y, 1.0))
	if uv.x < 0.0 or uv.x > 1.0 or uv.y < 0.0 or uv.y > 1.0:
		return 0.0
	var px := clampi(int(uv.x * float(_occ_w)), 0, _occ_w - 1)
	var py := clampi(int(uv.y * float(_occ_h)), 0, _occ_h - 1)
	var texel := _occ_img.get_pixel(px, py)
	return texel.g if skylight else texel.r


# Same two-unit ray and vertical opening as stack_lighting.gdshaderinc.
func opening_weight(p:Vector2,height:float) -> float:
	var at:=Vector2i((p-occ_origin).floor())
	if not Rect2i(0,0,_occ_w,_occ_h).has_point(at): return 0.
	var pane:=_occ_img.get_pixelv(at)
	var lo:=pane.b*32.
	var hi:=pane.a*32.
	var transmission:=smoothstep(lo-.65,lo+.65,height)*(1.-smoothstep(hi-.65,hi+.65,height))
	return transmission*lerpf(.30,1.,smoothstep(.35,1.25,absf(height-hi+5.)))


func sample_luminance(world_xy: Vector2, world_z: float = 4.0) -> float:
	var sun_d := sun_dir.normalized()
	var sun_ndl := clampf(sun_d.z, 0.0, 1.0)
	var occ_active := occ_params.w > 0.5
	var floor_z := occ_params.x
	var ceil_z := occ_params.y
	var step_len := maxf(occ_params.z, 1.4)

	var measured:=occ_params.w>2.5
	var occ_vol := occ_active and (world_z >= floor_z - 1.5) and (world_z < ceil_z - 0.5)
	var cover := _clouds.coverage(world_xy, world_z) if _clouds != null else 0.0
	var direct := sun_color * Color(1.0 - 0.79 * cover, 1.0 - 0.735 * cover, 1.0 - 0.64 * cover)
	var total_r := ambient_color.r + direct.r * sun_ndl
	var total_g := ambient_color.g + direct.g * sun_ndl
	var total_b := ambient_color.b + direct.b * sun_ndl

	if occ_vol:
		var occ := sample_occ(world_xy)
		if occ > 0.10 and occ < 0.85:
			var is_portal := 1.0 if (occ >= 0.42 and occ <= 0.72) else 0.0
			# (A) Nyquist-safe Direct Sunlight Ray-March (exact mirror of stack_lighting.gdshader!)
			var sun_vis := is_portal
			if is_portal < 0.5:
				var sun_xy_raw := Vector2(sun_d.x, sun_d.y)
				var sun_xy := sun_xy_raw.normalized() if sun_xy_raw.length() > 0.01 else Vector2(0.0, 1.0)
				var max_reach := clampf(0.72 / maxf(sun_d.z, 0.28), 0.70, 1.50) * (step_len * 22.0)
				var slope:=maxf(0.,sun_d.z)/maxf(.075,Vector2(sun_d.x,sun_d.y).length())
				var ray_p:=world_xy
				if measured:
					max_reach=minf(36.,maxf(.01,ceil_z-world_z)/maxf(.01,slope))
					ray_p=world_xy.floor()+Vector2(.5,.5)
				for s in range(1,19 if measured else 29):
					var dist_s := float(s) * step_len
					if dist_s > max_reach:
						break
					var so := sample_occ(ray_p + sun_xy * dist_s)
					if so >= 0.85:
						sun_vis = 0.0
						break
					if so < 0.10 or (so > 0.42 and so < 0.72):
						sun_vis = clampf(1.0 - (dist_s / max_reach) * 0.65, 0.20, 1.0)
						if measured and so>.42:
							var height:float=(world_z-floor_z+dist_s*slope)*31./(ceil_z-floor_z)
							sun_vis=opening_weight(ray_p+sun_xy*dist_s,height)*(1.-dist_s*.009)
						break

			# (B) Indirect Window/Sky Diffuse Bounce
			var bounce := is_portal * 0.85
			var dirs := [Vector2(1.0, 0.0), Vector2(-1.0, 0.0), Vector2(0.0, 1.0), Vector2(0.0, -1.0)]
			var b_step := 2.6 if measured else step_len * 1.1
			var b_max := b_step * (6.5 if measured else 13.0)
			for d in dirs:
				for k in range(1,7 if measured else 13):
					var kd := float(k) * b_step
					var ok := sample_occ(world_xy + (d as Vector2) * kd)
					if ok >= 0.85:
						break
					if ok < 0.10 or (ok > 0.42 and ok < 0.72):
						bounce += (1.0 - kd / b_max) * 0.45
						break
			bounce = clampf(bounce, 0.0, 1.0)

			var day_lum := clampf(sun_color.r * 0.30 + sun_color.g * 0.55 + sun_color.b * 0.15, 0.0, 1.2)
			var day_k := smoothstep(0.18, 0.78, day_lum)
			if occ_params.w > 1.5:
				bounce = maxf(bounce, sample_occ(world_xy, true) * day_k)
			var fill_k := lerpf(0.18, 0.62, day_k)
			var bounce_k := bounce * lerpf(0.18, 0.86, day_k)
			var direct_k := (sun_ndl * 0.78 + 0.22) * sun_vis * lerpf(0.45, 0.96, day_k)
			if measured:
				var tint:=Color(1.,1.,1.).lerp(Color(1.12,1.11,1.07),day_k)
				var sun:=direct*Color(1.22,1.13,.98)
				var base:=ambient_color*fill_k+(sun_color*.45+ambient_color*.55)*tint*bounce_k+sun*direct_k
				total_r=base.r
				total_g=base.g
				total_b=base.b
			else:
				total_r = ambient_color.r * fill_k + (sun_color.r * 0.45 + ambient_color.r * 0.55) * bounce_k + direct.r * direct_k
				total_g = ambient_color.g * fill_k + (sun_color.g * 0.45 + ambient_color.g * 0.55) * bounce_k + direct.g * direct_k
				total_b = ambient_color.b * fill_k + (sun_color.b * 0.45 + ambient_color.b * 0.55) * bounce_k + direct.b * direct_k

	# (C) Dynamic 3D Point & Spot Lights (Flashlight, Streetlights, RV Headlights) with wall occlusion!
	for lt in active_lights:
		var att := light_weight(lt, world_xy, world_z)
		if att <= 0.0: continue
		var col: Color = lt.color
		total_r += col.r * att
		total_g += col.g * att
		total_b += col.b * att

	# Perceived Rec.709 luminance
	return total_r * 0.2126 + total_g * 0.7152 + total_b * 0.0722


# Evaluate one real emitter with exactly the same falloff, close-range
# widening and occlusion as interaction lighting. Ambient fill is excluded.
func light_weight(lt: Dictionary, world_xy: Vector2, world_z: float) -> float:
	var occ_vol := occ_params.w > 0.5 and world_z >= occ_params.x - 1.5 and world_z < occ_params.y - 0.5
	var step_len := maxf(occ_params.z, 1.4)
	var lp: Vector2 = lt.pos
	var lz := float(lt.z)
	var rad := float(lt.radius)
	var to_l := Vector3(lp.x, lp.y, lz) - Vector3(world_xy.x, world_xy.y, world_z)
	var dist := to_l.length()
	if dist >= rad:
		return 0.0
	var cone_cos := float(lt.get("cone_cos", -1.0))
	var att := 1.0 - (dist / rad)
	att = att * att
	if cone_cos > -0.5:
		var d_xy := world_xy - lp
		var d_len := d_xy.length()
		var to_px := d_xy / maxf(d_len, 0.0001)
		var ldir2: Vector2 = lt.get("dir", Vector2.RIGHT)
		var eff_cone := lerpf(cone_cos, -0.25, smoothstep(24.0, 5.0, d_len))
		var cone_weight := smoothstep(eff_cone, eff_cone + 0.28, to_px.dot(ldir2))
		if cone_weight == 0.0:
			return 0.0
		att *= cone_weight
	var l_vis := 1.0
	if occ_vol and cone_cos > -0.5:
		var seg := lp - world_xy
		var seg_len := seg.length()
		var seg_dir := seg / maxf(seg_len, 0.001)
		var l_step := maxf(step_len * 1.1, seg_len / 30.0)
		for s in range(1, 31):
			var ds := float(s) * l_step
			if ds >= seg_len - step_len * 0.8:
				break
			if sample_occ(world_xy + seg_dir * ds) >= 0.85:
				l_vis = 0.0
				break
	if l_vis <= 0.01:
		return 0.0
	return att * l_vis


func can_interact_at(world_xy: Vector2, world_z: float = 4.0) -> bool:
	return sample_luminance(world_xy, world_z) >= MIN_INTERACT_LUMINANCE
