extends Node

## Atmospheric audio & music manager for "no friends but the mountains".
## Plays the generated Maqam Kurd theme (Duduk/Shimshal + Tanbur) in the Main Menu
## and softly in Chapter I, layered with procedural wind, rushing mountain river,
## fire crackle, helicopter rotor pulse, and gravel footsteps.

const THEME_MUSIC_PATH: String = "res://assets/audio/theme_maqam_kurd.wav"

var _music_player: AudioStreamPlayer
var _music_target_db: float = -40.0
var _music_active: bool = false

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

var _mode: String = "menu" # "menu", "prologue", "chapter1"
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

	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MaqamKurdMusic"
	_music_player.volume_db = -36.0
	_music_player.finished.connect(_on_music_finished)
	add_child(_music_player)

	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.name = "AmbientGenerator"
	var amb_gen := AudioStreamGenerator.new()
	amb_gen.mix_rate = _sample_rate
	amb_gen.buffer_length = 0.25
	_ambient_player.stream = amb_gen
	_ambient_player.volume_db = -8.0
	add_child(_ambient_player)

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "SfxGenerator"
	var sfx_gen := AudioStreamGenerator.new()
	sfx_gen.mix_rate = _sample_rate
	sfx_gen.buffer_length = 0.15
	_sfx_player.stream = sfx_gen
	_sfx_player.volume_db = -10.0
	add_child(_sfx_player)


func _ensure_music_loaded() -> bool:
	if _music_player.stream != null:
		return true
	if ResourceLoader.exists(THEME_MUSIC_PATH):
		var stream := load(THEME_MUSIC_PATH) as AudioStream
		if stream != null:
			_music_player.stream = stream
			return true
	return false


func _on_music_finished() -> void:
	if _music_active and _music_player.stream != null:
		_music_player.play()


func _ensure_players_running() -> void:
	if not _ambient_player.playing:
		_ambient_player.play()
		_ambient_playback = _ambient_player.get_stream_playback() as AudioStreamGeneratorPlayback
	if not _sfx_player.playing:
		_sfx_player.play()
		_sfx_playback = _sfx_player.get_stream_playback() as AudioStreamGeneratorPlayback


func start_menu_music() -> void:
	_mode = "menu"
	_target_ambient_gain = 0.25
	_stream_intensity = 0.0
	_fire_intensity = 0.0
	_helicopter_intensity = 0.0
	_ensure_players_running()
	if _ensure_music_loaded():
		_music_active = true
		_music_target_db = -4.5
		if not _music_player.playing:
			_music_player.volume_db = -26.0
			_music_player.play()


func start_prologue_ambience() -> void:
	_mode = "prologue"
	_target_ambient_gain = 1.0
	_fire_intensity = 0.55
	_helicopter_intensity = 0.45
	_stream_intensity = 0.0
	_music_target_db = -38.0
	_music_active = false
	_ensure_players_running()


func start_chapter1_ambience() -> void:
	_mode = "chapter1"
	_target_ambient_gain = 1.0
	_fire_intensity = 0.08
	_helicopter_intensity = 0.0
	_stream_intensity = 0.72
	_ensure_players_running()
	# Keep Maqam Kurd theme softly underscoring the high alpine dawn
	if _ensure_music_loaded():
		_music_active = true
		_music_target_db = -15.5
		if not _music_player.playing:
			_music_player.volume_db = -30.0
			_music_player.play()


func stop_ambience() -> void:
	_target_ambient_gain = 0.0
	_music_target_db = -40.0
	_music_active = false


func set_prologue_mix(fire_level: float, helicopter_level: float) -> void:
	_fire_intensity = clampf(fire_level, 0.0, 1.0)
	_helicopter_intensity = clampf(helicopter_level, 0.0, 1.0)


func set_chapter1_mix(fire_level: float, stream_level: float) -> void:
	_fire_intensity = clampf(fire_level, 0.0, 1.0)
	_stream_intensity = clampf(stream_level, 0.0, 1.0)


func play_footstep() -> void:
	_step_samples_left = int(_sample_rate * 0.075)


func play_choice_chime() -> void:
	_chime_samples_left = int(_sample_rate * 0.30)
	_chime_phase = 0.0


func _process(delta: float) -> void:
	_master_ambient_gain = move_toward(_master_ambient_gain, _target_ambient_gain, delta * 0.55)
	if _music_player.playing:
		_music_player.volume_db = move_toward(_music_player.volume_db, _music_target_db, delta * 14.0)
		if not _music_active and _music_player.volume_db <= -35.0:
			_music_player.stop()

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
			var wind: float = _wind_lp * wind_swell * 0.35

			var rotor_env: float = pow(0.5 + 0.5 * sin(_time * TAU * 6.4), 2.5)
			var heli_tone: float = sin(_time * TAU * 46.0) * 0.65 + sin(_time * TAU * 92.0) * 0.25
			_rumble_lp = lerpf(_rumble_lp, white, 0.008)
			var heli: float = (heli_tone * rotor_env * 0.24 + _rumble_lp * 0.32) * _helicopter_intensity

			var crackle: float = 0.0
			if _rng.randf() < 0.0022 * _fire_intensity:
				crackle = _rng.randf_range(-0.45, 0.45) * _fire_intensity

			sample = (wind + heli + crackle) * _master_ambient_gain
		elif _mode == "menu":
			_wind_lp = lerpf(_wind_lp, white, 0.015)
			var swell: float = 0.4 + 0.6 * sin(_time * 0.22)
			sample = _wind_lp * swell * 0.24 * _master_ambient_gain
		else:
			# High alpine Zagros wind + wide rushing snowmelt mountain river + campfire crackle
			_wind_lp = lerpf(_wind_lp, white, 0.018)
			var alpine_swell: float = 0.45 + 0.55 * sin(_time * 0.28)
			var wind: float = _wind_lp * alpine_swell * 0.26

			# Fuller cascading mountain river (low rumble + frothy mid-band rush)
			_stream_lp = lerpf(_stream_lp, white, 0.14)
			_river_bp = lerpf(_river_bp, white, 0.032)
			var rush_mod: float = 0.72 + 0.28 * sin(_time * 1.45 + sin(_time * 0.55))
			var river: float = ((_stream_lp - _wind_lp) * 0.30 + _river_bp * 0.22) * rush_mod * _stream_intensity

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
