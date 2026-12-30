extends PanelContainer

const TitleTheme := preload("res://view/title_theme.gd")
const TEAM_COLOR := Color("#91ddff")
const LOG_LIMIT := 80

signal sent(message: String, team: bool)

var entry := LineEdit.new()
var channel := Button.new()
var history := RichTextLabel.new()
var editing := false
var team := true
var _composer := HBoxContainer.new()
var _lobby := false
var _timeout: Timer
var _lines := 0


func configure(lobby: bool) -> void:
	_lobby = lobby
	theme = TitleTheme.theme()
	add_theme_stylebox_override("panel", TitleTheme.panel(9) if lobby else StyleBoxEmpty.new())
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	history.size_flags_vertical = Control.SIZE_EXPAND_FILL
	history.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	history.scroll_following = true
	history.add_theme_font_size_override("normal_font_size", 15)
	history.add_theme_constant_override("line_separation", 4)
	history.add_theme_color_override("default_color", Color("#fff1d9"))
	column.add_child(history)
	column.add_child(_composer)
	channel.custom_minimum_size = Vector2(114, 35)
	channel.tooltip_text = "Переключить между командным и общим чатом"
	channel.focus_mode = Control.FOCUS_NONE
	channel.pressed.connect(func() -> void: _set_team(not team))
	channel.visible = not lobby
	_composer.add_child(channel)
	entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entry.max_length = 180
	entry.placeholder_text = "Сообщение в лобби…" if lobby else "Сообщение…"
	entry.keep_editing_on_text_submit = true
	entry.text_submitted.connect(func(_value: String) -> void: submit())
	_composer.add_child(entry)
	var send := Button.new()
	send.text = "Отправить"
	send.focus_mode = Control.FOCUS_NONE
	send.custom_minimum_size.y = 35
	send.pressed.connect(submit)
	_composer.add_child(send)
	team = not lobby
	if not lobby:
		history.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		history.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		history.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.01, 0.94))
		history.add_theme_constant_override("outline_size", 5)
		history.add_theme_color_override("shadow_color", Color(0, 0, 0, 0.9))
		history.add_theme_constant_override("shadow_offset_y", 2)
		var input_bg := StyleBoxFlat.new()
		input_bg.bg_color = Color(0.05, 0.035, 0.02, 0.48)
		input_bg.border_color = Color("#dcb378")
		input_bg.border_width_bottom = 1
		input_bg.content_margin_left = 6
		input_bg.content_margin_right = 6
		entry.add_theme_stylebox_override("normal", input_bg)
		entry.add_theme_stylebox_override("focus", input_bg)
		entry.add_theme_constant_override("outline_size", 3)
		entry.add_theme_color_override("font_outline_color", Color.BLACK)
		_timeout = Timer.new()
		_timeout.one_shot = true
		_timeout.timeout.connect(hide)
		add_child(_timeout)
		history.get_v_scroll_bar().changed.connect(_follow_latest, CONNECT_DEFERRED)
		get_viewport().size_changed.connect(_fit)
		get_node("/root/PlayerSettings").changed.connect(_fit)
		hide()


func _fit() -> void:
	var screen := get_viewport_rect().size
	var values: Dictionary = get_node("/root/PlayerSettings").values
	history.add_theme_font_size_override("normal_font_size", values.chat_font)
	entry.add_theme_font_size_override("font_size", values.chat_font)
	history.scroll_active = editing
	var scale_factor := minf(screen.x / 2172.0, screen.y / 1200.0)
	var left := 120 * scale_factor + 10
	var bottom := screen.y - 465 * scale_factor - 12
	var width := clampf(screen.x * values.chat_width * 0.01, 368, screen.x - left - 12)
	var height := minf(bottom - 64, screen.y * values.chat_height * 0.01)
	size = Vector2(width, height if editing else height * 0.55)
	position = Vector2(left, bottom - size.y)


func _set_team(value: bool) -> void:
	team = value
	channel.text = "Команда" if team else "Все"
	channel.add_theme_color_override("font_color", TEAM_COLOR if team else TitleTheme.GOLD)
	entry.grab_focus()


func _follow_latest() -> void:
	# Wrapping can change the scroll range after the chat is resized.
	if not editing and visible:
		var bar := history.get_v_scroll_bar()
		bar.value = bar.max_value


func open_chat() -> void:
	_timeout.stop()
	editing = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	history.mouse_filter = Control.MOUSE_FILTER_STOP
	_composer.show()
	show()
	_fit()
	_set_team(true)
	history.scroll_to_line(maxi(0, history.get_line_count() - 1))


func close_chat() -> void:
	editing = false
	entry.clear()
	entry.release_focus()
	_composer.hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	history.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func reset() -> void:
	history.clear()
	_lines = 0
	entry.clear()
	if not _lobby:
		close_chat()


func submit() -> void:
	var message := entry.text.strip_escapes().strip_edges()
	entry.clear()
	if _lobby:
		entry.grab_focus()
	else:
		close_chat()
	if not message.is_empty():
		sent.emit(message, team)


func receive(author: String, message: String, private_team: bool) -> void:
	if _lines == LOG_LIMIT:
		history.remove_paragraph(0)
	else:
		_lines += 1
	if _lines > 1:
		history.newline()
	history.push_color(TEAM_COLOR if private_team else TitleTheme.GOLD)
	if not _lobby:
		history.add_text(tr("[Команда] ") if private_team else tr("[Все] "))
	history.add_text(author + "   ")
	history.pop()
	history.add_text(message)
	if not _lobby and not editing:
		close_chat()
		show()
		_fit()
		_timeout.start(7.0)
		_follow_latest()
