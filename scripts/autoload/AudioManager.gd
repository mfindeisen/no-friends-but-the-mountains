extends Node

## Atmospheric audio & music manager for "no friends but the mountains".
## Respects live Master, Music, and Ambience/SFX volume sliders from GameState.
## Music tracks, footsteps, foley and the ambience loops come from tools/gen_audio.py
## (except the two .wav themes).

## Audio buses routed into Master so volume sliders apply live without per-frame math.
const MUSIC_BUS: String = "Music"
## Ambience beds and the spatial sources in the scenes; its volume is the ambience slider.
const AMBIENCE_BUS: String = "Ambience"
## Footsteps, hand foley, and UI chime; follows the ambience/SFX slider without low-pass.
const SFX_BUS: String = "SFX"
## The distant helicopter's rotors, smeared by a long reverb as if thrown back by the
## valley walls; sends into Ambience, so the ambience slider still governs it.
const VALLEY_ECHO_BUS: String = "ValleyEcho"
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
	"rain": -14.5,
}
## How fast a bed follows a change of intensity (gain per second).
const BED_FADE: float = 0.8

## Silence level for music fades; a track below FADE_STOP_DB that is no longer wanted stops.
const MUSIC_SILENT_DB: float = -42.0
const MUSIC_FADE_STOP_DB: float = -38.0
const MUSIC_PATHS: Dictionary = {
	"menu": "res://assets/audio/theme_maqam_kurd.ogg",
	"prologue": "res://assets/audio/theme_prologue_village.ogg",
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
## People heard but not speaking: an infant behind the tents, Dayê's breath on the climb.
const VOICE_PATH: String = "res://assets/audio/sfx/voice_%s.wav"
## kind -> [takes, level at 1 m in dB, distance where it falls silent]
const VOICES: Dictionary = {
	"infant": [1, 0.0, 44.0],
	"breath": [3, -12.0, 9.0],
}
const UI_CHIME_PATH: String = "res://assets/audio/sfx/ui_chime.wav"
const UI_CHIME_DB: float = -10.0


class MusicTrack:
	var player: AudioStreamPlayer
	var path: String
	var base_db: float = MUSIC_SILENT_DB
	var target_db: float = MUSIC_SILENT_DB
	var active: bool = false


var _music: Dictionary = {}

var _beds: Dictionary = {} # layer -> AudioStreamPlayer
var _bed_level: Dictionary = {} # layer -> current linear gain
var _chime_player: AudioStreamPlayer

var _step_players: Array[AudioStreamPlayer] = []
var _step_streams: Dictionary = {}
var _step_next_voice: int = 0
var _step_last_variant: int = -1
var _step_surface: String = "earth"

var _foley_players: Array[AudioStreamPlayer] = []
var _foley_streams: Dictionary = {}
var _foley_next_voice: int = 0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _mode: String = "menu"
var _fire_intensity: float = 0.55
var _helicopter_intensity: float = 0.45
var _stream_intensity: float = 0.0
var _in_cave: bool = false
var _master_ambient_gain: float = 0.0
var _target_ambient_gain: float = 0.0
## Browsers suspend Web Audio until the first user gesture (click / key / touch).
var _web_audio_unlocked: bool = true


func _ready() -> void:
	_web_audio_unlocked = not OS.has_feature("web")
	_rng.randomize()
	_ensure_audio_buses()

	for track_name: String in MUSIC_PATHS:
		var track := MusicTrack.new()
		track.path = MUSIC_PATHS[track_name]
		track.player = AudioStreamPlayer.new()
		track.player.name = "Music_" + track_name
		track.player.bus = MUSIC_BUS
		track.player.volume_db = MUSIC_SILENT_DB
		# The .wav themes do not loop on import: restart them while they are wanted.
		track.player.finished.connect(func() -> void:
			if track.active and track.player.stream != null:
				track.player.play()
		)
		add_child(track.player)
		_music[track_name] = track

	for layer: String in BED_DB:
		var bed := AudioStreamPlayer.new()
		bed.name = "Bed_" + layer
		bed.bus = AMBIENCE_BUS
		bed.stream = _loop_stream(layer)
		add_child(bed)
		_beds[layer] = bed
		_bed_level[layer] = 0.0

	_chime_player = AudioStreamPlayer.new()
	_chime_player.name = "UiChime"
	_chime_player.bus = SFX_BUS
	_chime_player.volume_db = UI_CHIME_DB
	if ResourceLoader.exists(UI_CHIME_PATH):
		_chime_player.stream = load(UI_CHIME_PATH) as AudioStream
	add_child(_chime_player)

	for i in range(STEP_VOICES):
		var step := AudioStreamPlayer.new()
		step.name = "Footstep%d" % i
		step.bus = SFX_BUS
		add_child(step)
		_step_players.append(step)

	for i in range(FOLEY_VOICES):
		var foley := AudioStreamPlayer.new()
		foley.name = "Foley%d" % i
		foley.bus = SFX_BUS
		add_child(foley)
		_foley_players.append(foley)

	GameState.audio_settings_changed.connect(_apply_volume_offsets)
	_apply_volume_offsets()


func _input(event: InputEvent) -> void:
	if _web_audio_unlocked:
		return
	var is_gesture: bool = false
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		is_gesture = true
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		is_gesture = true
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		is_gesture = true
	if is_gesture:
		_unlock_web_audio()


func _unlock_web_audio() -> void:
	if _web_audio_unlocked:
		return
	_web_audio_unlocked = true
	_apply_volume_offsets()
	for track: MusicTrack in _music.values():
		if track.active and _ensure_stream(track) and not track.player.playing:
			track.player.volume_db = track.base_db
			track.player.play()


func _ensure_bus(bus_name: String) -> int:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx == -1:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, "Master")
	return idx


func _ensure_audio_buses() -> void:
	_ensure_bus(MUSIC_BUS)
	_ensure_bus(SFX_BUS)
	var amb_idx: int = _ensure_bus(AMBIENCE_BUS)
	if AudioServer.get_bus_effect_count(amb_idx) == 0:
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = AMBIENCE_LOWPASS_HZ
		lp.resonance = 0.5
		lp.db = AudioEffectFilter.FILTER_12DB
		AudioServer.add_bus_effect(amb_idx, lp)
	var echo_idx: int = _ensure_bus(VALLEY_ECHO_BUS)
	AudioServer.set_bus_send(echo_idx, AMBIENCE_BUS)
	if AudioServer.get_bus_effect_count(echo_idx) == 0:
		var verb := AudioEffectReverb.new()
		verb.predelay_msec = 140.0
		verb.predelay_feedback = 0.35
		verb.room_size = 0.9
		verb.damping = 0.72
		verb.spread = 0.85
		verb.hipass = 0.12
		verb.dry = 0.75
		verb.wet = 0.45
		AudioServer.add_bus_effect(echo_idx, verb)


func _gain_to_db(linear_gain: float) -> float:
	if linear_gain <= 0.01:
		return -80.0
	return linear_to_db(linear_gain)


func _apply_volume_offsets() -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Master"), _gain_to_db(GameState.master_volume))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(MUSIC_BUS), _gain_to_db(GameState.music_volume))
	var amb_db: float = _gain_to_db(GameState.ambience_volume)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(AMBIENCE_BUS), amb_db)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(SFX_BUS), amb_db)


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
		track.player.volume_db = track.base_db
		if _web_audio_unlocked:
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


## Bapîr Hesen humming his lawik once through, from `at` (a character node), on the
## Ambience bus. `stop_after` > 0 lets him break off after that many seconds (fading out).
func play_hum(at: Node3D, stop_after: float = 0.0, unit_db: float = -6.0) -> void:
	if at == null or not is_instance_valid(at):
		return
	var path: String = BED_PATH % "hum"
	if not ResourceLoader.exists(path):
		return
	var s := (load(path) as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
	s.loop = false
	var p := _play_once_at(s, at, Vector3.ZERO, unit_db, 22.0)
	p.name = "Sound_hum_once"
	if stop_after > 0.0:
		var tw := p.create_tween()
		tw.tween_interval(stop_after)
		tw.tween_property(p, "volume_db", -60.0, 1.2)
		tw.tween_callback(p.queue_free)


## Someone heard once from a place in the scene (see VOICES): under `at`, moved by `offset`
## in its frame, on the Ambience bus.
func play_voice(kind: String, at: Node3D, offset: Vector3 = Vector3.ZERO) -> void:
	if at == null or not is_instance_valid(at) or not VOICES.has(kind):
		return
	var spec: Array = VOICES[kind]
	var takes: int = int(spec[0])
	var path: String = VOICE_PATH % (kind if takes == 1 else "%s_%d" % [kind, _rng.randi_range(1, takes)])
	if not ResourceLoader.exists(path):
		return
	var p := _play_once_at(load(path) as AudioStream, at, offset, float(spec[1]), float(spec[2]))
	p.name = "Voice_" + kind


func _play_once_at(stream: AudioStream, at: Node3D, offset: Vector3, unit_db: float, max_distance: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.bus = AMBIENCE_BUS
	p.volume_db = unit_db
	p.unit_size = 3.0
	p.max_distance = max_distance
	p.position = offset
	at.add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
	return p


func start_menu_music() -> void:
	_mode = "menu"
	_target_ambient_gain = 0.24
	_stream_intensity = 0.0
	_fire_intensity = 0.0
	_helicopter_intensity = 0.0
	_play_music("menu", -5.0, -28.0)


func start_prologue_ambience() -> void:
	_mode = "prologue"
	_step_surface = "earth"
	_target_ambient_gain = 0.92
	_fire_intensity = 0.55
	_helicopter_intensity = 0.40
	_stream_intensity = 0.0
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


## Fades every music track out (e.g. inside the cave, or on the rain-swept pass where
## wind, rain, fire and breath carry the mood better than a looped melody).
func _fade_out_music() -> void:
	for other: MusicTrack in _music.values():
		other.active = false
		other.target_db = MUSIC_SILENT_DB


func start_chapter2_ambience() -> void:
	_mode = "chapter2"
	_in_cave = false
	_step_surface = "gravel"
	_target_ambient_gain = 0.88
	_fire_intensity = 0.05
	_helicopter_intensity = 0.22
	_stream_intensity = 0.12
	# Keep the theme very low beneath wind, footsteps and distant rotors on the dusk trail.
	_play_music("ridge", -19.0, -34.0)


func set_chapter2_mix(fire_level: float, helicopter_level: float, in_cave: bool) -> void:
	_fire_intensity = clampf(fire_level, 0.0, 1.0)
	_helicopter_intensity = clampf(helicopter_level, 0.0, 1.0)
	_target_ambient_gain = 0.65 if in_cave else 0.88
	var entered_cave: bool = in_cave and not _in_cave
	_in_cave = in_cave
	if entered_cave:
		# Inside the cave: firelight and wind outside carry the room, not the main menu theme.
		_fade_out_music()


func start_chapter3_ambience() -> void:
	_mode = "chapter3"
	_in_cave = false
	_step_surface = "gravel"
	_target_ambient_gain = 0.96
	_fire_intensity = 0.0
	_helicopter_intensity = 0.0
	_stream_intensity = 0.0
	# Stark wind on the exposed pass (and rain in the cloud); no music until Hesen hums at the crest.
	_fade_out_music()


func set_chapter3_mix(helicopter_level: float) -> void:
	_helicopter_intensity = clampf(helicopter_level, 0.0, 1.0)


func start_chapter4_ambience() -> void:
	_mode = "chapter4"
	_in_cave = false
	_step_surface = "earth"
	_target_ambient_gain = 0.78
	_fire_intensity = 0.14
	_helicopter_intensity = 0.0
	_stream_intensity = 0.0
	# Dry dusty wind across wire and canvas; no music, only the camp drum fire up close.
	_fade_out_music()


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
	player.volume_db = lerpf(STEP_WALK_DB, STEP_RUN_DB, run) + _rng.randf_range(-1.5, 1.0)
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
	player.volume_db = FOLEY_DB
	player.play()


## UI only (menus, dialogue choices). Things done in the world use play_foley().
func play_choice_chime() -> void:
	if _chime_player != null and _chime_player.stream != null:
		_chime_player.play()


func _process(delta: float) -> void:
	_master_ambient_gain = move_toward(_master_ambient_gain, _target_ambient_gain, delta * 0.45)

	for track: MusicTrack in _music.values():
		if not track.player.playing:
			continue
		track.base_db = move_toward(track.base_db, track.target_db, delta * 10.0)
		track.player.volume_db = track.base_db
		if not track.active and track.base_db <= MUSIC_FADE_STOP_DB:
			track.player.stop()

	_mix_beds(delta)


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
		"chapter3":
			# Rain belongs to the cloud. Under the sky they waited for there is only the wind.
			if GameState.chapter2_choice == "wait_neighbors":
				return {"wind": 1.0, "rotor": _helicopter_intensity * 0.7}
			return {"wind": 0.92, "rain": 0.95, "rotor": _helicopter_intensity * 0.7}
		"chapter4":
			return {"wind_soft": 0.85, "wind": 0.25, "fire": _fire_intensity * 0.22}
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
			if _web_audio_unlocked and not bed.playing:
				if OS.has_feature("web"):
					bed.play()
				else:
					bed.play(randf() * bed.stream.get_length())
		elif bed.playing:
			bed.stop()
