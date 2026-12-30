extends AudioStreamPlayer

const HUNT := preload("res://audio/battle/troll-hunt.wav")
const CAMP := [
	preload("res://audio/battle/troll-camp-1.mp3"),
	preload("res://audio/battle/troll-camp-2.mp3"),
	preload("res://audio/battle/troll-camp-3.mp3"),
]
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
var _known_bases := {}
var _announced := false
var _session: Node
var _next_found := 0
var _next_kill := 0
var _next_camp := 0
var _pending: Array[AudioStream] = []


func _ready() -> void:
	finished.connect(_play_next)


func configure(map_seed: int, state, session: Node = null) -> void:
	_session = session
	_next_found = posmod(map_seed, FOUND.size())
	_next_kill = posmod(map_seed, KILLS.size())
	_next_camp = posmod(map_seed, CAMP.size())
	# All listeners, including spectators, follow the same simulation events.
	state.hunt_tick.connect(_on_hunt_tick)
	state.hunter_killed_player.connect(_on_kill.unbind(1))
	state.camp_under_attack.connect(_warn_camp)


func silence() -> void:
	stop()
	_pending.clear()


func _enqueue(line: AudioStream) -> void:
	# Advance the rotation even while muted or replaying missed LAN ticks.
	if volume_linear <= 0.0 or (_session != null and _session.reconnecting):
		return
	_pending.append(line)
	if not playing:
		_play_next()


func _on_hunt_tick(state) -> void:
	if not _announced:
		_announced = true
		_enqueue(HUNT)
	if state.units[2].health <= 0.0:
		return
	# Meeting a builder in the field does not reveal where their base is.
	var found := false
	var window: int = 5 * state.ticks_per_second
	for id: int in state.units:
		if id == 2 or _met.has(id) or state.disconnected.has(id) or state.units[id].health <= 0.0:
			continue
		if state.hunter_sees_elf(id) and state.hunter_sight.hunter_sees_directly(state.units[id].position):
			_met[id] = state.tick
			if state.tick - int(_known_bases.get(id, -window)) >= window:
				found = true
	# Use the same live visibility as the map, including contact with a closed
	# gate. A remembered building or a lone length of wall is not a discovery.
	for anchor: Vector2i in state.structures:
		var building: Dictionary = state.structures[anchor]
		var owner: int = building.owner
		if owner <= 0 or owner == 2 or _known_bases.has(owner) or state.disconnected.has(owner):
			continue
		if building.kind == "wall" or building.health <= 0.0:
			continue
		if state.hunter_can_see(state.hunter_building_point(anchor, building.kind)):
			_known_bases[owner] = state.tick
			if state.tick - int(_met.get(owner, -window)) >= window:
				found = true
	if found:
		_enqueue(FOUND[_next_found])
		_next_found = (_next_found + 1) % FOUND.size()


func _warn_camp() -> void:
	_enqueue(CAMP[_next_camp])
	_next_camp = (_next_camp + 1) % CAMP.size()


func _on_kill() -> void:
	_enqueue(KILLS[_next_kill])
	_next_kill = (_next_kill + 1) % KILLS.size()


func _play_next() -> void:
	if not _pending.is_empty():
		stream = _pending.pop_front()
		play()
