extends ColorRect

signal closed()

const Looks := preload("res://data/elf_appearance.gd")
const Preview := preload("res://view/characters/builder_preview.gd")
const Title := preload("res://view/title_theme.gd")
const SIZE := Vector2(1008, 644)
const TABS := ["Одежда","Плащ","Внешность"]
const MUTED := Color("#c1ab8a")

@onready var preferences: Node = get_node("/root/PlayerSettings")
var _draft: Dictionary
var _panel := PanelContainer.new()
var _preview := Preview.new()
var _tabs: Array[Button] = []
var _poses: Array[Button] = []
var _pages: Array[VBoxContainer] = []
var _options := {}
var _captions := {}
var _notice: Label
var _cape_row: VBoxContainer
var _keep := Button.new()
var _cape_match: Button


func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = Color("#07060774")
	theme = Title.theme()
	add_child(_panel)
	var frame := Title.panel(18)
	frame.bg_color = Color("#171311fb")
	_panel.add_theme_stylebox_override("panel",frame)
	var content := _box(_panel, false, 9)
	var title := _label(content,"Внешность строителя",29)
	Title.StoneSkin.title(title)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rule(content)
	var body := _box(content,true,21)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	var left := _box(body,false,8)
	left.add_child(_preview)
	var poses := _box(left,true,3)
	for i in Preview.POSES.size():
		var button := _button(poses, Preview.POSES[i], _pose.bind(i))
		button.toggle_mode = true
		_poses.append(button)
	var right := _box(body,false,10)
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	var tabs := _box(right,true,2)
	for i in TABS.size():
		var button := _button(tabs,TABS[i],_change_page.bind(i))
		button.toggle_mode = true
		_tabs.append(button)
		var page := _box(right,false,9)
		page.visible = i == 0
		_pages.append(page)
	_rule(_pages[0])
	_outfits(_pages[0])
	for key in ["cloth","shirt","leather","metal"]:
		_palette(_pages[0],key)
	_capes(_pages[1])
	_appearance(_pages[2])
	_rule(content)
	var footer := _box(content,true,8)
	var reset := _button(footer,"Сбросить",_apply_draft.bind({}))
	reset.size_flags_horizontal = SIZE_SHRINK_BEGIN
	reset.custom_minimum_size.x = 143
	_notice = _label(footer,"",14,MUTED)
	_notice.size_flags_horizontal = SIZE_EXPAND_FILL
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var back := _button(footer,"Назад",_close)
	back.size_flags_horizontal = SIZE_SHRINK_END
	back.custom_minimum_size.x = 142
	var save := _button(footer,"Сохранить",_save)
	save.size_flags_horizontal = SIZE_SHRINK_END
	save.custom_minimum_size.x = 176
	save.add_theme_stylebox_override("normal",save.get_theme_stylebox("pressed"))
	resized.connect(_fit)
	_panel.minimum_size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	var target := SIZE.max(_panel.get_combined_minimum_size())
	var scale_factor := clampf(minf((size.x-26.)/target.x, (size.y-24.)/target.y),.1,1.35)
	_panel.size = target
	_panel.scale = Vector2.ONE*scale_factor
	_panel.position = (size - target*scale_factor)*.5


func _box(parent: Control, horizontal: bool, gap: int) -> BoxContainer:
	var box: BoxContainer = HBoxContainer.new() if horizontal else VBoxContainer.new()
	box.add_theme_constant_override("separation",gap)
	parent.add_child(box)
	return box


func _label(parent: Control, caption: String, pixels: int, tint := Title.GOLD) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size",pixels)
	label.add_theme_color_override("font_color",tint)
	parent.add_child(label)
	return label


func _rule(parent: Control) -> void:
	var line := ColorRect.new()
	line.custom_minimum_size.y = 1
	line.color = Color("#775734")
	parent.add_child(line)


func _button(parent: Control, caption: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 37
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _outfits(parent: Control) -> void:
	var heading := _box(parent,true,10)
	_label(heading,"Комплект",18).size_flags_horizontal = SIZE_EXPAND_FILL
	_keep.text = "Сохранить цвета"
	_keep.toggle_mode = true
	_keep.custom_minimum_size = Vector2(214, 36)
	_keep.tooltip_text = "Сменить только крой и наплечники"
	_keep.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	heading.add_child(_keep)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",7)
	grid.add_theme_constant_override("v_separation",6)
	parent.add_child(grid)
	_options.outfit = []
	for i in Looks.WARDROBES.size():
		var button := _button(grid,Looks.OPTIONS.outfit[i],_outfit.bind(i))
		button.toggle_mode = true
		button.custom_minimum_size.y = 41
		var preset: Dictionary = Looks.WARDROBES[i]
		var ribbon := _box(button,false,0)
		ribbon.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		ribbon.position = Vector2(24,9)
		for key in ["cloth","metal","leather"]:
			var fabric := ColorRect.new()
			fabric.color = Looks.color(key,preset[key])
			fabric.custom_minimum_size = Vector2(10,8)
			ribbon.add_child(fabric)
		_options.outfit.append(button)


func _capes(parent: Control) -> void:
	_rule(parent)
	_label(parent,"Длина и крой",18)
	_styles(parent, "cape", 2)
	_cape_row = _box(parent,false,10)
	_palette(_cape_row,"cape_color")
	_rule(parent)
	var note := _label(parent,"Цвет игрока зависит от выбора в лобби. В примерочной он нефритовый.",15,MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _appearance(parent: Control) -> void:
	_rule(parent)
	_label(parent, Looks.LABELS.hair,18)
	_styles(parent,"hair",3)
	for key in ["hair_color","skin","eyes"]:
		_palette(parent,key)


func _styles(parent: Control, key: String, columns: int) -> void:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation",5)
	grid.add_theme_constant_override("v_separation",6)
	parent.add_child(grid)
	_options[key] = []
	for i in Looks.OPTIONS[key].size():
		var button := _button(grid,Looks.OPTIONS[key][i],_choose.bind(i,key))
		button.toggle_mode = true
		_options[key].append(button)


func _palette(parent: Control, key: String) -> void:
	var block := _box(parent,false,4)
	var heading := _box(block,true,6)
	_label(heading, Looks.LABELS[key],16).size_flags_horizontal = SIZE_EXPAND_FILL
	_captions[key] = _label(heading,"",14,MUTED)
	var row := _box(block,true,7)
	_options[key] = []
	for i in Looks.OPTIONS[key].size():
		var button := _button(row,"",_choose.bind(i,key))
		button.tooltip_text = Looks.OPTIONS[key][i]
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(40,31)
		button.size_flags_horizontal = SIZE_SHRINK_BEGIN
		if key == "cape_color" and i == 8:
			_cape_match = button
		else:
			_swatch(button,Looks.color(key,i))
		_options[key].append(button)


func _swatch(button: Button, tint: Color) -> void:
	for state in ["normal","hover","pressed","hover_pressed","focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = tint
		box.set_corner_radius_all(4)
		var chosen: bool = state in ["pressed","hover_pressed"]
		box.border_color = Color("#ffe4a3") if chosen else (Color("#b79c72") if state!="normal" else Color("#675544"))
		box.set_border_width_all(3 if chosen else 1)
		box.shadow_size = 3 if chosen else 1
		box.shadow_color = Color("#ca913344") if chosen else Color("#080705")
		if state=="focus":
			box.draw_center = false
		button.add_theme_stylebox_override(state,box)
	button.add_theme_color_override("font_pressed_color",Color("#fff6d8"))
	button.add_theme_color_override("font_outline_color",Color("#241b14"))
	button.add_theme_constant_override("outline_size",4)


func open() -> void:
	show()
	_notice.text = "Перетащи для поворота, крути колесо для приближения"
	_keep.button_pressed = false
	_apply_draft(preferences.elf_appearance)
	_pose(0)
	_change_page(0)
	_fit()


func _pose(index: int) -> void:
	for i in _poses.size():
		_poses[i].set_pressed_no_signal(i==index)
	_preview.set_pose(index)


func _change_page(index: int) -> void:
	for i in _tabs.size():
		_tabs[i].set_pressed_no_signal(i==index)
		_pages[i].visible = i==index
	if index == 2:
		_pose(0)
	_preview.focus_page(index)


func _outfit(index: int) -> void:
	if _keep.button_pressed:
		_choose(index,"outfit")
	else:
		_draft.merge(Looks.WARDROBES[index],true)
		_refresh()


func _apply_draft(value: Dictionary) -> void:
	_draft = Looks.normalize(value)
	_refresh()


func _choose(index: int, key: String) -> void:
	_draft[key] = index
	_refresh()


func _refresh() -> void:
	_swatch(_cape_match,Looks.color("cloth",_draft.cloth))
	for key: String in _options:
		for i in _options[key].size():
			var button: Button = _options[key][i]
			var selected: bool = _draft[key]==i
			button.set_pressed_no_signal(selected)
			if _captions.has(key):
				button.text = "✓" if selected else ""
		if _captions.has(key):
			_captions[key].text = Looks.OPTIONS[key][_draft[key]]
	_cape_row.visible = _draft.cape != 3
	_preview.apply(_draft)


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _save() -> void:
	if preferences.save_elf_appearance(_draft) == OK:
		_close()
	else:
		_notice.text = "Не удалось сохранить внешность"


func _close() -> void:
	hide()
	closed.emit()
