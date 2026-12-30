extends AudioStreamPlayer

# ElevenLabs SFX · 0UTl8UHZUwHETZfxupkU and BNRXI6fMJJ7XYx3EleCy
const WIND := preload("res://audio/world/woodland-breeze.mp3")
const BIRD := preload("res://audio/world/distant-bird.mp3")
var _call := AudioStreamPlayer.new()
var _random := RandomNumberGenerator.new()
var _next_call := 0.0
var _gain := 0.0
var _fade := 0.0


func _ready() -> void:
	stream = WIND
	add_child(_call)
	_next_call = _random.randf_range(8.0, 18.0)
	set_process(false)


func set_level(level: float) -> void:
	_gain = clampf(level, 0.0, 1.0)
	if is_zero_approx(_gain):
		stop()
		_call.stop()
		_fade = 0.0
		set_process(false)
		return
	# Source levels are -49 dB RMS (wind) and -23 dB peak (bird).
	volume_linear = 3.2 * _gain * _fade
	_call.volume_linear = _gain
	if not playing:
		play(_random.randf_range(0.0, WIND.get_length() * 0.8))
		set_process(true)


func _process(delta: float) -> void:
	if _fade < 1.0:
		_fade = minf(1.0, _fade + delta * 0.5)
		volume_linear = 3.2 * _gain * _fade
	_next_call -= delta
	if _next_call <= 0.0:
		_next_call = _random.randf_range(26.0, 54.0)
		_call.stream = BIRD
		_call.pitch_scale = _random.randf_range(0.89, 1.09)
		_call.play()
