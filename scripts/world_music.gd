extends AudioStreamPlayer

# A world-owned transport shares the deck's mood decisions, never its playhead.
const Score := preload("res://scripts/adaptive_score.gd")
# +100% linear gain applies only to the empty-deck soundtrack.
const BASE_GAIN := 2.0
var score := Score.new()
var _mix := 0.0


func _ready() -> void:
	bus = &"Music"
	volume_db = -90
	stream = score.album("base")
	play()


func update_score(dt: float, tape: CassetteDeck, vinyl: TurntableDeck, paused: bool) -> void:
	# Inserting a cassette gives its controls exclusive priority, including
	# manual pause and automatic rests. A distant record yields to the world.
	var blocked := (not tape.loaded_id.is_empty() and tape._has_player) or (
		vinyl.playing and vinyl._music.volume_linear > .015)
	var goal := 0.0 if blocked else (.22 if paused else 1.0)
	var previous := _mix
	_mix = move_toward(_mix, goal, dt * (2.5 if blocked else .88))
	var next := tape.score.target
	score.target = next
	if _mix == 0.0:
		if not stream_paused:
			stream_paused = true
		return
	if stream_paused:
		stream_paused = false
		if score.mood != next:
			score.snap(get_playback_position())
	score.advance(dt, get_playback_position())
	if previous != _mix:
		volume_linear = maxf(.00001, smoothstep(0.0, 1.0, _mix) * BASE_GAIN)


func _exit_tree() -> void:
	stop()
