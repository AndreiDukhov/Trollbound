extends PanelContainer

signal answered(id: int, accept: bool)

const HumanMenu := preload("res://view/human_menu.gd")
const Icon := preload("res://view/rts_icon.gd")
var title := Label.new()
var detail := Label.new()
var countdown := Label.new()
var portrait := Icon.new()
var offer_id := 0


func _ready() -> void:
	hide()
	theme = HumanMenu.theme()
	add_theme_stylebox_override("panel", HumanMenu.plate("panel"))
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 340
	box.add_theme_constant_override("separation", 9)
	add_child(box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	portrait.custom_minimum_size = Vector2(62, 62)
	portrait.framed = true
	row.add_child(portrait)
	var labels := VBoxContainer.new()
	row.add_child(labels)
	labels.add_child(title)
	title.add_theme_color_override("font_color", Color("#ffda8b"))
	title.add_theme_font_size_override("font_size", 22)
	labels.add_child(countdown)
	countdown.add_theme_font_size_override("font_size", 14)
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.add_theme_font_size_override("font_size", 15)
	box.add_child(detail)
	var buttons := HBoxContainer.new()
	box.add_child(buttons)
	for accept: bool in [true, false]:
		var button := Button.new()
		button.text = tr("Принять") if accept else tr("Отказаться")
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size.y = 42
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		HumanMenu.button(button)
		button.pressed.connect(_answer.bind(accept))
		buttons.add_child(button)


func _answer(accept: bool) -> void:
	if visible:
		answered.emit(offer_id, accept)


func refresh(state, player: int, blocked: bool) -> void:
	var offer: Dictionary = state.invitations.get(player, {})
	visible = not blocked and not offer.is_empty() and state.winner.is_empty()
	if not visible:
		return
	if offer_id != offer["id"]:
		offer_id = offer["id"]
		var wolf: bool = offer["owner"] == 2
		portrait.show_mark("wolf" if wolf else "champion")
		title.text = tr("Вожак волков") if wolf else tr("Герой людей")
		detail.text = (tr("Сражайся на стороне тролля.\nПолучай опыт и усиливай Вожака.") if wolf else
			tr("Сражайся на стороне людей.\nКомандуй войсками вместе с призвавшим."))
	var left := ceili(float(offer["until"] - state.tick) / state.ticks_per_second)
	var caller := tr("Тролль · игрок 2") if offer["owner"] == 2 else tr("Игрок %d") % offer["owner"]
	countdown.text = tr("%s зовёт тебя · %d с") % [caller, left]
