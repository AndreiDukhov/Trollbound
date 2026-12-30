extends ColorRect

signal leave_match

const Archive := preload("res://data/match_archive.gd")
const Title := preload("res://view/title_theme.gd")
const Icon := preload("res://view/rts_icon.gd")
const Relic := preload("res://view/artifact_icon.gd")
const Chart := preload("res://view/match_chart.gd")
const HUMAN := preload("res://view/hud_art/human_portrait.png")
const TROLL := preload("res://view/hud_art/troll_portrait.png")
const GOLD := Color("#f4cd85")
const MUTED := Color("#c1ac91")
const TEXT := Color("#f4e9d8")
const SIZE := Vector2(1032, 584)
const TABS := ["Сражение", "Осада", "Экономика", "Развитие", "Графики"]
const COLUMNS := [
	["damage","received","kills","deaths","troops","losses"],
	["siege","gates","breaches","destroyed","lost","repairs"],
	["gold","gpm","wood","crystals","bounty"],
	["built","upgrades","research","trained","summons","casts"]
]
const LABELS := {
	"gpm":"Золото/мин", "camp_gold":"Золото от лагеря", "gate_tier":"Макс. уровень ворот",
	"camp_tier":"Макс. уровень ратуши", "level":"Уровень тролля",
	"damage":"Урон", "received":"Получено", "kills":"Убийства", "deaths":"Смерти",
	"troops":"Убито войск", "losses":"Потери", "tower":"Урон башен",
	"siege":"По зданиям", "gates":"По воротам", "breaches":"Проломы", "destroyed":"Снесено",
	"lost":"Потеряно", "repairs":"Ремонт", "gold":"Золото", "wood":"Древесина",
	"crystals":"Кристаллы", "bounty":"Золото за урон", "built":"Постройки",
	"upgrades":"Улучшения", "research":"Наука", "trained":"Найм", "summons":"Призывы", "casts":"Навыки"
}
const HINTS := {
	"gpm":"Средний доход за минуту с начала матча, включая подготовку.",
	"camp_gold":"Пассивный доход от улучшений лагеря тролля.",
	"gate_tier":"Самый высокий уровень ворот за матч, включая разрушенные.",
	"camp_tier":"Лучший уровень главного здания за матч, включая разрушенные.",
	"level":"Уровень тролля с учётом полученного опыта.",
	"tower":"Урон от башен, включая горение и яд.",
	"damage":"Весь нанесённый урон, включая войска, башни и осаду.",
	"received":"Урон, полученный игроком, его войсками и зданиями.",
	"kills":"Побеждённые игроки, включая героев и вожаков.",
	"deaths":"Гибель персонажа, в том числе после призыва.",
	"troops":"Убито вражеских бойцов и рабочих.",
	"losses":"Бойцы и рабочие, убитые противником.",
	"siege":"Урон всем зданиям противника, включая ворота и лагерь.",
	"gates":"Урон только воротам. Повторный урон после ремонта учитывается.",
	"breaches":"Уничтожено вражеских ворот.",
	"destroyed":"Уничтожено вражеских зданий, включая ворота.",
	"lost":"Свои здания, уничтоженные врагом.",
	"repairs":"Восстановлено здоровья зданий, включая работу инженеров.",
	"gold":"Заработано за матч без стартового запаса, переводов, продаж и возвратов.",
	"wood":"Добыто строителем и доставлено лесорубами.",
	"crystals":"Кристаллы, добытые за матч.",
	"bounty":"Часть заработанного золота, полученная троллем за нанесённый урон.",
	"built":"Завершённые постройки.",
	"upgrades":"Завершённые улучшения и специализации зданий.",
	"research":"Завершённые исследования всех уровней.",
	"trained":"Нанято рабочих, инженеров, солдат и волков.",
	"summons":"Принятые приглашения героям и вожакам.",
	"casts":"Успешные применения активных навыков."
}
const MODES := {"test":"Тестовый режим", "solo":"Соло", "lan":"Сетевая игра"}

var archive_path := Archive.PATH
var _card := PanelContainer.new()
var _column := VBoxContainer.new()
var _data: Dictionary
var _history := []
var _index := 0
var _tab := 0
var _metric := 0
var _sort_key := ""
var _descending := true
var _person := 0
var _game
var _final := false
var _saved := true
var _counter: Label
var _remaining := 0
var _metadata: Label
var _values := {}


func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	z_index = 50
	color = Color("#070708c6")
	theme = Title.theme()
	add_child(_card)
	var frame := Title.panel(18)
	frame.bg_color = Color("#171311fc")
	frame.border_color = Color("#ba8d53")
	_card.add_theme_stylebox_override("panel", frame)
	_card.add_child(_column)
	_column.add_theme_constant_override("separation", 8)
	resized.connect(_fit)
	_fit()


func _fit() -> void:
	var factor := minf(1.25, minf((size.x - 26) / SIZE.x, (size.y - 22) / SIZE.y))
	_card.size = SIZE
	_card.scale = Vector2.ONE * factor
	_card.position = (size - SIZE * factor) * .5


func open_history() -> void:
	_history = Archive.read_all(archive_path)
	_index = 0
	_open(_history.front() if not _history.is_empty() else {})


func open_live(game) -> void:
	_game = game
	_open(Archive.capture(game, true))
	_person = game.active_player
	_rebuild()


func finish(game) -> void:
	_game = null
	_final = true
	var result := Archive.capture(game)
	_saved = Archive.remember(result, archive_path)
	_open(result)


func _open(data: Dictionary) -> void:
	_data = data
	_sort_key = ""
	_tab = 0
	_person = 0
	get_viewport().gui_release_focus()
	show()
	if _game == null:
		_rebuild()


func _process(_delta: float) -> void:
	if not visible or _game == null:
		return
	var state = _game.simulation
	if floori(float(state.tick) / state.ticks_per_second) != _data.seconds and state.winner.is_empty():
		var current := Archive.capture(_game, true)
		var old: Dictionary = _data.players[0]
		_data = current
		var row: Dictionary = current.players[0]
		if old.role != row.role or old.items != row.items or old.name != row.name:
			_rebuild()
			return
		# Keep focus, hover hints and held clicks intact while the LAN match runs.
		_metadata.text = _info()
		for key: String in _values:
			_values[key].text = _format_stat(key, row[key])


func countdown(seconds: int) -> void:
	_remaining = seconds
	if _final and is_instance_valid(_counter) and _data.mode == "lan" and seconds > 0:
		_counter.text = tr("Возврат в лобби через %d с") % seconds


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		if _person and _game == null:
			_pick(0)
		elif not _final:
			_close()
		get_viewport().set_input_as_handled()


func _close() -> void:
	if _final:
		leave_match.emit()
		return
	_game = null
	hide()


func _box(parent: Control, horizontal := true, gap := 8) -> BoxContainer:
	var box: BoxContainer = HBoxContainer.new() if horizontal else VBoxContainer.new()
	parent.add_child(box)
	box.add_theme_constant_override("separation", gap)
	return box


func _label(parent: Control, caption: String, font_size := 16, tint := TEXT) -> Label:
	var label := Label.new()
	label.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	label.text = caption
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	parent.add_child(label)
	return label


func _button(parent: Control, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 36
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _line(parent: Control) -> void:
	var line := ColorRect.new()
	line.custom_minimum_size.y = 1
	line.color = Color("#735635")
	parent.add_child(line)


func _time() -> String:
	var seconds: int = _data.seconds
	return "%02d:%02d" % [seconds / 60, seconds % 60]


func _number(value: int) -> String:
	var s := str(value)
	var pos := s.length() - 3
	while pos > 0:
		s = s.insert(pos, " ")
		pos -= 3
	return s


func _format_stat(key: String, value: int) -> String:
	if key in ["camp_tier", "gate_tier"]:
		return "T%d" % value if value >= (0 if key == "camp_tier" else 1) else "—"
	return _number(value)


func _info() -> String:
	var info := [tr(_data.map), _time(), tr(MODES[_data.mode])]
	if not _history.is_empty():
		info.append(_data.date)
	return "     ·     ".join(info)


func _name_of(row: Dictionary) -> String:
	if not row.name.is_empty():
		return row.name
	return tr("Игрок %d") % row.id if _data.players.size() > 2 else tr(row.role)


func _rebuild() -> void:
	_values.clear()
	for node in _column.get_children():
		_column.remove_child(node)
		node.queue_free()
	if _data.is_empty():
		var empty := _label(_column, tr("История матчей"), 28, GOLD)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var hint := _label(_column, tr("Здесь появятся результаты завершённых матчей."), 19)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.size_flags_vertical = SIZE_EXPAND_FILL
		_button(_column, "Закрыть", _close)
	else:
		_header()
		_line(_column)
		if _person:
			for row: Dictionary in _data.players:
				if row.id == _person:
					_details(row)
					break
		else:
			_summary()
			var tabs := _box(_column, true, 5)
			for i in TABS.size():
				var tab := _button(tabs, TABS[i], _select.bind(i))
				tab.size_flags_horizontal = SIZE_EXPAND_FILL
				tab.toggle_mode = true
				tab.button_pressed = i == _tab
			if _tab == COLUMNS.size():
				_graph()
			else:
				_table()
		_footer()
	get_node("/root/MenuClick").bind_menu(self)
	_fit()


func _header() -> void:
	var top := _box(_column, true, 15)
	var hunter: bool = _data.winner == "hunter" if _game == null else _data.local == 2
	var portrait := TextureRect.new()
	portrait.texture = TROLL if hunter else HUMAN
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.custom_minimum_size = Vector2(69, 72)
	top.add_child(portrait)
	var names := _box(top, false, 4)
	names.size_flags_horizontal = SIZE_EXPAND_FILL
	var heading := tr("Тролль победил") if hunter else tr("Люди победили")
	var title := _label(names, heading if _game == null else tr("Моя статистика"), 29)
	Title.StoneSkin.title(title)
	_metadata = _label(names, _info(), 16, MUTED)
	if not _history.is_empty():
		var older := _button(top, "‹", _browse.bind(1))
		older.disabled = _index == _history.size()-1
		older.custom_minimum_size.x = 62
		older.size_flags_vertical = SIZE_SHRINK_CENTER
		var page := _label(top, "%d / %d" % [_index+1, _history.size()], 17, GOLD)
		page.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var newer := _button(top, "›", _browse.bind(-1))
		newer.disabled = _index == 0
		newer.custom_minimum_size.x = 62
		newer.size_flags_vertical = SIZE_SHRINK_CENTER
	else:
		_counter = _label(top, "", 17, GOLD)
		_counter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		countdown(_remaining)


func _browse(step: int) -> void:
	_index = clampi(_index + step, 0, _history.size()-1)
	_data = _history[_index]
	_person = 0
	_rebuild()


func _select(index: int) -> void:
	_tab = index
	_sort_key = ""
	_rebuild()


func _pick(id: int) -> void:
	_person = id
	_rebuild()


func _summary() -> void:
	var strip := _box(_column, true, 12)
	for item in [["gate","gates","Урон воротам"], ["repair","repairs","Восстановлено HP"], ["resource_gold","gold","Заработано золота"]]:
		var tile := _box(strip, true, 10)
		tile.size_flags_horizontal = SIZE_EXPAND_FILL
		var icon := Icon.new()
		icon.mark = item[0]
		icon.custom_minimum_size = Vector2(43,43)
		tile.add_child(icon)
		var total := 0
		for row: Dictionary in _data.players:
			total += int(row[item[1]])
		var lines := _box(tile, false, 0)
		_label(lines, tr(item[2]), 14, MUTED)
		_label(lines, _number(total), 20, GOLD)


func _table() -> void:
	var fields: Array = COLUMNS[_tab]
	var header := _box(_column, true, 0)
	var who := _label(header, tr("Игрок"), 15, MUTED)
	who.custom_minimum_size.x = 239
	var rows: Array = _data.players.duplicate()
	if not _sort_key.is_empty():
		rows.sort_custom(func(a, b):
			return a[_sort_key] > b[_sort_key] if _descending else a[_sort_key] < b[_sort_key])
	var widths := 730.0 / fields.size()
	var tops := {}
	for key: String in fields:
		var col := _button(header, tr(LABELS[key]), _sort.bind(key))
		col.custom_minimum_size = Vector2(widths, 29)
		col.clip_text = true
		col.tooltip_text = HINTS[key]
		col.add_theme_font_size_override("font_size", 15)
		for state in ["normal","hover","pressed"]:
			col.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		if _sort_key == key:
			col.text += " ↓" if _descending else " ↑"
		tops[key] = 1
		for row: Dictionary in rows:
			tops[key] = maxi(tops[key], row[key])
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_column.add_child(scroll)
	var list := _box(scroll, false, 3)
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	for row: Dictionary in rows:
		var block := _button(list, "", _pick.bind(row.id))
		block.custom_minimum_size.y = 49
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color("#382b1e") if row.id == _data.local else Color("#211e1a")
		bg.border_width_left = 3
		bg.border_color = row.color
		block.add_theme_stylebox_override("normal", bg)
		var hover := bg.duplicate() as StyleBoxFlat
		hover.bg_color = Color("#4b3823")
		block.add_theme_stylebox_override("hover", hover)
		block.add_theme_stylebox_override("pressed", hover)
		var cells := _box(block, true, 0)
		cells.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		var name_box := _box(cells, false, 0)
		name_box.custom_minimum_size.x = 239
		name_box.alignment = BoxContainer.ALIGNMENT_CENTER
		var name_label := _label(name_box, "   " + _name_of(row), 17, row.color)
		name_label.clip_text = true
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		block.tooltip_text = _name_of(row)
		_label(name_box, "    " + tr(row.role) + (tr("  ·  Вы") if row.id == _data.local else ""), 13, MUTED)
		for key: String in fields:
			var cell := Control.new()
			cell.custom_minimum_size.x = widths
			cells.add_child(cell)
			var value: int = row[key]
			var label := _label(cell, _number(value), 16, TEXT if value else MUTED)
			label.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			if value > 0:
				var bar := ColorRect.new()
				bar.color = Color(row.color, .8)
				bar.size = Vector2((widths - 22) * value / tops[key], 2)
				bar.position = Vector2(11, 42)
				cell.add_child(bar)
		cells.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED


func _sort(key: String) -> void:
	_descending = not _descending if _sort_key == key else true
	_sort_key = key
	_rebuild()


func _graph() -> void:
	if _data.seconds < 1:
		var none := _label(_column, tr("Матч слишком короткий для графика."), 16, MUTED)
		none.size_flags_vertical = SIZE_EXPAND_FILL
		return
	var main := _box(_column, true, 15)
	main.size_flags_vertical = SIZE_EXPAND_FILL
	var graph := Chart.new()
	main.add_child(graph)
	graph.configure(_data, _metric)
	var right := _box(main, false, 5)
	right.custom_minimum_size.x = 193
	for i in 2:
		var button := _button(right, "Урон" if i == 0 else "Золото", _set_metric.bind(i))
		button.toggle_mode = true
		button.button_pressed = _metric == i
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	var legend := _box(scroll, false, 4)
	legend.size_flags_horizontal = SIZE_EXPAND_FILL
	for row: Dictionary in _data.players:
		var label := _label(legend, "━  " + _name_of(row), 15, row.color)
		label.clip_text = true


func _set_metric(index: int) -> void:
	_metric = index
	_rebuild()


func _inventory(top: Control, row: Dictionary) -> void:
	for item: Dictionary in row.items:
		var icon: Control
		if row.id == 2:
			var relic := Relic.new()
			relic.configure(item.key, Color.WHITE, item.tier)
			icon = relic
		else:
			var supply := Icon.new()
			supply.mark = "supply:" + item.key
			icon = supply
		icon.custom_minimum_size = Vector2(34, 34)
		icon.tooltip_text = tr(item.title)
		top.add_child(icon)


func _details(row: Dictionary) -> void:
	var top := _box(_column)
	var heading := _name_of(row)
	if heading != tr(row.role):
		heading += "   ·   " + tr(row.role)
	var name_label := _label(top, heading, 21, row.color)
	name_label.clip_text = true
	name_label.size_flags_horizontal = SIZE_EXPAND_FILL
	_inventory(top, row)
	if _game == null:
		_button(top, "К таблице", _pick.bind(0))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_vertical = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",24)
	grid.add_theme_constant_override("v_separation",10)
	_column.add_child(grid)
	for i in COLUMNS.size():
		var section := _box(grid, false, 0)
		section.size_flags_horizontal = SIZE_EXPAND_FILL
		var title := _label(section,tr(TABS[i]),18,GOLD)
		Title.StoneSkin.title(title)
		var keys: Array = COLUMNS[i].duplicate()
		if i == 0 and row.id != 2:
			keys.append("tower")
		if i == 1 and row.id != 2:
			keys.append("gate_tier")
		if i == 2:
			keys = ["gold","gpm","bounty","camp_gold"] if row.id == 2 else ["gold","gpm","wood","crystals"]
		if i == 3:
			if row.id == 2:
				keys = ["level","camp_tier","upgrades","trained","summons","casts"]
			else:
				keys.append("camp_tier")
		for key: String in keys:
			var line := _box(section)
			line.mouse_filter = MOUSE_FILTER_STOP
			line.tooltip_text = HINTS[key]
			var caption: String = "Макс. уровень лагеря" if key == "camp_tier" and row.id == 2 else LABELS[key]
			var label := _label(line,tr(caption),15,MUTED)
			label.size_flags_horizontal = SIZE_EXPAND_FILL
			_values[key] = _label(line, _format_stat(key, row[key]), 15, TEXT)


func _footer() -> void:
	_line(_column)
	var footer := _box(_column)
	var caption := tr("Выбери игрока для подробностей или столбец для сортировки.")
	if _tab == COLUMNS.size():
		caption = tr("Наведи на график, чтобы сравнить показатели в этот момент.")
	if _person:
		caption = tr("Урон и ремонт учитывают только фактическое изменение HP.")
	if _game != null:
		caption = tr("До конца матча доступна только личная статистика.")
	if not _saved:
		caption = tr("Не удалось сохранить результат в историю.")
	var hint := _label(footer,caption,14,MUTED)
	hint.size_flags_horizontal = SIZE_EXPAND_FILL
	var action := "Закрыть"
	if _final:
		action = "Выйти из комнаты" if _data.mode == "lan" else "В меню"
	_button(footer,action,_close).custom_minimum_size.x = 197

