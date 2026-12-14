extends Node

const BEDS := [
	preload("res://assets/audio/field/air.ogg"),
	preload("res://assets/audio/field/dusk.ogg"),
	preload("res://assets/audio/field/rain.ogg"),
	preload("res://assets/audio/field/roof.ogg"),
]
const STEPS := [
	[preload("res://assets/audio/field/stone0.wav"), preload("res://assets/audio/field/stone1.wav"), preload("res://assets/audio/field/stone2.wav")],
	[preload("res://assets/audio/field/wood0.wav"), preload("res://assets/audio/field/wood1.wav"), preload("res://assets/audio/field/wood2.wav")],
	[preload("res://assets/audio/field/wet0.wav"), preload("res://assets/audio/field/wet1.wav"), preload("res://assets/audio/field/wet2.wav")],
]
const RUMBLE := preload("res://assets/audio/field/rumble.wav")

var _beds: Array[AudioStreamPlayer] = []
var _world_voices: Array[AudioStreamPlayer2D] = []
var _world_last := {}
var _rng := RandomNumberGenerator.new()
var _last_step := -1
var _thunder_delay := -1.0
var _duck := 1.0


func _ready() -> void:
	# Only localizable world events use stereo placement. UI and the four
	# stereo ambience beds remain independent of camera rotation.
	for i in 6:
		var voice := AudioStreamPlayer2D.new()
		voice.bus = &"Effects"
		voice.max_distance = 2048.0 # The caller already supplies distance attenuation.
		voice.panning_strength = 1.15
		add_child(voice)
		_world_voices.append(voice)
	for stream in BEDS:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"Field"
		voice.stream = stream
		voice.volume_db = -80.0
		add_child(voice)
		voice.play()
		_beds.append(voice)


func play_at(stream: AudioStream, pos: Vector2, gain_db: float) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_world_last.get(stream, -120)) < 105:
		return
	var idle: AudioStreamPlayer2D
	var overlaps := 0
	for voice in _world_voices:
		if not voice.playing and idle == null:
			idle = voice
		elif voice.playing and voice.stream == stream:
			overlaps += 1
	if idle == null or overlaps >= 2:
		return
	_world_last[stream] = now
	idle.position = pos
	idle.stream = stream
	idle.pitch_scale = _rng.randf_range(0.946, 1.041)
	idle.volume_db = gain_db - 3.5 * overlaps
	idle.play()


func lightning() -> void:
	_thunder_delay = _rng.randf_range(1.1, 2.8)


func update_mix(dt: float, night: float, rain: float, shelter: float, paused: bool, fx: CombatSystem) -> void:
	_duck = lerpf(_duck, 0.23 if paused else 1.0, 1.0 - exp(-dt * 5.0))
	var air := (1.0 - rain * 0.76) * (1.0 - shelter * 0.58)
	var levels := Vector4(
		0.092 * air * sqrt(1.0 - night), 0.072 * air * sqrt(night),
		0.185 * rain * (1.0 - shelter * 0.86), 0.142 * rain * shelter
	)
	var blend := 1.0 - exp(-dt * 2.8)
	for i in _beds.size():
		var voice := _beds[i]
		var target := maxf(0.0001, levels[i] * _duck)
		var current := voice.volume_linear
		if absf(current - target) > 0.000001:
			voice.volume_linear = lerpf(current, target, blend)
	if not paused and _thunder_delay >= 0.0:
		_thunder_delay -= dt
		if _thunder_delay < 0.0:
			fx.play_sfx(RUMBLE, -8.5 - shelter * 5.0, 0.065)


func step(fx: CombatSystem, inside: bool, wetness: float, sprint: bool, stealth: bool) -> void:
	var surface := 1 if inside else (2 if _rng.randf() < wetness else 0)
	_last_step = (_last_step + _rng.randi_range(1, 2)) % 3
	var gain := -19.0 if stealth else (-9.5 if sprint else -12.0)
	fx.play_sfx(STEPS[surface][_last_step], gain + _rng.randf_range(-1.2, 0.8), 0.065)


func _exit_tree() -> void:
	for local_voice in _world_voices:
		local_voice.stop()
	_world_voices.clear()
	for voice in _beds:
		voice.stop()
	_beds.clear()
