extends AudioStreamPlayer

const HUNT := preload("res://audio/battle/troll-hunt.wav")
const FOUND := [
	preload("res://audio/battle/troll-found-1.wav"),
	preload("res://audio/battle/troll-found-2.wav"),
]
const KILLS := [
	preload("res://audio/battle/troll-kill-1.wav"),
	preload("res://audio/battle/troll-kill-2.wav"),
	preload("res://audio/battle/troll-kill-3.wav"),
]

var _met := {}
var _checked_tick := -1
var _next_found := 0
var _next_kill := 0
var _pending_kills: Array[AudioStream] = []


func _ready() -> void:
	finished.connect(_play_next_kill)


func configure(map_seed: int) -> void:
	_next_found = posmod(map_seed, FOUND.size())
	_next_kill = posmod(map_seed, KILLS.size())


func silence() -> void:
	stop()
	_pending_kills.clear()


func start_hunt() -> void:
	if volume_linear > 0.0 and not playing:
		stream = HUNT
		play()


func check_encounters(state) -> void:
	if state.tick == _checked_tick or not state.hunt_started() or not state.winner.is_empty():
		return
	_checked_tick = state.tick
	if state.units[2].health <= 0.0 or playing:
		return
	# One greeting for a group entering the troll's own sight together.
	var found := false
	for id: int in state.units:
		if id == 2 or _met.has(id) or state.disconnected.has(id) or state.units[id].health <= 0.0:
			continue
		if state.hunter_sees_elf(id) and state.hunter_sight.hunter_sees_directly(state.units[id].position):
			_met[id] = true
			found = true
	if found and volume_linear > 0.0:
		stream = FOUND[_next_found]
		_next_found = (_next_found + 1) % FOUND.size()
		play()


func on_kill(victim: int, listener: int) -> void:
	# Advance on every peer, including muted clients and uninvolved players.
	var line: AudioStream = KILLS[_next_kill]
	_next_kill = (_next_kill + 1) % KILLS.size()
	if (listener != 2 and listener != victim) or volume_linear <= 0.0:
		return
	_pending_kills.append(line)
	if not playing or stream in FOUND:
		_play_next_kill()


func _play_next_kill() -> void:
	if not _pending_kills.is_empty():
		stream = _pending_kills.pop_front()
		play()
