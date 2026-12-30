extends CenterContainer

const RtsIcon := preload("res://view/rts_icon.gd")
const StoneSkin := preload("res://view/stone_skin.gd")
const PlayerColors := preload("res://data/player_colors.gd")
const TitleTheme := preload("res://view/title_theme.gd")

signal confirmed(role: String, map_id: String, color_id: String)
signal cancelled()
signal options_requested(peer_id: int)
signal history_requested
var _options := Button.new()
var _summary := Label.new()
var _rules_updated := false

var networked := false
var _latency := {}
var test_mode := CheckBox.new()
var _color_options: OptionButton
var _submitted := false
var _roles := ButtonGroup.new()
var _maps := ButtonGroup.new()
var _choices: Array[Button] = []
var _votes: Dictionary = {}
var _title: Label
var _vote_heading: Label
var _status: Label
var _confirm: Button
var _back: Button
var chat := preload("res://view/chat_panel.gd").new()
var _left := VBoxContainer.new()
var _roster := VBoxContainer.new()
var _people := Label.new()
var _room := HBoxContainer.new()
var _room_name := Label.new()
var _port := Label.new()
var _content := VBoxContainer.new()
var _lan: Node


func configure(presets: Dictionary) -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 510.0
	panel.add_theme_stylebox_override("panel", TitleTheme.panel(20))
	add_child(panel)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 14)
	panel.add_child(layout)
	layout.add_child(_room)
	_room.add_child(_room_name)
	StoneSkin.title(_room_name)
	_room_name.add_theme_font_size_override("font_size", 25)
	_room_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_room_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_room.add_child(_port)
	var history := Button.new()
	history.text = "История матчей"
	history.pressed.connect(func() -> void: history_requested.emit())
	_room.add_child(history)
	_room.add_child(_options)
	_options.text = "Правила матча"
	_options.pressed.connect(func() -> void: options_requested.emit(0))
	layout.add_child(_summary)
	_summary.add_theme_font_size_override("font_size", 15)
	_summary.add_theme_color_override("font_color", TitleTheme.GOLD)
	get_node("/root/LanSession").rules_changed.connect(_rules_changed)
	_port.add_theme_color_override("font_color", StoneSkin.GOLD)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 20)
	layout.add_child(columns)
	_left.custom_minimum_size.x = 400
	_left.add_theme_constant_override("separation", 7)
	columns.add_child(_left)
	_left.add_child(_people)
	StoneSkin.title(_people)
	_people.add_theme_font_size_override("font_size", 19)
	var players := PanelContainer.new()
	players.add_theme_stylebox_override("panel", TitleTheme.panel(10))
	players.custom_minimum_size.y = 182
	_left.add_child(players)
	players.add_child(_roster)
	_roster.add_theme_constant_override("separation", 2)
	var heading := _label(_left, "Чат лобби", 19)
	StoneSkin.title(heading)
	_left.add_child(chat)
	chat.configure(true)
	chat.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var content := _content
	content.custom_minimum_size.x = 470
	content.add_theme_constant_override("separation", 10)
	columns.add_child(content)

	_title = _label(content, "", 26)
	StoneSkin.title(_title)
	StoneSkin.title(_label(content, "Выбор роли", 19))
	var role_row := HBoxContainer.new()
	role_row.add_theme_constant_override("separation", 8)
	content.add_child(role_row)
	for role: String in ["elf", "troll"]:
		var button := _choice(role_row, _roles, role, "Человек" if role == "elf" else "Тролль")
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 48
		var portrait := RtsIcon.new()
		portrait.position = Vector2(12, 6)
		portrait.size = Vector2(36, 36)
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		portrait.show_mark("elf" if role == "elf" else "hunter")
		button.add_child(portrait)

	var color_row := HBoxContainer.new()
	content.add_child(color_row)
	_label(color_row, "Цвет строителя", 16).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_color_options = OptionButton.new()
	_color_options.custom_minimum_size.x = 205
	_color_options.add_item("Автоматически")
	_color_options.set_item_metadata(0, "")
	_color_options.select(0)
	for id: String in PlayerColors.PALETTE:
		var swatch := Image.create_empty(18, 18, false, Image.FORMAT_RGBA8)
		swatch.fill(PlayerColors.color(id))
		_color_options.add_icon_item(ImageTexture.create_from_image(swatch), PlayerColors.PALETTE[id]["name"])
		_color_options.set_item_metadata(_color_options.item_count - 1, id)
	_color_options.tooltip_text = "При совпадении один игрок получит свободный цвет."
	color_row.add_child(_color_options)

	test_mode.text = "Тестовый режим"
	test_mode.tooltip_text = "Обе стороны начнут с полным запасом ресурсов."
	content.add_child(test_mode)

	var map_header := HBoxContainer.new()
	content.add_child(map_header)
	var map_title := _label(map_header, "Выбор карты", 19)
	StoneSkin.title(map_title)
	map_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vote_heading = _label(map_header, "Голоса", 14)
	_vote_heading.add_theme_color_override("font_color", StoneSkin.GOLD)
	for id: String in presets:
		var button := _choice(content, _maps, id, "")
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var count := Label.new()
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		count.add_theme_color_override("font_color", StoneSkin.GOLD)
		count.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(count)
		count.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
		count.offset_left = -44
		count.offset_right = -12
		_votes[id] = count

	_status = _label(content, "", 14)
	_status.add_theme_color_override("font_color", StoneSkin.GOLD)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	content.add_child(actions)
	_back = Button.new()
	_back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_back.pressed.connect(func() -> void: cancelled.emit())
	get_node("/root/PlayerSettings").language_changed.connect(_refresh_maps.bind(presets))
	_refresh_maps(presets)
	actions.add_child(_back)
	_confirm = Button.new()
	_confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm.custom_minimum_size.y = 38
	_confirm.pressed.connect(_submit)
	actions.add_child(_confirm)


func _refresh_maps(presets: Dictionary) -> void:
	for button: Button in _maps.get_buttons():
		var preset: Dictionary = presets[button.get_meta("choice_id")]
		var side := int(preset["size"])
		button.text = tr("%s  ·  %d×%d  ·  Холмов %d") % [tr(preset.name), side, side, preset.hills.size()]


func open(is_networked: bool, lan: Node) -> void:
	networked = is_networked
	_lan = lan
	_summary.visible = networked
	_rules_updated = false
	_options.disabled = false
	if networked:
		_show_rules()
	_left.visible = networked
	_room.visible = networked
	_title.visible = not networked
	_content.add_theme_constant_override("separation", 14 if networked else 10)
	chat.custom_minimum_size.y = 202 if networked else 0
	chat.reset()
	if networked:
		_room_name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_room_name.text = lan.room_title
		_port.text = tr("Локальная игра   ·   UDP %d") % lan.room_port
	test_mode.visible = not networked
	test_mode.set_pressed_no_signal(false)
	_title.text = "Соло-режим"
	_confirm.text = tr("Подтвердить голос") if networked else tr("Начать матч")
	_back.text = tr("Покинуть лобби") if networked else tr("Назад")
	for button: Button in _choices:
		button.custom_minimum_size.y = 48 if button.button_group == _roles or networked else 35
		button.set_pressed_no_signal(false)
	_vote_heading.visible = networked
	for count: Label in _votes.values():
		count.visible = networked
		count.text = "0"
	_status.visible = networked
	_status.add_theme_font_size_override("font_size", 14)
	_status.text = "Выбери роль и проголосуй за карту"
	set_submitted(false)
	show()


func _show_rules() -> void:
	var rules: Dictionary = _lan.rules
	var prep := tr("По карте") if rules.preparation == 0 else tr("%d с") % rules.preparation
	_summary.text = tr("До охоты: %s    ·    Люди: %d золота, %d дерева, %d кристаллов    ·    Тролль: %d золота") % [
		prep, rules.gold, rules.wood, rules.crystals, rules.troll_gold]


func _rules_changed() -> void:
	_rules_updated = true
	set_submitted(false)
	_show_rules()


func show_loading(message: String) -> void:
	_options.disabled = true
	for row in _roster.get_children():
		for control in row.get_children():
			if control is Button: control.disabled = true
	set_submitted(true)
	_status.add_theme_font_size_override("font_size", 19)
	_status.text = message
	_back.text = "Покинуть лобби"


func update_counts(counts: Dictionary, ready_ids: PackedInt32Array, total: int) -> void:
	_people.text = tr("Игроки   %d / %d") % [total, _lan.rules.capacity]
	_latency.clear()
	for old in _roster.get_children():
		_roster.remove_child(old)
		old.queue_free()
	for id: int in _lan.roster:
		var row := HBoxContainer.new()
		_roster.add_child(row)
		var local := id == multiplayer.get_unique_id()
		var name_tag: String = _lan.display_name(id)
		if local:
			name_tag += tr("  ·  Вы")
		if id == 1:
			name_tag += tr("  ·  Хозяин")
		var player := _label(row, name_tag, 15)
		player.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		player.tooltip_text = name_tag
		player.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		player.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if local:
			player.add_theme_color_override("font_color", TitleTheme.GOLD)
		_latency[id] = _label(row, _lan.ping_text(id), 13)
		_latency[id].custom_minimum_size.x = 67
		var ready := ready_ids.has(id)
		var status := _label(row, tr("Готов") if ready else tr("Выбирает"), 14)
		status.add_theme_color_override("font_color", Color("#a3db88") if ready else Color("#bcaa91"))
		if _lan.hosting and id != 1:
			var kick := Button.new()
			kick.text = "×"
			kick.tooltip_text = tr("Исключить из лобби · %s") % _lan.display_name(id)
			kick.flat = true
			kick.custom_minimum_size.x = 24
			kick.add_theme_font_size_override("font_size", 16)
			kick.add_theme_color_override("font_color", Color("#ffad84"))
			kick.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
			kick.pressed.connect(options_requested.emit.bind(id))
			row.add_child(kick)
	for id: String in _votes:
		_votes[id].text = str(counts.get(id, 0))
	_status.text = tr("Готовы %d из %d  ·  Старт через 5 с после голосования") % [ready_ids.size(), total]
	if total == 1:
		_status.text = "Ждём подключения ещё хотя бы одного игрока"
	elif _rules_updated and not _submitted:
		_status.text = "Правила изменились. Подтвердите голос заново."


func update_pings() -> void:
	if visible and networked:
		for id: int in _latency:
			_latency[id].text = _lan.ping_text(id)


func set_submitted(submitted: bool) -> void:
	_submitted = submitted
	if networked:
		_confirm.text = tr("Голос принят") if submitted else tr("Подтвердить голос")
	_color_options.disabled = submitted
	for button: Button in _choices:
		button.disabled = submitted
		if submitted and button.button_pressed:
			button.add_theme_stylebox_override("disabled", button.get_theme_stylebox("pressed"))
			button.add_theme_color_override("font_disabled_color", TitleTheme.GOLD)
		else:
			button.remove_theme_stylebox_override("disabled")
			button.remove_theme_color_override("font_disabled_color")
	_refresh_confirm()


func _choice(parent: Control, group: ButtonGroup, id: String, label: String) -> Button:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size.y = 35
	button.toggle_mode = true
	button.button_group = group
	button.set_meta("choice_id", id)
	button.pressed.connect(_refresh_confirm)
	parent.add_child(button)
	_choices.append(button)
	return button


func _label(parent: Control, label: String, font_size: int) -> Label:
	var text := Label.new()
	text.text = label
	text.add_theme_font_size_override("font_size", font_size)
	parent.add_child(text)
	return text


func _refresh_confirm() -> void:
	_confirm.disabled = _submitted or _roles.get_pressed_button() == null or _maps.get_pressed_button() == null


func _submit() -> void:
	if _confirm.disabled:
		return
	var role: String = _roles.get_pressed_button().get_meta("choice_id")
	var map_id: String = _maps.get_pressed_button().get_meta("choice_id")
	set_submitted(true)
	confirmed.emit(role, map_id, _color_options.get_selected_metadata())
