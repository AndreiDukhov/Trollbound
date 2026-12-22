extends AudioStreamPlayer

# Keep the delayed stone impact playing across menu and scene transitions.
const GAIN := 0.15


func _ready() -> void:
	stream = load("res://audio/menu-stone.wav")
	max_polyphony = 2
	process_mode = Node.PROCESS_MODE_ALWAYS
	PlayerSettings.changed.connect(_sync_volume)
	_sync_volume()


func _sync_volume() -> void:
	volume_linear = GAIN * float(PlayerSettings.values["interface"])
	if volume_linear <= 0.0:
		stop()


func bind_menu(panel: Node) -> void:
	for button: BaseButton in panel.find_children("*", "BaseButton", true, false):
		if not button.button_down.is_connected(click):
			button.button_down.connect(click)


func click() -> void:
	if volume_linear > 0.0 and not AudioServer.is_bus_mute(0):
		play()
