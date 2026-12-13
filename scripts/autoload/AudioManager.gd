extends Node

## Atmospheric audio & music manager for "no friends but the mountains".
## Respects live Master, Music, and Ambience/SFX volume sliders from GameState.

const THEME_MENU_PATH: String = "res://assets/audio/theme_maqam_kurd.wav"
const THEME_PROLOGUE_PATH: String = "res://assets/audio/theme_prologue_village.wav"
const AMBIENCE_BUS: String = "Ambience"
## Gentle low-pass on the procedural wind/river bed so it sits under the duduk instead of hissing.
const AMBIENCE_LOWPASS_HZ: float = 1900.0
const AMBIENT_BASE_DB: float = -11.0

var _menu_music: AudioStreamPlayer
var _menu_base_db: float = -42.0
var _menu_target_base_db: float = -42.0
var _menu_active: bool = false

var _prologue_music: AudioStreamPlayer
var _prologue_base_db: float = -42.0
var _prologue_target_base_db: float = -42.0
var _prologue_active: bool = false

var _ambient_player: AudioStreamPlayer
var _ambient_playback: AudioStreamGeneratorPlayback
var _sfx_player: AudioStreamPlayer
var _sfx_playback: AudioStreamGeneratorPlayback

var _sample_rate: float = 22050.0
var _time: float = 0.0
var _wind_lp: float = 0.0
var _rumble_lp: float = 0.0
var _stream_lp: float = 0.0
var _river_bp: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _mode: String = "menu"
var _fire_intensity: float = 0.55
var _helicopter_intensity: float = 0.45
var _stream_intensity: float = 0.0
var _master_ambient_gain: float = 0.0
var _target_ambient_gain: float = 0.0

var _step_samples_left: int = 0
var _step_lp: float = 0.0
var _chime_samples_left: int = 0
var _chime_phase: float = 0.0


func _ready() -> void:
	_rng.randomize()

	_menu_music = AudioStreamPlayer.new()
	_menu_music.name = "MaqamKurdMusic"
	_menu_music.volume_db = -42.0
	_menu_music.finished.connect(func() -> void:
		if _menu_active and _menu_music.stream != null:
			_menu_music.play()
	)
	add_child(_menu_music)

	_prologue_music = AudioStreamPlayer.new()
	_prologue_music.name = "PrologueLamentMusic"
	_prologue_music.volume_db = -42.0
	_prologue_music.finished.connect(func() -> void:
		if _prologue_active and _prologue_music.stream != null:
			_prologue_music.play()
	)
	add_child(_prologue_music)

	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.name = "AmbientGenerator"
	var amb_gen := AudioStreamGenerator.new()
	amb_gen.mix_rate = _sample_rate
	amb_gen.buffer_length = 0.25
	_ambient_player.stream = amb_gen
	_ambient_player.volume_db = AMBIENT_BASE_DB
	_ambient_player.bus = _ensure_ambience_bus()
	add_child(_ambient_player)

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "SfxGenerator"
	var sfx_gen := AudioStreamGenerator.new()
	sfx_gen.mix_rate = _sample_rate
	sfx_gen.buffer_length = 0.15
	_sfx_player.stream = sfx_gen
	_sfx_player.volume_db = -10.0
	add_child(_sfx_player)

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
	if _ambient_player != null:
		_ambient_player.volume_db = AMBIENT_BASE_DB + amb_off
	if _sfx_player != null:
		_sfx_player.volume_db = -10.0 + amb_off
	var mus_off: float = _music_offset_db()
	if _menu_music != null:
		_menu_music.volume_db = _menu_base_db + mus_off
	if _prologue_music != null:
		_prologue_music.volume_db = _prologue_base_db + mus_off


func _ensure_stream(player: AudioStreamPlayer, path: String) -> bool:
	if player.stream != null:
		return true
	if ResourceLoader.exists(path):
		var s := load(path) as AudioStream
		if s != null:
			player.stream = s
			return true
	return false


func _ensure_players_running() -> void:
	if not _ambient_player.playing:
		_ambient_player.play()
		_ambient_playback = _ambient_player.get_stream_playback() as AudioStreamGeneratorPlayback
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

	_prologue_active = false
	_prologue_target_base_db = -42.0
	if _ensure_stream(_menu_music, THEME_MENU_PATH):
		_menu_active = true
		_menu_target_base_db = -5.0
		if not _menu_music.playing:
			_menu_base_db = -28.0
			_menu_music.volume_db = _menu_base_db + _music_offset_db()
			_menu_music.play()


func start_prologue_ambience() -> void:
	_mode = "prologue"
	_target_ambient_gain = 0.92
	_fire_intensity = 0.55
	_helicopter_intensity = 0.40
	_stream_intensity = 0.0
	_ensure_players_running()

	_menu_active = false
	_menu_target_base_db = -42.0
	if _ensure_stream(_prologue_music, THEME_PROLOGUE_PATH):
		_prologue_active = true
		_prologue_target_base_db = -13.5
		if not _prologue_music.playing:
			_prologue_base_db = -32.0
			_prologue_music.volume_db = _prologue_base_db + _music_offset_db()
			_prologue_music.play()


func set_prologue_music_swell(db_level: float) -> void:
	if _prologue_active:
		_prologue_target_base_db = clampf(db_level, -24.0, -7.5)


func start_chapter1_ambience() -> void:
	_mode = "chapter1"
	_target_ambient_gain = 0.72
	_fire_intensity = 0.08
	_helicopter_intensity = 0.0
	_stream_intensity = 0.72
	_ensure_players_running()

	_prologue_active = false
	_prologue_target_base_db = -42.0
	if _ensure_stream(_menu_music, THEME_MENU_PATH):
		_menu_active = true
		_menu_target_base_db = -12.5
		if not _menu_music.playing:
			_menu_base_db = -32.0
			_menu_music.volume_db = _menu_base_db + _music_offset_db()
			_menu_music.play()


func stop_ambience() -> void:
	_target_ambient_gain = 0.0
	_menu_active = false
	_menu_target_base_db = -42.0
	_prologue_active = false
	_prologue_target_base_db = -42.0


func set_prologue_mix(fire_level: float, helicopter_level: float) -> void:
	_fire_intensity = clampf(fire_level, 0.0, 1.0)
	_helicopter_intensity = clampf(helicopter_level, 0.0, 1.0)


func set_chapter1_mix(fire_level: float, stream_level: float) -> void:
	_fire_intensity = clampf(fire_level, 0.0, 1.0)
	_stream_intensity = clampf(stream_level, 0.0, 1.0)


func start_chapter2_ambience() -> void:
	_mode = "prologue"
	_target_ambient_gain = 0.86
	_fire_intensity = 0.05
	_helicopter_intensity = 0.22
	_stream_intensity = 0.12
	_ensure_players_running()

	_menu_active = false
	_menu_target_base_db = -42.0
	if _ensure_stream(_prologue_music, THEME_PROLOGUE_PATH):
		_prologue_active = true
		_prologue_target_base_db = -14.5
		if not _prologue_music.playing:
			_prologue_base_db = -32.0
			_prologue_music.volume_db = _prologue_base_db + _music_offset_db()
			_prologue_music.play()


func set_chapter2_mix(fire_level: float, helicopter_level: float, in_cave: bool) -> void:
	_fire_intensity = clampf(fire_level, 0.0, 1.0)
	_helicopter_intensity = clampf(helicopter_level, 0.0, 1.0)
	_target_ambient_gain = 0.65 if in_cave else 0.88
	if in_cave:
		_prologue_active = false
		_prologue_target_base_db = -42.0
		if _ensure_stream(_menu_music, THEME_MENU_PATH):
			_menu_active = true
			_menu_target_base_db = -13.0
			if not _menu_music.playing:
				_menu_base_db = -30.0
				_menu_music.volume_db = _menu_base_db + _music_offset_db()
				_menu_music.play()


func play_footstep() -> void:
	_step_samples_left = int(_sample_rate * 0.075)


func play_choice_chime() -> void:
	_chime_samples_left = int(_sample_rate * 0.30)
	_chime_phase = 0.0


func _process(delta: float) -> void:
	_master_ambient_gain = move_toward(_master_ambient_gain, _target_ambient_gain, delta * 0.45)
	var mus_off: float = _music_offset_db()

	if _menu_music.playing:
		_menu_base_db = move_toward(_menu_base_db, _menu_target_base_db, delta * 10.0)
		_menu_music.volume_db = _menu_base_db + mus_off
		if not _menu_active and _menu_base_db <= -38.0:
			_menu_music.stop()

	if _prologue_music.playing:
		_prologue_base_db = move_toward(_prologue_base_db, _prologue_target_base_db, delta * 10.0)
		_prologue_music.volume_db = _prologue_base_db + mus_off
		if not _prologue_active and _prologue_base_db <= -38.0:
			_prologue_music.stop()

	if _ambient_playback != null and _master_ambient_gain > 0.001:
		_fill_ambient_buffer()
	if _sfx_playback != null:
		_fill_sfx_buffer()


func _fill_ambient_buffer() -> void:
	var frames_available: int = _ambient_playback.get_frames_available()
	var dt: float = 1.0 / _sample_rate
	for _i in range(frames_available):
		_time += dt
		var white: float = _rng.randf_range(-1.0, 1.0)
		var sample: float = 0.0

		if _mode == "prologue":
			_wind_lp = lerpf(_wind_lp, white, 0.025)
			var wind_swell: float = 0.55 + 0.45 * sin(_time * 0.42)
			var wind: float = _wind_lp * wind_swell * 0.32

			var rotor_env: float = pow(0.5 + 0.5 * sin(_time * TAU * 6.4), 2.5)
			var heli_tone: float = sin(_time * TAU * 46.0) * 0.65 + sin(_time * TAU * 92.0) * 0.25
			_rumble_lp = lerpf(_rumble_lp, white, 0.008)
			var heli: float = (heli_tone * rotor_env * 0.22 + _rumble_lp * 0.28) * _helicopter_intensity

			var crackle: float = 0.0
			if _rng.randf() < 0.0022 * _fire_intensity:
				crackle = _rng.randf_range(-0.42, 0.42) * _fire_intensity

			sample = (wind + heli + crackle) * _master_ambient_gain
		elif _mode == "menu":
			_wind_lp = lerpf(_wind_lp, white, 0.015)
			var swell: float = 0.4 + 0.6 * sin(_time * 0.22)
			sample = _wind_lp * swell * 0.22 * _master_ambient_gain
		else:
			_wind_lp = lerpf(_wind_lp, white, 0.014)
			var alpine_swell: float = 0.45 + 0.55 * sin(_time * 0.28)
			var wind: float = _wind_lp * alpine_swell * 0.22

			# Softer, darker river: lower pole on the upper band and less of it in the mix.
			_stream_lp = lerpf(_stream_lp, white, 0.09)
			_river_bp = lerpf(_river_bp, white, 0.028)
			var rush_mod: float = 0.78 + 0.22 * sin(_time * 1.45 + sin(_time * 0.55))
			var river: float = ((_stream_lp - _wind_lp) * 0.19 + _river_bp * 0.18) * rush_mod * _stream_intensity

			var crackle: float = 0.0
			if _rng.randf() < 0.0020 * _fire_intensity:
				crackle = _rng.randf_range(-0.44, 0.44) * _fire_intensity

			sample = (wind + river + crackle) * _master_ambient_gain

		sample = clampf(sample, -0.85, 0.85)
		_ambient_playback.push_frame(Vector2(sample, sample))


func _fill_sfx_buffer() -> void:
	var frames_available: int = _sfx_playback.get_frames_available()
	var dt: float = 1.0 / _sample_rate
	for _i in range(frames_available):
		var out: float = 0.0
		if _step_samples_left > 0:
			var env: float = float(_step_samples_left) / (_sample_rate * 0.075)
			var grit: float = _rng.randf_range(-1.0, 1.0)
			_step_lp = lerpf(_step_lp, grit, 0.18)
			out += _step_lp * env * 0.38
			_step_samples_left -= 1
		if _chime_samples_left > 0:
			var env_c: float = float(_chime_samples_left) / (_sample_rate * 0.30)
			_chime_phase += dt * TAU * 293.66
			out += sin(_chime_phase) * env_c * env_c * 0.22
			_chime_samples_left -= 1
		_sfx_playback.push_frame(Vector2(out, out))
