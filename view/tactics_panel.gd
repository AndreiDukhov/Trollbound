extends PanelContainer

const MatchState := preload("res://simulation/match_state.gd")
const Icon := preload("res://view/rts_icon.gd")
const Art := preload("res://view/faction_art.gd")
const StoneSkin := preload("res://view/stone_skin.gd")
const HumanMenu := preload("res://view/human_menu.gd")
const HumanChoice := preload("res://view/human_choice.gd")

signal action(command: String, option: String)

var state: MatchState
var player: int = 1
var mode: String = ""
var anchor := Vector2i(-1, -1)
var title: Label
var stat_switch: Button
var growth_switch := Button.new()
var grid: GridContainer
var choices: Dictionary = {}
var slot_buttons: Dictionary = {}
var scrolling: ScrollContainer
var close := Button.new()
var emblem := Icon.new()
var balances: Dictionary = {}
@onready var bindings: Node = get_node("/root/PlayerSettings")

const TITLES := {
	"build": "Строительство", "skills": "Способности", "stats": "Характеристики", "stat_shop": "Характеристики",
	"research": "Исследовательский центр", "elf_shop": "Волшебная лавка",
	"specialize": "Специализация башни", "engineers": "Казарма инженеров", "woodcutters": "Наём лесорубов", "infantry": "Наём пехоты", "wolves": "Наём волков", "champions": "Призыв героя"
}
const STAT_LABELS := {
	"power": "Сила атаки", "health": "Максимум ХП", "armor": "Броня", "mana": "Максимум маны",
	"attack_speed": "Темп атаки", "regeneration": "Регенерация ХП", "move_speed": "Скорость движения", "magic_power": "Магическая сила",
	"magic_resist": "Сопротивление магии", "mana_regeneration": "Регенерация маны"
}


func configure(simulation: MatchState) -> void:
	state = simulation
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	var header := HBoxContainer.new()
	box.add_child(header)
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	emblem.custom_minimum_size = Vector2(34, 34)
	header.add_child(emblem)
	title = Label.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 19)
	StoneSkin.title(title)
	header.add_child(title)
	growth_switch.focus_mode = Control.FOCUS_NONE
	growth_switch.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	growth_switch.add_theme_font_size_override("font_size", 14)
	growth_switch.pressed.connect(_switch_growth_page)
	header.add_child(growth_switch)
	stat_switch = Button.new()
	stat_switch.focus_mode = Control.FOCUS_NONE
	stat_switch.pressed.connect(_switch_stat_mode)
	header.add_child(stat_switch)
	close.text = "×"
	close.tooltip_text = "Закрыть"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(close_panel)
	header.add_child(close)
	scrolling = ScrollContainer.new()
	scrolling.custom_minimum_size = Vector2(0, 205)
	scrolling.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scrolling)
	grid = GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	scrolling.add_child(grid)
	get_viewport().size_changed.connect(_fit_menu)
	hide()


func close_panel() -> void:
	mode = ""
	hide()


func open_panel(next_mode: String, player_id: int, building_anchor: Vector2i = Vector2i(-1, -1)) -> void:
	if next_mode == mode and player_id == player and anchor == building_anchor:
		close_panel()
		return
	mode = next_mode
	player = player_id
	anchor = building_anchor
	for child: Node in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	choices.clear()
	slot_buttons.clear()
	var data: Dictionary
	match mode:
		"build":
			data = state.content["buildings"]
		"skills":
			data = state.abilities_for(player)
		"stats", "stat_shop":
			data = state.content["hero"]["stats"]
		"research":
			data = state.content["research"]
		"elf_shop":
			data = state.content["elf_supplies"]
		"engineers":
			data = state.content["engineers"]["tiers"]
		"woodcutters":
			data = state.content["forestry"]["tiers"]
		"infantry":
			data = state.content["military"]["infantry"]["tiers"]
		"wolves":
			data = {"wolf": state.content["military"]["wolves"]}
			for id: int in state.units:
				if id != 2 and not state._bots.has(id):
					data[str(id)] = true
		"champions":
			for id: int in state.units:
				if id != player and id != 2 and not state._bots.has(id):
					data[str(id)] = true
		"specialize":
			data = state.content["buildings"]
	var ordered := data.keys()
	if mode == "build":
		for key: String in ["wall", "tower", "gate", "camp"]:
			ordered.erase(key)
			ordered.push_front(key)
	for key: String in ordered:
		if mode == "build" and state.build_kind("build:" + key).is_empty():
			continue
		if mode == "specialize" and not data[key].get("specialization", false):
			continue
		if mode == "skills" and player == 2:
			_add_skill_row(key)
		else:
			_add_choice(key, false)
	if mode == "skills" and player == 2:
		var label := Label.new()
		label.text = "Пассивные навыки · не занимают места"
		label.add_theme_font_size_override("font_size", 14)
		label.add_theme_color_override("font_color", Color("#e6bc7e"))
		grid.add_child(label)
		var passives := GridContainer.new()
		passives.columns = 2
		passives.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(passives)
		for key: String in state.content["hero"]["passives"]:
			_add_choice(key, true, passives)
	_style_menu()
	_fit_menu()
	scrolling.scroll_vertical = 0
	show()
	refresh()


func _style_menu() -> void:
	var human := player != 2
	add_theme_stylebox_override("panel", HumanMenu.plate("panel") if human else StoneSkin.panel(12))
	emblem.visible = human
	emblem.show_mark({
		"build": "build", "research": "study", "infantry": "barracks", "engineers": "repair",
		"woodcutters": "mill", "specialize": "tower", "champions": "champion", "elf_shop": "elf_shop"
	}.get(mode, "study"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if human else HORIZONTAL_ALIGNMENT_LEFT
	close.custom_minimum_size = Vector2(34, 34)
	close.text = "" if human else "×"
	close.icon = Icon.roster_image("cancel_order") if human else null
	close.add_theme_constant_override("icon_max_width", 26)
	for style: String in ["normal", "hover", "disabled", "pressed"]:
		if human:
			close.add_theme_stylebox_override(style, HumanMenu.plate(style))
		else:
			close.remove_theme_stylebox_override(style)


func _fit_menu() -> void:
	if mode.is_empty():
		return
	var screen := get_viewport_rect().size
	var human := player != 2
	var book := mode == "skills" and player == 2
	var growth := book or mode in ["stats", "stat_shop"]
	var menu_width := minf(610 if human or growth else 426, screen.x - 28)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if growth else TextServer.OVERRUN_NO_TRIMMING
	grid.columns = 2 if not book and menu_width >= 420 else 1
	var rows := ceili(float(choices.size()) / grid.columns)
	var dock_scale := minf(screen.x / 2172.0, screen.y / 1200.0)
	var space := maxf(64, screen.y - dock_scale * 360 - 140)
	var row_height := clampi(floori((space + 6) / maxi(1, rows)) - 6, 48, 58)
	for choice: Button in choices.values():
		if choice is HumanChoice:
			choice.fit_height(row_height)
	var content_height := rows * (row_height + 6 if human and mode != "skills" else 60) - 6
	scrolling.custom_minimum_size.y = minf(space, maxi(0, content_height) if human or growth else 205)
	if book:
		scrolling.custom_minimum_size.y = minf(space, grid.get_combined_minimum_size().y)
	offset_left = -menu_width - 14
	offset_bottom = offset_top + scrolling.custom_minimum_size.y + (68 if human else 66)


func _choice_icon(key: String) -> String:
	match mode:
		"woodcutters", "engineers", "infantry":
			return Icon.crew_portrait({"woodcutters": "woodcutter", "engineers": "engineer", "infantry": "infantry"}[mode], int(key))
		"champions":
			return "champion"
		"research":
			return "study:" + key
		"elf_shop":
			return "supply:" + key
	return key


func _add_skill_row(key: String) -> void:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(row)
	row.add_theme_constant_override("separation", 6)
	_add_choice(key, false, row)
	_add_choice(key, true, row)
	var learn: Button = choices["+" + key]
	learn.size_flags_horizontal = Control.SIZE_FILL
	learn.custom_minimum_size.x = 116
	var slot := Button.new()
	slot.focus_mode = Control.FOCUS_NONE
	slot.custom_minimum_size.x = 104
	slot.add_theme_font_size_override("font_size", 14)
	slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	slot.pressed.connect(_toggle_skill.bind(key))
	row.add_child(slot)
	slot_buttons[key] = slot


func _toggle_skill(key: String) -> void:
	action.emit("unequip_skill" if state.hunter_slots.has(key) else "equip_skill", key)


func _refresh_slot(key: String) -> void:
	var slot: Button = slot_buttons[key]
	var index := state.hunter_slots.find(key)
	slot.disabled = index < 0 and not state.hunter_slots.has("")
	var caption := tr("Убрать") if index >= 0 else tr("Выбрать")
	if slot.text != caption:
		slot.text = caption
		slot.add_theme_color_override("font_color", Color("#ffbb8b") if index >= 0 else Color("#bdeca2"))
	if index >= 0:
		slot.tooltip_text = tr("Убрать из ячейки %d. Ранг и перезарядка сохранятся.") % (index + 1)
	elif slot.disabled:
		slot.tooltip_text = "Панель заполнена. Сначала убери один из выбранных навыков."
	else:
		slot.tooltip_text = "Добавить в первую свободную ячейку. Применять можно после изучения."


func _add_choice(key: String, learn: bool, parent: Container = null) -> void:
	var card := player != 2 and mode != "skills"
	var button := HumanChoice.new() if card else Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 54)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 13)
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.pressed.connect(_choose.bind("learn" if learn else mode, key))
	(parent if parent != null else grid).add_child(button)
	var id := "+" + key if learn else key
	choices[id] = button
	if button is HumanChoice:
		button.setup(_choice_icon(key))
	elif player != 2:
		HumanMenu.button(button)
	if mode == "skills" and not learn:
		if player == 2:
			button.icon = Art.troll_skill(key)
			button.expand_icon = true
			button.add_theme_constant_override("icon_max_width", 38)
			button.add_theme_color_override("icon_disabled_color", Color("#c4bab0"))
		else:
			var mark := Icon.new()
			mark.position = Vector2(6, 7)
			mark.size = Vector2(26, 26)
			mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
			button.add_child(mark)
			mark.show_mark("ability:" + key)
			button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var cooldown := ProgressBar.new()
		cooldown.name = "Cooldown"
		cooldown.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cooldown.show_percentage = false
		cooldown.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		cooldown.offset_top = -4
		button.add_child(cooldown)


func refresh() -> void:
	if mode in ["research", "engineers", "specialize", "elf_shop", "woodcutters", "infantry", "wolves", "champions"] and anchor.x >= 0 and not state.buildings.has(anchor):
		close_panel()
	if mode == "specialize" and anchor.x >= 0:
		var tower := state.building_at(anchor)
		if tower.get("kind") != "tower" or int(tower.get("level", 0)) != 1:
			close_panel()
	if mode.is_empty():
		return
	var heading: String = tr(TITLES[mode])
	if mode == "champions" and choices.is_empty():
		heading = tr("Нужен погибший игрок-союзник")
	growth_switch.visible = player == 2 and mode in ["skills", "stats", "stat_shop"]
	if growth_switch.visible:
		var book := mode == "skills"
		var points := state.hero.stat_points if book else state.hero.ability_points
		var caption := tr("Характеристики") if book else tr("Навыки")
		growth_switch.text = tr("%s · %d очк.") % [caption, points]
		growth_switch.tooltip_text = "%s  [%s]" % [caption, bindings.binding_label("menu_secondary" if book else "menu_top")]
		growth_switch.modulate = Color("#ffdc82") if points > 0 else Color.WHITE
	if mode == "skills" and player == 2:
		var slots := state.hunter_slots
		heading = tr("Навыки · %d/%d · %d очк.") % [slots.size() - slots.count(""), slots.size(), state.hero.ability_points]
	stat_switch.visible = mode in ["stats", "stat_shop"]
	if mode == "stats":
		heading += tr(" · %d очк.") % state.hero.stat_points
		stat_switch.text = tr("За золото")
	elif mode == "stat_shop":
		stat_switch.text = tr("За очки")
	title.text = heading
	balances = {"gold": state.gold[player], "wood": state.wood[player], "crystals": state.crystals[player]}
	var tech := state.tech_level(player) if mode == "build" else 0
	for id: String in choices:
		var button: Button = choices[id]
		var key := id.trim_prefix("+")
		match mode:
			"build":
				var definition: Dictionary = state.content["buildings"][key]
				var tier := int(definition.get("tech", 0))
				var price := state._price(definition)
				var cost := _price_text(price)
				var shortage := state.resource_shortage(player, price)
				button.disabled = tech < tier
				var lock := tr("Нужна ратуша Т%d") % tier if button.disabled else ""
				(button as HumanChoice).offer(tr(definition["name"]), price, balances, lock)
				var description: String = tr(definition.get("description", ""))
				var width := int(definition["size"])
				var depth := int(definition.get("depth", width))
				var requirement := tr("\nТребуется ратуша уровня %d.") % tier if tier > 0 else ""
				var hint := tr("%s\n%s\nЦена: %s   ·   %d×%d клетки\nСтроительство: %.1f с после подхода%s") % [
					tr(definition["name"]), description, cost, width, depth,
					float(state.construction_ticks) / state.ticks_per_second, requirement
				]
				if not shortage.is_empty():
					hint += "\n" + shortage
				button.tooltip_text = hint
			"skills":
				_update_ability_button(button, key, id.begins_with("+"))
			"stats", "stat_shop":
				var paid := mode == "stat_shop"
				var perk := "+%s" % state.content["hero"]["stats"][key]
				button.text = "%s\n%s" % [tr(STAT_LABELS[key]), perk]
				if paid:
					var cost := state.stat_upgrade_cost()
					button.text += tr(" · %d зол.") % cost
					var reason := state.stat_purchase_error(key)
					button.disabled = not reason.is_empty()
					button.tooltip_text = tr("Постоянное усиление · %d зол.") % cost
					if not reason.is_empty():
						button.tooltip_text += "\n" + reason
				else:
					button.disabled = state.hero.stat_points <= 0
					button.tooltip_text = "Постоянное усиление · 1 очко уровня"
				if key == "armor":
					button.tooltip_text += tr("\nБроня снижает входящий физический урон.")
			"research":
				var definition: Dictionary = state.content["research"][key]
				var rank := state.projected_research_rank(player, key)
				var name: String = tr(definition["name"])
				if not definition.get("once", false):
					name += " %d" % (rank + 1)
				_job_button(button, name, tr(definition["description"]), "research", key)
			"elf_shop":
				var item: Dictionary = state.content["elf_supplies"][key]
				_job_button(button, tr(item["name"]), tr(item.get("description", "")), "elf_purchase", key)
			"specialize":
				var variant: Dictionary = state.content["buildings"][key]
				var description := tr("%s\nБазовые параметры · %.1f урона, %.1f кл., %.2f с между выстрелами.") % [
					tr(variant["description"]), variant["damage"], variant["range"], variant["shot_interval"]]
				_job_button(button, tr(variant["name"]), description, "specialize", key)
			"infantry", "wolves":
				if mode == "wolves" and key != "wolf":
					var rules: Dictionary = state.content["military"]["wolf_leader"]
					var hint := tr("%d ХП · %d урона · %d брони\nПогибший игрок сможет принять призыв и управлять Вожаком. Опыт за урон, очки за уровни. При отказе золото вернётся.") % [rules["health"], rules["damage"], rules["armor"]]
					_job_button(button, tr("Вожак волков · игрок %s") % key, hint, "hire_leader", key)
					continue
				var data: Dictionary = state.content["military"]["wolves"] if mode == "wolves" else state.content["military"]["infantry"]["tiers"][key]
				var name := tr(data["name"]) if mode == "wolves" else tr("%s · Т%s") % [tr(data["name"]), key]
				var description := tr("%d ХП · %d урона за удар · %.1f кл./с") % [data["health"], data["damage"], data["speed"]]
				if data.has("armor"):
					description += tr("\n%d брони · %.2f с между ударами") % [data["armor"], data["interval"]]
				if mode == "wolves":
					description += tr("\nАтакует ближайших врагов. %s + %s по земле — добавить точку маршрута.") % [bindings.binding_label("queue"), bindings.binding_label("order")]
				_job_button(button, name, description, "hire_wolf" if mode == "wolves" else "hire_infantry", key)
			"champions":
				var description := tr("Игрок сможет принять призыв и вернуться героем. Вы вместе управляете солдатами и инженерами. При отказе ресурсы вернутся.")
				_job_button(button, tr("Игрок %s") % key, description, "hire_champion", key)
			"woodcutters":
				var tier: Dictionary = state.content["forestry"]["tiers"][key]
				var description := tr("Груз до %d древесины · рубит %d ед./с.\nСдаёт древесину на ближайшую доступную лесопилку игрока.") % [
					tier["load"], tier["chop_per_second"]]
				var name := tr("%s · %d др. за рейс") % [tr(tier["name"]), tier["load"]]
				_job_button(button, name, description, "hire_woodcutter", key)
			"engineers":
				var tier: Dictionary = state.content["engineers"]["tiers"][key]
				var description := tr("%d ХП · Ремонт +%d ХП за такт.\nПКМ по повреждённому зданию — чинить. Delete — распустить выбранного.") % [tier["health"], tier["repair"]]
				_job_button(button, tr(tier["name"]), description, "hire_engineer", key)


func _price_text(price: Dictionary) -> String:
	var resources := PackedStringArray()
	for resource: String in ["gold", "wood", "crystals"]:
		if int(price.get(resource, 0)) > 0:
			var suffix: String = {"gold": tr("з."), "wood": tr("др."), "crystals": tr("кр.")}[resource]
			resources.append("%d %s" % [price[resource], suffix])
	return " · ".join(resources) if not resources.is_empty() else tr("Бесплатно")


func _job_button(button: Button, name: String, description: String, action: String, key: String) -> void:
	var job := state.building_order_info(player, anchor, action, key)
	var reason: String = job["error"]
	var cost := _price_text(job["price"]) if job.has("price") else ""
	var details := cost if reason.is_empty() else reason
	if button is HumanChoice:
		var lock := "" if job.get("shortage") == reason else reason
		button.offer(name, job.get("price", {}), balances, lock)
	else:
		button.text = "%s\n%s" % [name, details]
	var hint := "%s\n%s\n%s" % [name, description, details]
	if not reason.is_empty() and not cost.is_empty():
		hint += "\n" + cost
	button.tooltip_text = hint
	button.disabled = not reason.is_empty()


func _passive_effect(definition: Dictionary, rank: int) -> String:
	var bonus := float(definition.bonus)
	var percent := bool(definition.get("percent", false))
	var step := roundi(bonus * 100.0 if percent else bonus)
	var suffix := "%" if percent else ""
	var effect := "%s  +%d%s" % [tr(definition.effect), step * rank, suffix]
	if rank < 3:
		effect += "  →  +%d%s" % [step * (rank + 1), suffix]
	return effect


func _update_ability_button(button: Button, key: String, learn: bool) -> void:
	var definition := state.ability_definition(player, key)
	var passive := definition.is_empty()
	if passive:
		definition = state.content["hero"]["passives"][key]
	var rank := int(state.hero.skills.get(key, state.hero.passives.get(key, 0)))
	if learn:
		button.disabled = state.hero.ability_points <= 0 or rank >= 3 or state.hero.level < int(definition.get("requires", 1))
		if passive:
			var effect := _passive_effect(definition, rank)
			var cost := tr("Максимальный ранг") if rank == 3 else tr("Следующий ранг стоит 1 очко навыков")
			button.text = "%s  ·  %d/3\n%s" % [tr(definition.name), rank, effect]
			button.tooltip_text = tr("%s · Пассивный навык\n%s\n\n%s\n%s") % [tr(definition.name), tr(definition.description), effect, cost]
			return
		button.text = tr("+ %s\nРанг %d / 3") % [tr(definition["name"]), rank]
		if slot_buttons.has(key):
			var caption := tr("Изучить") if rank == 0 else (tr("Улучшить") if rank < 3 else tr("Максимум"))
			if state.hero.level < int(definition["requires"]):
				caption = tr("Нужен ур. %d") % definition["requires"]
			button.text = tr("%s\nРанг %d / 3") % [caption, rank]
		button.tooltip_text = tr(definition.get("description", definition["name"]))
		return
	if slot_buttons.has(key):
		_refresh_slot(key)
	var cooldown := maxi(0, int(state.units[player].cooldowns.get(key, 0)) - state.tick)
	var full_cooldown := state.ability_cooldown(player, key)
	var cost := tr("%d маны   ·   %.1f с") % [int(definition["mana"]), full_cooldown]
	if player != 2:
		cost += tr("   ·   Ур. %d") % maxi(1, state.tech_level(player))
	button.text = "%s  %s\n%s" % [
		bindings.binding_label(state.ability_set(player) + ":" + key), tr(definition["name"]), tr("Готово через %.1f с") % (float(cooldown) / state.ticks_per_second) if cooldown > 0 else cost
	]
	var notes := "%s\n%s" % [tr(definition.get("description", "")), cost]
	if definition.has("range"):
		notes += tr("\nДальность %s клеток") % definition["range"]
	if definition.has("duration"):
		notes += tr("\nДлительность %s с") % definition["duration"]
	button.tooltip_text = notes
	var meter: ProgressBar = button.get_node("Cooldown")
	meter.visible = cooldown > 0
	meter.max_value = full_cooldown * state.ticks_per_second
	meter.value = cooldown
	button.disabled = not state.ability_error(player, key).is_empty()


func _switch_growth_page() -> void:
	open_panel("stats" if mode == "skills" else "skills", player, anchor)


func _switch_stat_mode() -> void:
	open_panel("stat_shop" if mode == "stats" else "stats", player, anchor)


func _choose(kind: String, key: String) -> void:
	if kind == "build" and state.tech_level(player) < int(state.content["buildings"][key].get("tech", 0)):
		return
	action.emit(kind, key)
