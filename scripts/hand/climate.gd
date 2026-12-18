extends RefCounted
## Weather and age are runtime parameters. Resetting either restores the
## underlying model. Only elapsed game hours can be persisted, never paint.
var age:=0.
var damage:=0.
var tone:=0.
var age_per_day:=0.
var compare_clean:=false
var hours:=0.
var snow:=0.
var snowfall:=0.
var snow_target:=0.
var overlay:=ColorRect.new()
var flakes:=ShaderMaterial.new()
var _materials:Array[ShaderMaterial]=[]
var _last:=Vector4.INF
var _store:WorldChunkStore


func setup(game,layer:CanvasLayer,art:Dictionary) -> void:
	_store=game.chunk_store
	_materials.assign([game._ground_mat,game._renderer._stack_mat])
	age_per_day=maxf(0.,art.get("age_per_day",0.))
	hours=float(_store.get_delta("calendar").get("hours",0.))
	flakes.shader=preload("res://shaders/hand_snow.gdshader")
	overlay.material=flakes
	overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.visible=false
	layer.add_child(overlay)
	set_surface(art.get("age",0.),art.get("damage",0.),art.get("tone",0.))
	set_weather(game,art.get("weather","auto"),art.get("intensity",1.),true)


func advance(dt_hours:float) -> void:
	if age_per_day<=0. or dt_hours<=0.: return
	hours+=dt_hours
	_store.record_delta("calendar","hours",hours)


func set_surface(years:float,wear:float,warmth:float) -> void:
	age=clampf(years,0.,1.)
	damage=clampf(wear,0.,1.)
	tone=clampf(warmth,-1.,1.)
	_apply()


func toggle_clean() -> void:
	compare_clean=not compare_clean
	_apply()


func set_weather(game,kind:String,intensity:=1.,snap:=false) -> void:
	assert(kind in ["auto","clear","rain","snow"])
	snow_target=clampf(intensity,0.,1.) if kind=="snow" else 0.
	if kind!="auto":
		game._rain_active=kind=="rain"
		game._rain_timer=75.
		if snap:
			game._rain_intensity=clampf(intensity,0.,1.) if game._rain_active else 0.
			game._rain_wetness=game._rain_intensity
	if snap:
		snowfall=snow_target
		snow=snow_target
	_apply()


func _apply() -> void:
	var current:=Vector4(minf(1.,age+hours*age_per_day/24.),damage,snow,tone)
	if compare_clean: current=Vector4(0.,0.,snow,0.)
	if _last==current: return
	_last=current
	for mat in _materials:
		mat.set_shader_parameter("hand_finish",current)
		mat.set_shader_parameter("hand_treated",current!=Vector4.ZERO)


func tick(game,dt:float) -> void:
	if game._rain_active: snow_target=0.
	snowfall=move_toward(snowfall,snow_target,dt*.48)
	snow=move_toward(snow,snow_target,dt*(.026 if snow_target>snow else (.09 if game._rain_active else .012)))
	overlay.visible=snowfall>.001 and game._shelter<.998
	if overlay.visible:
		flakes.set_shader_parameter("elapsed",game._weather_time)
		flakes.set_shader_parameter("amount",snowfall*(1.-game._shelter))
		flakes.set_shader_parameter("drift",game._camera.position.rotated(-game._cam_angle)*.18)
	_apply()
