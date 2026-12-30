extends PanelContainer

const TitleTheme := preload("res://view/title_theme.gd")
const CURRENCIES := {"gold":"Золото", "wood":"Древесина", "crystals":"Кристаллы"}
var _game
var _rows := VBoxContainer.new()
var _controls := VBoxContainer.new()
var _currency := OptionButton.new()
var _amount := SpinBox.new()
var _share: Button
var _notice := Label.new()
var _hint := Label.new()
var _selected := 0
var _people := {}


func configure(game) -> void:
	_game = game
	theme = TitleTheme.theme()
	z_index = 6
	add_theme_stylebox_override("panel", TitleTheme.panel(20))
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 590
	column.add_theme_constant_override("separation", 10)
	add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := Label.new()
	title.text = "Участники матча"
	title.add_theme_font_size_override("font_size", 22)
	TitleTheme.StoneSkin.title(title)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_button(header, "Закрыть  ·  Tab", hide)
	column.add_child(_rows)
	column.add_child(_controls)
	var transfer := HBoxContainer.new()
	_controls.add_child(transfer)
	for resource: String in CURRENCIES:
		_currency.add_item(CURRENCIES[resource])
	transfer.add_child(_currency)
	_amount.min_value = 1
	_amount.max_value = 999999999
	_amount.value = 100
	_amount.custom_minimum_size.x = 135
	transfer.add_child(_amount)
	_button(transfer, "Передать", _give)
	_share = _button(transfer, "", _share_army)
	_share.tooltip_text = "Союзник сможет командовать твоими солдатами и инженерами. Увольнение доступно только владельцу."
	_notice.add_theme_color_override("font_color", TitleTheme.GOLD)
	_notice.add_theme_font_size_override("font_size", 14)
	column.add_child(_notice)
	var quick := HBoxContainer.new()
	column.add_child(quick)
	for caption: String in ["Нужна помощь!", "Тролль здесь!", "Атакуем лагерь!"]:
		_button(quick, caption, _quick.bind(caption)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 13)
	_hint.add_theme_color_override("font_color", Color("#c8b090"))
	column.add_child(_hint)
	_game.simulation.resource_sent.connect(_transferred)
	hide()


func _button(parent: Control, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = 34
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func toggle() -> void:
	if visible:
		hide()
		return
	_notice.text = "Выбери союзника для передачи ресурсов или управления войсками."
	var key: String = _game.preferences.binding_label("ping")
	_hint.text = tr("%s  ·  метка команды         Alt + %s  ·  личная метка") % [key, key]
	_people.clear()
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	for player: int in _game.lan.seats.values():
		var row := HBoxContainer.new()
		_rows.add_child(row)
		var label := _button(row, "", _choose.bind(player))
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.clip_text = true
		var role := Label.new()
		role.custom_minimum_size.x = 175
		row.add_child(role)
		var ping := Label.new()
		ping.custom_minimum_size.x = 85
		ping.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(ping)
		_people[player] = [label, role, ping]
	show()
	refresh()
	reset_size()


func _choose(player: int) -> void:
	_selected = player
	_notice.text = ""
	refresh()


func refresh() -> void:
	if not visible:
		return
	var state = _game.simulation
	var lan = _game.lan
	var me: int = _game.active_player
	if not state.can_assist(me, _selected):
		_selected = 0
	for player: int in _people:
		var id: int = lan.seats.find_key(player)
		var row: Array = _people[player]
		var available: bool = state.can_assist(me, player)
		if _selected == 0 and available:
			_selected = player
		row[0].disabled = not available
		row[0].text = ("◆  " if _selected == player else "") + lan.display_name(id) + (tr("  ·  Вы") if me == player else "")
		row[0].add_theme_color_override("font_color", Color("#a1efad") if _selected == player else TitleTheme.GOLD)
		var role := tr("Тролль") if player == 2 else tr("Человек")
		if state.warband.leaders.has(player):
			role = tr("Вожак")
		elif state.units[player].health <= 0:
			role = tr("Наблюдатель")
		elif state.warband.champions.has(player):
			role = tr("Герой")
		if state.shared_control.has(Vector2i(player, me)):
			role += tr("  ·  доступ")
		row[1].text = role
		row[2].text = tr("Нет связи") if state.disconnected.has(player) else lan.ping_text(id)
	_controls.visible = _selected != 0
	_share.text = tr("Отозвать доступ") if state.shared_control.has(Vector2i(me, _selected)) else tr("Дать контроль")
	if _selected == 0:
		_notice.text = "Командные сообщения видны только своей стороне."


func _give() -> void:
	_amount.apply()
	var resource: String = CURRENCIES.keys()[_currency.selected]
	var amount := int(_amount.value)
	if _game.simulation.get(resource)[_game.active_player] < amount:
		_notice.text = "Недостаточно ресурсов"
		return
	_game._send_command({"type":"transfer", "recipient":_selected, "resource":resource, "amount":amount})


func _share_army() -> void:
	var pair := Vector2i(_game.active_player, _selected)
	_game._send_command({"type":"share_control", "recipient":_selected, "enabled":not _game.simulation.shared_control.has(pair)})
	refresh()


func _transferred(sender: int, recipient: int, resource: String, amount: int) -> void:
	if _game.active_player not in [sender, recipient]:
		return
	var lan = _game.lan
	_notice.text = "%s  →  %s   ·   %s  +%d" % [lan.display_name(lan.seats.find_key(sender)), lan.display_name(lan.seats.find_key(recipient)), tr(CURRENCIES[resource]), amount]
	_game.chat.receive(tr("Передача"), _notice.text, true)


func _quick(caption: String) -> void:
	hide()
	_game.lan.send_chat(tr(caption), true)
	if not _game.spectator and not _game._hunter_blind():
		var point: Vector2 = _game.camera.focus
		if caption == "Атакуем лагерь!":
			point = _game.simulation.outpost_center()
		_game._send_command({"type":"ping", "target":point.clamp(Vector2.ZERO, Vector2.ONE * (_game.simulation.size - 0.1))})
