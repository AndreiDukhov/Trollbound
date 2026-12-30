extends ColorRect

const Rules := preload("res://network/room_rules.gd")
const TitleTheme := preload("res://view/title_theme.gd")
const LABELS := {
	"capacity": "Мест в лобби", "preparation": "До начала охоты",
	"gold": "Золото", "wood": "Древесина", "crystals": "Кристаллы", "troll_gold": "Золото"
}
var draft := Rules.DEFAULTS.duplicate()
var fields := {}
var _notice := Label.new()
var _apply := Button.new()
var _defaults := Button.new()
var _back := Button.new()
var _form := VBoxContainer.new()
var _heading := Label.new()
var _kick_id := 0
@onready var lan = get_node("/root/LanSession")


func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.01, 0.008, 0.004, 0.72)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", TitleTheme.panel(24))
	center.add_child(panel)
	var body := VBoxContainer.new()
	body.custom_minimum_size.x = 490
	body.add_theme_constant_override("separation", 13)
	panel.add_child(body)
	body.add_child(_heading)
	TitleTheme.StoneSkin.title(_heading)
	_heading.add_theme_font_size_override("font_size", 25)
	body.add_child(_form)
	_form.add_theme_constant_override("separation", 7)
	for key: String in Rules.OPTIONS:
		if key in ["gold", "troll_gold"]:
			_form.add_child(HSeparator.new())
			var label := Label.new()
			label.text = "Стартовые ресурсы людей" if key == "gold" else "Стартовые ресурсы тролля"
			TitleTheme.StoneSkin.title(label)
			label.add_theme_font_size_override("font_size", 17)
			_form.add_child(label)
		var row := HBoxContainer.new()
		_form.add_child(row)
		if key in ["gold", "wood", "crystals", "troll_gold"]:
			var icon := TextureRect.new()
			icon.custom_minimum_size = Vector2(26, 26)
			icon.texture = preload("res://view/rts_icon.gd").RESOURCES["resource_" + key.trim_prefix("troll_")]
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(icon)
		var caption := Label.new()
		caption.text = LABELS[key]
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(caption)
		var field := OptionButton.new()
		field.custom_minimum_size.x = 184
		row.add_child(field)
		fields[key] = field
	body.add_child(_notice)
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.add_theme_color_override("font_color", TitleTheme.GOLD)
	_notice.add_theme_font_size_override("font_size", 14)
	var actions := HBoxContainer.new()
	body.add_child(actions)
	for button: Button in [_back, _defaults, _apply]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(button)
	_back.text = "Назад"
	_defaults.text = "По умолчанию"
	_back.pressed.connect(hide)
	_defaults.pressed.connect(_fill.bind(Rules.DEFAULTS))
	_apply.pressed.connect(_commit)
	lan.rules_changed.connect(hide)
	lan.lobby_changed.connect(func(_msg: String) -> void:
		if not lan.voting: hide())


func open(kick_id := 0) -> void:
	_kick_id = kick_id
	var can_edit: bool = not lan.online or (lan.hosting and lan.voting)
	_apply.visible = can_edit
	_defaults.visible = can_edit and not kick_id
	_form.visible = not kick_id
	if kick_id:
		_heading.text = "Исключить игрока?"
		_apply.text = "Исключить"
		_notice.text = tr("Игрок «%s» будет отключён от лобби.") % lan.display_name(kick_id)
	else:
		_heading.text = "Правила матча"
		_apply.text = "Применить"
		_notice.text = "Изменение правил сбросит голоса всех игроков." if lan.online and can_edit else ""
		_fill(lan.rules if lan.online else draft)
	_notice.visible = not _notice.text.is_empty()
	show()
	_back.grab_focus()


func _fill(values: Dictionary) -> void:
	for key: String in fields:
		var field: OptionButton = fields[key]
		field.clear()
		for value: int in Rules.OPTIONS[key]:
			var caption := str(value)
			if key == "preparation":
				caption = tr("По карте") if value == 0 else tr("%d с") % value
			field.add_item(caption, value)
			if key == "capacity" and lan.online and value < lan.roster.size():
				field.set_item_disabled(field.item_count - 1, true)
		field.select(Rules.OPTIONS[key].find(values[key]))
		field.disabled = lan.online and not lan.hosting


func _commit() -> void:
	if _kick_id:
		lan.kick_player(_kick_id)
	else:
		var values := {}
		for key: String in fields:
			values[key] = fields[key].get_selected_id()
		if lan.online and not lan.change_rules(values):
			_notice.text = "В лобби уже больше игроков. Увеличьте число мест."
			_notice.show()
			return
		draft = values
	hide()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		hide()
