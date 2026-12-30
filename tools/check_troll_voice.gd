extends SceneTree

const Voice := preload("res://view/troll_voice.gd")
const State := preload("res://simulation/match_state.gd")
const SEED := 817
var errors := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		errors += 1


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	load("res://view/building_warmup.gd")._ready_for_play = true
	var scene = load("res://view/match.tscn").instantiate()
	scene.map_seed = SEED
	scene.starting_player = 1
	scene.extra_humans = 1
	root.add_child(scene)
	scene.set_process(false)
	scene.camera.set_process(false)
	var state: State = scene.simulation
	var voice: Voice = scene.troll_voice
	var initial_volume: float = scene.preferences.values.voice
	scene.preferences.values.voice = 1.0
	scene._apply_settings()
	scene.camera.set_focus(Vector2(8, 8))
	state.preparation_ticks = 2
	for id in [1,3]:
		var builder = state.units[id]
		builder.anchor = state.terrain.sites[id].camp
		builder.position = builder.center(builder.anchor)
	state.step()
	_check(not voice.playing, "Silent during preparation")
	state.step()
	_check(voice.playing and voice.stream == Voice.HUNT, "Human hears hunt start")
	var cell: Vector2i = state.units[2].anchor + Vector2i(-5, 0)
	state._add_building(cell, "gate", 1)
	state.step()
	state.step()
	_check(voice._pending == [Voice.FOUND[SEED % Voice.FOUND.size()]], "Base discovery plays once")
	state.resolve_unit_attack(1, {"cell":state.hunter_camp}, 25.0, "infantry")
	_check(voice._pending.back() in Voice.CAMP and scene.notices._entries.is_empty(), "Global voice, private camp marker")
	state._hit_elf(3, 500.0)
	_check(voice.stream == Voice.HUNT and voice._pending.size() == 3 and voice._pending.back() in Voice.KILLS,
		"Uninvolved player hears the kill without cutting off other lines")
	scene.preferences.values.voice = 0.0
	scene._apply_settings()
	state.hunter_killed_player.emit(1)
	_check(not voice.playing and voice._pending.is_empty(), "Muted voices stay silent")
	scene.preferences.values.voice = 1.0
	scene._apply_settings()
	state.hunter_killed_player.emit(1)
	_check(voice.playing and voice.stream == Voice.KILLS[(SEED + 2) % Voice.KILLS.size()], "Rotation continues while muted")
	scene.preferences.values.voice = initial_volume
	scene.queue_free()
	await process_frame
	_check_resume()
	await process_frame
	print("Troll voice errors: ", errors)
	quit(1 if errors else 0)


func _check_resume() -> void:
	var session := root.get_node("LanSession")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prototype.json"))
	var state := State.new(data, 0, SEED)
	state.preparation_ticks = 1
	var voice := Voice.new()
	root.add_child(voice)
	voice.configure(SEED, state, session)
	session.state = state
	session.reconnecting = true
	session._resume(4, [], session.access.cursor)
	_check(not session.reconnecting and state.tick == 4, "Replay reached current tick")
	_check(not voice.playing and voice._pending.is_empty(), "No stale announcements on reconnect")
	state.step()
	state.camp_under_attack.emit()
	_check(voice.playing and voice.stream in Voice.CAMP, "Live alerts resume")
	session.state = null
	voice.queue_free()

