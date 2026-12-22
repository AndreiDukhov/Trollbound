extends AudioStreamPlayer

const MOVE := [
	preload("res://audio/battle/builder-move-1.wav"),
	preload("res://audio/battle/builder-move-2.wav"),
]
const BUILD := [
	preload("res://audio/battle/builder-build.wav"),
	preload("res://audio/battle/builder-yes.wav"),
]
const WOOD := preload("res://audio/battle/builder-wood.wav")
const REPAIR := preload("res://audio/battle/builder-repair.wav")
const DANGER := preload("res://audio/battle/builder-danger.wav")
const ALLY := preload("res://audio/battle/builder-ally.wav")

var _move_index := 0
var _build_index := 0
var _next_reply := 0
var _last_checked := -1
var _next_warning := 0
var _next_danger := 0
var _next_ally := 0


func acknowledge(order: String) -> bool:
	var now := Time.get_ticks_msec()
	if playing or now < _next_reply or volume_linear <= 0.0:
		return false
	match order:
		"move_to":
			stream = MOVE[_move_index]
			_move_index = (_move_index + 1) % MOVE.size()
		"build_structure", "place_wall", "build_camp", "build_gate", "build_tower":
			stream = BUILD[_build_index]
			_build_index = (_build_index + 1) % BUILD.size()
		"gather_wood":
			stream = WOOD
		"repair":
			stream = REPAIR
		_:
			return false
	_next_reply = now + 1800
	play()
	return true


func check_alerts(state, viewer: int, enabled: bool) -> void:
	var tick: int = state.tick
	var previous := _last_checked
	_last_checked = tick
	if not enabled or volume_linear <= 0.0:
		if playing:
			stop()
		return
	if previous == tick or tick < _next_warning:
		return
	var danger := false
	var ally := false
	for alert: Dictionary in state.alerts.values():
		if alert["kind"] != "attack" or int(alert["from"]) <= previous or not state.alert_visible(alert, viewer):
			continue
		if alert["owner"] == viewer:
			danger = true
		elif int(alert["owner"]) > 0:
			ally = true
	if danger and tick >= _next_danger:
		stream = DANGER
		_next_danger = tick + 14 * state.ticks_per_second
	elif ally and tick >= _next_ally:
		stream = ALLY
		_next_ally = tick + 18 * state.ticks_per_second
	else:
		return
	_next_warning = tick + 5 * state.ticks_per_second
	_next_reply = Time.get_ticks_msec() + 2400
	play()
