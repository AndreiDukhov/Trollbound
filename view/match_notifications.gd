extends VBoxContainer

const Menu := preload("res://view/human_menu.gd")
const Icon := preload("res://view/rts_icon.gd")
const ICONS := {"gate":"gate", "ally":"elf", "research":"research", "level":"hunter", "camp":"hunter_camp"}
const TITLES := {
	"gate":"Ваши ворота разрушены!", "ally":"Союзник погиб!",
	"research":"Исследование завершено!", "level":"Тролль достиг 10-го уровня!",
	"camp":"Лагерь атакуют!"
}
const LIMIT := 3
var last_point := Vector2.INF
var _entries: Array[Dictionary] = []
var _voice := AudioStreamPlayer.new()
var _clips := {}
var _pending: Array[String] = []
var _game


func configure(game) -> void:
	_game = game
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2(14, 88)
	size.x = 344
	add_theme_constant_override("separation", 5)
	add_child(_voice)
	# Narration is optional. Camp attacks already have their own troll lines.
	for kind: String in ["gate", "ally", "research", "level"]:
		var path := "res://audio/battle/notice-%s.mp3" % kind
		if ResourceLoader.exists(path):
			_clips[kind] = load(path)
	game.simulation.battle_notice.connect(_receive)
	game.preferences.changed.connect(_refresh)
	_refresh()


func clear() -> void:
	last_point = Vector2.INF
	_voice.stop()
	_pending.clear()
	while not _entries.is_empty():
		_remove(0)


func _remove(index: int) -> void:
	var button: Button = _entries[index].button
	_entries.remove_at(index)
	remove_child(button)
	button.queue_free()


func _receive(kind: String, player: int, point: Vector2, detail: String) -> void:
	var hunter_team: bool = _game.active_player == 2 or _game.simulation.warband.leaders.has(_game.active_player)
	if hunter_team != (detail == "wolf") or (not hunter_team and _game.simulation.units[_game.active_player].health <= 0.0):
		return
	if kind == "ally":
		if player == _game.active_player:
			return
	elif player != _game.active_player:
		return
	post(kind, point, detail, player)


func post(kind: String, point: Vector2, detail := "", player := 0) -> void:
	if point.is_finite():
		last_point = point
	if _entries.size() == LIMIT:
		_remove(0)
	var button := Button.new()
	button.custom_minimum_size = Vector2(344, 53)
	button.focus_mode = Control.FOCUS_NONE
	Menu.button(button)
	if point.is_finite():
		button.pressed.connect(focus.bind(point))
	else:
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(button)
	move_child(button, 0)
	var icon := Icon.new()
	icon.position = Vector2(7, 6)
	icon.size = Vector2(41, 41)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mark: String = "study:" + detail if kind == "research" else ICONS[kind]
	icon.show_mark("wolf" if detail == "wolf" else mark)
	button.add_child(icon)
	var title := _line(button, 6, 15, Color("#ffb099") if kind in ["gate", "ally", "camp"] else Color("#ffdd90"))
	title.text = TITLES[kind]
	var subtitle := _line(button, 27, 13, Color("#ede2cd"))
	_entries.append({"button": button, "text": subtitle, "kind": kind, "detail": detail,
		"player": player, "point": point, "remaining": 6.5})
	_refresh()
	if _clips.has(kind) and _voice.volume_linear > 0.0 and not _pending.has(kind):
		_pending.append(kind)


func _line(parent: Button, y: int, pixels: int, tint: Color) -> Label:
	var label := Label.new()
	label.position = Vector2(55, y)
	label.size = Vector2(281, 20)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", tint)
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(label)
	return label


func _refresh() -> void:
	_voice.volume_linear = float(_game.preferences.values.voice) * 0.65
	if _voice.volume_linear <= 0.0:
		_voice.stop()
		_pending.clear()
	var key: String = _game.preferences.binding_label("last_event")
	for entry in _entries:
		var caption := ""
		if entry.kind == "research":
			caption = tr(_game.simulation.content.research[entry.detail].name)
		if entry.kind == "ally":
			var id: Variant = _game.lan.seats.find_key(entry.player) if _game.online_match else null
			caption = _game.lan.display_name(id) if id != null else tr("Игрок %d") % entry.player
		if entry.point.is_finite():
			if not caption.is_empty():
				caption += "   ·   "
			caption += tr("Показать на карте") if entry.point != last_point else tr("%s · показать на карте") % key
		else:
			caption = tr("Местоположение скрыто туманом войны")
		entry.text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		entry.text.text = caption


func focus(point: Vector2) -> void:
	if point.is_finite() and not _game.camera.controls_locked and not _game._hunter_blind():
		_game.camera.dragging = false
		_game.camera.set_focus(point)


func _process(delta: float) -> void:
	if _entries.is_empty():
		_pending.clear()
		return
	if not _pending.is_empty() and not _voice.playing and not _game.builder_voice.playing and not _game.troll_voice.playing:
		_voice.stream = _clips[_pending.pop_front()]
		_voice.play()
	for i in range(_entries.size() - 1, -1, -1):
		var entry := _entries[i]
		entry.remaining -= delta
		if entry.remaining <= 0.0:
			_remove(i)
		else:
			entry.button.modulate.a = minf(1.0, entry.remaining / 0.65)
