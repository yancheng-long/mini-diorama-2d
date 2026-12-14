extends RefCounted

# One transport for seven equal-length stems. Every deck owns its mix controls.
enum Mood { DAILY, HOME, ROAD, TENSION, FURY }
const LABELS := ["日常", "温馨", "公路", "紧张", "杀戮"]
const CALM_TRACKS := [68.0,
		preload("res://assets/audio/score/calm_bed.ogg"),
		preload("res://assets/audio/score/calm_daily.ogg"),
		preload("res://assets/audio/score/calm_home.ogg"),
		preload("res://assets/audio/score/calm_road.ogg"),
		preload("res://assets/audio/score/calm_tension.ogg"),
		preload("res://assets/audio/score/calm_fury.ogg"),
		preload("res://assets/audio/score/calm_fill.ogg")]
const ASH_TRACKS := [90.0,
		preload("res://assets/audio/score/ash_bed.ogg"),
		preload("res://assets/audio/score/ash_daily.ogg"),
		preload("res://assets/audio/score/ash_home.ogg"),
		preload("res://assets/audio/score/ash_road.ogg"),
		preload("res://assets/audio/score/ash_tension.ogg"),
		preload("res://assets/audio/score/ash_fury.ogg"),
		preload("res://assets/audio/score/ash_fill.ogg")]
const ALBUMS := {
	"base": CALM_TRACKS,
	"cassette_ash": ASH_TRACKS,
	"cassette_home": [90.0,
		preload("res://assets/audio/score/base_bed.ogg"),
		preload("res://assets/audio/score/base_daily.ogg"),
		preload("res://assets/audio/score/base_home.ogg"),
		preload("res://assets/audio/score/base_road.ogg"),
		preload("res://assets/audio/score/base_tension.ogg"),
		preload("res://assets/audio/score/base_fury.ogg"),
		preload("res://assets/audio/score/base_fill.ogg")],
	"cassette_red": [80.0,
		preload("res://assets/audio/score/red_bed.ogg"),
		preload("res://assets/audio/score/red_daily.ogg"),
		preload("res://assets/audio/score/red_home.ogg"),
		preload("res://assets/audio/score/red_road.ogg"),
		preload("res://assets/audio/score/red_tension.ogg"),
		preload("res://assets/audio/score/red_fury.ogg"),
		preload("res://assets/audio/score/red_fill.ogg")],
	"cassette_blue": [96.0,
		preload("res://assets/audio/score/blue_bed.ogg"),
		preload("res://assets/audio/score/blue_daily.ogg"),
		preload("res://assets/audio/score/blue_home.ogg"),
		preload("res://assets/audio/score/blue_road.ogg"),
		preload("res://assets/audio/score/blue_tension.ogg"),
		preload("res://assets/audio/score/blue_fury.ogg"),
		preload("res://assets/audio/score/blue_fill.ogg")],
	"cassette_elegy": [76.0,
		preload("res://assets/audio/score/elegy_bed.ogg"),
		preload("res://assets/audio/score/elegy_daily.ogg"),
		preload("res://assets/audio/score/elegy_home.ogg"),
		preload("res://assets/audio/score/elegy_road.ogg"),
		preload("res://assets/audio/score/elegy_tension.ogg"),
		preload("res://assets/audio/score/elegy_fury.ogg"),
		preload("res://assets/audio/score/elegy_fill.ogg")],
	"cassette_neon": [84.0,
		preload("res://assets/audio/score/neon_bed.ogg"),
		preload("res://assets/audio/score/neon_daily.ogg"),
		preload("res://assets/audio/score/neon_home.ogg"),
		preload("res://assets/audio/score/neon_road.ogg"),
		preload("res://assets/audio/score/neon_tension.ogg"),
		preload("res://assets/audio/score/neon_fury.ogg"),
		preload("res://assets/audio/score/neon_fill.ogg")],
	"cassette_alley": [82.0,
		preload("res://assets/audio/score/alley_bed.ogg"),
		preload("res://assets/audio/score/alley_daily.ogg"),
		preload("res://assets/audio/score/alley_home.ogg"),
		preload("res://assets/audio/score/alley_road.ogg"),
		preload("res://assets/audio/score/alley_tension.ogg"),
		preload("res://assets/audio/score/alley_fury.ogg"),
		preload("res://assets/audio/score/alley_fill.ogg")],
	"cassette_mist": [72.0,
		preload("res://assets/audio/score/mist_bed.ogg"),
		preload("res://assets/audio/score/mist_daily.ogg"),
		preload("res://assets/audio/score/mist_home.ogg"),
		preload("res://assets/audio/score/mist_road.ogg"),
		preload("res://assets/audio/score/mist_tension.ogg"),
		preload("res://assets/audio/score/mist_fury.ogg"),
		preload("res://assets/audio/score/mist_fill.ogg")],
	"cassette_ferry": [88.0,
		preload("res://assets/audio/score/ferry_bed.ogg"),
		preload("res://assets/audio/score/ferry_daily.ogg"),
		preload("res://assets/audio/score/ferry_home.ogg"),
		preload("res://assets/audio/score/ferry_road.ogg"),
		preload("res://assets/audio/score/ferry_tension.ogg"),
		preload("res://assets/audio/score/ferry_fury.ogg"),
		preload("res://assets/audio/score/ferry_fill.ogg")],
	"cassette_requiem": [80.0,
		preload("res://assets/audio/score/requiem_bed.ogg"),
		preload("res://assets/audio/score/requiem_daily.ogg"),
		preload("res://assets/audio/score/requiem_home.ogg"),
		preload("res://assets/audio/score/requiem_road.ogg"),
		preload("res://assets/audio/score/requiem_tension.ogg"),
		preload("res://assets/audio/score/requiem_fury.ogg"),
		preload("res://assets/audio/score/requiem_fill.ogg")],
	"cassette_guofeng": [78.0,
		preload("res://assets/audio/score/guofeng_bed.ogg"),
		preload("res://assets/audio/score/guofeng_daily.ogg"),
		preload("res://assets/audio/score/guofeng_home.ogg"),
		preload("res://assets/audio/score/guofeng_road.ogg"),
		preload("res://assets/audio/score/guofeng_tension.ogg"),
		preload("res://assets/audio/score/guofeng_fury.ogg"),
		preload("res://assets/audio/score/guofeng_fill.ogg")],
	"cassette_mandopop": [92.0,
		preload("res://assets/audio/score/mandopop_bed.ogg"),
		preload("res://assets/audio/score/mandopop_daily.ogg"),
		preload("res://assets/audio/score/mandopop_home.ogg"),
		preload("res://assets/audio/score/mandopop_road.ogg"),
		preload("res://assets/audio/score/mandopop_tension.ogg"),
		preload("res://assets/audio/score/mandopop_fury.ogg"),
		preload("res://assets/audio/score/mandopop_fill.ogg")],
	"cassette_country": [96.0,
		preload("res://assets/audio/score/country_bed.ogg"),
		preload("res://assets/audio/score/country_daily.ogg"),
		preload("res://assets/audio/score/country_home.ogg"),
		preload("res://assets/audio/score/country_road.ogg"),
		preload("res://assets/audio/score/country_tension.ogg"),
		preload("res://assets/audio/score/country_fury.ogg"),
		preload("res://assets/audio/score/country_fill.ogg")],
	"cassette_blues": [74.0,
		preload("res://assets/audio/score/blues_bed.ogg"),
		preload("res://assets/audio/score/blues_daily.ogg"),
		preload("res://assets/audio/score/blues_home.ogg"),
		preload("res://assets/audio/score/blues_road.ogg"),
		preload("res://assets/audio/score/blues_tension.ogg"),
		preload("res://assets/audio/score/blues_fury.ogg"),
		preload("res://assets/audio/score/blues_fill.ogg")],
	"cassette_jpop": [104.0,
		preload("res://assets/audio/score/jpop_bed.ogg"),
		preload("res://assets/audio/score/jpop_daily.ogg"),
		preload("res://assets/audio/score/jpop_home.ogg"),
		preload("res://assets/audio/score/jpop_road.ogg"),
		preload("res://assets/audio/score/jpop_tension.ogg"),
		preload("res://assets/audio/score/jpop_fury.ogg"),
		preload("res://assets/audio/score/jpop_fill.ogg")],
	"cassette_anime": [132.0,
		preload("res://assets/audio/score/anime_bed.ogg"),
		preload("res://assets/audio/score/anime_daily.ogg"),
		preload("res://assets/audio/score/anime_home.ogg"),
		preload("res://assets/audio/score/anime_road.ogg"),
		preload("res://assets/audio/score/anime_tension.ogg"),
		preload("res://assets/audio/score/anime_fury.ogg"),
		preload("res://assets/audio/score/anime_fill.ogg")],
}
# Bed and motif stay in place. The other voices enter over them.
const MIX := [
	[.86, .93, .0, .0, .0, .0],
	[.86, .93, .66, .0, .0, .0],
	[.86, .93, .0, .69, .0, .0],
	[.86, .93, .0, .0, .65, .0],
	[.86, .93, .0, .0, .65, .80],
]
# The common base motif is piano. Home adds its left hand only.
const BASE_MIX := [
	[.98, .86, .0, .0, .0, .0],
	[.98, .0, .84, .0, .0, .0],
	[.76, .34, .0, .88, .0, .0],
	[.55, .36, .0, .0, .94, .0],
	[.34, .0, .0, .0, .31, .98],
]
# Elegy: desolate cello/wind bed shared underneath five distinct 3-act arrangements.
const ELEGY_MIX := [
	[.78, .96, .0, .0, .0, .0],
	[.64, .0, .98, .0, .0, .0],
	[.62, .0, .0, .96, .0, .0],
	[.58, .24, .0, .0, .96, .0],
	[.42, .0, .0, .0, .28, .98],
]
# Default Minecraft-inspired warm felt piano: peaceful chords in Daily/Home/Road, SILENT during combat!
const CALM_MIX := [
	[.96, .88, .0, .0, .0, .0],
	[.94, .0, .92, .0, .0, .0],
	[.90, .0, .0, .88, .0, .0],
	[.0, .0, .0, .0, .0, .0],
	[.0, .0, .0, .0, .0, .0],
]
var _calm := false
var _base := false
var _ash := false
var _elegy := false
var _level_db := 5.5
const GAIN_DB := 5.5
const PHRASE := 8.0
const FILL := 6
var _rng := RandomNumberGenerator.new()
var _cycle := 0.0
var _rest_at := 0.0
var _return_at := INF
var _fill_at := INF
var _start := 0.0
var _last_tick := -1.0
var _arrangement := Mood.DAILY
var _destination := PackedFloat32Array()
var presence := 1.0
var fill_gain := 0.0
var mood := Mood.DAILY
var target := Mood.DAILY
var _candidate := Mood.DAILY
var _stable := 0.0
var _danger := 0.0
var _fury := 0.0
var _road := 0.0
var _stressed := false
var _beat := .75
var _reenter := false
var _duration := 0.0
var _from := PackedFloat32Array()
var gains := PackedFloat32Array()
var stream: AudioStreamSynchronized


func on_defeat() -> void:
	_fury = 7.5 if _fury > 0.0 else 5.0
	_danger = _fury + 4.5


func on_hurt() -> void:
	_danger = maxf(_danger, 6.0)


func observe(dt: float, indoors: bool, speed: float, threat: bool, stress: float) -> void:
	_fury = maxf(0.0, _fury - dt)
	_danger = maxf(0.0, _danger - dt)
	_road = maxf(0.0, _road - dt)
	_stressed = stress >= (54.0 if _stressed else 72.0)
	if threat or _stressed:
		_danger = maxf(_danger, 4.5)
	if absf(speed) > 9.0:
		_road = 2.8
	var wanted := Mood.HOME if indoors else Mood.DAILY
	if _road > 0.0:
		wanted = Mood.ROAD
	if _danger > 0.0:
		wanted = Mood.TENSION
	if _fury > 0.0:
		wanted = Mood.FURY
	if _candidate != wanted:
		_candidate = wanted
		_stable = 0.0
	_stable += dt
	if wanted >= Mood.TENSION or _stable >= (.42 if wanted == Mood.ROAD else 1.25):
		target = wanted


func _mix_table() -> Array:
	if _calm:
		return CALM_MIX
	if _elegy:
		return ELEGY_MIX
	return BASE_MIX if _base else MIX


func _configure_mix(id: String) -> void:
	_calm = id == "base"
	_ash = id == "cassette_ash"
	_elegy = id in ["cassette_elegy", "cassette_neon", "cassette_alley", "cassette_mist", "cassette_ferry", "cassette_requiem", "cassette_guofeng", "cassette_mandopop", "cassette_country", "cassette_blues", "cassette_jpop", "cassette_anime"]
	_base = _ash or id == "cassette_home"
	_level_db = GAIN_DB + (linear_to_db(2.0) if _base else 0.0)


func album(id: String) -> AudioStreamSynchronized:
	var spec: Array = ALBUMS[id]
	_configure_mix(id)
	_beat = 60.0 / float(spec[0])
	stream = AudioStreamSynchronized.new()
	stream.stream_count = 7
	for i in 7:
		var part: AudioStreamOggVorbis = spec[i + 1]
		assert(part.loop and absf(part.get_length() - 192.0 * _beat) < .01)
		stream.set_sync_stream(i, part)
	snap()
	return stream


# A second swap during a fade can return to the still-running transport.
func resume_album(id: String, previous: AudioStreamSynchronized) -> void:
	stream = previous
	_configure_mix(id)
	_beat = 60.0 / float(ALBUMS[id][0])
	for i in 6:
		gains[i] = db_to_linear(stream.get_sync_stream_volume(i) - _level_db)
	_reset_clock()
	_duration = 0.0
	_destination = gains.duplicate()
	# Re-evaluate the arrangement on the next transport tick.
	_reenter = true


func _reset_clock() -> void:
	_cycle = 0.0
	_last_tick = -1.0
	_fill_at = INF
	_return_at = INF
	_rest_at = 0.0
	_reenter = false
	fill_gain = 0.0
	presence = 1.0


func snap(position := 0.0) -> void:
	_reset_clock()
	mood = target
	_arrangement = mood if mood < Mood.TENSION else Mood.DAILY
	gains = PackedFloat32Array(_mix_table()[mood])
	if mood == Mood.FURY and not _calm:
		gains[5] = 0.0
		_fill_at = ceilf(position / _beat)
	_destination = gains.duplicate()
	_duration = 0.0
	_submit()


func _submit() -> void:
	for i in 7:
		var gain := fill_gain if i == FILL else gains[i]
		stream.set_sync_stream_volume(i, _level_db + linear_to_db(maxf(.000001, gain * presence)))


func _schedule_rest(tick: float) -> void:
	if _ash:
		# Let the 48-bar arc resolve before any automatic silence.
		_rest_at = (floorf((tick + 4.0) / 192.0) + 1.0) * 192.0
		_return_at = INF
		return
	_rest_at = (floorf(tick / PHRASE) + _rng.randi_range(10, 14)) * PHRASE
	_return_at = INF


func _phrase(tick: float) -> void:
	# Keep the sample clock running through rests. A user pause freezes it.
	if _rest_at == 0.0:
		_schedule_rest(tick)
	if target >= Mood.TENSION:
		if _return_at < INF or tick >= _rest_at - 4.0:
			_schedule_rest(tick)
		presence = move_toward(presence, 1.0, maxf(tick - _last_tick, 0.0) * 2.0)
		return
	if tick >= _rest_at - 4.0 and _return_at == INF:
		_return_at = _rest_at + PHRASE * _rng.randi_range(3, 6)
	if _return_at < INF:
		if tick < _rest_at:
			presence = 1.0 - smoothstep(_rest_at - 4.0, _rest_at, tick)
		else:
			presence = smoothstep(_return_at, _return_at + 2.0, tick)
		if tick >= _return_at + 2.0:
			_schedule_rest(tick)


func _enter(tick: float) -> void:
	_reenter = false
	mood = target
	if mood < Mood.TENSION:
		_arrangement = mood
	_from = gains.duplicate()
	_destination = PackedFloat32Array(_mix_table()[mood])
	if not _base and not _elegy and not _calm and mood >= Mood.TENSION:
		# Preserve the room arpeggio or road groove underneath combat.
		for i in [2, 3]:
			_destination[i] = MIX[_arrangement][i] * .64
	_start = tick
	if _calm:
		# Default warm piano: gently fade out to silence on combat (2 beats), softly bloom back on calm (4 beats).
		_duration = 2.0 if mood >= Mood.TENSION else 4.0
	elif _elegy:
		# Elegy: 1-beat punchy bar-downbeat entry for combat, 4-beat (1-bar) harmonic crossfade for calm/exit!
		_duration = 1.0 if mood >= Mood.TENSION else 4.0
	else:
		_duration = .5 if mood >= Mood.TENSION else 2.0
	_fill_at = INF
	if mood == Mood.FURY and not _calm:
		_fill_at = ceilf(tick - .035)
		_destination[5] = 0.0


func advance(_dt: float, pos: float) -> void:
	var tick := _cycle + pos / _beat
	if tick < _last_tick - 96.0:
		_cycle += 192.0
		tick += 192.0
	if tick < _last_tick:
		_reset_clock()
		tick = pos / _beat
		_reenter = true
	var old_presence := presence
	_phrase(tick)
	var grid := .25 if target >= Mood.TENSION else .5
	var pickup := 0.0
	var phrase_locked := _ash or _elegy or _calm
	if _calm:
		grid = 1.0 if target >= Mood.TENSION else PHRASE
		pickup = 0.0
	elif phrase_locked:
		# Wait for the next harmonic bar (4 beats) for combat or 2-bar cadence (8 beats) for calm/exit!
		# Fill occupies beat 4 right before the downbeat riff.
		grid = 4.0 if target >= Mood.TENSION else PHRASE
		pickup = 1.0 if target == Mood.FURY else 0.0
	var boundary := floorf((tick + pickup) / grid) * grid - pickup
	if _reenter or (target != mood and boundary > _last_tick):
		_enter(boundary if phrase_locked and not _reenter else tick)
	_last_tick = tick
	var dirty := old_presence != presence
	if _duration > 0.0:
		var t := smoothstep(_start, _start + _duration, tick)
		for i in 6:
			gains[i] = lerpf(_from[i], _destination[i], t)
		if tick >= _start + _duration:
			_duration = 0.0
		dirty = true
	if _fill_at < INF:
		# Every beat has a baked snare-to-tom pickup in the synchronized
		# seventh stem. Open just one beat, then land on the kit.
		var phase := tick - _fill_at
		fill_gain = 1.21 * smoothstep(-.035, .045, phase) * (1.0 - smoothstep(.88, 1.0, phase))
		gains[5] = float(_mix_table()[Mood.FURY][5]) * smoothstep(.94, 1.03, phase)
		if phase >= 1.03:
			_fill_at = INF
		dirty = true
	elif fill_gain > 0.0:
		fill_gain = 0.0
		dirty = true
	if dirty:
		_submit()
