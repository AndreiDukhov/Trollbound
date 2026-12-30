extends Control

const MATCH_SCENE := preload("res://view/match.tscn")
const SettingsPanel := preload("res://view/settings_panel.gd")
const StoneSkin := preload("res://view/stone_skin.gd")
const TitleTheme := preload("res://view/title_theme.gd")
const LanBrowser := preload("res://view/lan_browser.gd")
const SessionSetup := preload("res://view/session_setup.gd")
const ElfCustomizer := preload("res://view/elf_customizer.gd")

const TITLE_ATLAS := preload("res://view/title_art/menu_atlas.png")
const TITLE_PLATE := preload("res://view/title_plate.gdshader")
const TITLE_ICONS := {
	"Solo": Vector4(120, 342, 54, 51), "Online": Vector4(123, 432, 54, 49),
	"Lan": Vector4(123, 516, 53, 49), "Customize": Vector4(123, 601, 54, 49),
	"Settings": Vector4(123, 687, 53, 50), "Quit": Vector4(124, 774, 52, 50),
}
var last_front_button: Button
var language := Button.new()
var history := Button.new()
var report := preload("res://view/match_report.gd").new()
@onready var preferences: Node = get_node("/root/PlayerSettings")
var customizer: ElfCustomizer
var game_version := str(ProjectSettings.get_setting("application/config/version", ""))
@onready var server_browser: LanBrowser = $ServerBrowser
var network_page := ""
var network_origin := ""
var lobby_title := ""
var room_options := preload("res://view/room_options.gd").new()
var rules_button := Button.new()

@onready var menu_content: VBoxContainer = $Center/Panel/Margin/Content
@onready var setup: SessionSetup = $SessionSetup
@onready var lan: Node = get_node("/root/LanSession")
@onready var front: Control = $Front
@onready var nickname: LineEdit = $Center/Panel/Margin/Content/Nickname
@onready var password: LineEdit = $Center/Panel/Margin/Content/Password


func _ready() -> void:
	get_node("/root/GameMusic").enter_menu()
	theme = TitleTheme.theme()
	$Center/Panel.add_theme_stylebox_override("panel", TitleTheme.panel())
	StoneSkin.title(menu_content.get_node("Title"))
	_style_front()
	var settings := SettingsPanel.new()
	add_child(settings)
	settings.color = Color(0.035, 0.027, 0.022, 0.16)
	var actions := $Front/Inset/Content
	actions.get_node("Solo").pressed.connect(_open_setup.bind(false))
	actions.get_node("Lan").pressed.connect(_open_lan)
	actions.get_node("Online").pressed.connect(_open_online)
	actions.get_node("Customize").pressed.connect(_open_elf_customizer)
	actions.get_node("Settings").pressed.connect(func() -> void:
		front.hide()
		settings.open_panel())
	settings.dismissed.connect(front.show)
	actions.get_node("Quit").pressed.connect(func() -> void: get_tree().quit())
	menu_content.get_node("Back").pressed.connect(_back_from_lan)
	setup.configure(lan.map_presets)
	rules_button.text = "Правила матча"
	menu_content.add_child(rules_button)
	menu_content.move_child(rules_button, menu_content.get_node("NetworkActions").get_index())
	add_child(room_options)
	rules_button.pressed.connect(room_options.open)
	setup.options_requested.connect(room_options.open)
	setup.confirmed.connect(_confirm_setup)
	setup.cancelled.connect(_cancel_setup)
	menu_content.get_node("NetworkActions/Host").pressed.connect(_host)
	menu_content.get_node("NetworkActions/Join").pressed.connect(_join)
	lan.lobby_changed.connect(_network_status)
	lan.voting_opened.connect(_open_setup.bind(true))
	lan.voting_updated.connect(setup.update_counts)
	lan.chat_received.connect(setup.chat.receive)
	setup.chat.sent.connect(lan.send_chat)
	lan.launch.connect(_start_lan_match)
	preferences.language_changed.connect(_refresh_language)
	_refresh_language()
	menu_content.get_node("Browse").pressed.connect(_show_network.bind("create"))
	server_browser.create_requested.connect(_show_network.bind("create"))
	server_browser.direct_requested.connect(_show_network.bind("direct"))
	server_browser.join_requested.connect(_join_form)
	nickname.text = get_node("/root/PlayerSettings").values.nickname
	lan.ping_updated.connect(setup.update_pings)
	server_browser.back_requested.connect(_front_from_browser)
	add_child(report)
	setup.history_requested.connect(report.open_history)
	MenuClick.bind_menu(self)
	if lan.online and lan.voting:
		network_origin = "browser"
		_open_setup(true)
		setup.update_counts(lan.vote_counts, lan.ready_ids, lan.roster.size())
		for line: Array in lan.recent_chat:
			setup.chat.receive.callv(line)
	elif not lan.match_error.is_empty():
		_open_online()
		_network_status(lan.match_error)
		lan.match_error = ""


func _style_front() -> void:
	get_window().title = "Trollbound"
	var face := SystemFont.new()
	face.font_names = PackedStringArray(["Cambria", "Georgia", "Liberation Serif", "DejaVu Serif"])
	var inset := StyleBoxEmpty.new()
	inset.content_margin_left = 135
	var actions := $Front/Inset/Content
	for action: Button in actions.get_children():
		var material := _add_title_plate(action)
		material.set_shader_parameter("icon_region", TITLE_ICONS[str(action.name)])
		for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			action.add_theme_stylebox_override(state, inset)
		action.add_theme_font_override("font", face)
		action.add_theme_constant_override("outline_size", 2)
		action.add_theme_color_override("font_outline_color", Color("#37210f"))
		for tint in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			action.add_theme_color_override(tint, Color("#ffe4aa"))
		action.add_theme_color_override("font_disabled_color", Color("#bcaa91"))
		action.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		action.mouse_entered.connect(action.grab_focus)
		action.focus_entered.connect(func() -> void:
			last_front_button = action
			material.set_shader_parameter("highlight", 1.0))
		action.focus_exited.connect(func() -> void: material.set_shader_parameter("highlight", 0.0))
		action.button_down.connect(func() -> void: material.set_shader_parameter("brightness", 0.76))
		action.button_up.connect(func() -> void: material.set_shader_parameter("brightness", 1.0))
	var version: Label = $Version
	var plaque := _add_title_plate(version)
	plaque.set_shader_parameter("show_icon", false)
	plaque.set_shader_parameter("version_plate", true)
	version.add_theme_font_override("font", face)
	version.add_theme_font_size_override("font_size", 23)
	version.add_theme_color_override("font_color", Color("#ffe4aa"))
	version.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	version.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	version.size = Vector2(192, 52)
	language.name = "Language"
	language.size = version.size
	language.add_theme_font_override("font", face)
	language.add_theme_font_size_override("font_size", 23)
	language.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "focus"]:
		language.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	language.add_theme_color_override("font_color", Color("#ffe4aa"))
	language.add_theme_color_override("font_hover_color", Color("#fff9d4"))
	language.tooltip_text = "Язык интерфейса"
	front.add_child(language)
	var language_plate := _add_title_plate(language)
	language_plate.set_shader_parameter("show_icon", false)
	language_plate.set_shader_parameter("version_plate", true)
	language.mouse_entered.connect(func() -> void: language_plate.set_shader_parameter("brightness", 1.4))
	language.mouse_exited.connect(func() -> void: language_plate.set_shader_parameter("brightness", 1.0))
	language.pressed.connect(func() -> void:
		preferences.set_language("en" if preferences.values.language == "ru" else "ru"))
	history.text = "История матчей"
	history.size = Vector2(238, 50)
	history.add_theme_font_size_override("font_size", 21)
	history.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	front.add_child(history)
	history.pressed.connect(report.open_history)
	last_front_button = actions.get_node("Solo")
	front.visibility_changed.connect(_front_visibility_changed)
	resized.connect(_fit_front)
	_fit_front()
	last_front_button.grab_focus()


func _add_title_plate(control: Control) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = TITLE_PLATE
	var art := TextureRect.new()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.show_behind_parent = true
	art.texture = TITLE_ATLAS
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.material = material
	control.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return material


func _fit_front() -> void:
	var factor := minf(size.y / 941.0, size.x / 850.0)
	var stage: Control = $Front/Inset
	stage.scale = Vector2.ONE * factor
	stage.position = Vector2(maxf(0, size.x - 1672 * factor) * 0.12, (size.y - 941 * factor) * 0.5)
	var version: Label = $Version
	version.scale = Vector2.ONE * factor
	version.position = size - (version.size + Vector2(21, 29)) * factor
	language.scale = version.scale
	language.position = Vector2(version.position.x, 23 * factor)
	history.scale = version.scale
	history.position = Vector2(size.x - (history.size.x + 21) * factor, 83 * factor)


func _refresh_language() -> void:
	language.text = preferences.LANGUAGES["en" if preferences.values.language == "ru" else "ru"]
	$Version.text = tr("Версия %s") % game_version
	for action: Button in $Front/Inset/Content.get_children():
		var face := action.get_theme_font("font")
		var width := face.get_string_size(tr(action.text), HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
		action.add_theme_font_size_override("font_size", mini(32, floori(32.0 * 276.0 / maxf(1, width))))


func _front_visibility_changed() -> void:
	$Shade.visible = not front.visible
	if front.visible:
		last_front_button.grab_focus.call_deferred()


func _open_elf_customizer() -> void:
	if customizer == null:
		customizer = ElfCustomizer.new()
		add_child(customizer)
		MenuClick.bind_menu(customizer)
		customizer.closed.connect(front.show)
	front.hide()
	customizer.open()


func _open_lan() -> void:
	network_origin = "browser"
	front.hide()
	$Center.hide()
	network_page = ""
	server_browser.open()


func _front_from_browser() -> void:
	server_browser.close()
	front.show()


func _open_online() -> void:
	network_origin = "online"
	_show_network("direct")


func _show_network(page: String) -> void:
	if server_browser.visible:
		server_browser.close()
	front.hide()
	$Center.show()
	network_page = page
	var create := page == "create"
	rules_button.visible = create
	var waiting := page == "connecting"
	menu_content.get_node("Title").auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED if waiting else Node.AUTO_TRANSLATE_MODE_INHERIT
	var direct := page == "direct"
	menu_content.get_node("Title").text = lobby_title if waiting else (tr("Создание сервера") if create else tr("Мультиплеер"))
	nickname.visible = not waiting
	password.visible = not waiting
	password.clear()
	menu_content.get_node("LobbyName").visible = create
	menu_content.get_node("NetworkAddress").visible = not waiting
	menu_content.get_node("NetworkAddress/Address").visible = direct
	menu_content.get_node("NetworkAddress/Address").placeholder_text = "IP-адрес хозяина"
	menu_content.get_node("NetworkActions/Host").visible = create
	menu_content.get_node("NetworkActions/Host").text = "Создать сервер"
	menu_content.get_node("NetworkActions/Join").visible = direct
	menu_content.get_node("NetworkActions/Join").text = "Присоединиться"
	menu_content.get_node("Browse").visible = direct and network_origin == "online"
	menu_content.get_node("Browse").text = "Создать сервер"
	menu_content.get_node("Back").text = "Назад"
	menu_content.get_node("NetworkStatus").text = tr("Введите IP-адрес хозяина и игровой порт.") if direct else ""


func _back_from_lan() -> void:
	if lan.online:
		network_page = "lobby"
		lan.leave()
		return
	if network_origin == "browser":
		_open_lan()
	elif network_page in ["create", "lobby", "connecting"]:
		_open_online()
	else:
		$Center.hide()
		front.show()


func _open_setup(networked: bool) -> void:
	front.hide()
	$Center.hide()
	if networked:
		network_page = "lobby"
	setup.open(networked, lan)


func _close_setup() -> void:
	setup.hide()
	if setup.networked:
		$Center.show()
	else:
		front.show()


func _confirm_setup(role: String, map_id: String, color_id: String) -> void:
	if setup.networked:
		if not lan.submit_ballot(role, map_id, color_id, preferences.elf_appearance):
			setup.set_submitted(false)
		return
	_mount_match(0, int(Time.get_ticks_usec()), map_id, false, 0,
		2 if role == "troll" else 1, {1: color_id})


func _cancel_setup() -> void:
	if not setup.networked:
		_close_setup()
	else:
		lan.leave()


func _start_lan_match(settings: Dictionary) -> void:
	_mount_match(int(settings["bots"]), int(settings["seed"]), str(settings["map"]), true, int(settings["extra_humans"]),
		1, settings["colors"], settings.get("elf_looks", {}), settings["rules"])


func _mount_match(bots: int, seed_value: int, map_id: String, networked: bool, others: int, starting_player: int = 1, colors: Dictionary = {}, looks: Dictionary = {}, rules: Dictionary = {}) -> void:
	var tree := get_tree()
	var match_view := MATCH_SCENE.instantiate()
	match_view.bot_count = bots
	match_view.map_seed = seed_value
	match_view.map_id = map_id
	match_view.online_match = networked
	match_view.solo_test_mode = not networked and setup.test_mode.button_pressed
	match_view.extra_humans = others
	match_view.starting_player = starting_player
	match_view.elf_colors = colors
	match_view.elf_looks = looks
	match_view.room_rules = rules
	var error := tree.change_scene_to_node(match_view)
	if error != OK:
		match_view.queue_free()
		if networked:
			lan.fail_map_load(error)
		else:
			_network_status(tr("Godot не открыл сцену матча (%s)") % error_string(error))


func _host() -> void:
	var port := int(menu_content.get_node("NetworkAddress/Port").value)
	var title := str(menu_content.get_node("LobbyName").text).strip_edges()
	lobby_title = title if not title.is_empty() else tr("Лобби Trollbound")
	_save_nickname()
	if lan.host(port, lobby_title, nickname.text, password.text, room_options.draft) != OK:
		_network_status(tr("Не удалось открыть сервер на этом порту"))
	password.clear()


func _save_nickname() -> void:
	var prefs := get_node("/root/PlayerSettings")
	prefs.values.nickname = nickname.text.strip_edges()
	prefs.save()


func _join_form(address: String, port: int, title: String) -> void:
	var locked: bool = server_browser._selected_room().get("locked", false)
	_show_network("direct")
	menu_content.get_node("Title").auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	menu_content.get_node("Title").text = title
	menu_content.get_node("NetworkAddress/Address").text = address
	menu_content.get_node("NetworkAddress/Port").value = port
	menu_content.get_node("NetworkStatus").text = tr("Введи пароль комнаты") if locked else tr("Укажи имя для игры или оставь поле пустым.")
	password.visible = locked
	nickname.grab_focus()


func _join() -> void:
	var address: String = menu_content.get_node("NetworkAddress/Address").text.strip_edges()
	var port := int(menu_content.get_node("NetworkAddress/Port").value)
	_join_address(address, port, tr("Сетевое лобби"))


func _join_address(address: String, port: int, title: String) -> void:
	if server_browser.visible:
		_show_network("direct")
	menu_content.get_node("NetworkAddress/Address").text = address
	menu_content.get_node("NetworkAddress/Port").value = port
	lobby_title = title
	_save_nickname()
	if lan.join(address, port, nickname.text, password.text) != OK:
		_network_status(tr("Не удалось подключиться. Проверьте адрес и порт."))


func _network_status(message: String) -> void:
	if setup.visible and setup.networked:
		if lan.loading:
			setup.show_loading(message)
		elif not lan.voting:
			_close_setup()
	if lan.online and not setup.visible and not lan.hosting and network_page != "connecting":
		_show_network("connecting")
	elif not lan.online and network_page == "connecting":
		_show_network("direct")
		password.grab_focus()
	elif not lan.online and network_page in ["lobby", "connecting"]:
		_back_from_lan()
	if server_browser.visible:
		server_browser.get_node("%Status").text = message
	else:
		menu_content.get_node("NetworkStatus").text = message
