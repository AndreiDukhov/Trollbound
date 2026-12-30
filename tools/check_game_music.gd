# godot --headless --path . --script res://tools/check_game_music.gd
extends SceneTree

var errors := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		errors += 1


func _run() -> void:
	var music = root.get_node("GameMusic")
	var prefs = root.get_node("PlayerSettings")
	prefs.update("music", .5)
	for player: AudioStreamPlayer in music._players:
		var audio := player.stream
		var looped: bool = audio.loop if audio is AudioStreamMP3 else audio.loop_mode == AudioStreamWAV.LOOP_FORWARD
		_check(looped and audio.get_length() > 45, "Bad recording or loop " + audio.resource_path)
		var play := audio.instantiate_playback()
		play.start(audio.get_length() - .05)
		play.mix_audio(1.0, 12000)
		_check(play.is_playing(), "Failed to loop " + audio.resource_path)
		play.stop()
	var menu = load("res://view/menu.tscn").instantiate()
	root.add_child(menu)
	music._process(2)
	_check(music._players[music.MENU].playing, "No title music")
	menu.get_node("Front/Inset/Content/Settings").pressed.emit()
	var slider: HSlider
	for child in menu.get_children():
		if child.get_script() == preload("res://view/settings_panel.gd"):
			slider = child.fields.music
	var old_gain: float = music._players[music.MENU].volume_linear
	if slider != null:
		slider.value = .25
	_check(is_equal_approx(music._players[music.MENU].volume_linear, old_gain*.5), "Music volume slider")
	menu.queue_free()
	await process_frame
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/prototype.json"))
	var state = load("res://simulation/match_state.gd").new(data,0,817,"small",1)
	var site: Vector2i = state.terrain.sites[0].gate
	music.begin_match()
	music._process(2)
	_check(music._players[music.FIELD].playing and not music._players[music.MENU].playing, "Match fade")
	state.tick = state.preparation_ticks + 10
	state._attack_alert("unit:3", Vector2.ZERO, 3)
	state.alerts["ping:1"] = {"kind": "ping", "owner": 1}
	music.check_danger(state, 1, 0, false)
	_check(music._target == music.FIELD, "Ally or ping triggered danger")
	state.tick += 1
	state._attack_alert(site, Vector2(site), 1)
	music.check_danger(state, 1, 0, false)
	music._process(.34)
	_check(music._players[music.FIELD].volume_linear > 0 and music._players[music.SIEGE].volume_linear > 0, "Crossfade")
	music._process(1)
	_check(music._players[music.SIEGE].playing and music._players[music.FIELD].stream_paused, "Battle transition")
	state.tick += state.ticks_per_second * 6
	state._attack_alert("crew:123", Vector2.ZERO, 1)
	music.check_danger(state, 1, 0, false)
	state.alerts.clear()
	state.tick += state.ticks_per_second * 6
	music.check_danger(state, 1, 0, false)
	_check(music._target == music.SIEGE, "Repeated hits should extend danger")
	state.tick += state.ticks_per_second * 4
	music.check_danger(state, 1, 0, false)
	music._process(2)
	_check(music._players[music.FIELD].playing and not music._players[music.FIELD].stream_paused, "Return to field")
	state._attack_alert(site, Vector2(site), 2)
	music.check_danger(state, 2, 0, false)
	_check(music._target == music.SIEGE, "Camp under attack")
	music.check_danger(state, 2, 0, true)
	_check(music._target == music.FIELD, "Spectator or blackout")
	music.check_danger(state, 3, 300, false)
	_check(music._target == music.FIELD, "Leader reacted to unrelated damage")
	state.tick += 1
	state._attack_alert("crew:300", Vector2.ZERO, 2)
	music.check_danger(state, 3, 300, false)
	_check(music._target == music.SIEGE, "Wolf leader hit")
	prefs.update("music", 0.0)
	for player: AudioStreamPlayer in music._players:
		_check(not player.playing, "Mute")
	prefs.update("music", .45)
	music._process(2)
	_check(music._players[music.SIEGE].playing, "Unmute")
	music.enter_menu()
	music._process(2)
	_check(music._players[music.MENU].playing and not music._players[music.SIEGE].playing, "Return to menu")
	prefs.update("music", 0.0)
	await create_timer(.85).timeout
	print("Score test errors ", errors)
	quit(1 if errors else 0)
