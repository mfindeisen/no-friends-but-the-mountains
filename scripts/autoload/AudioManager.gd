extends Node

## Atmospheric audio manager for "no friends but the mountains".
## Synthesizes distinct soundscapes for Act 0 (fire, night wind, helicopter rotor pulse)
## and Act I (cold alpine wind, mountain stream babble, subdued duduk-like drone, campfire crackle).

var _ambient_player: AudioStreamPlayer
var _ambient_playback: AudioStreamGeneratorPlayback
var _sfx_player: AudioStreamPlayer
var _sfx_playback: AudioStreamGeneratorPlayback

var _sample_rate: float = 22050.0
var _time: float = 0.0
var _wind_lp: float = 0.0
var _rumble_lp: float = 0.0
var _stream_lp: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _mode: String = "prologue" # "prologue" or "chapter1"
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


func _ensure_players_running() -> void:
	if not _ambient_player.playing:
		_ambient_player.play()
		_ambient_playback = _ambient_player.get_stream_playback() as AudioStreamGeneratorPlayback
	if not _sfx_player.playing:
		_sfx_player.play()
		_sfx_playback = _sfx_player.get_stream_playback() as AudioStreamGeneratorPlayback


func start_prologue_ambience() -> void:
	_mode = "prologue"
	_target_ambient_gain = 1.0
	_fire_intensity = 0.55
	_helicopter_intensity = 0.45
	_stream_intensity = 0.0
	_ensure_players_running()


func start_chapter1_ambience() -> void:
	_mode = "chapter1"
	_target_ambient_gain = 1.0
	_fire_intensity = 0.08
	_helicopter_intensity = 0.0
	_stream_intensity = 0.45
	_ensure_players_running()


func stop_ambience() -> void:
	_target_ambient_gain = 0.0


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
		else:
			# Cold alpine dawn wind across Zagros limestone
			_wind_lp = lerpf(_wind_lp, white, 0.018)
			var alpine_swell: float = 0.45 + 0.55 * sin(_time * 0.28)
			var wind: float = _wind_lp * alpine_swell * 0.30

			# Mountain stream gentle babble
			_stream_lp = lerpf(_stream_lp, white, 0.11)
			var babble_mod: float = 0.65 + 0.35 * sin(_time * 2.1 + sin(_time * 0.7))
			var stream: float = (_stream_lp - _wind_lp) * babble_mod * 0.22 * _stream_intensity

			# Very quiet subdued duduk-like fifth drone (D3 146.83 Hz + A3 220 Hz)
			var drone_swell: float = 0.5 + 0.5 * sin(_time * 0.16)
			var drone: float = (sin(_time * TAU * 146.83) * 0.045 + sin(_time * TAU * 220.0) * 0.022) * drone_swell

			# Campfire crackle (grows warm when fire is restored)
			var crackle: float = 0.0
			if _rng.randf() < 0.0018 * _fire_intensity:
				crackle = _rng.randf_range(-0.42, 0.42) * _fire_intensity

			sample = (wind + stream + drone + crackle) * _master_ambient_gain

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
