extends Node

# ElevenLabs Music v2.5. Menu AhwTWrYhPIqJEnjhcAEQ, field aktdY2CfUyoTHQaqADFO.
# The siege loop is an orchestral edit of the menu recording (tools/edit_siege_loop.gd).
enum { MENU, FIELD, SIEGE }
const TRACKS := [
	preload("res://audio/music/menu.mp3"),
	preload("res://audio/music/field.mp3"),
	preload("res://audio/music/siege.wav"),
]
const GAIN := [.39, .21, .27]
const DANGER_SECONDS := 10
var _players: Array[AudioStreamPlayer] = []
var _mix := [0.0, 0.0, 0.0]
var _target := -1
var _level := 0.0
var _danger_until := -1
var _listener := 0
var _last_tick := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for track in TRACKS:
		var player := AudioStreamPlayer.new()
		player.stream = track
		player.volume_linear = 0.0
		add_child(player)
		_players.append(player)
	set_process(false)
	PlayerSettings.changed.connect(_sync_volume)
	_sync_volume()


func enter_menu() -> void:
	_change(MENU)


func begin_match() -> void:
	_listener = 0
	_last_tick = -1
	_danger_until = -1
	_change(FIELD)


func check_danger(state, player: int, leader: int, inactive: bool) -> void:
	# A resurrected wolf belongs to the troll but has its own human controller.
	var listener := -leader if leader != 0 else player
	if inactive or not state.winner.is_empty():
		listener = 0
	var tick: int = state.tick
	if listener != _listener or tick < _last_tick:
		_danger_until = -1
		_listener = listener
	elif _last_tick == tick:
		return
	_last_tick = tick
	if listener != 0:
		for key in state.alerts:
			var alert: Dictionary = state.alerts[key]
			if alert.kind != "attack":
				continue
			if leader != 0:
				if not key is String or key != "crew:%d" % leader:
					continue
			elif alert.owner != player:
				continue
			_danger_until = maxi(_danger_until, int(alert.from) + DANGER_SECONDS * state.ticks_per_second)
	_change(SIEGE if tick < _danger_until else FIELD)


func _change(track: int) -> void:
	if _target == track:
		return
	_target = track
	if _level > 0.0:
		_start_target()


func _start_target() -> void:
	var player := _players[_target]
	player.stream_paused = false
	if not player.playing:
		player.play()
	set_process(true)


func _sync_volume() -> void:
	_level = float(PlayerSettings.values.music)
	for i in _players.size():
		if _level <= 0.0:
			_players[i].stop()
			_players[i].stream_paused = false
			_mix[i] = 0.0
		_apply_gain(i)
	if _level <= 0.0:
		set_process(false)
	elif _target >= 0 and not _players[_target].playing:
		_start_target()


func _apply_gain(i: int) -> void:
	_players[i].volume_linear = _level * GAIN[i] * sin(_mix[i] * PI * .5)


func _process(delta: float) -> void:
	var duration := .72 if _target == SIEGE else 1.8
	var done := true
	for i in _players.size():
		var to := 1.0 if i == _target else 0.0
		_mix[i] = move_toward(_mix[i], to, delta / duration)
		_apply_gain(i)
		if _mix[i] != to:
			done = false
	if not done:
		return
	for i in _players.size():
		if i == _target:
			continue
		var player := _players[i]
		if i == FIELD and _target == SIEGE:
			# Resume the peaceful theme at the previous phrase after combat.
			player.stream_paused = true
		else:
			player.stop()
			player.stream_paused = false
	set_process(false)
