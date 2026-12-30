extends ColorRect

const Data := preload("res://view/technology_data.gd")
const Menu := preload("res://view/human_menu.gd")
const Stone := preload("res://view/stone_skin.gd")
const Icon := preload("res://view/rts_icon.gd")
const Relic := preload("res://view/artifact_icon.gd")
const TABS := {"settlement":"Поселение", "army":"Войска", "towers":"Башни", "studies":"Исследования", "outpost":"Крепость тролля"}
const GOLD := Color("#ffd88f")
const DONE := Color("#93dcba")
const LOCKED := Color("#caaca0")
const DIM := Color("#d0b998")
const PANEL := Vector2(1060, 596)
var data := Data.new()
var page := ""
var selected := ""
var _game
var _panel := PanelContainer.new()
var _tabs := HBoxContainer.new()
var _chart := Control.new()
var _scroll := ScrollContainer.new()
var _details := VBoxContainer.new()
var _buttons := {}
var _cards := {}
var _lines: Array[PackedVector2Array] = []
var _refresh_in := 0.0
var _view_key := ""
var _wallet := HBoxContainer.new()
var _balances := {}
var _shortage: Label


func configure(game) -> void:
	_game = game
	hide()
	color = Color(0.028, 0.019, 0.016, 0.72)
	theme = Menu.theme()
	z_index = 6
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_panel)
	_panel.add_theme_stylebox_override("panel", Menu.plate("panel"))
	var body := VBoxContainer.new()
	_panel.add_child(body)
	body.add_theme_constant_override("separation", 10)
	var header := HBoxContainer.new()
	body.add_child(header)
	var heading := _label(header, "Дерево технологий", 24, GOLD)
	Stone.title(heading)
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(_wallet)
	var close := _button(header, "×", hide)
	close.custom_minimum_size = Vector2(42, 37)
	body.add_child(_tabs)
	for key: String in TABS:
		var tab := _button(_tabs, TABS[key], _page.bind(key))
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		tab.custom_minimum_size.y = 39
		_buttons[key] = tab
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 14)
	body.add_child(columns)
	columns.add_child(_scroll)
	_scroll.custom_minimum_size.x = 665
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.add_child(_chart)
	_chart.draw.connect(_draw_links)
	_chart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var border := PanelContainer.new()
	border.add_theme_stylebox_override("panel", Menu.plate("panel"))
	border.size_flags_horizontal = SIZE_EXPAND_FILL
	columns.add_child(border)
	var scroll := ScrollContainer.new()
	# Don't let a long text's unwrapped first frame stretch the whole window.
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	border.add_child(scroll)
	scroll.add_child(_details)
	_details.size_flags_horizontal = SIZE_EXPAND_FILL
	_details.add_theme_constant_override("separation", 8)
	var legend := HBoxContainer.new()
	legend.add_theme_constant_override("separation", 22)
	body.add_child(legend)
	_label(legend, "● Освоено", 14, DONE)
	_label(legend, "● Открыто", 14, GOLD)
	_label(legend, "● Нужны улучшения", 14, LOCKED)
	var hint := _label(legend, "Нажми на требование, чтобы увидеть, как его выполнить.", 13, DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.size_flags_horizontal = SIZE_EXPAND_FILL
	resized.connect(_fit)
	visibility_changed.connect(_lock_camera)


func _fit() -> void:
	var factor := minf(1.0, minf((size.x - 16) / PANEL.x, (size.y - 16) / PANEL.y))
	_panel.size = PANEL
	_panel.scale = Vector2.ONE * factor
	_panel.position = ((size - _panel.size * factor) / 2.0).floor()


func _lock_camera() -> void:
	_game.camera.dragging = false
	_game.camera.controls_locked = visible or _game.match_menu.visible or (_game.online_match and _game.team_panel.visible)


func open() -> void:
	var troll: bool = _game.hunter_side()
	for key: String in _buttons:
		_buttons[key].visible = (key == "outpost") == troll
	data.refresh(_game.simulation, 2 if troll else _game.active_player)
	_page("outpost" if troll else "settlement")
	show()
	_fit.call_deferred()


func _button(parent: Control, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.text = caption
	Menu.button(button)
	button.add_theme_font_size_override("font_size", 15)
	button.pressed.connect(action)
	button.button_down.connect(MenuClick.click)
	parent.add_child(button)
	return button


func _label(parent: Control, caption: String, pixels: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", tint)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _clear(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func _page(key: String) -> void:
	page = key
	_scroll.scroll_vertical = 0
	_clear(_chart)
	_lines.clear()
	_cards.clear()
	for tab: String in _buttons:
		_buttons[tab].add_theme_stylebox_override("normal", Menu.plate("hover" if tab == page else "normal"))
	var y := 5.0
	for branch: Array in data.branches(page):
		var rows := ceili(branch[1].size() / 2.0)
		var center := y + 31.0 * rows - 4.0
		_node(branch[0], Rect2(1, center - 30, 180, 60), true)
		for index: int in branch[1].size():
			var row := index >> 1
			var x := 210.0 + 220.0 * (index % 2)
			var top := y + row * 62.0
			if index % 2 == 0:
				_lines.append(PackedVector2Array([Vector2(181,center), Vector2(195,center), Vector2(195,top + 27), Vector2(x,top + 27)]))
			_node(branch[1][index], Rect2(x, top, 213, 54), false)
		y += rows * 62.0 + 10
	_chart.custom_minimum_size = Vector2(645, y)
	_chart.size = _chart.custom_minimum_size
	_chart.queue_redraw()
	_choose({"settlement":"camp", "army":"infantry:1", "towers":"cannon", "studies":"study:damage", "outpost":"hunter_camp:2"}[page])


func _draw_links() -> void:
	for line in _lines:
		_chart.draw_polyline(line, Color("#b48953"), 2.0, true)
		_chart.draw_circle(line[1], 3.4, GOLD)


func _node(id: String, rect: Rect2, root: bool) -> void:
	var button := _button(_chart, "", _choose.bind(id))
	button.size = rect.size
	button.position = rect.position
	var icon := _picture(data.card_for(id))
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size = Vector2(40,40)
	icon.position = Vector2(8, (rect.size.y - 40) / 2)
	button.add_child(icon)
	var title := _label(button, "", 13 if root else 14, GOLD)
	title.position = Vector2(53, 0)
	title.size = rect.size - Vector2(61, 0)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.max_lines_visible = 3
	_cards[id] = [button, title, icon]


func _choose(id: String) -> void:
	selected = id
	_view_key = ""
	(_details.get_parent() as ScrollContainer).scroll_vertical = 0
	_refresh()


func _picture(card: Dictionary) -> Control:
	if card.id.begins_with("artefacts:"):
		var rank := int(card.id.get_slice(":", 1))
		return _relic(["hammer","ironmaul","titan_maul","citadel_maul","caldera_maul"][rank - 1], rank)
	var icon := Icon.new()
	icon.framed = true
	icon.show_mark("hunter" if card.icon == "hunter_camp" else card.icon)
	return icon


func _relic(item: String, rank: int) -> Control:
	var icon := Relic.new()
	icon.configure(item, Color.WHITE, rank)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


func _process(delta: float) -> void:
	if not visible:
		return
	_refresh_in -= delta
	if _refresh_in <= 0.0:
		_refresh_in = 0.4
		data.refresh(_game.simulation, data.player)
		_refresh()


func _refresh() -> void:
	for id: String in _cards:
		var card := data.card_for(id)
		var row: Array = _cards[id]
		var current := id == selected or (not id.contains(":") and selected.begins_with(id + ":"))
		var built: bool = not id.contains(":") and not card.badge.is_empty()
		var tint := DONE if card.owned or built else (GOLD if card.available else LOCKED)
		var caption: String = card.title
		if id.contains(":") and card.level >= 0:
			caption += " T%d" % card.level
		elif not card.badge.is_empty():
			caption += "  " + card.badge
		row[0].add_theme_stylebox_override("normal", Menu.plate("hover" if current else "normal"))
		row[0].tooltip_text = card.description
		row[1].text = caption
		row[1].add_theme_color_override("font_color", tint)
		row[2].modulate = Color.WHITE if card.available or card.owned else Color("#bcaa9e")
	var info := data.card_for(selected)
	var balance := {"gold": data.state.gold[data.player], "wood": data.state.wood[data.player], "crystals": data.state.crystals[data.player]}
	if balance != _balances:
		_balances = balance
		_clear(_wallet)
		_prices(_wallet, balance, true)
	var key := str(info)
	if _view_key != key:
		_view_key = key
		_details_view(info)
		_fit.call_deferred()
	if is_instance_valid(_shortage) and _shortage.is_inside_tree():
		_shortage.text = data.state.resource_shortage(data.player, info.price)
		_shortage.visible = not _shortage.text.is_empty()

func _prices(parent: HBoxContainer, price: Dictionary, wallet := false) -> void:
	for resource: String in ["gold", "wood", "crystals"]:
		if wallet and data.player == 2 and resource != "gold":
			continue
		var amount := int(price.get(resource, 0))
		if amount == 0 and not wallet:
			continue
		var icon := Icon.new()
		icon.show_mark("resource_" + resource)
		icon.custom_minimum_size = Vector2(26,26)
		parent.add_child(icon)
		_label(parent, str(amount) + "  ", 15, GOLD)
	if not wallet and parent.get_child_count() == 0:
		_label(parent, "Бесплатно", 15, GOLD)


func _details_view(card: Dictionary) -> void:
	_clear(_details)
	var header := HBoxContainer.new()
	_details.add_child(header)
	header.add_theme_constant_override("separation", 10)
	var icon := _picture(card)
	icon.custom_minimum_size = Vector2(52,52)
	header.add_child(icon)
	var title := _label(header, card.title, 19, GOLD)
	Stone.title(title)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	if card.level >= 0 and card.last > card.first:
		var stepper := HBoxContainer.new()
		_details.add_child(stepper)
		var prev := _button(stepper, "‹", _choose.bind("%s:%d" % [card.icon, card.level - 1]))
		prev.custom_minimum_size = Vector2(48, 32)
		prev.disabled = card.level <= card.first
		var label := _label(stepper, "T%d  /  T%d" % [card.level, card.last], 16, GOLD)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		var next := _button(stepper, "›", _choose.bind("%s:%d" % [card.icon, card.level + 1]))
		next.custom_minimum_size = Vector2(48,32)
		next.disabled = card.level >= card.last
	var description := _label(_details, card.description, 14, Color("#eadcca"))
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.add_child(HSeparator.new())
	if not card.needs.is_empty():
		_label(_details, "Требования", 15, DIM)
		for req: Dictionary in card.needs:
			var button := _button(_details, ("✓  " if req.met else "›  ") + req.title, _choose.bind(req.id))
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.add_theme_color_override("font_color", DONE if req.met else Color("#ffb899"))
			button.custom_minimum_size.y = 31
	var status := tr("Освоено") if card.owned else (tr("Открыто") if card.available else tr("Нужны улучшения"))
	if card.queued:
		status = tr("В очереди")
	_label(_details, status, 15, DONE if card.owned else (GOLD if card.available else LOCKED))
	if not card.price.is_empty():
		var costs := HBoxContainer.new()
		_details.add_child(costs)
		_prices(costs, card.price)
		if not card.owned:
			_shortage = _label(_details, "", 13, Color("#ffa07a"))
			_shortage.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if card.id.begins_with("artefacts:"):
		_show_artefacts(int(card.id.get_slice(":", 1)))


func _show_artefacts(tier: int) -> void:
	for key: String in data.state.content.items:
		var item: Dictionary = data.state.content.items[key]
		if data.state.item_tier(item) != tier:
			continue
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		row.tooltip_text = _game.trade._description(item)
		_details.add_child(row)
		var picture := _relic(key, tier)
		picture.custom_minimum_size = Vector2(32, 32)
		row.add_child(picture)
		var caption := _label(row, tr(item.name), 13, Color("#f0dbbb"))
		caption.size_flags_horizontal = SIZE_EXPAND_FILL
		caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_label(row, tr("%d зол.") % item.cost, 13, GOLD)
