extends Node

## Atmospheric audio & music manager for "no friends but the mountains".
## Respects live Master, Music, and Ambience/SFX volume sliders from GameState.
## Music tracks, footsteps, foley and the ambience loops come from tools/gen_audio.py
## (except the two .wav themes).

## Ambience beds and the spatial sources in the scenes; its volume is the ambience slider.
const AMBIENCE_BUS: String = "Ambience"
## Takes the last hiss off the synthesised loops.
const AMBIENCE_LOWPASS_HZ: float = 5500.0

## Ambience beds: seamless loops mixed from the chapter's intensities (set_*_mix).
## Levels in dB at full intensity, balancing the loops against each other and the music.
const BED_PATH: String = "res://assets/audio/amb_%s.ogg"
const BED_DB: Dictionary = {
	"wind": -17.0,
	"wind_soft": -19.0,
	"fire": -13.0,
	"river": -10.0,
	"rotor": -10.0,
}
## How fast a bed follows a change of intensity (gain per second).
const BED_FADE: float = 0.8

## Silence level for music fades; a track below FADE_STOP_DB that is no longer wanted stops.
const MUSIC_SILENT_DB: float = -42.0
const MUSIC_FADE_STOP_DB: float = -38.0
const MUSIC_PATHS: Dictionary = {
	"menu": "res://assets/audio/theme_maqam_kurd.wav",
	"prologue": "res://assets/audio/theme_prologue_village.wav",
	## Act I after the Prologue: blûr over a drone (Chapter I ridge, Chapter II trail).
	"ridge": "res://assets/audio/theme_ridge_dawn.ogg",
}

## Footsteps: short recorded-style samples, a few variants per surface.
const STEP_PATH: String = "res://assets/audio/sfx/step_%s_%d.wav"
const STEP_VARIANTS: int = 5
const STEP_WALK_DB: float = -22.0
const STEP_RUN_DB: float = -16.5
const STEP_VOICES: int = 4

## Hand foley: what Avîn touches (cloth, herbs, wood, water, beads, glass, fire).
## Replaces the old choice chime for things done in the world; the chime stays for menus.
const FOLEY_PATH: String = "res://assets/audio/sfx/foley_%s.wav"
const FOLEY_DB: float = -13.0
const FOLEY_VOICES: int = 2


class MusicTrack:
	var player: AudioStreamPlayer
	var path: String
	var base_db: float = MUSIC_SILENT_DB
	var target_db: float = MUSIC_SILENT_DB
	var active: bool = false


var _music: Dictionary = {}

var _beds: Dictionary = {} # layer -> AudioStreamPlayer
var _bed_level: Dictionary = {} # layer -> current linear gain
var _sfx_player: AudioStreamPlayer
var _sfx_playback: AudioStreamGeneratorPlayback

var _step_players: Array[AudioStreamPlayer] = []
var _step_streams: Dictionary = {}
var _step_next_voice: int = 0
var _step_last_variant: int = -1
var _step_surface: String = "earth"

var _foley_players: Array[AudioStreamPlayer] = []
var _foley_streams: Dictionary = {}
var _foley_next_voice: int = 0

var _sample_rate: float = 22050.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _mode: String = "menu"
var _fire_intensity: float = 0.55
var _helicopter_intensity: float = 0.45
var _stream_intensity: float = 0.0
var _in_cave: bool = false
var _master_ambient_gain: float = 0.0
var _target_ambient_gain: float = 0.0

var _chime_samples_left: int = 0
var _chime_phase: float = 0.0


func _ready() -> void:
	_rng.randomize()

	for track_name: String in MUSIC_PATHS:
		var track := MusicTrack.new()
		track.path = MUSIC_PATHS[track_name]
		track.player = AudioStreamPlayer.new()
		track.player.name = "Music_" + track_name
		track.player.volume_db = MUSIC_SILENT_DB
		# The .wav themes do not loop on import: restart them while they are wanted.
		track.player.finished.connect(func() -> void:
			if track.active and track.player.stream != null:
				track.player.play()
		)
		add_child(track.player)
		_music[track_name] = track

	var amb_bus: String = _ensure_ambience_bus()
	for layer: String in BED_DB:
		var bed := AudioStreamPlayer.new()
		bed.name = "Bed_" + layer
		bed.bus = amb_bus
		bed.stream = _loop_stream(layer)
		add_child(bed)
		_beds[layer] = bed
		_bed_level[layer] = 0.0

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "SfxGenerator"
	var sfx_gen := AudioStreamGenerator.new()
	sfx_gen.mix_rate = _sample_rate
	sfx_gen.buffer_length = 0.15
	_sfx_player.stream = sfx_gen
	_sfx_player.volume_db = -10.0
	add_child(_sfx_player)

	for i in range(STEP_VOICES):
		var step := AudioStreamPlayer.new()
		step.name = "Footstep%d" % i
		add_child(step)
		_step_players.append(step)

	for i in range(FOLEY_VOICES):
		var foley := AudioStreamPlayer.new()
		foley.name = "Foley%d" % i
		add_child(foley)
		_foley_players.append(foley)

	GameState.audio_settings_changed.connect(_apply_volume_offsets)
	_apply_volume_offsets()


func _ensure_ambience_bus() -> String:
	if AudioServer.get_bus_index(AMBIENCE_BUS) == -1:
		AudioServer.add_bus()
		var idx: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, AMBIENCE_BUS)
		AudioServer.set_bus_send(idx, "Master")
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = AMBIENCE_LOWPASS_HZ
		lp.resonance = 0.5
		lp.db = AudioEffectFilter.FILTER_12DB
		AudioServer.add_bus_effect(idx, lp)
	return AMBIENCE_BUS


func _gain_to_db(linear_gain: float) -> float:
	if linear_gain <= 0.01:
		return -80.0
	return linear_to_db(linear_gain)


func _music_offset_db() -> float:
	return _gain_to_db(GameState.master_volume * GameState.music_volume)


func _ambience_offset_db() -> float:
	return _gain_to_db(GameState.master_volume * GameState.ambience_volume)


func _apply_volume_offsets() -> void:
	var amb_off: float = _ambience_offset_db()
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(AMBIENCE_BUS), amb_off)
	if _sfx_player != null:
		_sfx_player.volume_db = -10.0 + amb_off
	var mus_off: float = _music_offset_db()
	for track: MusicTrack in _music.values():
		track.player.volume_db = track.base_db + mus_off


func _ensure_stream(track: MusicTrack) -> bool:
	if track.player.stream != null:
		return true
	if ResourceLoader.exists(track.path):
		var s := load(track.path) as AudioStream
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
		if s != null:
			track.player.stream = s
			return true
	return false


## Fades every other track out and `track_name` in to `target_db`;
## if it is not already playing it starts at `start_db`.
func _play_music(track_name: String, target_db: float, start_db: float) -> void:
	for other_name: String in _music:
		if other_name != track_name:
			var other: MusicTrack = _music[other_name]
			other.active = false
			other.target_db = MUSIC_SILENT_DB
	var track: MusicTrack = _music[track_name]
	if not _ensure_stream(track):
		return
	track.active = true
	track.target_db = target_db
	if not track.player.playing:
		track.base_db = start_db
		track.player.volume_db = track.base_db + _music_offset_db()
		track.player.play()


## One of the ambience loops (wind, wind_soft, fire, river, rotor), set to loop.
func _loop_stream(layer: String) -> AudioStream:
	var path: String = BED_PATH % layer
	if not ResourceLoader.exists(path):
		return null
	var s := load(path) as AudioStreamOggVorbis
	if s != null:
		s.loop = true
	return s


## A looping ambience layer that sits at a place in the scene (a fire, the river, the
## helicopter): add it under the source. `unit_db` is its level at 1 m, `max_distance`
## where it falls silent. It plays on the Ambience bus, so it follows the slider.
func make_spatial_loop(layer: String, unit_db: float, max_distance: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.name = "Sound_" + layer
	p.stream = _loop_stream(layer)
	p.bus = AMBIENCE_BUS
	p.volume_db = unit_db
	p.unit_size = 3.0
	p.max_distance = max_distance
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.attenuation_filter_cutoff_hz = 9000.0
	p.autoplay = true
	return p


func _ensure_players_running() -> void:
	if not _sfx_player.playing:
		_sfx_player.play()
		_sfx_playback = _sfx_player.get_stream_playback() as AudioStreamGeneratorPlayback


func start_menu_music() -> void:
	_mode = "menu"
	_target_ambient_gain = 0.24
	_stream_intensity = 0.0
	_fire_intensity = 0.0
	_helicopter_intensity = 0.0
	_ensure_players_running()
	_play_music("menu", -5.0, -28.0)


func start_prologue_ambience() -> void:
	_mode = "prologue"
	_step_surface = "earth"
	_target_ambient_gain = 0.92
	_fire_intensity = 0.55
	_helicopter_intensity = 0.40
	_stream_intensity = 0.0
	_ensure_players_running()
	_play_music("prologue", -13.5, -32.0)


func set_prologue_music_swell(db_level: float) -> void:
	var track: MusicTrack = _music["prologue"]
	if track.active:
		track.target_db = clampf(db_level, -24.0, -7.5)


func start_chapter1_ambience() -> void:
	_mode = "chapter1"
	_step_surface = "gravel"
	_target_ambient_gain = 0.72
	_fire_intensity = 0.08
	_helicopter_intensity = 0.0
	_stream_intensity = 0.72
	_ensure_players_running()
	_play_music("ridge", -10.0, -32.0)


func stop_ambience() -> void:
	_target_ambient_gain = 0.0
	for track: MusicTrack in _music.values():
		track.active = false
		track.target_db = MUSIC_SILENT_DB


func set_prologue_mix(fire_level: float, helicopter_level: float) -> void:
	_fire_intensity = clampf(fire_level, 0.0, 1.0)
	_helicopter_intensity = clampf(helicopter_level, 0.0, 1.0)


func set_chapter1_mix(fire_level: float, stream_level: float) -> void:
	_fire_intensity = clampf(fire_level, 0.0, 1.0)
	_stream_intensity = clampf(stream_level, 0.0, 1.0)


func start_chapter2_ambience() -> void:
	_mode = "chapter2"
	_in_cave = false
	_step_surface = "gravel"
	_target_ambient_gain = 0.86
	_fire_intensity = 0.05
	_helicopter_intensity = 0.22
	_stream_intensity = 0.12
	_ensure_players_running()
	_play_music("ridge", -12.5, -32.0)


func set_chapter2_mix(fire_level: float, helicopter_level: float, in_cave: bool) -> void:
	_fire_intensity = clampf(fire_level, 0.0, 1.0)
	_helicopter_intensity = clampf(helicopter_level, 0.0, 1.0)
	_target_ambient_gain = 0.65 if in_cave else 0.88
	_in_cave = in_cave
	if in_cave:
		_play_music("menu", -13.0, -30.0)


## One footstep at heel strike. `run_amount` 0 = walking, 1 = running.
func play_footstep(run_amount: float = 0.0) -> void:
	var variants: Array = _step_variants(_step_surface)
	if variants.is_empty():
		return
	var pick: int = _rng.randi_range(0, variants.size() - 1)
	if pick == _step_last_variant and variants.size() > 1:
		pick = (pick + 1 + _rng.randi_range(0, variants.size() - 2)) % variants.size()
	_step_last_variant = pick

	var player: AudioStreamPlayer = _step_players[_step_next_voice]
	_step_next_voice = (_step_next_voice + 1) % _step_players.size()
	player.stream = variants[pick]
	player.pitch_scale = _rng.randf_range(0.93, 1.06)
	var run: float = clampf(run_amount, 0.0, 1.0)
	player.volume_db = lerpf(STEP_WALK_DB, STEP_RUN_DB, run) + _rng.randf_range(-1.5, 1.0) + _ambience_offset_db()
	player.play()


func _step_variants(surface: String) -> Array:
	if not _step_streams.has(surface):
		var list: Array = []
		for k in range(1, STEP_VARIANTS + 1):
			var path: String = STEP_PATH % [surface, k]
			if ResourceLoader.exists(path):
				var s := load(path) as AudioStream
				if s != null:
					list.append(s)
		_step_streams[surface] = list
	return _step_streams[surface]


## A short handled sound: "cloth", "herb", "wood", "water", "beads", "glass" or "fire".
func play_foley(kind: String) -> void:
	if not _foley_streams.has(kind):
		var path: String = FOLEY_PATH % kind
		_foley_streams[kind] = load(path) as AudioStream if ResourceLoader.exists(path) else null
	var stream: AudioStream = _foley_streams[kind]
	if stream == null:
		return
	var player: AudioStreamPlayer = _foley_players[_foley_next_voice]
	_foley_next_voice = (_foley_next_voice + 1) % _foley_players.size()
	player.stream = stream
	player.pitch_scale = _rng.randf_range(0.95, 1.04)
	player.volume_db = FOLEY_DB + _ambience_offset_db()
	player.play()


## UI only (menus, dialogue choices). Things done in the world use play_foley().
func play_choice_chime() -> void:
	_chime_samples_left = int(_sample_rate * 0.30)
	_chime_phase = 0.0


func _process(delta: float) -> void:
	_master_ambient_gain = move_toward(_master_ambient_gain, _target_ambient_gain, delta * 0.45)
	var mus_off: float = _music_offset_db()

	for track: MusicTrack in _music.values():
		if not track.player.playing:
			continue
		track.base_db = move_toward(track.base_db, track.target_db, delta * 10.0)
		track.player.volume_db = track.base_db + mus_off
		if not track.active and track.base_db <= MUSIC_FADE_STOP_DB:
			track.player.stop()

	_mix_beds(delta)
	if _sfx_playback != null:
		_fill_sfx_buffer()


## Which beds sound in the current mode, at what share of their level. Where a scene
## has the source itself (FireEmitter.add_sound, the river, the helicopter on the
## searchlight), the bed keeps only a share of it as distance and background.
func _bed_gains() -> Dictionary:
	match _mode:
		"menu":
			return {"wind_soft": 0.9}
		"prologue":
			# The whole village burning; the helicopter is also heard where it hovers.
			return {"wind": 1.0, "fire": _fire_intensity, "rotor": _helicopter_intensity * 0.6}
		"chapter2":
			var wind: String = "wind_soft" if _in_cave else "wind"
			return {wind: 1.0, "fire": _fire_intensity * 0.35, "rotor": _helicopter_intensity * 0.6, "river": _stream_intensity}
		_:
			return {"wind_soft": 1.0, "river": _stream_intensity * 0.45, "fire": _fire_intensity * 0.3}


func _mix_beds(delta: float) -> void:
	var gains: Dictionary = _bed_gains()
	for layer: String in _beds:
		var bed: AudioStreamPlayer = _beds[layer]
		if bed.stream == null:
			continue
		var want: float = float(gains.get(layer, 0.0)) * _master_ambient_gain
		var level: float = move_toward(float(_bed_level[layer]), want, delta * BED_FADE)
		_bed_level[layer] = level
		if level > 0.005:
			bed.volume_db = float(BED_DB[layer]) + linear_to_db(level)
			if not bed.playing:
				bed.play(randf() * bed.stream.get_length())
		elif bed.playing:
			bed.stop()


func _fill_sfx_buffer() -> void:
	var frames_available: int = _sfx_playback.get_frames_available()
	var dt: float = 1.0 / _sample_rate
	for _i in range(frames_available):
		var out: float = 0.0
		if _chime_samples_left > 0:
			var env_c: float = float(_chime_samples_left) / (_sample_rate * 0.30)
			_chime_phase += dt * TAU * 293.66
			out += sin(_chime_phase) * env_c * env_c * 0.22
			_chime_samples_left -= 1
		_sfx_playback.push_frame(Vector2(out, out))
