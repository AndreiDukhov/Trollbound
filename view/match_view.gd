extends Node3D

const MatchState = preload("res://simulation/match_state.gd")
const TerrainView = preload("res://view/terrain_view.gd")
const SceneDetails = preload("res://view/scene_details.gd")
const BuildingWarmup := preload("res://view/building_warmup.gd")
const BuildingDamage := preload("res://view/building_damage.gd")
const BuildingRuins := preload("res://view/building_ruins.gd")
const ConstructionSite := preload("res://view/construction_site.gd")
const SuppliedActor := preload("res://view/characters/supplied_actor.gd")
const Forester := preload("res://view/characters/foresters/forester.gd")
const CompanyActor := preload("res://view/characters/company/actor.gd")
const CrewModels := preload("res://view/crew_models.gd")
const ForestModels = preload("res://view/forest_models.gd")
const Minimap = preload("res://view/minimap.gd")
const HunterStatusFx := preload("res://view/hunter_status_fx.gd")
const HunterHud = preload("res://view/hunter_hud.gd")
const HunterTrade = preload("res://view/hunter_trade.gd")
const RtsIcon = preload("res://view/rts_icon.gd")
const BuildingQueue = preload("res://view/building_queue.gd")
const TacticsPanel = preload("res://view/tactics_panel.gd")
const WorldHealth = preload("res://view/world_health.gd")
const MatchSounds = preload("res://view/match_sounds.gd")
const BuilderVoice := preload("res://view/builder_voice.gd")
const TrollVoice := preload("res://view/troll_voice.gd")
const WoodlandAmbience := preload("res://view/woodland_ambience.gd")
const Unit = preload("res://simulation/unit_state.gd")
const RtsCamera = preload("res://view/rts_camera.gd")
const SettingsPanel = preload("res://view/settings_panel.gd")
const StoneSkin = preload("res://view/stone_skin.gd")
const PlayerColors := preload("res://data/player_colors.gd")
const ElfAppearance := preload("res://data/elf_appearance.gd")
const HunterImpact := preload("res://view/hunter_impact.gd")
const TowerProjectile := preload("res://view/tower_projectile.gd")
const Footprints := preload("res://view/footprints.gd")
const WoodlandBirds := preload("res://view/woodland_birds.gd")
const IMPACT_HEARING_RADIUS := 16.0
@onready var preferences: Node = get_node("/root/PlayerSettings")
@onready var music: Node = get_node("/root/GameMusic")
@onready var lan: Node = get_node("/root/LanSession")
var settings: SettingsPanel
var building_queue := BuildingQueue.new()

@onready var camera: RtsCamera = $Camera3D
@onready var menu_button: Button = $HUD/MenuButton
@onready var match_menu: ColorRect = $HUD/MatchMenu
@onready var menu_content: VBoxContainer = $HUD/MatchMenu/Center/Card/Content
@onready var info: Label = $HUD/Selection/Row/Details/Info
@onready var selection_stats: Label = $HUD/Selection/Row/Details/Stats
@onready var portrait: RtsIcon = $HUD/Selection/Row/Portrait
@onready var vitals: Control = $HUD/Selection/Row/Details/Vitals
@onready var health_row: Control = $HUD/Selection/Row/Details/Health
@onready var health_bar: ProgressBar = $HUD/Selection/Row/Details/Health/Bar
@onready var health_value: Label = $HUD/Selection/Row/Details/Health/Value
@onready var hunter_hud: HunterHud = $HUD/HunterHud
@onready var selection_card: PanelContainer = $HUD/Selection
@onready var trade: HunterTrade = $HUD/Trade
@onready var minimap: Minimap = $HUD/Minimap
@onready var tactics: TacticsPanel = $HUD/Tactics

@export var bot_count: int = 0
@export var map_seed: int = 0
@export var map_id: String = "small"
@export var online_match: bool = false
var solo_test_mode := false
@export var extra_humans: int = 0
var elf_colors: Dictionary = {}
var elf_looks: Dictionary = {}
var footprints: Footprints
var birds := WoodlandBirds.new()
@export_enum("Человек:1", "Тролль:2") var starting_player: int = 1

var terrain_view: TerrainView
var construction_markers: Dictionary = {}
var ruins: Array[BuildingRuins] = []
var remembered_bodies: Dictionary = {}
var income_popups: Dictionary = {}
var damage_popups: Dictionary = {}
var ui_sounds: MatchSounds
var combat_sounds: MatchSounds
var builder_voice := BuilderVoice.new()
var room_rules := {}
var troll_voice := TrollVoice.new()
var ambience: WoodlandAmbience
var camp_notice := Label.new()
var notices := preload("res://view/match_notifications.gd").new()
var technology := preload("res://view/technology_tree.gd").new()
var tech_button := Button.new()
var next_tower_sound := {}
var next_world_sound := {}
var last_foot_contact := -1
var next_footstep := 0
var footstep_variant := 0
var sound_random := RandomNumberGenerator.new()
var last_combat_audio_id: int = 0
var last_hunter_level: int = 1
var tree_mesh := BoxMesh.new()

var shop_mesh := BoxMesh.new()
var simulation: MatchState
var bodies: Dictionary = {}
var active_player: int = 1
var leader_id := 0
var summon_panel := preload("res://view/summon_panel.gd").new()
var chat := preload("res://view/chat_panel.gd").new()
const TeamPanel := preload("res://view/team_panel.gd")
var team_panel: TeamPanel
var report := preload("res://view/match_report.gd").new()
var _result_shown := false
var performance_label := Label.new()
var next_sample := 0
var personal_ping := false
var detail_level := 2
var _view_frame := 0
var _leader_level := 0
var selected_player: int = 1
var building_bodies: Dictionary = {}
var worker_bodies: Dictionary = {}
var fading_trees: Dictionary = {}
var covered_trees: Dictionary = {}
var tree_scan_remaining := 0.0
var stump_bodies: Dictionary = {}
var build_action: String = ""
var build_turns: int = 0
var last_shop_arrival: int = -1
var ghost_facing: MeshInstance3D
var aimed_ability: String = ""
var aimed_order: String = ""
var extra_meshes: Dictionary = {}
var last_hunt_started: bool = false
var effect_nodes: Dictionary = {}
var ping_markers: Dictionary = {}
var played_effect_id: int = 0
var ghost: MeshInstance3D
var ghost_material: StandardMaterial3D
var wall_mesh := BoxMesh.new()
var gate_mesh := BoxMesh.new()
var tower_mesh := BoxMesh.new()
var camp_mesh := BoxMesh.new()
var attack_mesh := ImmediateMesh.new()
var upgrade_button: Button
var gate_button: Button
var selected_building: StaticBody3D
var groups := preload("res://view/control_groups.gd").new()
var _layout_revision := -1
var _last_tree_view := -1
var _tree_revision := -1
var _last_tree_tick := -1
var selected_engineer: int = 0
var selected_squad := PackedInt32Array()
var squad_rings: Dictionary = {}
var selection_box: Panel
var selection_start := Vector2.ZERO
var selecting: bool = false
var selection_additive: bool = false
var selection_baseline := PackedInt32Array()
var selection_had_main: bool = false
var spectator: bool = false
var tower_hint: PanelContainer
var tower_hint_text: Label
var _next_hover_check: int = 0
var accumulator: float = 0.0
var grid_view: MeshInstance3D
var route_view: MeshInstance3D
var rally_flag: Node3D
@onready var elf_bag_row: PanelContainer = $HUD/BuilderBag
var elf_bag_icons: Array[RtsIcon] = []
var last_impact_id: int = 0
var last_tower_shot_id := 0
var tower_effects: Node3D
var ring: MeshInstance3D
var route_mesh := ImmediateMesh.new()
var range_view: MeshInstance3D
var range_mesh := ImmediateMesh.new()
var _last_range := Vector4.ZERO
var faction_dock := preload("res://view/faction_dock.gd").new()
var _preparing_buildings := true


func _ready() -> void:
	if online_match:
		lan.closed.connect(_network_closed)
		lan.returning.connect(_network_closed.bind(""))
		if not lan.online:
			_network_closed(lan.match_error)
			return
	for control: Control in $HUD.get_children():
		control.theme = StoneSkin.theme()
	$HUD/Dock.add_theme_stylebox_override("panel", StoneSkin.panel(0, true))
	for card: Control in [selection_card, hunter_hud, tactics]:
		card.add_theme_stylebox_override("panel", StoneSkin.panel(12))
	StoneSkin.title(info)
	$HUD/Selection/Row/Details.add_child(building_queue)
	_make_elf_bag()
	_create_tower_hint()
	selection_box = Panel.new()
	selection_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box_style := StyleBoxFlat.new()
	box_style.bg_color = Color(0.91, 0.81, 0.44, 0.10)
	box_style.border_color = Color("#ead389")
	box_style.set_border_width_all(1)
	selection_box.add_theme_stylebox_override("panel", box_style)
	$HUD.add_child(selection_box)
	selection_box.hide()
	ui_sounds = MatchSounds.new()
	combat_sounds = MatchSounds.new()
	add_child(ui_sounds)
	add_child(combat_sounds)
	add_child(builder_voice)
	add_child(troll_voice)
	$HUD.add_child(camp_notice)
	camp_notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	camp_notice.grow_horizontal = Control.GROW_DIRECTION_BOTH
	camp_notice.position.y = 82
	camp_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	camp_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camp_notice.add_theme_color_override("font_outline_color", Color("#160d0a"))
	camp_notice.add_theme_constant_override("outline_size", 6)
	camp_notice.add_theme_font_size_override("font_size", 19)
	active_player = lan.local_player() if online_match else starting_player
	music.begin_match()
	selected_player = active_player
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prototype.json"))
	simulation = MatchState.new(data, bot_count, map_seed, map_id, extra_humans, solo_test_mode, room_rules)
	simulation.order_completed.connect(_order_completed)
	troll_voice.configure(map_seed, simulation, lan if online_match else null)
	simulation.summon_notice.connect(_summon_notice)
	simulation.camp_under_attack.connect(_camp_warning)
	$HUD.add_child(notices)
	$HUD.move_child(notices, $HUD/HunterBlackout.get_index())
	notices.configure(self)
	$HUD.add_child(summon_panel)
	summon_panel.answered.connect(_answer_invitation)
	elf_colors = PlayerColors.assign(simulation.units.keys(), elf_colors)
	if not online_match and not elf_looks.has(1):
		elf_looks[1] = preferences.elf_appearance
	footprints = Footprints.new()
	add_child(footprints)
	footprints.configure(simulation)
	add_child(birds)
	var local_unit: Unit = simulation.units[active_player]
	camera.bottom_hud = $HUD/Dock
	camera.configure(float(simulation.size), local_unit.position + Vector2(6, -1))
	settings = SettingsPanel.new()
	$HUD.add_child(settings)
	settings.z_index = 9
	StoneSkin.title(menu_button)
	StoneSkin.title(menu_content.get_node("Title"))
	var plate := StoneSkin.panel(8)
	menu_button.add_theme_stylebox_override("normal", plate)
	var hover := plate.duplicate() as StyleBoxTexture
	hover.modulate_color = Color(1.20, 1.14, 1.02)
	menu_button.add_theme_stylebox_override("hover", hover)
	menu_button.pressed.connect(_open_match_menu)
	$HUD.add_child(technology)
	technology.configure(self)
	$HUD.add_child(tech_button)
	tech_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tech_button.offset_left = -296
	tech_button.offset_right = -143
	tech_button.offset_top = 10
	tech_button.offset_bottom = 49
	tech_button.text = "Технологии"
	tech_button.focus_mode = Control.FOCUS_NONE
	preload("res://view/human_menu.gd").button(tech_button)
	tech_button.add_theme_font_size_override("font_size", 16)
	tech_button.pressed.connect(_open_technology)
	tech_button.button_down.connect(MenuClick.click)
	menu_content.get_node("Return").pressed.connect(_close_match_menu)
	menu_content.get_node("Statistics").pressed.connect(report.open_live.bind(self))
	menu_content.get_node("Settings").pressed.connect(_open_settings)
	menu_content.get_node("Leave").pressed.connect(_return_to_menu)
	MenuClick.bind_menu(match_menu)
	MenuClick.bind_menu(settings)
	menu_button.button_down.connect(MenuClick.click)
	settings.dismissed.connect(func() -> void: menu_content.get_node("Settings").grab_focus())
	preferences.changed.connect(_apply_settings)
	_make_board()
	_apply_settings()
	portrait.framed = true
	_make_construction()
	trade.configure(simulation)
	trade.artifact_drag_started.connect(ui_sounds.play_effect.bind("artifact_drag"))
	hunter_hud.configure(simulation, $HUD/Selection/Row/Details/StatIcons)
	hunter_hud.cast_requested.connect(func(key: String) -> void: _begin_ability(key, preferences.binding_held("queue")))
	hunter_hud.action_requested.connect(_elf_panel_action)
	upgrade_button = hunter_hud.building_actions["upgrade"]
	gate_button = hunter_hud.building_actions["gate"]
	$HUD/Selection/Row/Details/Health/Heart.show_mark("stat:health")
	$HUD/Selection/Row/Details/Vitals/ManaIcon.show_mark("stat:mana")
	trade.sender = _send_hunter_command
	minimap.configure(simulation, camera, elf_colors)
	minimap.confirm_point = _confirm_minimap_point
	minimap.order_requested.connect(_order_from_minimap)
	$HUD/FocusElf/Portrait.show_mark("elf")
	$HUD/FocusElf.pressed.connect(_focus_own_unit)
	tactics.configure(simulation)
	tactics.action.connect(_use_tactic)
	trade.notice.connect(_trade_notice)
	_make_outpost()
	_make_units()
	_make_indicators()
	faction_dock.configure(self)
	$HUD.add_child(chat)
	chat.configure(false)
	$HUD.add_child(performance_label)
	performance_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	performance_label.position = Vector2(get_viewport().get_visible_rect().size.x - 293, 53)
	performance_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	performance_label.add_theme_constant_override("outline_size", 4)
	performance_label.add_theme_color_override("font_outline_color", Color.BLACK)
	if online_match:
		team_panel = TeamPanel.new()
		$HUD.add_child(team_panel)
		team_panel.configure(self)
		team_panel.visibility_changed.connect(func() -> void: camera.controls_locked = team_panel.visible or match_menu.visible)
		lan.chat_received.connect(chat.receive)
		chat.sent.connect(lan.send_chat)
		for line: Array in lan.recent_chat:
			chat.receive.callv(line)
	else:
		chat.sent.connect(func(message: String, team: bool) -> void: chat.receive(tr("Вы"), message, team))
	$HUD.add_child(report)
	report.leave_match.connect(_return_to_menu)
	get_viewport().size_changed.connect(faction_dock.fit)
	_refresh_view(0.0)
	await BuildingWarmup.prepare(self, simulation.content["buildings"], $Sun)
	if not is_inside_tree():
		return
	_preparing_buildings = false
	ambience = WoodlandAmbience.new()
	add_child(ambience)
	ambience.set_level(preferences.values.ambience)
	if online_match:
		var presets: Dictionary = data["map"]["presets"]
		var preset: Dictionary = presets.get(map_id, presets["small"])
		lan.match_started.connect(_network_started.bind(preset["name"]))
		lan.command_rejected.connect(_network_rejected)
		lan.local_order_accepted.connect(_command_feedback)
		$HUD/Status.text = "Ждём загрузки карты у всех игроков…"
		lan.attach(simulation)


func _process(delta: float) -> void:
	if online_match and lan.reconnecting:
		$HUD/HunterBlackout.show()
		$HUD/HunterBlackout/Countdown.text = "Восстанавливаем соединение…"
		return
	if simulation == null or _preparing_buildings:
		return
	if Time.get_ticks_msec() >= next_sample:
		next_sample = Time.get_ticks_msec() + 350
		var readings := PackedStringArray()
		if preferences.values.show_fps:
			readings.append("%d FPS" % Engine.get_frames_per_second())
		if online_match:
			if preferences.values.show_ping:
				readings.append(lan.ping_text(multiplayer.get_unique_id()))
			team_panel.refresh()
			report.countdown(lan.result_seconds)
		performance_label.text = "   ·   ".join(readings)
	if _result_shown or (match_menu.visible and not online_match):
		return
	if not match_menu.visible:
		_refresh_tower_hint()
	_refresh_ruins(delta)
	if online_match:
		_refresh_view(get_node("/root/LanSession").visual_alpha())
		return
	var interval := 1.0 / float(simulation.ticks_per_second)
	accumulator += delta
	while accumulator >= interval:
		simulation.step()
		accumulator -= interval
	_refresh_view(accumulator / interval)


func _input(event: InputEvent) -> void:
	if report.visible:
		return
	if settings.visible:
		return
	if technology.visible:
		if preferences.binding_pressed("cancel", event) or preferences.binding_pressed("technology", event):
			technology.hide()
			get_viewport().set_input_as_handled()
		return
	if online_match and not match_menu.visible and not chat.editing:
		if event is InputEventKey and event.pressed and not event.echo and lan.playing and not lan.reconnecting:
			if event.keycode == KEY_TAB or (team_panel.visible and event.keycode == KEY_ESCAPE):
				team_panel.toggle()
				get_viewport().set_input_as_handled()
				return
		if team_panel.visible:
			if event is InputEventMouseButton and event.pressed and not team_panel.get_global_rect().has_point(event.position):
				team_panel.hide()
				get_viewport().set_input_as_handled()
			return
	if not match_menu.visible and (not _preparing_buildings or online_match) and (not online_match or not lan.reconnecting):
		if not chat.editing and not summon_panel.visible and not _preparing_buildings and not _hunter_blind() and simulation.winner.is_empty() and (not online_match or lan.playing):
			if preferences.binding_pressed("last_event", event):
				notices.focus(notices.last_point)
				get_viewport().set_input_as_handled()
				return
			if preferences.binding_pressed("technology", event):
				_open_technology()
				get_viewport().set_input_as_handled()
				return
			if event is InputEventKey and event.pressed and not event.echo and not spectator and leader_id == 0 and groups.shortcut(self, event):
				get_viewport().set_input_as_handled()
				return
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode in [KEY_ENTER, KEY_KP_ENTER] and (chat.editing or not summon_panel.visible):
				if chat.editing:
					chat.submit()
				else:
					selecting = false
					selection_box.hide()
					camera.dragging = false
					chat.open_chat()
				get_viewport().set_input_as_handled()
				return
		if chat.editing:
			var outside: bool = event is InputEventMouseButton and event.pressed and not chat.get_global_rect().has_point(event.position)
			if outside or (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE):
				chat.close_chat()
				get_viewport().set_input_as_handled()
			return
	if preferences.binding_pressed("cancel", event):
		if match_menu.visible:
			_close_match_menu()
		else:
			_open_match_menu()
		get_viewport().set_input_as_handled()
		return
	if match_menu.visible:
		return
	if selecting and event is InputEventMouseMotion:
		_show_selection_box(event.position)
	elif selecting and preferences.binding_matches("select", event) and not event.is_pressed():
		_finish_selection(_pointer_position(event))
		get_viewport().set_input_as_handled()
	if not build_action.is_empty() and preferences.binding_pressed("order", event):
		_cancel_build()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if report.visible:
		return
	if technology.visible:
		return
	if chat.editing or (online_match and (team_panel.visible or lan.reconnecting)):
		return
	if match_menu.visible or settings.visible or summon_panel.visible or (online_match and lan.loading) or not event.is_pressed() or event.is_echo():
		return
	if preferences.binding_pressed("settings", event):
		_open_settings()
		return
	if not simulation.winner.is_empty():
		return
	if _hunter_blind() and not preferences.binding_pressed("test_role", event):
		return
	var queued: bool = preferences.binding_held("queue", event)
	if not build_action.is_empty() and preferences.binding_pressed("rotate", event):
		build_turns = (build_turns + 1) % 4
		return
	var ability := _hotkey_ability(event)
	if not ability.is_empty() and (selected_squad.is_empty() or selected_player == active_player):
		_begin_ability(ability, queued)
		return
	if preferences.binding_pressed("select", event):
		_select_at(_pointer_position(event), queued, event is InputEventMouseButton and event.double_click)
		return
	if preferences.binding_pressed("order", event):
		_order_at(_pointer_position(event), queued)
		return
	if preferences.binding_pressed("ping", event):
		_begin_order("ping")
		personal_ping = event is InputEventWithModifiers and event.alt_pressed
		if personal_ping:
			$HUD/Status.text = "Личная метка · укажи место"
		return
	_run_shortcut(event)


func _run_shortcut(event: InputEvent) -> void:
	for action: String in preferences.bindings:
		if leader_id != 0 and action not in ["attack_move", "move_order", "stop_order", "focus", "grid", "test_role"]:
			continue
		if not preferences.binding_matches(action, event):
			continue
		match action:
			"attack_move", "move_order", "stop_order":
				_begin_combat_order(action)
			"menu_top":
				_open_tactics("build" if active_player != 2 else "skills")
			"menu_secondary":
				_open_tactics("skills" if active_player != 2 else "stats")
			"grid":
				_toggle_grid()
			"wall":
				_begin_build("place_wall")
			"demolish":
				_begin_build("remove_wall")
			"upgrade":
				_upgrade_selected()
			"tower":
				_begin_build("build_tower")
			"hall":
				_begin_build("build_camp")
			"gate":
				_begin_build("build_gate")
			"toggle_gate":
				_toggle_selected_gate()
			"focus":
				_focus_own_unit()
			"repair":
				if _builder_active():
					_begin_order("repair")
			"clear_queue":
				_clear_selected_queue()
			"building_menu":
				_open_selected_building_menu()
			"call_champion":
				if selected_building != null and hunter_hud.building_actions["champion_menu"].visible:
					_elf_panel_action("champion_menu")
			"sell_item":
				if active_player == 2:
					var slot := trade.bag_slots.find(get_viewport().gui_get_hovered_control())
					if slot >= 0:
						trade._sell(slot)
			"dismiss":
				_dismiss_selection()
			"test_role":
				_switch_local_role()
			_:
				if action.begins_with("item_"):
					_send_command({"type": "use_item", "slot": int(action.trim_prefix("item_"))})
				elif action.begins_with("construct_"):
					_begin_build("build:" + action.trim_prefix("construct_"))


func _pointer_position(event: InputEvent) -> Vector2:
	return event.position if event is InputEventMouseButton else get_viewport().get_mouse_position()


func _select_at(screen: Vector2, queued: bool, double_click: bool) -> void:
	if not aimed_ability.is_empty() or not aimed_order.is_empty():
		_target_tactic(screen, queued)
		return
	if not build_action.is_empty():
		_confirm_build(screen, queued)
		return
	if leader_id != 0:
		return
	selecting = not double_click
	selection_start = screen
	selection_additive = queued
	selection_baseline = selected_squad.duplicate()
	selection_had_main = selected_player == active_player
	_pick(screen, double_click)
	if queued and selected_building == null:
		for id: int in selection_baseline:
			if not selected_squad.has(id):
				selected_squad.append(id)
		if selection_had_main:
			selected_player = active_player


func _order_from_minimap(point: Vector2, queued: bool) -> void:
	if spectator or match_menu.visible or settings.visible or (online_match and lan.loading):
		return
	if _hunter_blind() or not simulation.winner.is_empty():
		return
	_order_at(Vector2.ZERO, queued, point)


func _order_at(screen: Vector2, queued: bool, map_point := Vector2.INF) -> void:
	if not aimed_ability.is_empty() or not aimed_order.is_empty():
		aimed_ability = ""
		aimed_order = ""
		$HUD/Status.text = ""
		return
	if not build_action.is_empty():
		_cancel_build()
		return
	if selected_building != null:
		var cell: Vector2i = selected_building.get_meta("anchor")
		var building := simulation.building_at(cell)
		if building.get("owner") == active_player and simulation.supports_rally(building):
			var point: Variant = _world(map_point) if map_point.is_finite() else terrain_view.ray_point(camera, screen)
			if point is Vector3 and _send_command({"type": "set_rally", "cell": cell, "target": Vector2(point.x, point.z)}):
				$HUD/Status.text = "Точка сбора назначена"
			return
	if not selected_squad.is_empty():
		_order_group(screen, queued, map_point)
	elif selected_engineer != 0:
		_issue_engineer_order(screen, map_point)
	if selected_player == active_player:
		_issue_order(screen, queued, map_point)


func _dismiss_selection() -> void:
	if selected_building != null:
		var cell: Vector2i = selected_building.get_meta("anchor")
		if simulation.building_at(cell).get("owner") == active_player:
			_send_command({"type": "demolish_building", "cell": cell})
		return
	if not selected_squad.is_empty():
		var batch := MatchState.Warband.GROUP_LIMIT
		for start: int in range(0, selected_squad.size(), batch):
			_send_command({"type": "group_order", "members": selected_squad.slice(start, start + batch), "intent": "dismiss"})
	elif selected_engineer != 0 and _send_command({"type": "dismiss_engineer", "engineer": selected_engineer}):
		selected_engineer = 0
		selected_player = active_player


func _switch_local_role() -> void:
	if online_match:
		return
	_cancel_build()
	active_player = 3 - active_player
	notices.clear()
	builder_voice.stop()
	tree_scan_remaining = 0.0
	for effect: Node in tower_effects.get_children():
		effect.queue_free()
	selected_squad.clear()
	selected_engineer = 0
	trade.close_shop()
	tactics.close_panel()
	aimed_order = ""
	aimed_ability = ""
	var unit: Unit = simulation.units[active_player]
	selected_player = active_player if unit.health > 0.0 else 0
	$HUD/Status.text = ""
	selected_building = null
	camera.set_focus(unit.position)


func _show_selection_box(end: Vector2) -> void:
	var bounds := Rect2(selection_start, end - selection_start).abs()
	selection_box.position = bounds.position
	selection_box.size = bounds.size
	selection_box.visible = bounds.size.length() >= 7.0


func _finish_selection(end: Vector2) -> void:
	selecting = false
	selection_box.hide()
	var bounds := Rect2(selection_start, end - selection_start).abs()
	if bounds.size.length() < 7.0:
		return
	_select_group(bounds, selection_additive)


func _select_group(bounds: Rect2, additive: bool = false) -> void:
	selected_squad = selection_baseline.duplicate() if additive else PackedInt32Array()
	selected_player = active_player if additive and selection_had_main else 0
	selected_engineer = 0
	selected_building = null
	tactics.close_panel()
	var own_body: StaticBody3D = bodies.get(active_player)
	if own_body != null and _inside_selection(bounds, own_body):
		selected_player = active_player
	for id: int in worker_bodies:
		if _can_select_crew(id) and not selected_squad.has(id) and _inside_selection(bounds, worker_bodies[id]):
			selected_squad.append(id)
	if selected_squad.is_empty() and selected_player == 0:
		groups.box(self, bounds, additive)


func _inside_selection(bounds: Rect2, body: StaticBody3D) -> bool:
	var center := body.global_position + Vector3.UP * 0.45
	return body.visible and not camera.is_position_behind(center) and bounds.has_point(camera.unproject_position(center))


func _order_group(screen: Vector2, queued: bool = false, map_point := Vector2.INF) -> void:
	var members := PackedInt32Array()
	for id: int in selected_squad:
		if not simulation.forestry.workers.has(id):
			members.append(id)
	if members.is_empty():
		return
	var body := _body_at(screen) if not map_point.is_finite() else null
	var command := {"type": "group_order", "members": members, "intent": "attack"}
	if body != null:
		if body.has_meta("anchor"):
			var cell: Vector2i = body.get_meta("anchor")
			var building := simulation.building_at(cell)
			var owner := int(building.get("owner", 0))
			if owner > 0 and ((owner == 2) != hunter_side() or (not hunter_side() and float(building["health"]) < simulation.building_max_health(building))):
				command["cell"] = cell
		elif body.has_meta("worker_id"):
			var id := int(body.get_meta("worker_id"))
			var owner := int(simulation.crew_member(id).get("owner", 0))
			if owner > 0 and (owner == 2) != hunter_side():
				command["target_worker"] = id
		elif body.has_meta("player_id"):
			var player := int(body.get_meta("player_id"))
			if (player == 2) != hunter_side():
				command["target_player"] = player
	if command.size() == 3:
		var point: Variant = _world(map_point) if map_point.is_finite() else terrain_view.ray_point(camera, screen)
		if not point is Vector3:
			return
		command["intent"] = "move"
		command["target"] = Vector2(point.x, point.z)
	var shift_path: bool = queued and command["intent"] == "move"
	$HUD/Status.text = (tr("Точка добавлена в маршрут") if shift_path else tr("Приказ отдан")) if _send_command(command, shift_path) else tr("Цель недоступна")


func _create_tower_hint() -> void:
	tower_hint = PanelContainer.new()
	tower_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tower_hint.theme = StoneSkin.theme()
	tower_hint.z_index = 2
	$HUD.add_child(tower_hint)
	tower_hint_text = Label.new()
	tower_hint_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tower_hint_text.add_theme_font_size_override("font_size", 14)
	tower_hint.add_child(tower_hint_text)
	tower_hint.hide()


func _tower_hint_for(building: Dictionary) -> String:
	var stats := simulation.tower_stats(building)
	var definition: Dictionary = simulation.content["buildings"][building["kind"]]
	var text := tr("%s · ур. %d\nУрон %.1f · Дальность %.1f кл.\nЗалп раз в %.2f с · Броня %.0f\nХП %.0f / %.0f") % [
		tr(definition["name"]), building["level"], stats["damage"], stats["range"], stats["interval"],
		simulation.building_armor(building), building["health"], simulation.building_max_health(building)]
	match stats["effect"]:
		"frost":
			text += tr("\nЗамедление %.0f%% на %.1f с") % [100.0 * stats["power"], stats["duration"]]
		"burn":
			text += tr("\nГорение %.1f ХП/с · %.1f с") % [stats["power"], stats["duration"]]
		"poison":
			text += tr("\nЯд %.1f ХП/с · %.1f с · снижает регенерацию") % [stats["power"], stats["duration"]]
		"mana_burn":
			text += tr("\nСжигает %.1f маны за выстрел") % stats["power"]
	return text


func _refresh_tower_hint() -> void:
	var now := Time.get_ticks_msec()
	if now < _next_hover_check:
		return
	_next_hover_check = now + 55
	if settings.visible or not build_action.is_empty() or get_viewport().gui_get_hovered_control() != null:
		tower_hint.hide()
		return
	_show_tower_under_cursor(get_viewport().get_mouse_position())


func _show_tower_under_cursor(mouse: Vector2) -> void:
	var body := _body_at(mouse)
	if body == null or not body.has_meta("anchor"):
		tower_hint.hide()
		return
	var building := simulation.building_at(body.get_meta("anchor"))
	if building.is_empty() or not simulation.content["buildings"][building["kind"]].has("damage"):
		tower_hint.hide()
		return
	tower_hint_text.text = _tower_hint_for(building)
	tower_hint.reset_size()
	var limit := get_viewport().get_visible_rect().end - tower_hint.size
	tower_hint.position = (mouse + Vector2(16, 23)).min(limit).max(Vector2.ZERO)
	tower_hint.show()


func _issue_engineer_order(screen: Vector2, map_point := Vector2.INF) -> void:
	var body := _body_at(screen) if not map_point.is_finite() else null
	if body != null and body.has_meta("anchor"):
		var cell: Vector2i = body.get_meta("anchor")
		var target := simulation.building_at(cell)
		if int(target.get("owner", 0)) > 0 and int(target["owner"]) != 2:
			var ok := _send_command({"type": "engineer_repair", "engineer": selected_engineer, "cell": cell})
			$HUD/Status.text = tr("Инженер идёт чинить") if ok else tr("Ремонт недоступен")
			return
	var point: Variant = _world(map_point) if map_point.is_finite() else terrain_view.ray_point(camera, screen)
	if point is Vector3:
		var ok := _send_command({"type": "engineer_move", "engineer": selected_engineer, "target": Vector2(point.x, point.z)})
		$HUD/Status.text = "" if ok else tr("Нет пути")


func _issue_order(screen: Vector2, queued: bool = false, map_point := Vector2.INF) -> void:
	if active_player == 2 and not simulation.hunt_started():
		$HUD/Status.text = "Тролль ещё в лагере"
		return
	var body := _body_at(screen) if not map_point.is_finite() else null
	if active_player != 2 and body != null and body.has_meta("anchor"):
		var cell: Vector2i = body.get_meta("anchor")
		var building := simulation.building_at(cell)
		if building.get("kind") == "gate" and not building["open"]:
			var center := Rect2(simulation._building_area(cell, "gate")).get_center()
			var accepted := _send_command({"type": "move_to", "target": center}, queued)
			$HUD/Status.text = "" if accepted else tr("К воротам нет подхода")
			return
		if building.get("kind") == "tree":
			var accepted := _send_command({"type": "gather_wood", "cell": cell}, queued)
			$HUD/Status.text = "" if accepted else tr("К дереву нет подхода")
			return
	if simulation.warband.champions.has(active_player) and body != null:
		var target := {}
		if body.has_meta("player_id") and int(body.get_meta("player_id")) == 2:
			target["target_player"] = 2
		elif body.has_meta("worker_id") and simulation.crew_member(int(body.get_meta("worker_id"))).get("owner") == 2:
			target["target_worker"] = body.get_meta("worker_id")
		elif body.has_meta("anchor") and simulation.building_at(body.get_meta("anchor")).get("owner") == 2:
			target["cell"] = body.get_meta("anchor")
		if not target.is_empty():
			target["type"] = "attack"
			_send_command(target, queued)
			return
	if active_player == 2:
		if body != null:
			if _interact_with_shop(body, true, queued):
				return
			var command := {"type": "attack"}
			if body.has_meta("anchor") and simulation.building_at(body.get_meta("anchor")).get("owner") != active_player:
				command["cell"] = body.get_meta("anchor")
			elif body.has_meta("worker_id") and simulation.crew_member(body.get_meta("worker_id")).get("owner") != active_player:
				command["target_worker"] = body.get_meta("worker_id")
			elif body.has_meta("player_id") and int(body.get_meta("player_id")) != active_player:
				command["target_player"] = body.get_meta("player_id")
			if command.size() > 1:
				var accepted := _send_command(command, queued)
				$HUD/Status.text = "" if accepted else tr("Цель недоступна")
				return
	var point: Variant = _world(map_point) if map_point.is_finite() else terrain_view.ray_point(camera, screen)
	if point is Vector3:
		var accepted := _send_command({
			"type": "move_to", "target": Vector2(point.x, point.z)
		}, queued)
		$HUD/Status.text = "" if accepted else tr("Путь недоступен")


func _body_at(screen: Vector2) -> StaticBody3D:
	if _hunter_blind():
		return null
	var origin := camera.project_ray_origin(screen)
	var end := origin + camera.project_ray_normal(screen) * camera.far
	var query := PhysicsRayQueryParameters3D.create(origin, end)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var body := hit.get("collider") as StaticBody3D
	if body == null or body.collision_layer == 0:
		return null
	var skipped: Array[RID] = []
	var candidate := body
	while candidate.has_meta("tree_mesh") and float(candidate.get_meta("tree_mesh").transparency) > 0.3:
		skipped.append(candidate.get_rid())
		query.exclude = skipped
		var behind := get_world_3d().direct_space_state.intersect_ray(query)
		candidate = behind.get("collider") as StaticBody3D
		if candidate == null:
			break
		if not candidate.has_meta("tree_mesh"):
			body = candidate
			hit = behind
			break
	var ground: Variant = terrain_view.ray_point(camera, screen)
	if ground is Vector3 and origin.distance_to(ground) + 0.1 < origin.distance_to(hit["position"]):
		return null
	return body


func _pick(screen: Vector2, double_click: bool = false) -> void:
	var body := _body_at(screen)
	if active_player == 2 and body != null and _interact_with_shop(body, false):
		return
	selected_player = 0
	selected_squad.clear()
	selected_engineer = 0
	selected_building = null
	if tactics.mode in ["research", "elf_shop", "build", "specialize", "engineers", "woodcutters", "infantry", "champions", "wolves"]:
		tactics.close_panel()
	if body == null:
		return
	ui_sounds.play_effect("select")
	if body.has_meta("worker_id"):
		var id := int(body.get_meta("worker_id"))
		var worker := simulation.crew_member(id)
		if worker.get("kind") == "goblin_wave":
			if worker.get("owner") == active_player:
				$HUD/Status.text = "Гоблины следуют к флажку крепости"
			return
		if _can_select_crew(id):
			if double_click:
				_select_matching_units(id)
			else:
				selected_squad.append(id)
			selected_engineer = id if id < 0 and selected_squad.size() == 1 else 0
			$HUD/Status.text = tr("%s — уволить лесоруба") % preferences.binding_label("dismiss") if simulation.forestry.workers.has(id) else tr("%s — приказ отряду") % preferences.binding_label("order")
		return
	if body.has_meta("player_id"):
		selected_player = int(body.get_meta("player_id"))
	else:
		selected_building = body
		groups.click(self, selection_additive, double_click)


func _select_matching_units(id: int) -> void:
	var signature := _crew_type(id)
	var region := get_viewport().get_visible_rect()
	region.end.y = minf(region.end.y, $HUD/Dock.get_global_rect().position.y)
	for candidate: int in worker_bodies:
		if _can_select_crew(candidate) and _crew_type(candidate) == signature and _inside_selection(region, worker_bodies[candidate]):
			selected_squad.append(candidate)


func _can_select_crew(id: int) -> bool:
	return simulation.warband.can_control(simulation, active_player, id)


func _company_members(kind: String) -> PackedInt32Array:
	var result := PackedInt32Array()
	var crew := simulation.engineers.crew if kind == "engineer" else simulation.warband.fighters
	for id: int in crew:
		if crew[id].get("kind", "engineer") == kind and _can_select_crew(id):
			result.append(id)
	return result


func _select_company(kind: String) -> void:
	if spectator or hunter_side() or not simulation.winner.is_empty():
		return
	var members := _company_members(kind)
	if members.is_empty():
		return
	_cancel_build()
	tactics.close_panel()
	selecting = false
	selection_box.hide()
	aimed_order = ""
	aimed_ability = ""
	selected_building = null
	selected_player = 0
	selected_engineer = 0
	selected_squad = members
	ui_sounds.play_effect("select")


func _crew_type(id: int) -> Array:
	var member := simulation.crew_member(id)
	var fallback := "engineer" if id < 0 else "woodcutter"
	return [member.get("kind", fallback), member.get("tier", 0)]


func _open_technology() -> void:
	if match_menu.visible or chat.editing or settings.visible or _hunter_blind() or spectator or summon_panel.visible or _preparing_buildings or (online_match and (not lan.playing or lan.reconnecting or team_panel.visible)):
		return
	_cancel_build()
	selecting = false
	selection_box.hide()
	tower_hint.hide()
	aimed_order = ""
	aimed_ability = ""
	technology.open()


func _open_match_menu() -> void:
	technology.hide()
	selecting = false
	selection_box.hide()
	tower_hint.hide()
	_cancel_build()
	aimed_order = ""
	aimed_ability = ""
	camera.controls_locked = true
	camera.dragging = false
	match_menu.show()
	menu_content.get_node("Return").grab_focus()


func _close_match_menu() -> void:
	match_menu.hide()
	camera.controls_locked = false


func _open_settings() -> void:
	if not match_menu.visible:
		_open_match_menu()
	settings.open_panel()


func _apply_settings() -> void:
	var values: Dictionary = preferences.values
	detail_level = clampi(values.quality, 0, 2)
	var shadow_level := clampi(values.shadows, 0, 2)
	get_viewport().scaling_3d_scale = [0.7, 0.85, 1.0][detail_level]
	get_viewport().mesh_lod_threshold = [4.0, 2.0, 1.0][detail_level]
	$Sun.shadow_enabled = shadow_level > 0
	$Sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if shadow_level == 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	$Sun.directional_shadow_max_distance = minf(155.0 if shadow_level == 2 else 55.0, simulation.size)
	$HUD/FocusElf.tooltip_text = tr("Выбрать своего персонажа и навести камеру · %s") % preferences.binding_label("focus")
	camera.edge_scroll = values["edge_scroll"]
	camera.arrow_keys = values["arrow_keys"]
	camera.invert_zoom = values["invert_zoom"]
	camera.pan_speed = values["camera_speed"]
	menu_button.tooltip_text = tr("Меню матча · %s") % preferences.binding_label("cancel")
	tech_button.tooltip_text = tr("Дерево технологий") + " · " + preferences.binding_label("technology")
	ui_sounds.volume_linear = values["interface"]
	combat_sounds.volume_linear = values["combat"]
	builder_voice.volume_linear = float(values["voice"]) * 0.58
	troll_voice.volume_linear = float(values["voice"]) * 0.62
	if ambience != null:
		ambience.set_level(values.ambience)
	if troll_voice.volume_linear <= 0.0:
		troll_voice.silence()


func _make_board() -> void:
	terrain_view = TerrainView.new()
	add_child(terrain_view)
	terrain_view.configure(simulation.terrain, simulation.size, simulation.outpost_center(), simulation.biome)
	var atmosphere: Environment = $WorldEnvironment.environment.duplicate()
	var sun: DirectionalLight3D = $Sun
	atmosphere.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#71869c")
	sky_material.sky_horizon_color = Color("#c4c6bc")
	sky_material.ground_bottom_color = Color("#504b40")
	var sky := Sky.new()
	sky.sky_material = sky_material
	atmosphere.sky = sky
	atmosphere.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	atmosphere.ambient_light_color = Color("#bcc7d0")
	atmosphere.ambient_light_energy = 0.32
	sun.shadow_normal_bias = 0.75
	sun.light_angular_distance = 0.43
	sun.shadow_blur = 1.08
	sun.directional_shadow_split_1 = 0.09
	sun.light_energy = 1.08
	sun.directional_shadow_max_distance = minf(155.0, simulation.size)
	match simulation.biome:
		"moor":
			sun.light_color = Color("#ffe0b9")
			atmosphere.fog_light_color = Color("#9b8d79")
			atmosphere.fog_density = 0.0032
		"alpine":
			sun.light_color = Color("#eafbff")
			atmosphere.fog_light_color = Color("#9faeb8")
			atmosphere.fog_density = 0.0037
		_:
			atmosphere.fog_light_color = Color("#879080")
			atmosphere.fog_density = 0.0022
	atmosphere.background_color = atmosphere.fog_light_color
	$WorldEnvironment.environment = atmosphere


func _toggle_grid() -> void:
	if grid_view != null:
		grid_view.visible = not grid_view.visible
		return
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for i: int in range(simulation.size + 1):
		for j: int in range(simulation.size):
			mesh.surface_add_vertex(_world(Vector2(i, j)) + Vector3.UP * 0.025)
			mesh.surface_add_vertex(_world(Vector2(i, j + 1)) + Vector3.UP * 0.025)
			mesh.surface_add_vertex(_world(Vector2(j, i)) + Vector3.UP * 0.025)
			mesh.surface_add_vertex(_world(Vector2(j + 1, i)) + Vector3.UP * 0.025)
	mesh.surface_end()
	grid_view = _add_mesh(self, mesh, _material(Color("#5b7868"), true))

func _make_units() -> void:
	for player_id: int in simulation.units:
		_make_unit(player_id)


func _make_unit(player_id: int) -> void:
	var unit: Unit = simulation.units[player_id]
	var champion := simulation.warband.champions.has(player_id)
	var capsule := CapsuleMesh.new()
	capsule.radius = float(unit.size) * 0.4
	capsule.height = 1.68 if champion else float(unit.size) * 1.25
	var shape := CapsuleShape3D.new()
	shape.radius = capsule.radius
	shape.height = capsule.height
	var color := Color("#ec8761") if player_id == 2 else PlayerColors.color(elf_colors.get(player_id, ""))
	var look := {} if player_id == 2 else ElfAppearance.normalize(elf_looks.get(player_id, {}))
	var body := _add_body(shape, capsule, _material(color), unit.definition, capsule.height * 0.5,
		"hunter" if player_id == 2 else "builder", 1, look, not champion)
	body.set_meta("player_id", player_id)
	body.set_meta("champion", champion)
	if player_id == 2:
		var status_fx := HunterStatusFx.new()
		body.add_child(status_fx)
		body.set_meta("status_fx", status_fx)
	if champion and body.has_meta("rig"):
		SceneDetails.arm_champion(body.get_meta("rig"), true)
	_add_health_bar(body, float(unit.size) * 0.8, capsule.height + 0.25)
	bodies[player_id] = body


func _add_body(shape: Shape3D, fallback: Mesh, material: Material, definition: Dictionary, center_y: float, kind: String,
		level: int = 1, appearance: Dictionary = {}, supplied: bool = false, shop: String = "attack") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.set_meta("definition", definition)
	add_child(body)
	if kind == "gate":
		SceneDetails.make_gate(body, (fallback as BoxMesh).size, material.albedo_color, level)
		return body
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = center_y
	body.add_child(collider)
	if kind == "tree":
		return body
	var path: String = definition["model"]
	var model: PackedScene
	if kind not in ["builder", "hunter"] and not path.is_empty() and ResourceLoader.exists(path):
		model = load(path) as PackedScene
	if model:
		body.add_child(model.instantiate())
	else:
		if kind == "builder" or kind == "hunter":
			var rig := SceneDetails.make_supplied_unit(body, center_y * 2.0, material.albedo_color, kind == "hunter", appearance) if supplied else SceneDetails.make_unit(body, center_y * 2.0, material.albedo_color, kind == "hunter", appearance)
			body.set_meta("rig", rig)
		else:
			SceneDetails.make_building(body, kind, (fallback as BoxMesh).size, material.albedo_color, level, shop)
	return body


func _make_indicators() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.47
	torus.outer_radius = 0.53
	ring = _add_mesh(self, torus, _material(Color("#fce68a"), true))
	route_view = _add_mesh(self, route_mesh, _material(Color("#7cf0fc"), true))
	var border := GradientTexture1D.new()
	border.gradient = Gradient.new()
	border.gradient.offsets = PackedFloat32Array([0.0, 0.1, 0.18, 0.46, 0.57, 1.0])
	border.gradient.colors = PackedColorArray([Color("#142d36aa"), Color("#142d36de"), Color("#caffff"),
		Color("#65f7ff"), Color("#36d5f55c"), Color("#36d5f500")])
	var range_material := _material(Color.WHITE, true)
	range_material.albedo_texture = border
	range_material.texture_repeat = false
	range_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	range_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	range_material.no_depth_test = true
	range_view = _add_mesh(self, range_mesh, range_material)
	range_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	range_view.hide()
	_add_mesh(self, attack_mesh, _material(Color("#ffbd57"), true))
	tower_effects = Node3D.new()
	tower_effects.name = "TowerEffects"
	add_child(tower_effects)
	rally_flag = SceneDetails.make_rally_flag(self)


func _refresh_rally_flag(cell: Vector2i) -> void:
	var building := simulation.building_at(cell)
	var point: Variant = building.get("rally")
	rally_flag.visible = not spectator and building.get("owner") == active_player and point is Vector2
	if rally_flag.visible:
		rally_flag.position = _world(point)


func _make_elf_bag() -> void:
	elf_bag_row.add_theme_stylebox_override("panel", StoneSkin.panel(8))
	StoneSkin.title($HUD/BuilderBag/Contents/Title)
	var slots: GridContainer = $HUD/BuilderBag/Contents/Slots
	for slot: int in range(MatchState.ELF_BAG_SLOTS):
		var button := Button.new()
		button.custom_minimum_size = Vector2(38, 38)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_use_elf_slot.bind(slot))
		slots.add_child(button)
		var icon := RtsIcon.new()
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 2)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(icon)
		elf_bag_icons.append(icon)


func _use_elf_slot(slot: int) -> void:
	_send_command({"type": "use_item", "slot": slot})


func _refresh_elf_bag(cell: Vector2i) -> void:
	var building := simulation.building_at(cell)
	var own_shop: bool = building.get("kind") == "elf_shop" and building.get("owner") == active_player
	elf_bag_row.visible = active_player != 2 and not spectator and (own_shop or (selected_player == active_player and selected_building == null))
	if not elf_bag_row.visible:
		return
	var items := simulation.elf_bag(active_player)
	for slot: int in range(items.size()):
		var icon := elf_bag_icons[slot]
		var button := icon.get_parent() as Button
		var item: Dictionary = simulation.content["elf_supplies"].get(items[slot], {})
		var hotkey: String = preferences.binding_label("item_%d" % slot)
		button.disabled = item.is_empty()
		button.tooltip_text = tr("Свободная ячейка · %s") % hotkey if item.is_empty() else "%s · %s\n%s" % [tr(item["name"]), hotkey, tr(item["description"])]
		icon.show_mark("" if item.is_empty() else "supply:" + str(items[slot]))


func hunter_side() -> bool:
	return active_player == 2 or leader_id != 0


func _camp_warning() -> void:
	if active_player == 2:
		notices.post("camp", simulation.hunter_building_point(simulation.hunter_camp, "hunter_camp"))


func _summon_notice(player: int, message: String) -> void:
	if player == active_player:
		$HUD/Status.text = message


func _answer_invitation(id: int, accept: bool) -> void:
	_send_command({"type": "answer_summon", "id": id, "accept": accept})


func _improve_leader(stat: String) -> void:
	if leader_id != 0:
		_send_command({"type": "spend_stat", "stat": stat})


func _refresh_view(alpha: float) -> void:
	_view_frame += 1
	var previous_leader := leader_id
	leader_id = simulation.warband.leaders.get(active_player, 0)
	var viewer := 2 if hunter_side() else active_player
	footprints.begin_frame(viewer)
	_refresh_building_bodies()
	_refresh_crew(alpha)
	var was_spectator := spectator
	spectator = leader_id == 0 and simulation.units[active_player].health <= 0.0
	if spectator != was_spectator or previous_leader != leader_id:
		technology.hide()
		chat.reset()
		notices.clear()
	summon_panel.refresh(simulation, active_player, match_menu.visible or settings.visible)
	if spectator and not was_spectator:
		selecting = false
		selection_box.hide()
		aimed_order = ""
		aimed_ability = ""
		selected_squad.clear()
		selected_building = null
		tactics.close_panel()
		_cancel_build()
		selected_engineer = 0
		selected_player = 0
		$HUD/Status.text = "Наблюдатель · тебя могут призвать героем или Вожаком волков"
	elif leader_id != 0:
		var member: Dictionary = simulation.warband.fighters[leader_id]
		if previous_leader != leader_id:
			_focus_own_unit()
			_leader_level = 1
			$HUD/Status.text = "Ты Вожак волков · сражайся на стороне тролля"
		if member["progress"].level > _leader_level:
			_leader_level = member["progress"].level
			ui_sounds.play_effect("level_up")
	elif was_spectator and not spectator:
		_focus_own_unit()
		$HUD/Status.text = "Герой людей вернулся в бой"
	for player: int in simulation.units:
		if simulation.units[player].health <= 0.0:
			continue
		var existing: StaticBody3D = bodies.get(player)
		if existing != null and existing.get_meta("champion") != simulation.warband.champions.has(player):
			remove_child(existing)
			existing.queue_free()
			bodies.erase(player)
		if not bodies.has(player):
			_make_unit(player)
	_refresh_construction()
	for player_id: int in bodies.keys():
		var unit: Unit = simulation.units[player_id]
		var body: StaticBody3D = bodies[player_id]
		if unit.health <= 0.0:
			if selected_player == player_id:
				selected_player = 0
			if body.get_meta("rig", null) is SuppliedActor and body.visible:
				var actor: SuppliedActor = body.get_meta("rig")
				actor.reparent(self, true)
				actor.fall()
			remove_child(body)
			body.queue_free()
			bodies.erase(player_id)
			continue
		body.position = _world(unit.previous_position.lerp(unit.position, alpha))
		if player_id == 2:
			var status_fx: HunterStatusFx = body.get_meta("status_fx")
			var left := simulation.recall_until - simulation.tick
			var total := float(simulation.ability_definition(2, "recall")["duration"]) * simulation.ticks_per_second
			status_fx.show_recall(1.0 - (left - alpha) / total if left > 0 else -1.0)
			status_fx.refresh(unit.has_effect("burn", simulation.tick), unit.has_effect("poison", simulation.tick),
				simulation.hunter_slow() > 0.0, (simulation.tick + alpha) / simulation.ticks_per_second)
		var maximum := simulation.hunter_max_health() if player_id == 2 else float(unit.definition["health"])
		_update_health_bar(body, unit.health, maximum, selected_player == player_id)
		if body.has_meta("rig"):
			var rig: Node3D = body.get_meta("rig")
			var project: Dictionary = simulation.construction.get(player_id, {})
			var work_direction := Vector2.ZERO
			if int(project.get("elapsed", 0)) > 0:
				var area: Rect2i = project["area"]
				work_direction = Rect2(area).get_center() - unit.position
			elif simulation.gathering.has(player_id) and unit.path.is_empty():
				work_direction = Vector2(simulation.gathering[player_id]["tree"]) + Vector2(0.5, 0.5) - unit.position
			else:
				var cell: Variant = simulation.gate_repairs.find_key(player_id)
				if cell is Vector2i and simulation.buildings.has(cell):
					work_direction = simulation.hunter_building_point(cell, simulation.buildings[cell]["kind"]) - unit.position
			var movement := unit.position - unit.previous_position
			if rig is SuppliedActor:
				var now := (simulation.tick + alpha) / simulation.ticks_per_second
				var speed := simulation.movement_speed(player_id)
				if player_id == 2:
					SceneDetails.update_troll_equipment(rig, simulation.hunter_attack_power(), simulation.hunter_armor(), simulation.hunter_inventory)
					var phase := simulation.hunter_swing_phase(alpha)
					if phase >= 0.0:
						rig.stride(Vector2.ZERO, simulation.hunter_swing_target - unit.position, now, speed,
							phase, simulation.hunter_swing_impact_phase())
					else:
						var rage: Dictionary = unit.effects.get("berserk", {})
						rig.stride(movement, Vector2.ZERO, now, speed, -1.0, 0.35, int(rage.get("until", 0)))
				else:
					rig.stride(movement, work_direction, now, speed)
			else:
				SceneDetails.animate_unit(rig, movement, work_direction, simulation.tick + alpha)
				if simulation.warband.champions.has(player_id):
					_animate_fighter(rig, simulation.warband.champions[player_id], alpha)
	_refresh_visibility(alpha)
	birds.sample(simulation, hunter_side(), bodies.has(2) and bodies[2].visible, camera, building_bodies, alpha)
	_refresh_tree_transparency(get_process_delta_time())
	footprints.end_frame()
	_refresh_income_popups(alpha)
	_refresh_damage_popups(alpha)
	_refresh_hunter_impacts()
	_refresh_attacks(alpha)
	_refresh_combat_sounds()
	_refresh_game_status()
	_refresh_ability_effects()
	_refresh_ping_markers(alpha)
	tactics.refresh()
	minimap.visible = not _hunter_blind()
	minimap.refresh(viewer, leader_id)
	var active: Unit = simulation.units[active_player]
	$HUD/Resources.refresh(simulation, viewer)
	var elapsed := floori(float(simulation.tick) / simulation.ticks_per_second)
	$HUD/Time.text = "%02d:%02d" % [floori(float(elapsed) / 60.0), elapsed % 60]
	var troll_view := active_player == 2
	var play_trade := troll_view and simulation.winner.is_empty() and active.health > 0.0
	if play_trade and int(simulation.hunter_shop_arrival.get("tick", -1)) > last_shop_arrival:
		last_shop_arrival = int(simulation.hunter_shop_arrival["tick"])
		trade.open_shop(simulation.hunter_shop_arrival["shop"])
	trade.refresh(play_trade)
	var building_cell: Vector2i = selected_building.get_meta("anchor") if selected_building != null else Vector2i(-1, -1)
	hunter_hud.refresh(viewer, selected_player, simulation.winner.is_empty() and not spectator, building_cell,
		not selected_squad.is_empty() and selected_player != active_player, _has_combat_selection(), aimed_order)
	building_queue.refresh(simulation, active_player, building_cell)
	_refresh_rally_flag(building_cell)
	_refresh_elf_bag(building_cell)
	if not simulation.winner.is_empty() and not _result_shown:
		_result_shown = true
		technology.hide()
		settings.hide()
		match_menu.hide()
		summon_panel.hide()
		if chat.editing:
			chat.close_chat()
		if online_match:
			team_panel.hide()
		_cancel_build()
		camera.controls_locked = true
		camera.dragging = false
		report.finish(self)
	route_mesh.clear_surfaces()
	range_view.hide()
	if not build_action.is_empty():
		_update_ghost(get_viewport().get_mouse_position())
	groups.refresh(self)
	_refresh_upgrade_button()
	_refresh_gate_button()
	_refresh_selection()
	faction_dock.refresh()


func _refresh_selection() -> void:
	vitals.hide()
	_refresh_squad_rings()
	if selected_squad.size() > 1 or selected_player == active_player:
		for id: int in selected_squad:
			var member := simulation.crew_member(id)
			_draw_selection_route(member.unit, worker_bodies[id].position, member.get("waypoints", []))
	if selected_engineer != 0 and not _can_select_crew(selected_engineer):
		selected_engineer = 0
		if selected_squad.is_empty():
			selected_player = active_player
	ring.visible = selected_player != 0 or selected_building != null or selected_engineer != 0
	if not selected_squad.is_empty() and selected_player == 0:
		ring.hide()
		if selected_squad.size() == 1:
			var id := int(selected_squad[0])
			var member := simulation.crew_member(id)
			var unit: Unit = member["unit"]
			if simulation.forestry.workers.has(id):
				var tier: Dictionary = simulation.content["forestry"]["tiers"][str(member["tier"])]
				_set_card(tr(tier["name"]), RtsIcon.crew_portrait("woodcutter", member["tier"]), unit.health, simulation.content["forestry"]["worker_health"],
					tr("Груз %d/%d · %s — уволить") % [member["load"], member["capacity"], preferences.binding_label("dismiss")])
				_draw_selection_route(unit, worker_bodies[id].position)
				return
			if id >= 0:
				var stats := tr("Урон %.0f · Скорость %.1f") % [unit.definition["damage"], unit.speed]
				var waypoints: Array = member.get("waypoints", [])
				if member.has("progress"):
					var growth = member["progress"]
					var progress := tr("Макс. уровень") if growth.level >= int(growth.rules["level_cap"]) else tr("Опыт %d / %d") % [growth.xp, growth.next_xp()]
					stats = tr("%s · Броня %d\nУрон %d · %.2f уд./с\nСкорость %.1f · +%.1f ХП/с") % [progress, unit.definition["armor"], unit.definition["damage"], 1.0 / float(unit.definition["interval"]), unit.speed, unit.definition["regeneration"]]
				elif member["kind"] in ["wolf", "infantry"]:
					stats += tr("\n%s + %s — добавить точку (%d)") % [preferences.binding_label("queue"), preferences.binding_label("order"), waypoints.size()]
				_set_card(tr(unit.definition["name"]), RtsIcon.crew_portrait(member["kind"], member["tier"]), unit.health, unit.definition["health"], stats)
				_draw_selection_route(unit, worker_bodies[id].position, waypoints)
				return
			selected_engineer = id
		else:
			var hint := tr("%s — приказ бойцам") % preferences.binding_label("order")
			if active_player != 2 and not simulation.warband.champions.has(active_player):
				hint += tr(" · %s — распустить") % preferences.binding_label("dismiss")
			_set_card(tr("Отряд · %d") % selected_squad.size(), _squad_portrait(), 0, 0, hint)
			return
	if selected_engineer != 0:
		var engineer: Dictionary = simulation.engineers.crew[selected_engineer]
		var data: Dictionary = simulation.content["engineers"]["tiers"][str(engineer["tier"])]
		var unit: Unit = engineer["unit"]
		_set_ring(worker_bodies[selected_engineer].position, Vector2.ONE)
		_draw_selection_route(unit, worker_bodies[selected_engineer].position)
		var hint := tr("Ремонт +%d ХП за такт\n%s — приказ") % [data["repair"], preferences.binding_label("order")]
		if engineer["owner"] == active_player:
			hint += tr(" · %s — распустить") % preferences.binding_label("dismiss")
		_set_card(tr(data["name"]), RtsIcon.crew_portrait("engineer", engineer["tier"]), unit.health, float(data["health"]), hint)
	elif selected_player != 0:
		var unit: Unit = simulation.units[selected_player]
		var body: StaticBody3D = bodies[selected_player]
		_set_ring(body.position, Vector2.ONE * unit.size)
		var orders: Array = simulation.unit_orders.get(selected_player, [])
		if selected_player == active_player:
			_draw_selection_route(unit, body.position, orders)
		var suffix := tr("\nВ очереди %d") % orders.size() if selected_player == active_player and not orders.is_empty() else ""
		_show_vitals(unit, selected_player)
		if selected_player == 2:
			var stats := tr("Атака по пути") if unit.march_target.is_finite() else ""
			var effects := _effect_summary(unit)
			if effects != tr("Без эффектов"):
				stats += ("\n" if not stats.is_empty() else "") + effects
			_set_card(tr(unit.definition["name"]), "hunter", unit.health, simulation.hunter_max_health(), stats + suffix)
		else:
			var stats := ""
			var effects := _effect_summary(unit)
			if effects != tr("Без эффектов"):
				stats += ("\n" if not stats.is_empty() else "") + effects
			var face := "champion" if simulation.warband.champions.has(selected_player) else "elf"
			_set_card(tr(unit.definition["name"]), face, unit.health, float(unit.definition["health"]), stats + suffix)
	elif selected_building != null:
		_show_building_card()
	else:
		_set_card(tr("Нет выделения"), "", 0.0, 0.0, "")


func _squad_portrait() -> String:
	var first := _crew_type(selected_squad[0])
	for id: int in selected_squad:
		var other := _crew_type(id)
		if other[0] != first[0]:
			return "helmet"
		if other[1] != first[1]:
			first[1] = 1
	return RtsIcon.crew_portrait(first[0], first[1])


func _refresh_squad_rings() -> void:
	var living := PackedInt32Array()
	for id: int in selected_squad:
		if worker_bodies.has(id) and _can_select_crew(id):
			living.append(id)
			var marker: MeshInstance3D = squad_rings.get(id)
			if marker == null:
				marker = _add_mesh(self, ring.mesh, ring.material_override)
				squad_rings[id] = marker
			marker.position = worker_bodies[id].position + Vector3.UP * 0.05
	for id: int in squad_rings.keys():
		if not living.has(id):
			squad_rings[id].queue_free()
			squad_rings.erase(id)
	selected_squad = living


func _animate_fighter(rig: Node3D, member: Dictionary, alpha: float) -> void:
	var age := simulation.tick + alpha - int(member["swing"])
	if age >= 9.0:
		return
	SceneDetails.animate_swing(rig, member["facing"], clampf((age + 2.5) / 9.0, 0.0, 1.0), 0.28)


func _draw_selection_route(unit: Unit, origin: Vector3, waypoints: Array = []) -> void:
	var offset := Vector3.UP * 0.07
	var points := PackedVector3Array([origin + offset])
	for cell: Vector2i in unit.path:
		var point := unit.center(cell)
		if hunter_side() and not simulation.hunter_can_see(point):
			break
		points.append(_world(point) + offset)
	for job: Dictionary in waypoints:
		var destination: Variant = job.get("target")
		if job.get("cell") is Vector2i:
			destination = Vector2(job.cell) + Vector2(0.5, 0.5)
		if destination is Vector2 and destination.is_finite() and Rect2(0, 0, simulation.size, simulation.size).has_point(destination):
			points.append(_world(destination) + offset)
	if points.size() < 2:
		return
	route_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for point: Vector3 in points:
		route_mesh.surface_add_vertex(point)
	route_mesh.surface_end()


func _refresh_crew(alpha: float) -> void:
	for id: int in worker_bodies.keys():
		if simulation.crew_member(id).is_empty():
			var body: StaticBody3D = worker_bodies[id]
			var rig: Node3D = body.get_meta("rig")
			if (rig is Forester or rig is CompanyActor) and body.visible and rig.unit.health <= 0.0:
				if rig is Forester:
					body.get_meta("cargo").hide()
				rig.reparent(self, true)
				rig.fall()
			body.queue_free()
			worker_bodies.erase(id)
	var crew := simulation.forestry.workers.duplicate()
	crew.merge(simulation.engineers.crew)
	crew.merge(simulation.warband.fighters)
	for id: int in crew:
		var worker: Dictionary = crew[id]
		var engineer := id < 0
		var fighter := simulation.warband.fighters.has(id)
		var wolf: bool = worker.get("kind") == "wolf"
		var raid: bool = worker.get("kind") == "goblin_wave"
		var tier := int(worker.get("tier", 1))
		var unit: Unit = worker["unit"]
		var body: StaticBody3D = worker_bodies.get(id)
		if body == null:
			body = StaticBody3D.new()
			add_child(body)
			var team := PlayerColors.color(elf_colors.get(int(worker["owner"]), ""))
			var new_rig: Node3D
			if wolf:
				new_rig = SceneDetails.make_wolf(body, worker.has("controller"))
			elif raid:
				new_rig = CrewModels.make_raid(body, int(unit.definition["members"]), tier)
			elif engineer or fighter:
				var soldier := CrewModels.make(body, engineer, tier, team)
				soldier.unit = unit
				new_rig = soldier
			elif Forester.MODELS.has(tier):
				var forester := SceneDetails.make_forester(body, tier, team)
				forester.unit = unit
				new_rig = forester
			else:
				var clothes := team.lerp(Color("#c98d52"), 0.28)
				new_rig = SceneDetails.make_worker(body, 1.05, clothes)
				body.set_meta("cargo", SceneDetails.make_lumber_load(new_rig))
			var shape := CapsuleShape3D.new()
			shape.radius = float(new_rig.get_meta("pick_radius", 0.27))
			shape.height = float(new_rig.get_meta("model_height", 1.08))
			var collider := CollisionShape3D.new()
			collider.shape = shape
			collider.position.y = shape.height * 0.5
			body.add_child(collider)
			body.set_meta("worker_id", id)
			body.set_meta("rig", new_rig)
			_add_health_bar(body, 0.6, shape.height + (0.50 if engineer and tier == 2 else 0.09))
			worker_bodies[id] = body
		body.position = _world(unit.previous_position.lerp(unit.position, alpha))
		var shown: bool
		if wolf or raid:
			shown = hunter_side() or simulation.elf_can_see(unit.position)
		else:
			shown = not hunter_side() or simulation.hunter_can_see(unit.position)
		_set_body_visibility(body, shown)
		# Keep movement and picking current, but stagger expensive off-screen animation.
		var on_screen := camera.is_position_in_frustum(body.position + Vector3.UP * 0.6)
		var stride := 1 if on_screen else 6
		if on_screen and camera.height > 32.0 and detail_level < 2:
			stride = 3 - detail_level
		if stride > 1 and posmod(_view_frame + id, stride) != 0 and not selected_squad.has(id):
			continue
		footprints.sample(unit, Vector2(body.position.x, body.position.z), int(worker["owner"]), "wolf" if wolf else "boot", shown)
		if not shown:
			continue
		var direction := Vector2.ZERO
		var recessed_panel := false
		var full_health: float
		if engineer:
			var target: Vector2i = worker["target"]
			if worker["working"] and simulation.buildings.has(target):
				# Face the nearest panel, including at the ends of wide gates.
				var building: Dictionary = simulation.buildings[target]
				var area := Rect2(simulation._building_area(target, building["kind"]))
				recessed_panel = building["kind"] == "gate" and not building.get("open", false)
				direction = unit.position.clamp(area.position,area.end) - unit.position
				if direction.is_zero_approx():
					direction = area.get_center() - unit.position
			full_health = float(simulation.content["engineers"]["tiers"][str(worker["tier"])]["health"])
		elif fighter:
			full_health = float(unit.definition["health"])
		else:
			var target: Vector2i = worker["tree"]
			if target != Vector2i(-1, -1) and unit.path.is_empty():
				direction = Vector2(target) + Vector2(0.5, 0.5) - unit.position
			_refresh_lumber_cargo(body, worker, alpha)
			full_health = float(simulation.content["forestry"]["worker_health"])
		var rig: Node3D = body.get_meta("rig")
		if rig is Forester:
			rig.harvest(direction, (simulation.tick + alpha) / simulation.ticks_per_second)
			if rig.has_saw():
				if rig.gait == &"chop":
					_world_sound("saw", unit.position, 800)
			elif rig.work_contact(&"chop", 0.62 if tier == 1 else 0.56):
				_world_sound("chop", unit.position, 215)
		elif wolf:
			SceneDetails.animate_wolf(rig, unit.position - unit.previous_position, worker["facing"], simulation.tick + alpha, int(worker["swing"]))
		elif raid:
			CrewModels.animate_raid(rig, unit.position - unit.previous_position, worker["facing"], simulation.tick + alpha, int(worker["swing"]))
		elif rig is CompanyActor:
			var seconds := (simulation.tick + alpha) / simulation.ticks_per_second
			var swing_age := (simulation.tick + alpha - int(worker.get("swing", -100))) / simulation.ticks_per_second
			# Anticipate a repeat attack only while the unit keeps its order.
			# The actual swing still needs a confirmed hit from the simulation.
			var until_hit := INF
			if fighter and not worker.get("order", {}).is_empty() and unit.path.is_empty():
				until_hit = (int(worker["next_hit"]) - simulation.tick - alpha) / simulation.ticks_per_second
			if rig.advance(unit.position - unit.previous_position, direction, worker.get("facing", Vector2.ZERO), seconds, swing_age, recessed_panel, until_hit):
				_world_sound("hammer", unit.position, 175)
		else:
			SceneDetails.animate_unit(rig, unit.position - unit.previous_position, direction, simulation.tick + alpha)
		_update_health_bar(body, unit.health, full_health, id == selected_engineer or selected_squad.has(id))
	for cell: Vector2i in stump_bodies.keys():
		if not simulation.forestry.stumps.has(cell) or not simulation.building_at(cell).is_empty():
			stump_bodies[cell].queue_free()
			stump_bodies.erase(cell)
	for cell: Vector2i in simulation.forestry.stumps:
		var stump: Node3D = stump_bodies.get(cell)
		if stump == null:
			if not simulation.building_at(cell).is_empty():
				continue
			stump = Node3D.new()
			add_child(stump)
			stump.position = _world(Vector2(cell) + Vector2(0.5, 0.5))
			SceneDetails.make_stump(stump)
			stump_bodies[cell] = stump
		stump.visible = not hunter_side() or simulation.hunter_can_see(Vector2(stump.position.x, stump.position.z))


func _refresh_lumber_cargo(body: StaticBody3D, worker: Dictionary, alpha: float) -> void:
	var cargo: Node3D = body.get_meta("cargo")
	cargo.visible = bool(worker["returning"]) and int(worker["load"]) > 0
	var unloading: Node3D = body.get_meta("unloading") if body.has_meta("unloading") else null
	var elapsed := (simulation.tick + alpha - int(worker.get("unloaded_tick", -100))) / simulation.ticks_per_second
	if elapsed < 0.0 or elapsed >= 0.52:
		if unloading != null:
			unloading.hide()
		return
	if unloading == null:
		unloading = Node3D.new()
		unloading.name = "UnloadingTimber"
		body.add_child(unloading)
		unloading.top_level = true
		SceneDetails.make_timber_bundle(unloading)
		body.set_meta("unloading", unloading)
	var from: Vector2 = worker["unloaded_from"]
	var mill: Vector2i = worker["unloaded_at"]
	var center := simulation.hunter_building_point(mill, "mill")
	var landing := from.lerp(center, 0.46)
	var travel := smoothstep(0.0, 0.40, elapsed)
	var height := lerpf(0.76, 0.09, travel) + sin(travel * PI) * 0.13
	unloading.global_position = _world(from.lerp(landing, travel)) + Vector3.UP * height
	var toward := center - from
	unloading.rotation = Vector3(0.0, atan2(-toward.x, -toward.y) + travel * 0.24, sin(travel * PI) * 0.38)
	for index: int in range(unloading.get_child_count()):
		var beam := unloading.get_child(index) as Node3D
		beam.position.y = (index - 1) * 0.092 * (1.0 - travel)
		beam.position.z = lerpf((index % 2) * 0.025, (index - 1) * 0.15, travel)
	unloading.show()


func _show_building_card() -> void:
	var definition: Dictionary = selected_building.get_meta("definition")
	var anchor: Vector2i = selected_building.get_meta("anchor")
	var building := simulation.building_at(anchor)
	var kind: String = building["kind"]
	var footprint := simulation._building_area(anchor, kind)
	_set_ring(_world(Rect2(footprint).get_center()), Vector2(footprint.size))
	if definition.has("damage") and build_action.is_empty():
		_draw_radius(Rect2(footprint).get_center(), simulation.tower_range(building))
	if kind == "shop":
		var shop: Dictionary = simulation.hunter_outpost["shops"][building["shop"]]
		_set_card(tr(shop["name"]), kind, 0.0, 0.0, "")
		return
	if kind == "tree":
		_set_card(tr(definition["name"]), kind, 0.0, 0.0, tr("Древесина %d\n%s — добывать") % [int(building["wood"]), preferences.binding_label("order")])
		return
	var stats := tr("Уровень %d") % int(building["level"])
	if kind == "barracks":
		stats += tr("\nПехота %d/%d") % [simulation.army_count(int(building["owner"]), "hire_infantry", true), simulation.content["military"]["infantry"]["limit"]]
	elif kind == "hunter_camp":
		if active_player == 2:
			stats += tr("\nВолки %d/%d") % [simulation.army_count(2, "hire_wolf", true), simulation.content["military"]["wolves"]["limit"]]
		else:
			stats += tr("\nРазрушение крепости приносит людям победу")
	elif kind == "mill":
		stats = tr("Лесорубы %d/%d") % [simulation.forestry.staff(anchor), simulation.forestry.capacity(simulation)]
	elif kind == "repair":
		stats += tr("\nИнженеры %d/3 · доступен T%d") % [simulation.engineer_count(int(building["owner"]), true), building["level"]]
	var queued: bool = building["owner"] == active_player and (simulation.upgrades.has(anchor) or simulation.building_orders.has(anchor))
	if building["owner"] == active_player and not queued and simulation.supports_rally(building) and not building.has("rally"):
		stats += tr(" · %s — точка сбора") % preferences.binding_label("order")
	if building["owner"] == active_player and not queued:
		var upgrade := simulation.building_order_info(active_player, anchor, "upgrade_building")
		if upgrade.has("price"):
			stats += tr("   ·   След. уровень %s") % _upgrade_price_text(upgrade["price"])
		elif kind == "wall" and int(building["level"]) < 6:
			stats += tr("   ·   Ратуша %d ур.") % ceili((float(building["level"]) + 1.0) * 0.5)
	match kind:
		"wall":
			var tiers: Array = definition["tiers"]
			stats += "\n%s" % tr(tiers[int(building["level"]) - 1])
		"gate":
			stats += "   ·   " + (tr("Открыты") if building["open"] else tr("Закрыты"))
			if simulation.gate_repairs.has(anchor):
				stats += tr("   ·   Ремонт")
		"camp":
			stats += tr("\n%s · +%d золота/с") % [tr(definition["tiers"][int(building["level"])]), simulation.camp_income(building)]
		"hunter_camp":
			stats += tr("\nАртефакты до Т%d") % simulation.shop_tier()
		"mine":
			stats += "\n%s" % tr(definition["tiers"][int(building["level"]) - 1])
	if definition.has("resource"):
		stats += tr("\nДоход +%.1f/с") % simulation.building_income(building)
	if definition.has("damage"):
		var data := simulation.tower_stats(building)
		stats += tr("\nУрон %.1f · %.1f кл. · интервал %.2f с") % [data["damage"], data["range"], data["interval"]]
	elif kind == "watch":
		stats += tr("\nОбнаружение %.0f кл.") % simulation.watch_sight(building)
	if queued:
		stats = stats.replace("\n", " · ")
	var heading := tr("Здания × %d") % groups.cells.size() if groups.cells.size() > 1 else tr(definition["name"])
	_set_card(heading, _structure_icon(kind), float(building["health"]), simulation.building_max_health(building), stats)


func _draw_radius(center: Vector2, radius: float) -> void:
	range_view.show()
	var thickness := clampf(camera.height * 0.007, 0.06, 0.42)
	var key := Vector4(center.x, center.y, radius, thickness)
	if _last_range == key:
		return
	_last_range = key
	range_mesh.clear_surfaces()
	range_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 193:
		var ray := Vector2.from_angle(TAU * i / 192.0)
		range_mesh.surface_set_uv(Vector2.ZERO)
		range_mesh.surface_add_vertex(_world(center + ray * radius) + Vector3.UP * 0.08)
		range_mesh.surface_set_uv(Vector2.RIGHT)
		range_mesh.surface_add_vertex(_world(center + ray * (radius - thickness)) + Vector3.UP * 0.08)
	range_mesh.surface_end()


func _set_ring(center: Vector3, footprint: Vector2) -> void:
	ring.position = center + Vector3.UP * 0.04
	ring.scale = Vector3(footprint.x, 1.0, footprint.y)


func _show_vitals(unit: Unit, player: int) -> void:
	vitals.show()
	vitals.get_node("Mana").max_value = simulation.max_mana(player)
	vitals.get_node("Mana").value = unit.mana
	var regen := simulation.hunter_mana_regeneration() if player == 2 else float(simulation.content["simulation"]["elf_mana_per_second"])
	vitals.get_node("ManaText").tooltip_text = tr("Восстановление маны · %.2f/с") % regen
	vitals.get_node("ManaText").mouse_filter = Control.MOUSE_FILTER_PASS
	vitals.get_node("ManaText").text = "%d / %d" % [roundi(unit.mana), roundi(simulation.max_mana(player))]
	var xp: ProgressBar = vitals.get_node("XP")
	xp.visible = player == 2
	var level := simulation.hero.level if player == 2 else maxi(1, simulation.tech_level(player))
	vitals.get_node("Level").text = tr("Ур. %d") % level
	if player == 2:
		var capped := level >= int(simulation.hero.rules["level_cap"])
		xp.max_value = simulation.hero.next_xp()
		xp.value = xp.max_value if capped else simulation.hero.xp
		xp.tooltip_text = tr("Максимальный уровень") if capped else tr("Опыт · %d / %d") % [int(xp.value), int(xp.max_value)]


func _set_card(title: String, icon: String, current_health: float, max_health: float, description: String) -> void:
	selection_stats.visible = not description.is_empty()
	if info.text != title:
		info.text = title
		var title_width := info.get_theme_font("font").get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 42).x
		info.add_theme_font_size_override("font_size", clampi(floori(42.0 * 460.0 / maxf(1, title_width)), 25, 42))
	if selection_stats.text != description:
		selection_stats.text = description
	portrait.show_mark(icon)
	health_row.visible = max_health > 0.0
	if health_row.visible:
		health_bar.max_value = max_health
		health_bar.value = current_health
		var text := "%d / %d" % [roundi(current_health), roundi(max_health)]
		if health_value.text != text:
			health_value.text = text


func _world(point: Vector2) -> Vector3:
	return terrain_view.point(point)


func _add_mesh(parent: Node3D, mesh: Mesh, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	parent.add_child(instance)
	return instance


func _material(color: Color, unshaded: bool = false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	if unshaded:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material


func _make_construction() -> void:
	var wall_width := float(simulation.content["buildings"]["wall"]["size"]) - 0.02
	wall_mesh.size = Vector3(wall_width, 1.15, wall_width)
	var tower_width := float(simulation.content["buildings"]["tower"]["size"]) - 0.02
	var camp_width := float(simulation.content["buildings"]["camp"]["size"]) - 0.02
	tower_mesh.size = Vector3(tower_width, 2.6, tower_width)
	camp_mesh.size = Vector3(camp_width, 1.8, camp_width)
	var gate_definition: Dictionary = simulation.content["buildings"]["gate"]
	var gate_depth := float(gate_definition["depth"])
	gate_mesh.size = Vector3(float(gate_definition["size"]), 1.7, gate_depth)
	tree_mesh.size = Vector3(0.88, 2.1, 0.88)
	shop_mesh.size = Vector3(0.98, 1.9, 0.98)
	for kind: String in simulation.content["buildings"]:
		var definition: Dictionary = simulation.content["buildings"][kind]
		var width := float(definition["size"]) - 0.03
		var shape := BoxMesh.new()
		var height := 1.55
		if definition.has("damage"):
			height = 2.55
		elif kind in ["elf_shop", "watch"]:
			height = SceneDetails.Landmark.height(kind, 1, width)
		elif kind == "hunter_camp":
			height = SceneDetails.TradeBuilding.height(kind, 1, width)
		elif kind == "research":
			height = SceneDetails.ResearchCenter.height(1, width)
		elif kind == "barracks":
			height = SceneDetails.Barracks.height(1, width)
		elif kind == "repair":
			height = SceneDetails.EngineerBarracks.height(1, width)
		shape.size = Vector3(width, height, width)
		extra_meshes[kind] = shape
	ghost_material = _material(Color.WHITE, true)
	ghost_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost = _add_mesh(self, wall_mesh, ghost_material)
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var indicator := ImmediateMesh.new()
	indicator.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for vertex: Vector3 in [Vector3(-0.24, 0, 0), Vector3(0.24, 0, 0), Vector3(0, 0, 0.42)]:
		indicator.surface_add_vertex(vertex)
	indicator.surface_end()
	var arrow_material := _material(Color("#ffe3a1"), true)
	arrow_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	ghost_facing = _add_mesh(ghost, indicator, arrow_material)
	ghost_facing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ghost.hide()
	for cell: Vector2i in simulation.buildings:
		_sync_building(cell)


func _sync_building(cell: Vector2i) -> void:
	if building_bodies.has(cell):
		var old: StaticBody3D = building_bodies[cell]
		if not simulation.buildings.has(cell) and old.has_meta("roof_height"):
			_collapse(old)
		if selected_building == old:
			selected_building = null
		remove_child(old)
		old.queue_free()
		building_bodies.erase(cell)
	if simulation.buildings.has(cell):
		building_bodies[cell] = _make_building_body(cell, simulation.buildings[cell], false)


func _collapse(body: StaticBody3D) -> void:
	var area: Rect2i = body.get_meta("footprint")
	if hunter_side() and body.get_meta("kind") != "hunter_camp" and not simulation.hunter_can_see(Rect2(area).get_center()):
		return
	var remains := BuildingRuins.new()
	add_child(remains)
	remains.setup(body, area, simulation.terrain, detail_level)
	ruins.append(remains)


func _refresh_ruins(delta: float) -> void:
	for i in range(ruins.size() - 1, -1, -1):
		var remains := ruins[i]
		var area := remains.footprint
		var visible_here := not hunter_side() or remains.friendly_camp or simulation.hunter_can_see(Rect2(area).get_center())
		var occupied := false
		for project: Dictionary in simulation.construction.values():
			if area.intersects(project.area):
				occupied = true
				break
		if not occupied and _layout_revision != simulation.layout_revision:
			for y in range(area.position.y, area.end.y):
				for x in range(area.position.x, area.end.x):
					if not simulation.building_at(Vector2i(x, y)).is_empty():
						occupied = true
						break
		if not visible_here or occupied or not remains.advance(delta):
			remains.queue_free()
			ruins.remove_at(i)


func _shop_stage() -> int:
	return clampi(simulation.shop_tier(), 1, SceneDetails.TradeBuilding.LODGES.size())


func _make_building_body(cell: Vector2i, building: Dictionary, memory: bool) -> StaticBody3D:
	var kind: String = building["kind"]
	var definition: Dictionary = simulation.content["buildings"][kind]
	var mesh := _building_mesh(kind)
	var color := Color("#9e9c8d")
	match kind:
		"tower":
			color = Color("#568b9d")
		"camp":
			color = PlayerColors.color(elf_colors.get(int(building["owner"]), ""))
		"tree":
			color = Color("#526d47")
		"shop":
			color = Color(simulation.hunter_outpost["shops"][building["shop"]]["color"])
		"gate":
			color = PlayerColors.color(elf_colors.get(int(building["owner"]), ""))
		"wall":
			var palette: Array[Color] = [Color("#967d5d"), Color("#ad9576"), Color("#97a297"), Color("#768e99"), Color("#a296c7"), Color("#92c5b8")]
			color = palette[clampi(int(building["level"]) - 1, 0, palette.size() - 1)]
		"repair":
			color = Color("#be9967")
	var shape := BoxShape3D.new()
	shape.size = mesh.size
	var level := int(building["level"])
	var stage := _shop_stage() if kind == "shop" else level
	if kind == "research":
		shape.size.y = SceneDetails.ResearchCenter.height(level, minf(mesh.size.x, mesh.size.z))
	elif kind == "barracks":
		shape.size.y = SceneDetails.Barracks.height(level, minf(mesh.size.x, mesh.size.z))
	elif kind == "repair":
		shape.size.y = SceneDetails.EngineerBarracks.height(level, minf(mesh.size.x, mesh.size.z))
	elif kind == "camp":
		shape.size.y = SceneDetails.town_hall_height(level, minf(mesh.size.x, mesh.size.z))
	elif kind == "mill":
		shape.size.y = SceneDetails.SAWMILL_HEIGHT * minf(mesh.size.x, mesh.size.z)
	elif kind == "mine":
		shape.size.y = SceneDetails.GoldMine.height(level, minf(mesh.size.x, mesh.size.z))
	elif kind in ["crystal", "shop", "hunter_camp"]:
		shape.size.y = SceneDetails.TradeBuilding.height(kind, stage, minf(mesh.size.x, mesh.size.z))
	elif kind in ["elf_shop", "watch"]:
		shape.size.y = SceneDetails.Landmark.height(kind, level, minf(mesh.size.x, mesh.size.z))
	elif definition.has("damage"):
		shape.size.y = SceneDetails.tower_height(kind, level)
	var material := _material(_tower_color(kind) if definition.has("damage") and kind != "tower" else color)
	var body := _add_body(shape, mesh, material, definition, shape.size.y * 0.5, kind, stage, {}, false, building.get("shop", "attack"))
	var turns := int(building.get("turns", simulation.placement_turns(cell, kind, 0)))
	body.rotation.y = turns * PI * 0.5
	if kind != "tree":
		body.set_meta("footprint", simulation._building_area(cell, kind, turns))
	if not memory and definition.has("health"):
		var roof_height := float(body.get_meta("gate_top", shape.size.y))
		body.set_meta("roof_height", roof_height)
		# Allow for the back half of the roof in the angled camera view.
		var depth := shape.size.z if turns % 2 == 0 else shape.size.x
		var clearance := minf(1.35, depth * 0.58) if kind not in ["gate", "wall"] else 0.0
		if kind in ["research", "barracks", "repair", "hunter_camp", "elf_shop", "watch"]:
			# The tallest details sit near the middle of the roof.
			clearance = depth * 0.32
		_add_health_bar(body, minf(mesh.size.x, 2.25), roof_height + 0.22 + clearance)
		body.get_meta("health").rotation.y = -body.rotation.y
	body.set_meta("anchor", cell)
	body.set_meta("level", level)
	body.set_meta("kind", kind)
	body.position = _world(Rect2(simulation._building_area(cell, kind, turns)).get_center())
	if kind == "tree":
		ForestModels.add_tree(body, simulation.biome, cell)
		body.rotation.y = fposmod(float(cell.x * 19 + cell.y * 7), TAU)
	if kind == "gate":
		body.set_meta("gate_open", building["open"])
		var axis := body.transform.basis.x
		var across := Vector2(axis.x, axis.z) * 1.8
		var center := Vector2(body.position.x, body.position.z)
		var positive := simulation.terrain.elevation(center + across)
		var negative := simulation.terrain.elevation(center - across)
		var frame: MeshInstance3D = body.get_node("Ironwork")
		frame.set_instance_shader_parameter("foundation", clampf(0.08 + absf(positive-negative)*0.35, 0.08, 0.52))
		frame.extra_cull_margin = 0.52
		body.set_meta("gate_swing_direction", -1.0 if positive > negative + 0.08 else 1.0)
		SceneDetails.pose_gate(body, float(building["open"]))
	if kind == "shop":
		body.set_meta("shop_stage", stage)
		var shop: Dictionary = simulation.hunter_outpost["shops"][building["shop"]]
		SceneDetails.mark_shop(body, shop["name"], color, shape.size.y)
	if memory:
		body.collision_layer = 0
		SceneDetails.tint_memory(body)
	return body


func _begin_build(action: String) -> void:
	if hunter_side() or not simulation.winner.is_empty() or simulation.warband.champions.has(active_player):
		return
	var unit: Unit = simulation.units[active_player]
	if unit.health <= 0.0:
		return
	build_turns = 0
	build_action = action
	var kind := simulation.build_kind(action)
	if kind.is_empty():
		return
	tactics.close_panel()
	aimed_ability = ""
	aimed_order = ""
	ghost.mesh = _building_mesh(kind)
	$HUD/Status.text = ""


func _cancel_build() -> void:
	build_action = ""
	ghost.hide()
	range_view.hide()
	$HUD/Status.text = ""


func _update_ghost(cursor: Vector2) -> void:
	var point: Variant = terrain_view.ray_point(camera, cursor)
	ghost.visible = point is Vector3 and get_viewport().gui_get_hovered_control() == null
	if not ghost.visible:
		return
	var cell := Vector2i(floori(point.x), floori(point.z))
	var reason := simulation.build_error(active_player, build_action, cell, build_turns, preferences.binding_held("queue"))
	var building := simulation.building_at(cell)
	var removing := build_action == "remove_wall"
	var anchor := simulation.building_anchor(cell) if removing else cell
	var kind := simulation.build_kind(build_action)
	if kind == "gate" and not removing:
		anchor = simulation.terrain.gate_anchor_at(anchor)
	if removing:
		kind = building.get("kind", kind)
	var turns := int(building.get("turns", 0)) if removing else simulation.placement_turns(anchor, kind, build_turns)
	ghost.rotation.y = turns * PI * 0.5
	var mesh := _building_mesh(kind)
	ghost.mesh = mesh
	ghost_facing.visible = not removing
	ghost_facing.position = Vector3(0, mesh.size.y * 0.5 + 0.035, mesh.size.z * 0.33)
	var center := Rect2(simulation._building_area(anchor, kind, turns)).get_center()
	ghost.position = _world(center) + Vector3.UP * mesh.size.y * 0.5
	var definition: Dictionary = simulation.content.buildings[kind]
	if not removing and definition.has("damage"):
		var preview := {"kind":kind, "owner":active_player, "level":definition.get("starting_level", 1)}
		_draw_radius(center, simulation.tower_range(preview))
	ghost.scale = Vector3.ONE * (1.04 if removing else 1.0)
	ghost_material.albedo_color = Color(0.27, 1, 0.53, 0.54) if reason.is_empty() else Color(1, 0.24, 0.24, 0.54)
	if not reason.is_empty():
		$HUD/Status.text = reason
	elif removing:
		$HUD/Status.text = tr("%s — снести сооружение") % preferences.binding_label("select")
	else:
		$HUD/Status.text = tr("%s — поставить · %s — в очередь · %s — повернуть") % [
			preferences.binding_label("select"), preferences.binding_label("queue"), preferences.binding_label("rotate")]


func _confirm_build(screen: Vector2, queued: bool = false) -> void:
	var point: Variant = terrain_view.ray_point(camera, screen)
	if point is Vector3:
		var cell := Vector2i(floori(point.x), floori(point.z))
		var anchor := simulation.building_anchor(cell)
		var reason := simulation.build_error(active_player, build_action, cell, build_turns, queued)
		var command := {"type": build_action, "cell": cell, "turns": build_turns}
		if build_action.begins_with("build:"):
			command["type"] = "build_structure"
			command["kind"] = simulation.build_kind(build_action)
		if (not queued or reason.is_empty()) and _send_command(command, queued):
			if not queued:
				_sync_building(anchor)
				_cancel_build()
			selected_player = active_player
			selected_engineer = 0
			selected_building = null
		else:
			$HUD/Status.text = tr("Стройка недоступна") if reason.is_empty() else reason


func _cell_center(cell: Vector2i, width: int) -> Vector3:
	var half := float(width) * 0.5
	return _world(Vector2(cell) + Vector2(half, half))


func _refresh_upgrade_button() -> void:
	var presentation := _upgrade_presentation()
	# Avoid resetting the pressed state between mouse-down and mouse-up.
	if upgrade_button.disabled != presentation["disabled"]:
		upgrade_button.disabled = presentation["disabled"]
	if upgrade_button.text != presentation["text"]:
		upgrade_button.text = presentation["text"]
	if upgrade_button.tooltip_text != presentation["hint"]:
		upgrade_button.tooltip_text = presentation["hint"]


func _upgrade_presentation() -> Dictionary:
	var hotkey: String = preferences.binding_label("upgrade")
	if groups.cells.size() > 1:
		return {"disabled":false, "text":tr("Улучшить × %d") % groups.cells.size(), "hint":tr("Улучшить выбранные здания по порядку. Недоступные заказы будут пропущены.")}
	var view := {"disabled": true, "text": tr("Улучшить [%s]") % hotkey, "hint": tr("Выбери своё сооружение.")}
	if selected_building == null:
		return view
	var anchor: Vector2i = selected_building.get_meta("anchor")
	var building := simulation.building_at(anchor)
	if building.get("owner") != active_player:
		return view
	var job := simulation.building_order_info(active_player, anchor, "upgrade_building")
	if not job.has("price"):
		view["hint"] = job["error"]
		return view
	var definition: Dictionary = simulation.content["buildings"][job["building"]]
	var price: Dictionary = job["price"]
	var cost := _upgrade_price_text(price)
	var effects := PackedStringArray()
	for pair: Array in [["upgrade_health", tr("ХП")], ["upgrade_armor", tr("брони")], ["upgrade_income", tr("в секунду")]]:
		if float(definition.get(pair[0], 0.0)) > 0.0:
			effects.append("+%d %s" % [int(definition[pair[0]]), pair[1]])
	if definition.has("damage"):
		effects.append(tr("+16% базового урона и +0,25 клетки к дальности"))
		if definition.has("effect"):
			effects.append(tr("+20% к базовой силе эффекта"))
			if definition.has("effect_seconds"):
				effects.append(tr("+15% к базовой длительности"))
	elif building["kind"] == "watch":
		effects.append(tr("+1 клетка к радиусу обнаружения"))
	elif building["kind"] == "hunter_camp":
		var next_level := int(job["level"])
		if next_level <= int(simulation.hunter_outpost["max_shop_tier"]):
			effects.append(tr("Открывает артефакты Т%d во всех лавках") % next_level)
		var raid_level := int(simulation.content["military"]["goblins"]["unlock_level"])
		if next_level >= raid_level:
			effects.append(tr("Открывает призыв гоблинов") if next_level == raid_level else tr("Усиливает гоблинов"))
	if building["kind"] == "camp":
		var tier := int(job["level"])
		effects.append(tr("Новый облик: %s") % tr(definition["tiers"][tier]))
		effects.append(tr("Базовый доход: %d → %d золота/с") % [definition["income_by_level"][tier - 1], definition["income_by_level"][tier]])
	var duration := float(simulation.upgrade_duration()) / simulation.ticks_per_second
	view["hint"] = tr("%s · улучшение [%s]\nЦена: %s   ·   %.1f с") % [
		tr(definition["name"]), hotkey, cost, duration
	]
	if not effects.is_empty():
		view["hint"] += "\n" + ", ".join(effects)
	if job["building"] == "tower" and int(job["level"]) == 2:
		view["hint"] += tr("\nУлучшение закрепляет стрелковую ветку.")
	view["text"] = tr("Улучшить [%s] · %s") % [hotkey, cost]
	view["disabled"] = not job["error"].is_empty()
	if view["disabled"]:
		view["hint"] += "\n" + job["error"]
	return view


func _upgrade_price_text(price: Dictionary) -> String:
	var cost := tr("%d з.") % price["gold"]
	if int(price["wood"]) > 0:
		cost += tr(" · %d др.") % price["wood"]
	if int(price["crystals"]) > 0:
		cost += tr(" · %d кр.") % price["crystals"]
	return cost


func _upgrade_selected() -> void:
	if selected_building == null or not build_action.is_empty():
		return
	if groups.cells.size() > 1:
		var ok := _send_command({"type":"batch_upgrade", "cells":groups.cells.duplicate()})
		$HUD/Status.text = tr("Отправлен заказ на доступные улучшения") if ok else tr("Нет доступных улучшений")
		return
	var anchor: Vector2i = selected_building.get_meta("anchor")
	var building := simulation.building_at(anchor)
	var action := "upgrade_camp" if building.get("kind") == "camp" else "upgrade_building"
	_submit_building_job(action, anchor)


func _submit_building_job(action: String, anchor: Vector2i, key: String = "") -> void:
	var job := simulation.building_order_info(active_player, anchor, action, key)
	if not job["error"].is_empty():
		$HUD/Status.text = job["error"]
		return
	var accepted := _send_command({"type": action, "cell": anchor, "key": key})
	$HUD/Status.text = tr("Заказ принят") if accepted else tr("Заказ недоступен")


func _building_mesh(kind: String) -> BoxMesh:
	match kind:
		"gate":
			return gate_mesh
		"tower":
			return tower_mesh
		"camp":
			return camp_mesh
		"tree":
			return tree_mesh
		"shop":
			return shop_mesh
	return extra_meshes.get(kind, wall_mesh)


func _refresh_attacks(alpha: float = 0.0) -> void:
	var phase := simulation.tick + alpha
	for cell: Vector2i in simulation.structures:
		var body: StaticBody3D = building_bodies[cell]
		var building: Dictionary = simulation.buildings[cell]
		if not body.visible or not simulation.content["buildings"][building["kind"]].has("damage"):
			continue
		var target: Variant = building.get("shot_target")
		var recoil := 0.0
		if target is Vector2:
			target = _world(target)
			recoil = 1.0 - smoothstep(0.0, 7.0, phase - float(building["last_shot"]))
		SceneDetails.animate_tower(body, target, phase, recoil)
	_refresh_tower_shots(phase)
	attack_mesh.clear_surfaces()
	var segments := PackedVector3Array()
	var hunter: StaticBody3D = bodies.get(2)
	var hit := simulation.hunter_hit
	if hunter != null and hunter.visible and not hit.is_empty():
		var victim: StaticBody3D
		if hit.has("cell"):
			victim = building_bodies.get(hit["cell"])
		elif hit.has("target_worker"):
			victim = worker_bodies.get(hit["target_worker"])
		else:
			victim = bodies.get(hit["target_player"])
		if victim != null and victim.visible:
			segments.append(hunter.position + Vector3.UP * 1.25)
			segments.append(victim.position + Vector3.UP * 0.6)
	if segments.is_empty():
		return
	attack_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for point: Vector3 in segments:
		attack_mesh.surface_add_vertex(point)
	attack_mesh.surface_end()


func _refresh_tower_shots(phase: float) -> void:
	var volley := {}
	for shot: Dictionary in simulation.tower_shots:
		var id: int = shot["id"]
		if id <= last_tower_shot_id:
			continue
		last_tower_shot_id = id
		var age := (phase - float(shot["tick"])) / simulation.ticks_per_second
		if _hunter_blind() or age > 0.45:
			continue
		var wolf: int = shot["wolf"]
		var victim: StaticBody3D = bodies.get(2) if wolf == 0 else worker_bodies.get(wolf)
		var height := 1.25 if wolf == 0 else 0.56
		var finish := _world(shot["point"]) + Vector3.UP * height
		var source: StaticBody3D = building_bodies.get(shot["cell"])
		if not hunter_side() and not shot["elves"]:
			continue
		if source == null or not source.visible or source.get_meta("kind") != shot["kind"]:
			_show_tower_impact(finish, shot["kind"], id)
			continue
		var muzzle := SceneDetails.tower_muzzle(source)
		var kind: String = shot["kind"]
		var gain := _hearing_gain(Vector2(muzzle.x, muzzle.z))
		if gain > float(volley.get(kind, 0.0)) and Time.get_ticks_msec() >= int(next_tower_sound.get(kind, 0)):
			volley[kind] = gain
		var projectile := TowerProjectile.new()
		tower_effects.add_child(projectile)
		if hunter_side():
			projectile.can_see = _hunter_can_see_projectile
		projectile.arrived.connect(_show_tower_impact.bind(shot["kind"], id), CONNECT_ONE_SHOT)
		projectile.launch(shot["kind"], muzzle, finish, victim, height, age)
	# Keep the closest audible shot of each kind when several towers fire together.
	var mix_gain := 1.0 / sqrt(maxi(1, volley.size()))
	for kind: String in volley:
		combat_sounds.play_effect(kind, volley[kind] * mix_gain, sound_random.randf_range(0.97, 1.03))
		next_tower_sound[kind] = Time.get_ticks_msec() + 140


func _hunter_can_see_projectile(point: Vector3) -> bool:
	return simulation.hunter_can_see(Vector2(point.x, point.z))


func _show_tower_impact(point: Vector3, kind: String, seed_value: int) -> void:
	if _hunter_blind():
		return
	var impact := HunterImpact.new()
	tower_effects.add_child(impact)
	impact.position = point
	impact.burst(kind, seed_value)


func _refresh_building_bodies() -> void:
	var layout_changed := _layout_revision != simulation.layout_revision
	if layout_changed:
		_layout_revision = simulation.layout_revision
		for cell: Vector2i in building_bodies.keys():
			if not simulation.buildings.has(cell):
				_sync_building(cell)
	for cell: Vector2i in (simulation.buildings if layout_changed else simulation.structures):
		if layout_changed and simulation.buildings[cell].kind == "tree" and building_bodies.has(cell) and building_bodies[cell].get_meta("kind") == "tree":
			continue
		if not building_bodies.has(cell):
			_sync_building(cell)
			if simulation.buildings[cell]["owner"] == active_player:
				ui_sounds.play_effect("build")
		else:
			var node: StaticBody3D = building_bodies[cell]
			var building: Dictionary = simulation.buildings[cell]
			var is_gate: bool = building["kind"] == "gate"
			var gate_changed: bool = is_gate and node.get_meta("gate_open") != building["open"]
			var level_changed := int(node.get_meta("level")) != int(building["level"])
			var specialized: bool = node.get_meta("kind") != building["kind"]
			var rebuild: bool = specialized or (level_changed and (building["kind"] in ["wall", "gate", "watch", "repair", "barracks", "camp", "hunter_camp", "research", "mine", "crystal", "elf_shop"] or simulation.content["buildings"][building["kind"]].has("damage")))
			if building["kind"] == "shop":
				rebuild = rebuild or int(node.get_meta("shop_stage")) != _shop_stage()
			if (specialized or level_changed) and building["owner"] == active_player:
				ui_sounds.play_effect("upgrade")
			if rebuild:
				var keep_selected := node == selected_building
				var opening := float(node.get_meta("gate_opening", 0.0))
				_sync_building(cell)
				node = building_bodies[cell]
				if is_gate:
					SceneDetails.pose_gate(node, opening)
				if keep_selected:
					selected_building = node
			elif level_changed:
				node.set_meta("level", int(building["level"]))
			if is_gate and (gate_changed or rebuild):
				_animate_gate(node, building["open"])
				if gate_changed and building["owner"] != active_player:
					var point := Vector2(node.position.x, node.position.z)
					if not hunter_side() or simulation.hunter_can_see(point):
						_world_sound("gate", point, 250)
				if gate_changed and node == selected_building and building["owner"] == active_player:
					$HUD/Status.text = tr("Ворота открыты") if building["open"] else tr("Ворота закрыты")


func _animate_gate(body: StaticBody3D, opened: bool) -> void:
	body.set_meta("gate_open", opened)
	if body.has_meta("gate_tween"):
		var previous: Tween = body.get_meta("gate_tween")
		if previous.is_valid():
			previous.kill()
	var from := float(body.get_meta("gate_opening"))
	var target := float(opened)
	if is_equal_approx(from, target):
		return
	var tween := body.create_tween()
	body.set_meta("gate_tween", tween)
	var update := func(fraction: float) -> void: SceneDetails.pose_gate(body, fraction)
	tween.tween_method(update, from, target, 0.52 * absf(target - from)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _make_outpost() -> void:
	var center := _world(simulation.outpost_center())
	SceneDetails.make_outpost(self, center, float(simulation.hunter_outpost["healing_radius"]))


func _interact_with_shop(body: StaticBody3D, visit: bool, queued: bool = false) -> bool:
	if not body.has_meta("anchor"):
		return false
	var building := simulation.building_at(body.get_meta("anchor"))
	if building.get("kind") != "shop":
		return false
	var shop: String = building["shop"]
	selected_building = null
	selected_player = 2
	if simulation.shop_in_range(shop) and not (visit and queued):
		trade.open_shop(shop)
		$HUD/Status.text = ""
	elif visit:
		if _send_command({"type": "visit_shop", "shop": shop}, queued):
			$HUD/Status.text = tr("Лавка в очереди") if queued else ""
		else:
			$HUD/Status.text = "К лавке нет пути"
	else:
		$HUD/Status.text = tr("%s по лавке, чтобы подойти") % preferences.binding_label("order")
	return true


func _trade_notice(message: String) -> void:
	$HUD/Status.text = message


func _return_to_menu() -> void:
	if online_match:
		get_node("/root/LanSession").leave()
	get_tree().change_scene_to_file("res://view/menu.tscn")


func _refresh_visibility(alpha: float = 0.0) -> void:
	var seconds := (simulation.tick + alpha) / simulation.ticks_per_second
	terrain_view.update_fog(hunter_side() and simulation.hunt_started(), simulation.hunter_sight)
	minimap.hunter_fog = terrain_view.hunter_fog_texture
	_refresh_memory_bodies()
	for player_id: int in bodies:
		var body: StaticBody3D = bodies[player_id]
		var unit: Unit = simulation.units[player_id]
		var visible_to_player: bool = (player_id == 2 or simulation.hunter_sees_elf(player_id)) if hunter_side() else (player_id != 2 or simulation.elf_can_see(unit.position))
		_set_body_visibility(body, visible_to_player)
		if player_id != 2 and body.get_meta("rig") is SuppliedActor:
			var builder: SuppliedActor = body.get_meta("rig")
			if builder.work_contact(&"strike", 0.87) and visible_to_player:
				_world_sound("chop" if simulation.gathering.has(player_id) else "hammer", unit.position, 170)
		footprints.sample(unit, Vector2(body.position.x, body.position.z), player_id,
			"troll" if player_id == 2 else "boot", visible_to_player)
		if not visible_to_player and selected_player == player_id:
			selected_player = 0
	var view_id := int(hunter_side())
	var refresh_trees := _last_tree_view != view_id or _tree_revision != simulation.layout_revision or (view_id == 1 and _last_tree_tick != simulation.tick)
	var refresh_plots := refresh_trees or _last_tree_tick != simulation.tick
	_last_tree_view = view_id
	_last_tree_tick = simulation.tick
	_tree_revision = simulation.layout_revision
	for cell: Vector2i in (building_bodies if refresh_trees else simulation.structures):
		var body: StaticBody3D = building_bodies[cell]
		var building: Dictionary = simulation.buildings[cell]
		var visible_to_player: bool = not hunter_side() or building["owner"] == 2 or simulation.hunter_can_see(Vector2(body.position.x, body.position.z))
		_set_body_visibility(body, visible_to_player)
		if body.has_meta("health"):
			var bar: WorldHealth = body.get_meta("health")
			var maximum := simulation.building_max_health(building)
			bar.refresh(float(building["health"]), maximum, body == selected_building, simulation.upgrades.get(cell, {}))
			BuildingDamage.refresh(body, building.health, maximum)
		if visible_to_player and building["kind"] == "mill":
			var offset := posmod(cell.x * 17 + cell.y * 11, 34) * 0.1
			SceneDetails.animate_sawmill(body, seconds + offset)
		elif visible_to_player and building["kind"] == "crystal":
			var quarry: SceneDetails.TradeBuilding = body.get_node("TradeBuilding")
			quarry.sample(seconds + posmod(cell.x * 17 + cell.y * 11, 60) * 0.1)
		elif visible_to_player and building["kind"] == "research":
			var center: SceneDetails.ResearchCenter = body.get_node("ResearchCenter")
			center.sample(seconds + posmod(cell.x * 17 + cell.y * 11, 66) * 0.1, simulation.upgrades.get(cell, {}))
		elif visible_to_player and building["kind"] == "barracks":
			var hall: MeshInstance3D = body.get_meta("barracks_hall")
			hall.set_instance_shader_parameter("training", float(simulation.upgrades.has(cell)))
		elif visible_to_player and building["kind"] == "repair":
			var workshop: SceneDetails.EngineerBarracks = body.get_node("EngineerBarracks")
			workshop.sample(seconds + posmod(cell.x * 17 + cell.y * 11, 80) * 0.1, simulation.upgrades.get(cell, {}))
		elif visible_to_player and building["kind"] == "mine" and int(building["level"]) >= 3:
			var mine: SceneDetails.GoldMine = body.get_node("GoldMine")
			mine.sample(seconds + posmod(cell.x * 17 + cell.y * 11, 61) * 0.1)
		if not visible_to_player and selected_building == body:
			selected_building = null
	if refresh_plots:
		_refresh_cleared_plots()


func _refresh_cleared_plots() -> void:
	# Hidden construction or demolition must not change vegetation in the fog.
	var plots := {}
	for cell: Vector2i in simulation.structures:
		var body: StaticBody3D = building_bodies[cell]
		if body.visible:
			plots[body.get_meta("footprint")] = true
	for body: StaticBody3D in remembered_bodies.values():
		if body.has_meta("footprint"):
			plots[body.get_meta("footprint")] = true
	for marker: ConstructionSite in construction_markers.values():
		if marker.visible:
			plots[marker.area] = true
	terrain_view.clear_under_buildings(plots)


func _refresh_tree_transparency(delta: float) -> void:
	tree_scan_remaining -= delta
	if tree_scan_remaining <= 0.0:
		tree_scan_remaining = 0.055
		covered_trees.clear()
		if not _hunter_blind():
			_scan_tree_coverage()
		for tree: MeshInstance3D in covered_trees:
			fading_trees[tree] = true
	for tree: Variant in fading_trees.keys():
		if not is_instance_valid(tree) or tree.is_queued_for_deletion():
			fading_trees.erase(tree)
			continue
		var target := 0.90 if covered_trees.has(tree) else 0.0
		if not is_equal_approx(tree.transparency, target):
			var speed := 10.0 if target > 0.0 else 5.0
			ForestModels.fade(tree, move_toward(tree.transparency, target, delta * speed))
		if is_zero_approx(tree.transparency) and target == 0.0:
			fading_trees.erase(tree)


func _scan_tree_coverage() -> void:
	for group: Dictionary in [bodies, worker_bodies, construction_markers]:
		for subject: Node3D in group.values():
			if subject.visible:
				_find_covering_trees(subject.global_position + Vector3.UP * 0.60)
				if subject.get_meta("player_id", 0) == 2:
					# The troll's shoulders and head can enter the crown a full step before his feet.
					var shoulders := subject.global_position + Vector3.UP * 1.80
					_find_covering_trees(shoulders + Vector3.RIGHT * 0.48)
					_find_covering_trees(shoulders - Vector3.RIGHT * 0.48)
	for body: StaticBody3D in building_bodies.values():
		if body.visible and not body.has_meta("tree_mesh"):
			var roof := body.global_position + Vector3.UP * 0.82
			_find_covering_trees(roof)
			var definition: Dictionary = body.get_meta("definition")
			if int(definition["size"]) >= 2:
				var half := minf(1.3, float(definition["size"]) * 0.33)
				_find_covering_trees(roof + Vector3(half, 0, half))
				_find_covering_trees(roof + Vector3(-half, 0, half))


func _find_covering_trees(subject: Vector3) -> void:
	if not camera.is_position_in_frustum(subject):
		return
	var eye := camera.global_position
	var center := Vector2i(floori(subject.x), floori(subject.z))
	for y: int in range(center.y - 6, center.y + 7):
		for x: int in range(center.x - 6, center.x + 7):
			var cell := Vector2i(x, y)
			var body: StaticBody3D = remembered_bodies.get(cell, building_bodies.get(cell))
			if body == null or not body.visible or not body.has_meta("tree_mesh"):
				continue
			var tree: MeshInstance3D = body.get_meta("tree_mesh")
			if not covered_trees.has(tree) and ForestModels.crown_covers(tree, eye, subject):
				covered_trees[tree] = true


func _set_body_visibility(body: StaticBody3D, show_body: bool) -> void:
	body.visible = show_body
	body.collision_layer = 1 if show_body else 0


func _refresh_construction() -> void:
	for player_id: int in construction_markers.keys():
		var marker: ConstructionSite = construction_markers[player_id]
		if marker.area != simulation.construction.get(player_id, {}).get("area", Rect2i()):
			marker.queue_free()
			construction_markers.erase(player_id)
	for player_id: int in simulation.construction:
		var project: Dictionary = simulation.construction[player_id]
		var area: Rect2i = project["area"]
		var center := Rect2(area).get_center()
		var marker: ConstructionSite = construction_markers.get(player_id)
		if marker == null:
			marker = ConstructionSite.new()
			add_child(marker)
			marker.setup(area)
			marker.position = _world(center)
			construction_markers[player_id] = marker
		marker.visible = not hunter_side() or simulation.hunter_can_see(center)
		marker.sample(float(project.elapsed) / simulation.construction_ticks)


func _refresh_memory_bodies() -> void:
	for cell: Vector2i in remembered_bodies.keys():
		var body: StaticBody3D = remembered_bodies[cell]
		var point := Vector2(body.position.x, body.position.z)
		if not hunter_side() or not simulation.hunter_memory.has(cell) or simulation.hunter_can_see(point):
			body.queue_free()
			remembered_bodies.erase(cell)
	if not hunter_side():
		return
	for cell: Vector2i in simulation.hunter_memory:
		var snapshot: Dictionary = simulation.hunter_memory[cell]
		var point := simulation.hunter_building_point(cell, snapshot["kind"])
		if not remembered_bodies.has(cell) and not simulation.hunter_can_see(point):
			remembered_bodies[cell] = _make_building_body(cell, snapshot, true)


func _refresh_gate_button() -> void:
	var building: Dictionary = {}
	if selected_building != null:
		building = simulation.building_at(selected_building.get_meta("anchor"))
	var available: bool = building.get("kind") == "gate" and building.get("owner") == active_player
	gate_button.disabled = not available
	var title := (tr("Закрыть ворота") if building["open"] else tr("Открыть ворота")) if available else tr("Ворота")
	gate_button.text = "%s [%s]" % [title, preferences.binding_label("toggle_gate")]
	gate_button.tooltip_text = gate_button.text if available else tr("Выбери свои ворота.")


func _toggle_selected_gate() -> void:
	if selected_building == null or not build_action.is_empty():
		return
	var anchor: Vector2i = selected_building.get_meta("anchor")
	var building := simulation.building_at(anchor)
	if building.get("kind") != "gate" or building.get("owner") != active_player:
		return
	if not _send_command({"type": "toggle_gate", "cell": anchor}):
		$HUD/Status.text = "Юнит в проходе"


func _open_tactics(mode: String) -> void:
	if spectator or leader_id != 0 or (not selected_squad.is_empty() and selected_player != active_player):
		return
	if mode == "build" and active_player == 2 or mode == "stats" and active_player != 2:
		return
	_cancel_build()
	aimed_ability = ""
	aimed_order = ""
	trade.close_shop()
	var anchor: Vector2i = selected_building.get_meta("anchor") if selected_building != null else Vector2i(-1, -1)
	tactics.open_panel(mode, active_player, anchor)


func _hotkey_ability(event: InputEvent) -> String:
	if leader_id != 0:
		return ""
	var family := simulation.ability_set(active_player)
	for id: String in simulation.abilities_for(active_player):
		if active_player == 2 and not simulation.hunter_slots.has(id):
			continue
		if preferences.binding_matches(family + ":" + id, event):
			return id
	return ""


func _use_tactic(command: String, option: String) -> void:
	match command:
		"build":
			_begin_build("build:" + option)
		"skills":
			_begin_ability(option, preferences.binding_held("queue"))
		"learn":
			_send_command({"type": "learn", "ability": option})
		"equip_skill", "unequip_skill":
			_send_command({"type": command, "ability": option})
		"stats", "stat_shop":
			var upgrade := "buy_stat" if command == "stat_shop" else "spend_stat"
			_send_command({"type": upgrade, "stat": option})
		"research", "elf_shop", "engineers", "specialize", "woodcutters", "infantry", "wolves", "champions":
			var action: String = {"elf_shop": "elf_purchase", "engineers": "hire_engineer", "woodcutters": "hire_woodcutter",
				"infantry": "hire_infantry", "wolves": "hire_wolf", "champions": "hire_champion"}.get(command, command)
			if command == "wolves" and option != "wolf":
				action = "hire_leader"
			_submit_building_job(action, tactics.anchor, option)
	tactics.refresh()


func _selected_fighters() -> PackedInt32Array:
	var fighters := PackedInt32Array()
	for id: int in selected_squad:
		var member: Dictionary = simulation.warband.fighters.get(id, {})
		if _can_select_crew(id) and member.get("kind") in ["wolf", "infantry"]:
			fighters.append(id)
	return fighters


func _has_combat_selection() -> bool:
	return not spectator and selected_building == null and ((active_player == 2 and selected_player == 2) or not _selected_fighters().is_empty())


func _begin_combat_order(key: String) -> void:
	if not _has_combat_selection() or _hunter_blind():
		return
	_cancel_build()
	tactics.close_panel()
	aimed_ability = ""
	aimed_order = key
	if key == "stop_order":
		_confirm_combat_order(Vector2.ZERO, false)
		return
	var title := tr("Атака по пути") if key == "attack_move" else tr("Идти")
	$HUD/Status.text = tr("%s · %s по земле или миникарте") % [title, preferences.binding_label("select")]


func _confirm_combat_order(point: Vector2, queued: bool) -> void:
	var intent: String = {"attack_move": "attack_move", "move_order": "move", "stop_order": "stop"}[aimed_order]
	aimed_order = ""
	var accepted := false
	if _has_combat_selection():
		var fighters := _selected_fighters()
		if not fighters.is_empty():
			accepted = _send_command({"type": "group_order", "members": fighters, "intent": intent, "target": point}, queued)
		if active_player == 2 and selected_player == 2:
			var action: String = {"move": "move_to", "attack_move": "attack_move", "stop": "cancel_move"}[intent]
			accepted = _send_command({"type": action, "target": point}, queued) or accepted
	$HUD/Status.text = (tr("В очереди") if queued else tr("Приказ принят")) if accepted else tr("Приказ недоступен")


func _confirm_minimap_point(point: Vector2) -> bool:
	if aimed_ability == "scout":
		if _cast_tactic({"type":"cast", "ability":"scout", "target":point}, preferences.binding_held("queue")):
			aimed_ability = ""
		return true
	if aimed_order in ["attack_move", "move_order"]:
		_confirm_combat_order(point, preferences.binding_held("queue"))
		return true
	return _place_ping(point)


func _begin_order(order: String) -> void:
	personal_ping = false
	if order == "repair" and simulation.warband.champions.has(active_player):
		return
	if order == "ping":
		if spectator:
			return
		selecting = false
		selection_box.hide()
	_cancel_build()
	tactics.close_panel()
	aimed_ability = ""
	aimed_order = order
	var hotkey: String = preferences.binding_label("select")
	$HUD/Status.text = tr("%s по союзному зданию") % hotkey if order == "repair" else tr("Метка · %s по карте или миникарте") % hotkey


func _begin_ability(key: String, queued: bool = false) -> void:
	var reason := simulation.ability_error(active_player, key)
	if not reason.is_empty() and (not queued or reason not in [tr("Перезарядка"), tr("Недостаточно маны")]):
		$HUD/Status.text = reason
		return
	_cancel_build()
	aimed_order = ""
	aimed_ability = ""
	var ability := simulation.ability_definition(active_player, key)
	if ability["target"] == "self":
		_cast_tactic({"type": "cast", "ability": key}, queued)
		return
	tactics.close_panel()
	aimed_ability = key
	$HUD/Status.text = tr("%s · %s по цели") % [tr(ability["name"]), preferences.binding_label("select")]
	if key == "scout":
		$HUD/Status.text = "Разведка · выбери точку на карте или миникарте"


func _target_tactic(screen: Vector2, queued: bool = false) -> void:
	if aimed_order == "ping" and minimap.visible and minimap.get_global_rect().has_point(screen):
		_place_ping(minimap.world_point_at(screen))
		return
	var point: Variant = terrain_view.ray_point(camera, screen)
	if aimed_order in ["attack_move", "move_order"]:
		if point is Vector3:
			_confirm_combat_order(Vector2(point.x, point.z), queued)
		return
	if aimed_order == "ping":
		if point is Vector3:
			_place_ping(Vector2(point.x, point.z))
		return
	var body := _body_at(screen)
	var command := {"type": aimed_order if not aimed_order.is_empty() else "cast", "ability": aimed_ability}
	if body != null:
		if body.has_meta("anchor"):
			command["cell"] = body.get_meta("anchor")
		elif body.has_meta("worker_id"):
			command["target_worker"] = body.get_meta("worker_id")
		elif body.has_meta("player_id"):
			command["target_player"] = body.get_meta("player_id")
	if point is Vector3:
		command["target"] = Vector2(point.x, point.z)
	if _cast_tactic(command, queued):
		aimed_ability = ""
		aimed_order = ""


func _cast_tactic(command: Dictionary, queued: bool = false) -> bool:
	var ok := _send_command(command, queued)
	$HUD/Status.text = (tr("В очереди") if queued else "") if ok else tr("Цель вне дальности или действие недоступно")
	return ok


func _place_ping(point: Vector2) -> bool:
	if aimed_order != "ping":
		return false
	aimed_order = ""
	if personal_ping:
		personal_ping = false
		simulation.alerts["local"] = {"kind":"ping", "point":point, "from":simulation.tick, "until":simulation.tick + 5 * simulation.ticks_per_second, "owner":2 if hunter_side() else active_player}
		$HUD/Status.text = "Метка видна только тебе"
		return true
	$HUD/Status.text = "" if _send_command({"type": "ping", "target": point}) else tr("Метка недоступна")
	return true


func _focus_own_unit() -> void:
	var unit: Unit = simulation.warband.fighters[leader_id]["unit"] if leader_id != 0 else simulation.units[active_player]
	if unit.health <= 0.0:
		return
	selecting = false
	selection_box.hide()
	selected_squad.clear()
	selected_building = null
	selected_engineer = 0
	selected_player = active_player
	if leader_id != 0:
		selected_player = 0
		selected_squad.append(leader_id)
	aimed_order = ""
	aimed_ability = ""
	tactics.close_panel()
	_cancel_build()
	camera.set_focus(unit.position)


func _refresh_game_status() -> void:
	var channel := simulation.recall_until - simulation.tick
	camp_notice.visible = active_player == 2 and channel > 0 and simulation.winner.is_empty()
	if camp_notice.visible:
		camp_notice.modulate = Color("#96edff")
		camp_notice.text = tr("Возврат на базу · %.1f с") % (float(channel) / simulation.ticks_per_second)
	var hunting := simulation.hunt_started()
	$HUD/Phase.visible = not hunting and not _hunter_blind()
	if $HUD/Phase.visible:
		var seconds := ceili(float(simulation.preparation_ticks - simulation.tick) / simulation.ticks_per_second)
		$HUD/Phase.text = tr("До охоты · %d с") % seconds
	if hunting and not last_hunt_started:
		ui_sounds.play_effect("release", 0.45 if troll_voice.volume_linear > 0.0 else 1.0)
	var loading: bool = online_match and lan.loading
	$HUD/HunterBlackout.visible = loading or _hunter_blind()
	if loading:
		$HUD/HunterBlackout/Countdown.text = "Ждём загрузки у всех игроков…"
	elif _hunter_blind():
		var seconds := ceili(float(simulation.preparation_ticks - simulation.tick) / simulation.ticks_per_second)
		$HUD/HunterBlackout/Countdown.text = tr("Охота начнётся через %d с") % seconds
	last_hunt_started = hunting
	$HUD/FocusElf.visible = not spectator and not _hunter_blind()
	tech_button.visible = not spectator and not _hunter_blind() and not loading and simulation.winner.is_empty()


func _effect_summary(unit: Unit) -> String:
	var labels: Dictionary = {
		"frost": "Холод", "stun": "Оглушение", "poison": "Яд", "burn": "Горение", "hide": "Скрыт",
		"escape": "Побег", "berserk": "Берсерк", "regrowth": "Регенерация",
		"unbroken": "Несокрушимость", "shield": "Щит", "hasten": "Ускорение",
		"tonic": "Настой", "charge": "Рывок", "instinct": "Чутьё", "shaken": "Ослаблен", "shadow": "Невидимость", "tools": "Набор ремонта", "restoration": "Обновление"
	}
	var names := PackedStringArray()
	for key: String in labels:
		if unit.has_effect(key, simulation.tick):
			names.append(tr(labels[key]))
	return ", ".join(names) if not names.is_empty() else tr("Без эффектов")


func _structure_icon(kind: String) -> String:
	return "camp" if kind == "hunter_camp" else kind


func _tower_color(kind: String) -> Color:
	match kind:
		"cannon":
			return Color("#b5a38a")
		"frost":
			return Color("#88d4f0")
		"fire":
			return Color("#ff8c5a")
		"arcane":
			return Color("#b98afa")
		"poison":
			return Color("#9dde57")
	return Color("#eac176")


func _add_health_bar(body: StaticBody3D, width: float, height: float) -> void:
	var new_bar := WorldHealth.new()
	body.add_child(new_bar)
	new_bar.configure(width, height)
	body.set_meta("health", new_bar)


func _update_health_bar(body: StaticBody3D, health: float, maximum: float, selected: bool) -> void:
	var world_bar: WorldHealth = body.get_meta("health")
	world_bar.refresh(health, maximum, selected)


func _refresh_ping_markers(alpha: float) -> void:
	var shown: Dictionary = {}
	if not _hunter_blind():
		for key: Variant in simulation.alerts:
			var alert: Dictionary = simulation.alerts[key]
			if alert["kind"] != "ping" or not simulation.alert_visible(alert, 2 if hunter_side() else active_player):
				continue
			shown[key] = true
			var marker: Node3D = ping_markers.get(key)
			if marker == null:
				marker = _make_ping_marker()
				ping_markers[key] = marker
			if marker.get_meta("ping_tick", -1) != alert["from"]:
				marker.set_meta("ping_tick", alert["from"])
				if simulation.tick - int(alert["from"]) < simulation.ticks_per_second:
					ui_sounds.play_effect("ping")
			marker.position = _world(alert["point"]) + Vector3.UP * 0.12
			var age := (simulation.tick + alpha - float(alert["from"])) / simulation.ticks_per_second
			var pulse := 0.5 + 0.5 * sin(age * TAU * 1.5)
			marker.get_node("Halo").scale = Vector3(0.92 + pulse * 0.5, 1.0, 0.92 + pulse * 0.5)
			marker.get_node("Beacon").position.y = 1.5 + pulse * 0.45
	for key: Variant in ping_markers.keys():
		if not shown.has(key):
			ping_markers[key].queue_free()
			ping_markers.erase(key)


func _make_ping_marker() -> Node3D:
	var marker := Node3D.new()
	add_child(marker)
	var glow := _material(Color("#90ffd1"), true)
	glow.emission_enabled = true
	glow.emission = Color("#5cffa9")
	glow.emission_energy_multiplier = 1.3
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.81
	ring_mesh.outer_radius = 0.98
	ring_mesh.rings = 8
	ring_mesh.ring_segments = 30
	var halo := _add_mesh(marker, ring_mesh, glow)
	halo.name = "Halo"
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tip := PrismMesh.new()
	tip.size = Vector3(0.65, 0.90, 0.28)
	var beacon := _add_mesh(marker, tip, glow)
	beacon.name = "Beacon"
	beacon.rotation.z = PI
	beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return marker


func _refresh_ability_effects() -> void:
	var active: Dictionary = {}
	for event: Dictionary in simulation.ability_effects:
		if event["key"] == "scout" and not hunter_side():
			continue
		var point: Vector2 = event["point"]
		if hunter_side() and int(event["owner"]) != 2 and not simulation.hunter_can_see(point):
			continue
		if not hunter_side() and int(event["owner"]) == 2 and not simulation.elf_can_see(point):
			continue
		var id: int = event["id"]
		active[id] = true
		if not effect_nodes.has(id):
			var hoop := TorusMesh.new()
			hoop.inner_radius = 0.955
			hoop.outer_radius = 1.0
			hoop.rings = 48
			hoop.ring_segments = 8
			var color := Color("#f2b477") if event["key"] in ["strike", "stun", "roar", "quake"] else Color("#8fd8c4")
			var ring_view := _add_mesh(self, hoop, _material(color, true))
			ring_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ring_view.position = _world(point) + Vector3.UP * 0.12
			effect_nodes[id] = ring_view
			if id > played_effect_id:
				_play_ability_sound(event["key"], point, event["owner"])
				played_effect_id = id
		var node: MeshInstance3D = effect_nodes[id]
		var phase := float(simulation.tick - int(event["from"])) / maxi(1, int(event["until"]) - int(event["from"]))
		var radius := lerpf(float(event["radius"]) * 0.24, float(event["radius"]), phase)
		node.scale = Vector3(radius, 1.0, radius)
	for id: int in effect_nodes.keys():
		if not active.has(id):
			effect_nodes[id].queue_free()
			effect_nodes.erase(id)


func _play_ability_sound(key: String, point: Vector2, owner: int) -> void:
	# Strike already produces its sound on impact.
	if key == "strike" or _hunter_blind():
		return
	var gain := 1.0 if owner == active_player else _hearing_gain(point)
	if gain <= 0.0:
		return
	match key:
		"berserk", "quake", "stun":
			combat_sounds.play_effect(key, gain)
		"shadow", "hide":
			combat_sounds.play_effect("shadow", gain, 0.81 if key == "shadow" else 1.12)
		"shield", "gate_shield":
			combat_sounds.play_effect("shield", gain)
		"teleport", "escape":
			combat_sounds.play_effect("blink", gain)
		"hasten":
			combat_sounds.play_effect("haste", gain)
		"item", "emergency":
			combat_sounds.play_effect("restore", gain)


func _order_completed(owner: int, action: String) -> void:
	if owner != active_player:
		return
	match action:
		"hire_wolf", "hire_leader":
			ui_sounds.play_effect("howl")
		"hire_engineer", "hire_woodcutter", "hire_infantry", "hire_champion":
			ui_sounds.play_effect("trained")
		"research":
			ui_sounds.play_effect("research")
		"elf_purchase":
			ui_sounds.play_effect("trade")


func _world_sound(key: String, point: Vector2, spacing_ms: int) -> void:
	if _hunter_blind() or simulation.tick < int(next_world_sound.get(key, 0)):
		return
	var gain := _hearing_gain(point)
	if gain > 0.0:
		combat_sounds.play_effect(key, gain, sound_random.randf_range(0.94, 1.06))
		next_world_sound[key] = simulation.tick + ceili(spacing_ms * 0.001 * simulation.ticks_per_second)


func _hearing_gain(point: Vector2) -> float:
	return 1.0 - smoothstep(4.0, IMPACT_HEARING_RADIUS, camera.focus.distance_to(point))


func _refresh_footsteps() -> void:
	var hunter: StaticBody3D = bodies.get(2)
	var rig: SuppliedActor = hunter.get_meta("rig") if hunter != null and hunter.visible else null
	var contact := rig.troll_foot_contact() if rig != null else -1
	if contact == last_foot_contact:
		return
	last_foot_contact = contact
	var now := Time.get_ticks_msec()
	if contact < 0 or now < next_footstep:
		return
	var gain := _hearing_gain(simulation.units[2].position)
	if gain > 0.0:
		footstep_variant = (footstep_variant + sound_random.randi_range(1, 2)) % 3
		combat_sounds.play_effect("step-%d" % (footstep_variant + 1), gain, sound_random.randf_range(0.93, 1.04))
		next_footstep = now + 125


func _builder_active() -> bool:
	return not hunter_side() and not spectator and not simulation.warband.champions.has(active_player)


func _hunter_blind() -> bool:
	return active_player == 2 and not simulation.hunt_started()


func _refresh_combat_sounds() -> void:
	music.check_danger(simulation, active_player, leader_id, spectator or _hunter_blind())
	builder_voice.check_alerts(simulation, active_player, _builder_active())
	if last_hunter_level < 10 and simulation.hero.level >= 10 and not _hunter_blind():
		var point: Vector2 = simulation.units[2].position
		notices.post("level", point if hunter_side() or simulation.elf_can_see(point) else Vector2.INF)
	if active_player == 2 and simulation.hero.level > last_hunter_level:
		ui_sounds.play_effect("level_up")
	last_hunter_level = simulation.hero.level
	if _hunter_blind():
		return
	for event: Dictionary in simulation.combat_audio:
		if int(event["id"]) <= last_combat_audio_id:
			continue
		last_combat_audio_id = int(event["id"])
		var point: Vector2 = event["point"]
		if event["key"] in ["blade", "bite", "collapse"]:
			if simulation.hunter_can_see(point) if hunter_side() else simulation.elf_can_see(point):
				_world_sound(event["key"], point, 140)
			continue
		if event["gate_owner"] == active_player or camera.focus.distance_squared_to(point) <= IMPACT_HEARING_RADIUS * IMPACT_HEARING_RADIUS:
			combat_sounds.play_effect(event["key"])
	_refresh_footsteps()


func _elf_panel_action(key: String) -> void:
	if key in ["hero_skills", "hero_stats"]:
		_open_tactics("skills" if key == "hero_skills" else "stats")
		return
	if key in ["attack_move", "move_order", "stop_order"]:
		_begin_combat_order(key)
		return
	if key == "ping":
		_begin_order("ping")
		return
	if active_player == 2 and key not in ["wolf_menu", "upgrade", "clear_building_queue", "summon_goblins"]:
		return
	match key:
		"build":
			_open_tactics("build")
		"upgrade":
			_upgrade_selected()
		"gate":
			_toggle_selected_gate()
		"research_menu", "shop_menu", "specialize_menu", "engineer_menu", "woodcutter_menu", "infantry_menu", "wolf_menu", "champion_menu":
			var menu: String = {"research_menu": "research", "shop_menu": "elf_shop", "woodcutter_menu": "woodcutters",
				"specialize_menu": "specialize", "engineer_menu": "engineers", "infantry_menu": "infantry",
				"wolf_menu": "wolves", "champion_menu": "champions"}[key]
			_open_tactics(menu)
		"clear_building_queue":
			_clear_selected_queue()
		"summon_goblins":
			if selected_building != null:
				var anchor: Vector2i = selected_building.get_meta("anchor")
				var summoned := _send_command({"type": "summon_goblins", "cell": anchor})
				$HUD/Status.text = tr("Гоблины выдвинулись к флажку") if summoned else tr("Нужен свободный выход из крепости")
		"remove":
			_begin_build("remove_wall")
		_:
			_begin_order(key)


func _open_selected_building_menu() -> void:
	if selected_building == null:
		return
	for key: String in ["research_menu", "specialize_menu", "engineer_menu", "infantry_menu", "woodcutter_menu", "wolf_menu", "shop_menu"]:
		if hunter_hud.building_actions[key].visible:
			_elf_panel_action(key)
			return


func _clear_selected_queue() -> void:
	var command: Dictionary
	if selected_building != null:
		command = {"type": "clear_building_queue", "cell": selected_building.get_meta("anchor")}
	elif selected_player == active_player:
		command = {"type": "cancel_move"}
	else:
		return
	if _send_command(command):
		$HUD/Status.text = "Очередь очищена"


func _refresh_income_popups(alpha: float) -> void:
	var active: Dictionary = {}
	var duration := float(simulation.income_pop_ticks())
	for award: Dictionary in simulation.gold_income_events:
		var cell: Vector2i = award["cell"]
		var body: StaticBody3D = building_bodies.get(cell)
		if body == null or not body.visible:
			continue
		var earned_tick := int(award["tick"])
		var age := clampf((simulation.tick - earned_tick + alpha) / duration, 0.0, 1.0)
		var id := Vector3i(cell.x, cell.y, earned_tick)
		active[id] = true
		var label: Label3D = income_popups.get(id)
		if label == null:
			label = Label3D.new()
			var resource: String = award.get("resource", "gold")
			var suffix: String = {"wood": tr(" др."), "crystals": tr(" кр.")}.get(resource, "")
			label.text = "+%d%s" % [int(award["amount"]), suffix]
			label.font_size = 36
			label.pixel_size = 0.009
			label.outline_size = 10
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			add_child(label)
			income_popups[id] = label
		var health_bar: WorldHealth = body.get_meta("health")
		var drift := float(posmod(earned_tick, 5) - 2) * 0.055
		label.position = body.position + Vector3(drift, health_bar.position.y + 0.10 + age * 0.85, 0.0)
		var fade := 1.0 - smoothstep(0.2, 1.0, age)
		var resource: String = award.get("resource", "gold")
		var tint: Color = {"wood": Color("#dcb082"), "crystals": Color("#a3d9ff")}.get(resource, Color("#ffe173"))
		tint.a = fade
		label.modulate = tint
		label.outline_modulate = Color(0.19, 0.14, 0.07, fade)
	for id: Vector3i in income_popups.keys():
		if not active.has(id):
			income_popups[id].queue_free()
			income_popups.erase(id)


func _refresh_damage_popups(alpha: float) -> void:
	var shown: Dictionary = {}
	var now := Time.get_ticks_msec()
	var viewer := "troll" if hunter_side() else "elves"
	if not _hunter_blind():
		for event: Dictionary in simulation.damage_events:
			if not event[viewer]:
				continue
			var target: Variant = event["target"]
			var body: StaticBody3D
			if target is Vector2i:
				body = building_bodies.get(target)
			elif target.begins_with("unit:"):
				body = bodies.get(int(target.get_slice(":", 1)))
			else:
				body = worker_bodies.get(int(target.get_slice(":", 1)))
			if body != null and not body.visible:
				continue
			var id: int = event["id"]
			var popup: Dictionary = damage_popups.get(id, {})
			var elapsed := (simulation.tick - int(event["tick"]) + alpha) / simulation.ticks_per_second
			var age := maxf(elapsed, (now - int(popup.get("started", now))) / 1000.0) / 0.9
			if popup.is_empty():
				if age >= 1.0:
					continue
				var number := Label3D.new()
				number.font_size = 42
				number.pixel_size = 0.01
				number.outline_size = 10
				number.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				number.no_depth_test = true
				add_child(number)
				popup = {"label": number, "started": now}
				damage_popups[id] = popup
			shown[id] = true
			var label: Label3D = popup["label"]
			label.visible = age < 1.0
			if not label.visible:
				continue
			var amount := float(event["amount"])
			var text := "−" + ("%.1f" % amount).trim_suffix(".0") if amount >= 0.05 else "<0.1"
			if label.text != text:
				label.text = text
			var height := 1.75
			if body != null and body.has_meta("health"):
				var health: WorldHealth = body.get_meta("health")
				height = health.position.y + 0.35
			elif target is Vector2i:
				height = _building_mesh(event["kind"]).size.y + 0.45
			elif target == "unit:2":
				height = 3.1
			var drift := float(posmod(id, 7) - 3) * 0.11
			label.position = _world(event["point"]) + Vector3(drift, height + age * 1.0, 0.0)
			var fade := 1.0 - smoothstep(0.35, 1.0, age)
			var tint := Color("#ffc276") if event["periodic"] else Color("#ff8c76")
			tint.a = fade
			label.modulate = tint
			label.outline_modulate = Color(0.17, 0.04, 0.035, fade)
	for id: int in damage_popups.keys():
		if not shown.has(id):
			damage_popups[id]["label"].queue_free()
			damage_popups.erase(id)


func _refresh_hunter_impacts() -> void:
	var viewer := "troll" if hunter_side() else "elves"
	var hunter: StaticBody3D = bodies.get(2)
	for event: Dictionary in simulation.damage_events:
		var id: int = event["id"]
		if id <= last_impact_id:
			continue
		last_impact_id = id
		var kind: String = event.get("impact", "")
		if kind != "melee" or not event[viewer] or _hunter_blind():
			continue
		if hunter != null and not hunter.visible:
			continue
		if simulation.tick - int(event["tick"]) > simulation.ticks_per_second / 2.0:
			continue
		var impact := HunterImpact.new()
		add_child(impact)
		impact.position = _world(event["point"]) + Vector3.UP * 1.25
		impact.burst(kind, id)


func _send_command(command: Dictionary, queued: bool = false) -> bool:
	if queued:
		command["queued"] = true
	if online_match:
		return get_node("/root/LanSession").issue(command)
	var accepted := simulation.apply_command(active_player, command)
	if accepted:
		_command_feedback(command)
	return accepted


func _command_feedback(command: Dictionary) -> void:
	var order := str(command.get("type", ""))
	if _builder_active() and builder_voice.acknowledge(order):
		return
	match order:
		"buy_item", "sell_item", "buy_stat":
			ui_sounds.play_effect("trade")
		"craft":
			ui_sounds.play_effect("forge")
		"summon_goblins":
			ui_sounds.play_effect("trained", 1.0, 0.75)
		"toggle_gate":
			ui_sounds.play_effect("gate")
		"move_to", "attack_move", "group_order", "attack", "gather_wood", "repair", "visit_shop", "build_structure", "place_wall", "build_camp", "build_gate", "build_tower":
			ui_sounds.play_effect("command")


func _send_hunter_command(command: Dictionary) -> bool:
	return _send_command(command) if active_player == 2 else false


func _network_started(map_name: String) -> void:
	chat.reset()
	var notice := tr("Карта по итогам голосования · %s") % tr(map_name)
	$HUD/Status.text = notice
	await get_tree().create_timer(3.0).timeout
	if $HUD/Status.text == notice:
		$HUD/Status.text = ""


func _network_closed(message: String) -> void:
	if not is_inside_tree():
		return
	$HUD/Status.text = message
	set_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)
	online_match = false
	get_tree().change_scene_to_file.call_deferred("res://view/menu.tscn")


func _network_rejected() -> void:
	$HUD/Status.text = "Приказ отклонён"
