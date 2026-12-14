extends RefCounted

# One-shots only. Nodes live under the owning scene/device, never an autoload.
# Busy voices finish their own tails, even during rapid changes of material.
var voices: Array[AudioStreamPlayer] = []
var _rng := RandomNumberGenerator.new()
var _last_played := {}
var _reserved := 0


func setup(parent: Node, size: int, reserved: int = 0) -> void:
	assert(voices.is_empty() and size > reserved)
	_reserved = reserved
	for i in size:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"Effects"
		parent.add_child(voice)
		voices.append(voice)


func play(stream: AudioStream, gain_db: float, jitter: float, priority := false, pitch := 1.0) -> void:
	if stream == null:
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_played.get(stream, -100)) < 42:
		return
	var limit := voices.size() if priority else voices.size() - _reserved
	var idle: AudioStreamPlayer
	var overlap := 0
	for i in limit:
		var voice := voices[i]
		if not voice.playing:
			if idle == null:
				idle = voice
		elif voice.stream == stream:
			overlap += 1
	if idle == null or overlap >= 3:
		return
	_last_played[stream] = now
	idle.stream = stream
	idle.volume_db = minf(gain_db, 0.0) - 3.0 * overlap
	var spread := clampf(jitter, 0.0, 0.085)
	idle.pitch_scale = pitch * _rng.randf_range(1.0 - spread, 1.0 + spread)
	idle.play()
